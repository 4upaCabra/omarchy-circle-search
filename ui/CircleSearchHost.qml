import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons as Commons

Scope {
  id: host

  Commons.Translations {
    id: i18n
    directory: Qt.resolvedUrl("../i18n")
  }
  readonly property alias strings: i18n

  // idle | capturing | selecting | selected | settings_only
  property string phase: "idle"
  property var cfg: ({
    defaultSearchEngine: "google_lens",
    searchAutoPaste: true,
    searchAutoPasteDelaySec: 2.2,
    geminiWebappUrl: "https://gemini.google.com/app?hl=ru",
    geminiDefaultPrompt: "Объясни, что на картинке",
    geminiAutoSend: true,
    geminiNewWindow: false,
    geminiLaunchDelaySec: 2.5,
    closeAfterBrowserSearch: true
  })

  property var targetScreen: null
  property string shotPath: ""
  property string cropPath: ""
  property rect selRect: Qt.rect(0, 0, 0, 0)
  property bool settingsOpen: false
  property string statusBanner: ""
  property string cfgSaveState: "" // "" | "saving" | "saved" | "error"
  property string cfgSaveError: ""

  // QR state
  property var qrItems: []
  property var pendingAction: null

  readonly property string baseDir: {
    var raw = decodeURIComponent(String(Qt.resolvedUrl("..")).replace(/^file:\/\//, ""))
    return raw.endsWith("/") ? raw : (raw + "/")
  }
  readonly property string captureScript: baseDir + "backend/capture.sh"
  readonly property string configPy: baseDir + "backend/config.py"
  readonly property string searchPy: baseDir + "backend/search.py"
  readonly property string qrPy: baseDir + "backend/qr.py"
  readonly property string aiPy: baseDir + "backend/ai.py"

  property var missingDeps: []

  function sanitizePlainText(value) {
    return String(value || "")
      .replace(/[\u0000-\u001F\u007F]+/g, " ")
      .replace(/</g, "‹")
      .replace(/>/g, "›")
      .trim()
      .slice(0, 400)
  }

  function notify(msg) {
    Quickshell.execDetached([
      "omarchy-notification-send",
      "--app-name", "Circle to Search",
      "-g", "󰍉",
      "Circle to Search",
      sanitizePlainText(msg)
    ])
  }

  function findFocusedScreen() {
    var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    for (var i = 0; i < Quickshell.screens.length; i++) {
      if (Quickshell.screens[i].name === name) return Quickshell.screens[i]
    }
    return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
  }

  function clearResults() {
    qrItems = []
    pendingAction = null
    statusBanner = ""
  }

  function cleanFiles(paths) {
    var valid = []
    if (Array.isArray(paths)) {
      for (var i = 0; i < paths.length; i++) {
        var p = String(paths[i] || "").trim()
        if (p) valid.push(p)
      }
    }
    if (valid.length === 0) return
    Quickshell.execDetached([captureScript, "clean"].concat(valid))
  }

  function hideOverlayKeepFiles() {
    phase = "idle"
    settingsOpen = false
    shotPath = ""
    cropPath = ""
    selRect = Qt.rect(0, 0, 0, 0)
    clearResults()
    shotProc.running = false
    cropProc.running = false
    qrProc.running = false
  }

  function reset() {
    var oldShot = shotPath
    var oldCrop = cropPath
    hideOverlayKeepFiles()
    if (!webappProc.running && !searchProc.running && !copyImgProc.running && !saveImgProc.running) {
      Quickshell.execDetached([captureScript, "clean"])
    } else {
      cleanFiles([oldShot, oldCrop])
    }
  }

  function readConfig() {
    if (cfgReadProc.running) return
    cfgReadProc.command = ["python3", "-I", configPy, "read"]
    cfgReadProc.running = true
  }

  function saveConfig(patch) {
    cfgWriteProc.running = false
    cfgSaveState = "saving"
    cfgSaveError = ""
    cfgWriteProc.pendingPayload = JSON.stringify(patch)
    cfgWriteProc.command = ["python3", "-I", configPy, "write"]
    cfgWriteProc.stdinEnabled = true
    cfgWriteProc.running = true
  }

  function start() {
    if (phase !== "idle" && phase !== "settings_only") {
      reset()
      return
    }
    if (missingDeps.length > 0) {
      notify(i18n.t("notify.missingDeps").arg(missingDeps.join(", ")))
      return
    }
    readConfig()
    clearResults()
    settingsOpen = false
    targetScreen = findFocusedScreen()
    phase = "capturing"
    shotProc.command = [captureScript, "shot", targetScreen ? targetScreen.name : ""]
    shotProc.running = true
  }

  function openSettingsStandalone() {
    readConfig()
    cfgSaveState = ""
    cfgSaveError = ""
    if (phase === "idle") {
      targetScreen = findFocusedScreen()
      phase = "settings_only"
    }
    settingsOpen = true
  }

  function updateSelection(x, y, w, h, viewW, viewH) {
    var oldCrop = cropPath
    selRect = Qt.rect(x, y, w, h)
    cropPath = ""
    clearResults()
    if (oldCrop) cleanFiles([oldCrop])
    if (!shotPath) return
    phase = "selected"
    cropProc.running = false
    var vw = viewW || (targetScreen ? targetScreen.width : 0)
    var vh = viewH || (targetScreen ? targetScreen.height : 0)
    cropProc.command = [
      captureScript, "crop", shotPath,
      String(x), String(y), String(w), String(h), String(vw), String(vh)
    ]
    cropProc.running = true
  }

  function runQrScan() {
    if (!cropPath) return
    qrProc.running = false
    qrProc.command = ["python3", "-I", qrPy, cropPath]
    qrProc.running = true
  }

  function searchImage(engineId) {
    if (!cropPath) {
      if (cropProc.running) pendingAction = { type: "search", engineId: engineId }
      return
    }
    if (searchProc.running) return
    var target = engineId || cfg.defaultSearchEngine || "google_lens"
    var activeShot = shotPath
    var activeCrop = cropPath
    var closeAfter = cfg.closeAfterBrowserSearch !== false
    searchProc.cleanupFiles = closeAfter ? [activeShot, activeCrop] : []
    searchProc.lastError = ""
    searchProc.command = ["python3", "-I", searchPy, "image", target, activeCrop]
    searchProc.running = true
    if (closeAfter) hideOverlayKeepFiles()
  }

  function openExternalUrl(url) {
    if (!url) return
    urlProc.running = false
    urlProc.command = ["python3", "-I", searchPy, "url", String(url)]
    urlProc.running = true
  }

  function copyCropImage(closeOverlay) {
    if (!cropPath) {
      if (cropProc.running) pendingAction = { type: "copy", closeOverlay: Boolean(closeOverlay) }
      return
    }
    if (copyImgProc.running) return
    var activeShot = shotPath
    var activeCrop = cropPath
    var shouldClose = Boolean(closeOverlay)
    copyImgProc.cleanupFiles = shouldClose ? [activeShot, activeCrop] : []
    copyImgProc.notifyOnDone = shouldClose
    copyImgProc.command = [captureScript, "copy-image", activeCrop]
    copyImgProc.running = true
    if (shouldClose) hideOverlayKeepFiles()
    else statusBanner = i18n.t("status.copiedImage")
  }

  function saveCropImage(closeOverlay) {
    if (!cropPath) {
      if (cropProc.running) pendingAction = { type: "save", closeOverlay: Boolean(closeOverlay) }
      return
    }
    if (saveImgProc.running) return
    var activeShot = shotPath
    var activeCrop = cropPath
    var shouldClose = Boolean(closeOverlay)
    saveImgProc.cleanupFiles = shouldClose ? [activeShot, activeCrop] : []
    saveImgProc.command = [captureScript, "save-image", activeCrop]
    saveImgProc.running = true
    if (shouldClose) hideOverlayKeepFiles()
  }

  function copyTextToClipboard(text) {
    var val = String(text || "")
    if (!val) return
    copyTextProc.running = false
    copyTextProc.pendingText = val
    copyTextProc.command = [captureScript, "copy-text"]
    copyTextProc.stdinEnabled = true
    copyTextProc.running = true
    statusBanner = i18n.t("status.copiedText")
  }

  function askGemini(promptText, newWindowOverride) {
    if (!cropPath) {
      if (cropProc.running) {
        pendingAction = {
          type: "gemini",
          promptText: promptText,
          newWindowOverride: newWindowOverride
        }
      }
      return
    }
    if (webappProc.running) return
    var userPrompt = String(promptText || "").trim()
    var useNew = (typeof newWindowOverride === "boolean") ? newWindowOverride : Boolean(cfg.geminiNewWindow)
    var webPayload = {
      provider: "gemini_webapp",
      image_path: cropPath,
      prompt: userPrompt || (cfg.geminiDefaultPrompt || i18n.t("gemini.defaultPrompt")),
      new_window: useNew
    }
    webappProc.cleanupFiles = [shotPath, cropPath]
    webappProc.pendingJson = JSON.stringify(webPayload)
    webappProc.lastError = ""
    webappProc.command = ["python3", "-I", aiPy]
    webappProc.stdinEnabled = true
    webappProc.running = true

    // Immediately hide overlay so Gemini web app can take keyboard focus cleanly;
    // files stay on disk until webappProc exits.
    hideOverlayKeepFiles()
  }

  IpcHandler {
    target: "circlesearch"
    function start(): void { host.start() }
    function settings(): void { host.openSettingsStandalone() }
    function cancel(): void { host.reset() }
  }

  Component.onCompleted: {
    readConfig()
    checkProc.command = [captureScript, "check"]
    checkProc.running = true
  }

  Process {
    id: checkProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var missing = []
        var lines = String(text || "").split("\n")
        for (var i = 0; i < lines.length; i++) {
          var line = lines[i].trim()
          if (line.indexOf("MISSING\t") === 0) missing.push(line.slice(8))
        }
        host.missingDeps = missing
      }
    }
  }

  Process {
    id: cfgReadProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var parsed = JSON.parse(text || "{}")
          if (parsed && typeof parsed === "object") host.cfg = Object.assign({}, host.cfg, parsed)
        } catch (e) {}
      }
    }
  }

  Process {
    id: cfgWriteProc
    property string pendingPayload: ""
    onStarted: {
      write(pendingPayload)
      pendingPayload = ""
      stdinEnabled = false
    }
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var parsed = JSON.parse(text || "{}")
          if (parsed && typeof parsed === "object" && !parsed.error) {
            host.cfg = Object.assign({}, host.cfg, parsed)
            host.cfgSaveState = "saved"
            host.cfgSaveError = ""
            host.statusBanner = i18n.t("status.settingsSaved")
            host.notify(i18n.t("notify.settingsSaved"))
          } else {
            host.cfgSaveState = "error"
            host.cfgSaveError = (parsed && parsed.error) ? String(parsed.error) : i18n.t("settings.saveFailed")
          }
        } catch (e) {
          host.cfgSaveState = "error"
          host.cfgSaveError = i18n.t("notify.configParseError")
        }
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var err = String(text || "").trim()
        if (err && host.cfgSaveState === "saving") {
          host.cfgSaveState = "error"
          host.cfgSaveError = err
        }
      }
    }
    onExited: function(code) {
      if (code !== 0 && host.cfgSaveState === "saving") {
        host.cfgSaveState = "error"
        if (!host.cfgSaveError) host.cfgSaveError = i18n.t("notify.configExitError").arg(code)
      }
    }
  }

  Process {
    id: shotProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var p = String(text || "").trim()
        if (host.phase !== "capturing") {
          if (p) host.cleanFiles([p])
          return
        }
        if (p) {
          host.shotPath = p
          host.phase = "selecting"
        } else {
          host.notify(i18n.t("notify.shotFailed"))
          host.reset()
        }
      }
    }
    onExited: function(code) {
      if (code !== 0 && host.phase === "capturing") {
        host.notify(i18n.t("notify.grimFailed"))
        host.reset()
      }
    }
  }

  Process {
    id: cropProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var p = String(text || "").trim()
        if (host.phase !== "selected") {
          if (p) host.cleanFiles([p])
          return
        }
        if (p) {
          host.cropPath = p
          host.runQrScan()
          var act = host.pendingAction
          host.pendingAction = null
          if (act) {
            if (act.type === "gemini") host.askGemini(act.promptText, act.newWindowOverride)
            else if (act.type === "search") host.searchImage(act.engineId)
            else if (act.type === "copy") host.copyCropImage(act.closeOverlay)
            else if (act.type === "save") host.saveCropImage(act.closeOverlay)
          }
        }
      }
    }
  }

  Process {
    id: qrProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (host.phase !== "selected") return
        try {
          var parsed = JSON.parse(text || "{}")
          host.qrItems = Array.isArray(parsed.qr) ? parsed.qr : []
        } catch (e) {
          host.qrItems = []
        }
      }
    }
  }

  Process {
    id: webappProc
    property string pendingJson: ""
    property string lastError: ""
    property var cleanupFiles: []
    onStarted: {
      write(pendingJson)
      pendingJson = ""
      stdinEnabled = false
    }
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var res = JSON.parse(text || "{}")
          if (!res.ok) webappProc.lastError = String(res.error || i18n.t("notify.geminiFailed"))
        } catch (e) {}
      }
    }
    onExited: function(code) {
      if (code !== 0 || webappProc.lastError) {
        host.notify(webappProc.lastError || i18n.t("notify.geminiFailed"))
      }
      var files = webappProc.cleanupFiles
      webappProc.cleanupFiles = []
      webappProc.lastError = ""
      host.cleanFiles(files)
    }
  }

  Process {
    id: searchProc
    property string lastError: ""
    property var cleanupFiles: []
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var res = JSON.parse(text || "{}")
          if (!res.ok) searchProc.lastError = String(res.error || i18n.t("notify.searchFailed"))
        } catch (e) {}
      }
    }
    onExited: function(code) {
      if (code !== 0 || searchProc.lastError) {
        host.notify(searchProc.lastError || i18n.t("notify.searchFailed"))
      }
      var files = searchProc.cleanupFiles
      searchProc.cleanupFiles = []
      searchProc.lastError = ""
      host.cleanFiles(files)
    }
  }

  Process { id: urlProc; stdout: StdioCollector { waitForEnd: true } }
  Process {
    id: copyImgProc
    property var cleanupFiles: []
    property bool notifyOnDone: false
    stdout: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      if (code === 0 && copyImgProc.notifyOnDone) {
        host.notify(i18n.t("status.copiedImage"))
      } else if (code !== 0) {
        host.notify(i18n.t("notify.copyFailed"))
      }
      var files = copyImgProc.cleanupFiles
      copyImgProc.cleanupFiles = []
      copyImgProc.notifyOnDone = false
      host.cleanFiles(files)
    }
  }
  Process {
    id: saveImgProc
    property var cleanupFiles: []
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var dest = String(text || "").trim()
        if (dest) {
          var msg = i18n.t("status.savedTo").arg(dest)
          if (host.phase !== "idle") host.statusBanner = msg
          host.notify(msg)
        }
      }
    }
    onExited: function(code) {
      if (code !== 0) {
        host.notify(i18n.t("notify.saveFailed"))
      }
      var files = saveImgProc.cleanupFiles
      saveImgProc.cleanupFiles = []
      host.cleanFiles(files)
    }
  }
  Process {
    id: copyTextProc
    property string pendingText: ""
    onStarted: {
      write(pendingText)
      pendingText = ""
      stdinEnabled = false
    }
    stdout: StdioCollector { waitForEnd: true }
  }

  Loader {
    id: overlayLoader
    active: host.phase === "selecting" || host.phase === "selected" || host.phase === "settings_only"
    source: Qt.resolvedUrl("OverlayWindow.qml")
    onLoaded: {
      if (item) item.host = host
    }
  }
}
