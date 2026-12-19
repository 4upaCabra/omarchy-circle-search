import QtQuick
import qs.Commons as Commons

Rectangle {
  id: dlg

  property var host: null
  signal closeRequested()

  readonly property color accentColor: Commons.Color.accent || "#8ab4f8"
  readonly property color bgSurface: Commons.Color.background || "#14161a"
  readonly property color fgColor: Commons.Color.foreground || "#e4e6eb"
  readonly property color mutedColor: Commons.Color.muted || "#8e95a2"
  readonly property color okColor: "#50c878"
  readonly property color errColor: Commons.Color.urgent || "#e06c75"
  readonly property string uiFont: Commons.Style.font.family
  readonly property int uiFontBody: Math.round(Commons.Style.font.body * 1.05)
  readonly property int uiFontSmall: Math.round(Commons.Style.font.bodySmall * 1.05)
  readonly property int uiFontTitle: Math.round(Commons.Style.font.title * 1.05)
  readonly property int uiFontHeading: Math.round(Commons.Style.font.heading * 1.05)
  readonly property int uiRadius: Commons.Style.cornerRadius > 0 ? Commons.Style.cornerRadius : 12

  property string draftSearchEngine: "google_lens"
  property bool draftSearchAutoPaste: true
  property bool draftGeminiAutoSend: true
  property bool draftGeminiNewWindow: false
  property bool draftCloseAfterBrowser: true

  property bool userDirty: false
  property bool awaitingSaveClose: false

  function syncFromHost() {
    if (!host || !host.cfg) return
    var c = host.cfg
    draftSearchEngine = c.defaultSearchEngine || "google_lens"
    draftSearchAutoPaste = c.searchAutoPaste !== false
    draftGeminiAutoSend = c.geminiAutoSend !== false
    draftGeminiNewWindow = c.geminiNewWindow === true
    draftCloseAfterBrowser = c.closeAfterBrowserSearch !== false

    searchDelayInput.text = Commons.I18n.formatNumber(c.searchAutoPasteDelaySec !== undefined ? Number(c.searchAutoPasteDelaySec) : 2.2, 1)
    geminiWebappUrlInput.text = c.geminiWebappUrl || "https://gemini.google.com/app?hl=ru"
    geminiPromptInput.text = c.geminiDefaultPrompt || (host ? host.strings.t("gemini.defaultPrompt") : "")
    geminiDelayInput.text = Commons.I18n.formatNumber(c.geminiLaunchDelaySec !== undefined ? Number(c.geminiLaunchDelaySec) : 2.5, 1)

    userDirty = false
    awaitingSaveClose = false
    savedCloseTimer.stop()
  }

  onVisibleChanged: {
    if (visible) {
      if (host) {
        host.cfgSaveState = ""
        host.cfgSaveError = ""
      }
      syncFromHost()
    } else {
      awaitingSaveClose = false
      savedCloseTimer.stop()
    }
  }
  Component.onCompleted: syncFromHost()

  Timer {
    id: savedCloseTimer
    interval: 700
    onTriggered: {
      dlg.awaitingSaveClose = false
      dlg.closeRequested()
    }
  }

  Connections {
    target: host
    function onCfgChanged() {
      if (dlg.visible && !dlg.userDirty) dlg.syncFromHost()
    }
    function onCfgSaveStateChanged() {
      if (!host || !dlg.visible) return
      if (host.cfgSaveState === "saved" && dlg.awaitingSaveClose) {
        dlg.userDirty = false
        savedCloseTimer.restart()
      } else if (host.cfgSaveState === "error") {
        dlg.awaitingSaveClose = false
      }
    }
  }

  width: 580
  height: Math.min(630, col.implicitHeight + 38)
  radius: dlg.uiRadius
  color: bgSurface
  border.width: 1
  border.color: Qt.rgba(fgColor.r, fgColor.g, fgColor.b, 0.2)

  MouseArea { anchors.fill: parent } // block backdrop close inside dialog

  Flickable {
    anchors.fill: parent
    anchors.margins: 18
    contentHeight: col.implicitHeight
    clip: true

    Column {
      id: col
      width: parent.width
      spacing: 12

      Row {
        width: parent.width
        Text {
          textFormat: Text.PlainText
          width: parent.width - 26
          anchors.verticalCenter: parent.verticalCenter
          text: host ? host.strings.t("settings.title") : ""
          color: dlg.fgColor
          font.family: dlg.uiFont
          font.pixelSize: dlg.uiFontHeading
          font.weight: Font.Bold
        }
        Rectangle {
          width: 26; height: 26; radius: Math.min(6, dlg.uiRadius)
          anchors.verticalCenter: parent.verticalCenter
          color: closeDlgHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.25) : "transparent"
          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "✕"
            color: dlg.mutedColor
            font.family: dlg.uiFont
            font.pixelSize: dlg.uiFontTitle
          }
          MouseArea {
            id: closeDlgHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: dlg.closeRequested()
          }
        }
      }

      // Search engine default
      Text {
        textFormat: Text.PlainText
        text: host ? host.strings.t("settings.searchSection") : ""
        color: dlg.mutedColor
        font.family: dlg.uiFont
        font.pixelSize: dlg.uiFontSmall
        wrapMode: Text.Wrap
        width: parent.width
      }
      Row {
        spacing: 6
        Repeater {
          model: [
            { id: "google_lens" },
            { id: "yandex" }
          ]
          delegate: Rectangle {
            required property var modelData
            height: 30; width: seTxt.implicitWidth + 16; radius: Math.min(7, dlg.uiRadius)
            color: dlg.draftSearchEngine === modelData.id ? dlg.accentColor : Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.1)
            Text {
              id: seTxt
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: modelData.id === "yandex" ? (host ? host.strings.t("engine.yandex") : "Yandex") : "Google Lens"
              color: dlg.draftSearchEngine === modelData.id ? dlg.bgSurface : dlg.fgColor
              font.family: dlg.uiFont
              font.pixelSize: dlg.uiFontSmall
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                dlg.draftSearchEngine = modelData.id
                dlg.userDirty = true
              }
            }
          }
        }
      }

      // Search auto-paste toggle & delay
      Row {
        width: parent.width
        spacing: 12

        Row {
          spacing: 8
          anchors.verticalCenter: parent.verticalCenter
          Rectangle {
            width: 34; height: 20; radius: 10
            color: dlg.draftSearchAutoPaste ? dlg.accentColor : Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.2)
            Rectangle { x: dlg.draftSearchAutoPaste ? 16 : 2; y: 2; width: 16; height: 16; radius: 8; color: dlg.bgSurface }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                dlg.draftSearchAutoPaste = !dlg.draftSearchAutoPaste
                dlg.userDirty = true
              }
            }
          }
          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: host ? host.strings.t("settings.searchAutoPaste") : ""
            color: dlg.fgColor
            font.family: dlg.uiFont
            font.pixelSize: dlg.uiFontBody
          }
        }

        Row {
          visible: dlg.draftSearchAutoPaste
          spacing: 6
          anchors.verticalCenter: parent.verticalCenter
          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: host ? host.strings.t("settings.pauseSec") : ""
            color: dlg.mutedColor
            font.family: dlg.uiFont
            font.pixelSize: dlg.uiFontSmall
          }
          Rectangle {
            height: 30; width: 58; radius: Math.min(7, dlg.uiRadius)
            color: Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.08)
            border.width: 1; border.color: searchDelayInput.activeFocus ? dlg.accentColor : Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.16)
            TextInput {
              id: searchDelayInput
              anchors.fill: parent; anchors.margins: 6; verticalAlignment: TextInput.AlignVCenter
              horizontalAlignment: TextInput.AlignHCenter
              color: dlg.fgColor
              font.family: dlg.uiFont
              font.pixelSize: dlg.uiFontBody
              clip: true
              onTextEdited: dlg.userDirty = true
            }
          }
        }
      }

      // Gemini Web App settings
      Text {
        textFormat: Text.PlainText
        text: host ? host.strings.t("settings.geminiSection") : ""
        color: dlg.mutedColor
        font.family: dlg.uiFont
        font.pixelSize: dlg.uiFontSmall
      }

      Rectangle {
        height: 32; width: parent.width; radius: Math.min(7, dlg.uiRadius)
        color: Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.08)
        border.width: 1; border.color: geminiWebappUrlInput.activeFocus ? dlg.accentColor : Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.16)
        TextInput {
          id: geminiWebappUrlInput
          anchors.fill: parent; anchors.margins: 8; verticalAlignment: TextInput.AlignVCenter
          color: dlg.fgColor
          font.family: dlg.uiFont
          font.pixelSize: dlg.uiFontBody
          clip: true
          onTextEdited: dlg.userDirty = true
          Text {
            textFormat: Text.PlainText
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            text: host ? host.strings.t("settings.geminiUrlPlaceholder") : ""
            color: dlg.mutedColor
            font.family: dlg.uiFont
            font.pixelSize: dlg.uiFontSmall
            visible: !parent.text
          }
        }
      }

      Rectangle {
        height: 32; width: parent.width; radius: Math.min(7, dlg.uiRadius)
        color: Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.08)
        border.width: 1; border.color: geminiPromptInput.activeFocus ? dlg.accentColor : Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.16)
        TextInput {
          id: geminiPromptInput
          anchors.fill: parent; anchors.margins: 8; verticalAlignment: TextInput.AlignVCenter
          color: dlg.fgColor
          font.family: dlg.uiFont
          font.pixelSize: dlg.uiFontBody
          clip: true
          onTextEdited: dlg.userDirty = true
          Text {
            textFormat: Text.PlainText
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            text: host ? host.strings.t("settings.geminiPromptPlaceholder") : ""
            color: dlg.mutedColor
            font.family: dlg.uiFont
            font.pixelSize: dlg.uiFontSmall
            visible: !parent.text
          }
        }
      }

      Row {
        width: parent.width
        spacing: 12

        Row {
          spacing: 8
          anchors.verticalCenter: parent.verticalCenter
          Rectangle {
            width: 34; height: 20; radius: 10
            color: dlg.draftGeminiAutoSend ? dlg.accentColor : Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.2)
            Rectangle { x: dlg.draftGeminiAutoSend ? 16 : 2; y: 2; width: 16; height: 16; radius: 8; color: dlg.bgSurface }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                dlg.draftGeminiAutoSend = !dlg.draftGeminiAutoSend
                dlg.userDirty = true
              }
            }
          }
          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: host ? host.strings.t("settings.geminiAutoSend") : ""
            color: dlg.fgColor
            font.family: dlg.uiFont
            font.pixelSize: dlg.uiFontBody
          }
        }

        Row {
          spacing: 6
          anchors.verticalCenter: parent.verticalCenter
          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: host ? host.strings.t("settings.launchPauseSec") : ""
            color: dlg.mutedColor
            font.family: dlg.uiFont
            font.pixelSize: dlg.uiFontSmall
          }
          Rectangle {
            height: 30; width: 58; radius: Math.min(7, dlg.uiRadius)
            color: Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.08)
            border.width: 1; border.color: geminiDelayInput.activeFocus ? dlg.accentColor : Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.16)
            TextInput {
              id: geminiDelayInput
              anchors.fill: parent; anchors.margins: 6; verticalAlignment: TextInput.AlignVCenter
              horizontalAlignment: TextInput.AlignHCenter
              color: dlg.fgColor
              font.family: dlg.uiFont
              font.pixelSize: dlg.uiFontBody
              clip: true
              onTextEdited: dlg.userDirty = true
            }
          }
        }
      }

      Row {
        spacing: 8
        Rectangle {
          width: 34; height: 20; radius: 10
          color: dlg.draftGeminiNewWindow ? dlg.accentColor : Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.2)
          Rectangle { x: dlg.draftGeminiNewWindow ? 16 : 2; y: 2; width: 16; height: 16; radius: 8; color: dlg.bgSurface }
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              dlg.draftGeminiNewWindow = !dlg.draftGeminiNewWindow
              dlg.userDirty = true
            }
          }
        }
        Text {
          textFormat: Text.PlainText
          anchors.verticalCenter: parent.verticalCenter
          text: host ? host.strings.t("settings.geminiNewWindow") : ""
          color: dlg.fgColor
          font.family: dlg.uiFont
          font.pixelSize: dlg.uiFontBody
        }
      }

      // Close behavior
      Row {
        spacing: 8
        Rectangle {
          width: 30; height: 18; radius: 9
          color: dlg.draftCloseAfterBrowser ? dlg.accentColor : Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.2)
          Rectangle { x: dlg.draftCloseAfterBrowser ? 14 : 2; y: 2; width: 14; height: 14; radius: 7; color: dlg.bgSurface }
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              dlg.draftCloseAfterBrowser = !dlg.draftCloseAfterBrowser
              dlg.userDirty = true
            }
          }
        }
        Text {
          textFormat: Text.PlainText
          text: host ? host.strings.t("settings.closeAfterBrowser") : ""
          color: dlg.fgColor
          font.family: dlg.uiFont
          font.pixelSize: dlg.uiFontSmall
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      // Footer status + actions
      Row {
        width: parent.width
        spacing: 8

        Text {
          textFormat: Text.PlainText
          width: parent.width - footerButtons.width - 8
          anchors.verticalCenter: parent.verticalCenter
          elide: Text.ElideRight
          text: {
            if (!host) return ""
            if (host.cfgSaveState === "saving") return host.strings.t("settings.saving")
            if (host.cfgSaveState === "saved") return host.strings.t("settings.savedPath")
            if (host.cfgSaveState === "error") return host.strings.t("settings.saveError").arg(host.cfgSaveError || host.strings.t("settings.saveFailed"))
            return ""
          }
          color: {
            if (!host) return dlg.mutedColor
            if (host.cfgSaveState === "saved") return dlg.okColor
            if (host.cfgSaveState === "error") return dlg.errColor
            return dlg.mutedColor
          }
          font.family: dlg.uiFont
          font.pixelSize: dlg.uiFontSmall
          font.weight: (host && host.cfgSaveState === "saved") ? Font.DemiBold : Font.Normal
        }

        Row {
          id: footerButtons
          spacing: 8
          Rectangle {
            height: 34; width: 96; radius: Math.min(8, dlg.uiRadius)
            color: Qt.rgba(dlg.fgColor.r, dlg.fgColor.g, dlg.fgColor.b, 0.12)
            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: host ? host.strings.t("settings.close") : ""
              color: dlg.fgColor
              font.family: dlg.uiFont
              font.pixelSize: dlg.uiFontBody
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dlg.closeRequested() }
          }
          Rectangle {
            height: 34; width: 114; radius: Math.min(8, dlg.uiRadius)
            color: dlg.accentColor
            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: (host && host.cfgSaveState === "saving") ? host.strings.t("settings.saving") : (host ? host.strings.t("settings.save") : "")
              color: dlg.bgSurface
              font.family: dlg.uiFont
              font.pixelSize: dlg.uiFontBody
              font.weight: Font.Bold
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (!host) return
                dlg.awaitingSaveClose = true
                var parsedSearchDelay = parseFloat(searchDelayInput.text.replace(",", "."))
                var parsedGeminiDelay = parseFloat(geminiDelayInput.text.replace(",", "."))
                host.saveConfig({
                  defaultSearchEngine: dlg.draftSearchEngine,
                  searchAutoPaste: dlg.draftSearchAutoPaste,
                  searchAutoPasteDelaySec: isFinite(parsedSearchDelay) ? parsedSearchDelay : 2.2,
                  geminiWebappUrl: geminiWebappUrlInput.text,
                  geminiDefaultPrompt: geminiPromptInput.text,
                  geminiAutoSend: dlg.draftGeminiAutoSend,
                  geminiNewWindow: dlg.draftGeminiNewWindow,
                  geminiLaunchDelaySec: isFinite(parsedGeminiDelay) ? parsedGeminiDelay : 2.5,
                  closeAfterBrowserSearch: dlg.draftCloseAfterBrowser
                })
              }
            }
          }
        }
      }
    }
  }
}
