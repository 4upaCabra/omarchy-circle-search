import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons as Commons

PanelWindow {
  id: win

  property var host: null

  screen: host ? host.targetScreen : null
  anchors { top: true; left: true; right: true; bottom: true }
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  visible: host !== null && (host.phase === "settings_only" || bgImg.status === Image.Ready)

  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "circle-search"

  readonly property color accentColor: Commons.Color.accent || "#8ab4f8"
  readonly property color bgSurface: Commons.Color.background || "#14161a"
  readonly property color fgColor: Commons.Color.foreground || "#e4e6eb"
  readonly property color mutedColor: Commons.Color.muted || "#8e95a2"
  readonly property string uiFont: Commons.Style.font.family
  readonly property int uiFontBody: Math.round(Commons.Style.font.body * 1.05)
  readonly property int uiFontSmall: Math.round(Commons.Style.font.bodySmall * 1.05)
  readonly property int uiFontIcon: Math.round(Commons.Style.font.icon * 1.05)
  readonly property int uiRadius: Commons.Style.cornerRadius > 0 ? Commons.Style.cornerRadius : 10

  readonly property bool isSettingsOnly: host ? host.phase === "settings_only" : false
  readonly property bool hasSelection: host ? (host.phase === "selected" && host.selRect.width >= 12 && host.selRect.height >= 12) : false
  readonly property real selX: host ? host.selRect.x : 0
  readonly property real selY: host ? host.selRect.y : 0
  readonly property real selW: host ? host.selRect.width : 0
  readonly property real selH: host ? host.selRect.height : 0

  // Drawing state (rectangle only)
  property bool drawing: false
  property real startX: 0
  property real startY: 0
  property real curX: 0
  property real curY: 0

  readonly property real liveX: Math.max(0, Math.min(startX, curX))
  readonly property real liveY: Math.max(0, Math.min(startY, curY))
  readonly property real liveW: Math.min(win.width - liveX, Math.abs(curX - startX))
  readonly property real liveH: Math.min(win.height - liveY, Math.abs(curY - startY))

  readonly property bool hasActiveCutout: !win.isSettingsOnly && (win.drawing ? (win.liveW >= 2 && win.liveH >= 2) : win.hasSelection)
  readonly property real cutX: win.drawing ? win.liveX : win.selX
  readonly property real cutY: win.drawing ? win.liveY : win.selY
  readonly property real cutW: win.drawing ? win.liveW : win.selW
  readonly property real cutH: win.drawing ? win.liveH : win.selH

  readonly property real bracketLen: Math.max(8, Math.min(20, win.cutW / 3, win.cutH / 3))
  readonly property real bracketThickness: 3
  readonly property real bracketRadius: 3

  // Corner handle resize / box move state
  property string activeHandle: ""
  property rect dragOrigRect: Qt.rect(0, 0, 0, 0)
  property bool movingSelection: false

  function restoreKeyFocus() {
    Qt.callLater(function() {
      if (win.visible && !actionPill.promptFocused && !(host && host.settingsOpen)) {
        keyRoot.forceActiveFocus()
      }
    })
  }

  onVisibleChanged: {
    if (visible) win.restoreKeyFocus()
  }

  function commitRect() {
    if (!host) return
    var x = win.liveX
    var y = win.liveY
    var w = win.liveW
    var h = win.liveH
    if (w >= 12 && h >= 12) {
      host.updateSelection(x, y, w, h, win.width, win.height)
    }
  }

  function handleCloseEscape() {
    if (!host) return
    if (host.settingsOpen) {
      host.settingsOpen = false
      if (isSettingsOnly) host.reset()
      else win.restoreKeyFocus()
      return
    }
    if (actionPill.promptOpen) {
      actionPill.closePrompt()
      win.restoreKeyFocus()
      return
    }
    if (actionPill.enginePickerOpen || actionPill.geminiMenuOpen) {
      actionPill.enginePickerOpen = false
      actionPill.geminiMenuOpen = false
      win.restoreKeyFocus()
      return
    }
    host.reset()
  }

  readonly property bool navShortcutsEnabled: win.hasSelection
    && !win.isSettingsOnly
    && !(host && host.settingsOpen)
    && !actionPill.promptFocused

  Item {
    id: keyRoot
    anchors.fill: parent
    focus: true
    Keys.priority: Keys.BeforeItem

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        win.handleCloseEscape()
        event.accepted = true
        return
      }
      if (!win.navShortcutsEnabled) return

      var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
      var k = event.key
      var sc = event.nativeScanCode

      if (ctrl && (k === Qt.Key_C || k === 0x0421 || k === 0x0441 || sc === 54)) {
        if (host) host.copyCropImage(true)
        event.accepted = true
        return
      }
      if (ctrl && (k === Qt.Key_S || k === 0x042B || k === 0x044B || sc === 39)) {
        if (host) host.saveCropImage(true)
        event.accepted = true
        return
      }
      if (k === Qt.Key_Return || k === Qt.Key_Enter) {
        if (event.modifiers & Qt.ShiftModifier) actionPill.triggerGemini()
        else if (host) host.searchImage(actionPill.selectedEngine)
        event.accepted = true
        return
      }
      if (k === Qt.Key_Tab || k === Qt.Key_Slash || event.text === "/") {
        actionPill.openPrompt()
        event.accepted = true
        return
      }
    }

    // Frozen desktop image
    Image {
      id: bgImg
      anchors.fill: parent
      visible: !win.isSettingsOnly
      source: (host && host.shotPath && !win.isSettingsOnly) ? ("file://" + host.shotPath) : ""
      fillMode: Image.PreserveAspectCrop
      cache: false
      asynchronous: false
    }

    // Scrim outside active selection cutout
    Rectangle {
      anchors.fill: parent
      visible: !win.isSettingsOnly && !win.hasActiveCutout
      color: "#66000000"
    }

    Item {
      anchors.fill: parent
      visible: win.hasActiveCutout

      Rectangle { x: 0; y: 0; width: parent.width; height: Math.max(0, win.cutY); color: "#77000000" }
      Rectangle { x: 0; y: win.cutY + win.cutH; width: parent.width; height: Math.max(0, parent.height - (win.cutY + win.cutH)); color: "#77000000" }
      Rectangle { x: 0; y: win.cutY; width: Math.max(0, win.cutX); height: win.cutH; color: "#77000000" }
      Rectangle { x: win.cutX + win.cutW; y: win.cutY; width: Math.max(0, parent.width - (win.cutX + win.cutW)); height: win.cutH; color: "#77000000" }
    }

    // Settings-only translucent backdrop
    Rectangle {
      anchors.fill: parent
      visible: win.isSettingsOnly
      color: "#88000000"
      MouseArea {
        anchors.fill: parent
        onClicked: win.handleCloseEscape()
      }
    }

    // Primary drawing MouseArea (new rectangle selection)
    MouseArea {
      id: drawArea
      anchors.fill: parent
      visible: !win.isSettingsOnly && !(host && host.settingsOpen)
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.CrossCursor

      onPressed: function(mouse) {
        if (mouse.button === Qt.RightButton) {
          win.handleCloseEscape()
          return
        }
        actionPill.enginePickerOpen = false
        actionPill.geminiMenuOpen = false
        win.drawing = true
        win.startX = mouse.x
        win.startY = mouse.y
        win.curX = mouse.x
        win.curY = mouse.y
      }

      onPositionChanged: function(mouse) {
        if (!win.drawing) return
        win.curX = mouse.x
        win.curY = mouse.y
      }

      onReleased: function(mouse) {
        if (!win.drawing) return
        win.curX = mouse.x
        win.curY = mouse.y
        win.drawing = false
        win.commitRect()
        win.restoreKeyFocus()
      }
    }

    // Selection frame with Lens-style corner brackets, move & corner resize
    Item {
      id: selectionBox
      visible: win.hasActiveCutout
      x: win.cutX
      y: win.cutY
      width: win.cutW
      height: win.cutH

      // Subtle hairline outline so selection stays clear on bright backgrounds
      Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.25)
      }

      // 4 L-shaped corner brackets
      // Top-left
      Rectangle { x: -1; y: -1; width: win.bracketLen; height: win.bracketThickness; radius: win.bracketRadius; color: win.accentColor }
      Rectangle { x: -1; y: -1; width: win.bracketThickness; height: win.bracketLen; radius: win.bracketRadius; color: win.accentColor }
      // Top-right
      Rectangle { x: parent.width - win.bracketLen + 1; y: -1; width: win.bracketLen; height: win.bracketThickness; radius: win.bracketRadius; color: win.accentColor }
      Rectangle { x: parent.width - win.bracketThickness + 1; y: -1; width: win.bracketThickness; height: win.bracketLen; radius: win.bracketRadius; color: win.accentColor }
      // Bottom-left
      Rectangle { x: -1; y: parent.height - win.bracketThickness + 1; width: win.bracketLen; height: win.bracketThickness; radius: win.bracketRadius; color: win.accentColor }
      Rectangle { x: -1; y: parent.height - win.bracketLen + 1; width: win.bracketThickness; height: win.bracketLen; radius: win.bracketRadius; color: win.accentColor }
      // Bottom-right
      Rectangle { x: parent.width - win.bracketLen + 1; y: parent.height - win.bracketThickness + 1; width: win.bracketLen; height: win.bracketThickness; radius: win.bracketRadius; color: win.accentColor }
      Rectangle { x: parent.width - win.bracketThickness + 1; y: parent.height - win.bracketLen + 1; width: win.bracketThickness; height: win.bracketLen; radius: win.bracketRadius; color: win.accentColor }

      // Move selection by dragging inside
      MouseArea {
        id: dragArea
        anchors.fill: parent
        visible: win.hasSelection && !win.drawing && !(host && host.settingsOpen)
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property real pressGlobalX: 0
        property real pressGlobalY: 0
        property bool moved: false

        onPressed: function(mouse) {
          var g = mapToItem(win.contentItem, mouse.x, mouse.y)
          pressGlobalX = g.x
          pressGlobalY = g.y
          moved = false
          win.movingSelection = true
          win.dragOrigRect = Qt.rect(win.selX, win.selY, win.selW, win.selH)
        }
        onPositionChanged: function(mouse) {
          if (!pressed || !host) return
          var g = mapToItem(win.contentItem, mouse.x, mouse.y)
          var dx = g.x - pressGlobalX
          var dy = g.y - pressGlobalY
          if (Math.abs(dx) >= 2 || Math.abs(dy) >= 2) moved = true
          var r = win.dragOrigRect
          var nx = Math.max(0, Math.min(win.width - r.width, r.x + dx))
          var ny = Math.max(0, Math.min(win.height - r.height, r.y + dy))
          host.selRect = Qt.rect(nx, ny, r.width, r.height)
        }
        onReleased: {
          win.movingSelection = false
          if (moved && host) {
            host.updateSelection(host.selRect.x, host.selRect.y, host.selRect.width, host.selRect.height, win.width, win.height)
          }
          moved = false
        }
      }

      // Corner resize handles (invisible hit zones over brackets)
      Repeater {
        model: [
          { id: "tl", hx: -9, hy: -9, cur: Qt.SizeFDiagCursor },
          { id: "tr", hx: selectionBox.width - 9, hy: -9, cur: Qt.SizeBDiagCursor },
          { id: "bl", hx: -9, hy: selectionBox.height - 9, cur: Qt.SizeBDiagCursor },
          { id: "br", hx: selectionBox.width - 9, hy: selectionBox.height - 9, cur: Qt.SizeFDiagCursor }
        ]
        delegate: MouseArea {
          required property var modelData
          visible: win.hasSelection && !win.drawing && !(host && host.settingsOpen)
          x: modelData.hx
          y: modelData.hy
          width: 18
          height: 18
          cursorShape: modelData.cur
          property real pressGlobalX: 0
          property real pressGlobalY: 0

          onPressed: function(mouse) {
            var g = mapToItem(win.contentItem, mouse.x, mouse.y)
            pressGlobalX = g.x
            pressGlobalY = g.y
            win.activeHandle = modelData.id
            win.dragOrigRect = Qt.rect(win.selX, win.selY, win.selW, win.selH)
          }
          onPositionChanged: function(mouse) {
            if (!pressed || !host) return
            var g = mapToItem(win.contentItem, mouse.x, mouse.y)
            var dx = g.x - pressGlobalX
            var dy = g.y - pressGlobalY
            var r = win.dragOrigRect
            var nx = r.x, ny = r.y, nw = r.width, nh = r.height
            if (modelData.id === "tl" || modelData.id === "bl") {
              nx = Math.max(0, Math.min(r.x + r.width - 16, r.x + dx))
              nw = (r.x + r.width) - nx
            }
            if (modelData.id === "tr" || modelData.id === "br") {
              nw = Math.max(16, Math.min(win.width - r.x, r.width + dx))
            }
            if (modelData.id === "tl" || modelData.id === "tr") {
              ny = Math.max(0, Math.min(r.y + r.height - 16, r.y + dy))
              nh = (r.y + r.height) - ny
            }
            if (modelData.id === "bl" || modelData.id === "br") {
              nh = Math.max(16, Math.min(win.height - r.y, r.height + dy))
            }
            host.selRect = Qt.rect(nx, ny, nw, nh)
          }
          onReleased: {
            win.activeHandle = ""
            if (host) {
              host.updateSelection(host.selRect.x, host.selRect.y, host.selRect.width, host.selRect.height, win.width, win.height)
            }
          }
        }
      }
    }

    // Top minimal hint bar
    Rectangle {
      id: topHintBar
      visible: !win.isSettingsOnly && !(host && host.settingsOpen)
      anchors.top: parent.top
      anchors.topMargin: 16
      anchors.horizontalCenter: parent.horizontalCenter
      height: 36
      width: topRow.implicitWidth + 22
      radius: win.uiRadius
      color: Qt.rgba(win.bgSurface.r, win.bgSurface.g, win.bgSurface.b, 0.92)
      border.width: 1
      border.color: Qt.rgba(win.fgColor.r, win.fgColor.g, win.fgColor.b, 0.16)

      Row {
        id: topRow
        anchors.centerIn: parent
        spacing: 10

        Text {
          textFormat: Text.PlainText
          anchors.verticalCenter: parent.verticalCenter
          text: (host && host.statusBanner) ? host.statusBanner
            : (win.hasSelection ? "Enter — поиск · Shift+Enter — Gemini · Ctrl+C / Ctrl+S · Esc — выход" : "Выделите область рамкой · Esc — отмена")
          color: win.fgColor
          font.family: win.uiFont
          font.pixelSize: win.uiFontSmall
        }

        Rectangle {
          width: 26; height: 26; radius: Math.min(6, win.uiRadius)
          color: gearHover.containsMouse ? Qt.rgba(win.fgColor.r, win.fgColor.g, win.fgColor.b, 0.14) : "transparent"
          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "󰒓"
            color: win.fgColor
            font.family: win.uiFont
            font.pixelSize: win.uiFontIcon
          }
          MouseArea {
            id: gearHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (host) host.settingsOpen = true
          }
        }

        Rectangle {
          width: 26; height: 26; radius: Math.min(6, win.uiRadius)
          color: closeHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.25) : "transparent"
          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "✕"
            color: win.fgColor
            font.family: win.uiFont
            font.pixelSize: win.uiFontSmall
          }
          MouseArea {
            id: closeHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: win.handleCloseEscape()
          }
        }
      }
    }

    // Action pill below/above selection
    ActionPill {
      id: actionPill
      host: win.host
      overlayWin: win
      shown: !win.isSettingsOnly && win.hasSelection && !win.drawing && !win.movingSelection && !win.activeHandle && !(host && host.settingsOpen)
      onPromptOpenChanged: if (!promptOpen) win.restoreKeyFocus()
      x: Math.max(12, Math.min(win.width - width - 12, win.selX + win.selW / 2 - width / 2))
      y: (win.selY + win.selH + height + 14 <= win.height)
        ? (win.selY + win.selH + 10)
        : Math.max(60, win.selY - height - 10)
    }

    // Settings modal
    SettingsDialog {
      id: settingsDialog
      host: win.host
      visible: host !== null && host.settingsOpen
      anchors.centerIn: parent
      onCloseRequested: win.handleCloseEscape()
    }
  }
}
