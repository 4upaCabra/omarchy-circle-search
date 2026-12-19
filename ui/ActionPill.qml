import QtQuick
import qs.Commons as Commons

Rectangle {
  id: pill

  property var host: null
  property var overlayWin: null
  property bool shown: false

  readonly property color accentColor: Commons.Color.accent || "#8ab4f8"
  readonly property color bgSurface: Commons.Color.background || "#14161a"
  readonly property color fgColor: Commons.Color.foreground || "#e4e6eb"
  readonly property color mutedColor: Commons.Color.muted || "#8e95a2"
  readonly property string uiFont: Commons.Style.font.family
  readonly property int uiFontBody: Math.round(Commons.Style.font.body * 1.05)
  readonly property int uiFontSmall: Math.round(Commons.Style.font.bodySmall * 1.05)
  readonly property int uiFontSub: Math.round(Commons.Style.font.subtitle * 1.05)
  readonly property int uiRadius: Commons.Style.cornerRadius > 0 ? Commons.Style.cornerRadius : 10

  property string selectedEngine: host ? (host.cfg.defaultSearchEngine || "google_lens") : "google_lens"
  property bool openNewGeminiWindow: host ? Boolean(host.cfg.geminiNewWindow) : false
  property bool enginePickerOpen: false
  property bool geminiMenuOpen: false
  property bool promptOpen: false
  readonly property bool promptFocused: promptOpen && promptInput.activeFocus

  readonly property var searchOptions: [
    { id: "google_lens" },
    { id: "yandex" }
  ]

  function engineLabel(id) {
    if (id === "yandex") return host ? host.strings.t("engine.yandex") : "Yandex"
    return "Google Lens"
  }

  function triggerGemini() {
    if (!host) return
    host.askGemini(promptInput.text, pill.openNewGeminiWindow)
  }

  function openPrompt() {
    pill.enginePickerOpen = false
    pill.geminiMenuOpen = false
    pill.promptOpen = true
    promptFocusTimer.restart()
  }

  function closePrompt() {
    promptInput.focus = false
    pill.promptOpen = false
  }

  onShownChanged: {
    if (!shown) {
      enginePickerOpen = false
      geminiMenuOpen = false
    }
  }

  Timer {
    id: promptFocusTimer
    interval: 10
    onTriggered: promptInput.forceActiveFocus()
  }

  Connections {
    target: host
    function onCfgChanged() {
      if (!host || !host.cfg) return
      pill.selectedEngine = host.cfg.defaultSearchEngine || "google_lens"
      pill.openNewGeminiWindow = Boolean(host.cfg.geminiNewWindow)
    }
  }

  visible: opacity > 0.01
  opacity: shown ? 1 : 0
  scale: shown ? 1 : 0.96
  transformOrigin: Item.Center

  Behavior on opacity {
    NumberAnimation {
      duration: Commons.Style.duration(pill.shown ? 160 : 110)
      easing.type: Easing.OutCubic
    }
  }
  Behavior on scale {
    NumberAnimation {
      duration: Commons.Style.duration(pill.shown ? 160 : 110)
      easing.type: Easing.Bezier
      easing.bezierCurve: Commons.Style.easeOut
    }
  }

  width: Math.min(overlayWin ? overlayWin.width - 24 : 760, mainCol.implicitWidth + 22)
  height: mainCol.implicitHeight + 18
  radius: pill.uiRadius
  color: Qt.rgba(bgSurface.r, bgSurface.g, bgSurface.b, 0.95)
  border.width: 1
  border.color: Qt.rgba(fgColor.r, fgColor.g, fgColor.b, 0.18)

  Column {
    id: mainCol
    anchors.centerIn: parent
    spacing: 8

    // Row 1: Compact primary actions
    Row {
      id: actionRow
      spacing: 6

      // Search split button (auto-paste + clipboard + browser)
      Rectangle {
        height: 30
        width: searchBtnRow.implicitWidth + 14
        radius: Math.min(7, pill.uiRadius)
        color: pill.accentColor

        Row {
          id: searchBtnRow
          anchors.centerIn: parent
          spacing: 6

          Text {
            textFormat: Text.PlainText
            text: host ? host.strings.t("action.searchPrefix").arg(pill.engineLabel(pill.selectedEngine)) : "Google Lens"
            color: pill.bgSurface
            font.family: pill.uiFont
            font.pixelSize: pill.uiFontBody
            font.weight: Font.Bold
            anchors.verticalCenter: parent.verticalCenter
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: if (host) host.searchImage(pill.selectedEngine)
            }
          }

          Rectangle { width: 1; height: 14; color: Qt.rgba(0, 0, 0, 0.25); anchors.verticalCenter: parent.verticalCenter }

          Text {
            textFormat: Text.PlainText
            text: "▾"
            color: pill.bgSurface
            font.family: pill.uiFont
            font.pixelSize: pill.uiFontBody
            anchors.verticalCenter: parent.verticalCenter
            MouseArea {
              anchors.fill: parent
              anchors.margins: -4
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                pill.geminiMenuOpen = false
                pill.enginePickerOpen = !pill.enginePickerOpen
              }
            }
          }
        }
      }

      // Gemini split button (click sends, ▾ switches open/new window mode)
      Rectangle {
        height: 30
        width: geminiBtnRow.implicitWidth + 14
        radius: Math.min(7, pill.uiRadius)
        color: Qt.rgba(pill.accentColor.r, pill.accentColor.g, pill.accentColor.b, 0.18)
        border.width: 1
        border.color: pill.accentColor

        Row {
          id: geminiBtnRow
          anchors.centerIn: parent
          spacing: 6

          Text {
            textFormat: Text.PlainText
            text: "Gemini"
            color: pill.fgColor
            font.family: pill.uiFont
            font.pixelSize: pill.uiFontBody
            font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: pill.triggerGemini()
            }
          }

          Rectangle {
            width: 1; height: 14
            color: Qt.rgba(pill.fgColor.r, pill.fgColor.g, pill.fgColor.b, 0.25)
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            textFormat: Text.PlainText
            text: "▾"
            color: pill.fgColor
            font.family: pill.uiFont
            font.pixelSize: pill.uiFontBody
            anchors.verticalCenter: parent.verticalCenter
            MouseArea {
              anchors.fill: parent
              anchors.margins: -4
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                pill.enginePickerOpen = false
                pill.geminiMenuOpen = !pill.geminiMenuOpen
              }
            }
          }
        }
      }

      // Auto QR button
      Rectangle {
        visible: host && host.qrItems && host.qrItems.length > 0
        height: 30
        width: qrLbl.implicitWidth + 14
        radius: Math.min(7, pill.uiRadius)
        color: Qt.rgba(0.25, 0.78, 0.48, 0.22)
        border.width: 1
        border.color: "#40c77a"
        Text {
          id: qrLbl
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: host ? host.strings.t("action.qrPrefix").arg((host.qrItems.length > 0) ? String(host.qrItems[0]).slice(0, 18) : "") : ""
          color: pill.fgColor
          font.family: pill.uiFont
          font.pixelSize: pill.uiFontSmall
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (!host || !host.qrItems.length) return
            var val = String(host.qrItems[0])
            if (val.indexOf("http://") === 0 || val.indexOf("https://") === 0) host.openExternalUrl(val)
            else host.copyTextToClipboard(val)
          }
        }
      }

      // Copy
      Rectangle {
        height: 30
        width: copyLbl.implicitWidth + 14
        radius: Math.min(7, pill.uiRadius)
        color: Qt.rgba(pill.fgColor.r, pill.fgColor.g, pill.fgColor.b, 0.1)
        Text {
          id: copyLbl
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: host ? host.strings.t("action.copy") : ""
          color: pill.fgColor
          font.family: pill.uiFont
          font.pixelSize: pill.uiFontSmall
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: if (host) host.copyCropImage()
        }
      }

      // Save
      Rectangle {
        height: 30
        width: saveLbl.implicitWidth + 14
        radius: Math.min(7, pill.uiRadius)
        color: Qt.rgba(pill.fgColor.r, pill.fgColor.g, pill.fgColor.b, 0.1)
        Text {
          id: saveLbl
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: host ? host.strings.t("action.save") : ""
          color: pill.fgColor
          font.family: pill.uiFont
          font.pixelSize: pill.uiFontSmall
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: if (host) host.saveCropImage()
        }
      }

      // Prompt toggle button
      Rectangle {
        height: 30
        width: 30
        radius: Math.min(7, pill.uiRadius)
        color: (pill.promptOpen || promptInput.text !== "")
          ? Qt.rgba(pill.accentColor.r, pill.accentColor.g, pill.accentColor.b, 0.25)
          : Qt.rgba(pill.fgColor.r, pill.fgColor.g, pill.fgColor.b, 0.1)
        border.width: (pill.promptOpen || promptInput.text !== "") ? 1 : 0
        border.color: pill.accentColor
        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: "✎"
          color: pill.fgColor
          font.family: pill.uiFont
          font.pixelSize: pill.uiFontBody
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (pill.promptOpen) pill.closePrompt()
            else pill.openPrompt()
          }
        }
      }
    }

    // Inline picker for search engines
    Row {
      visible: pill.enginePickerOpen
      spacing: 6
      Repeater {
        model: pill.searchOptions
        delegate: Rectangle {
          required property var modelData
          height: 26
          width: optTxt.implicitWidth + 14
          radius: Math.min(6, pill.uiRadius)
          color: modelData.id === pill.selectedEngine ? pill.accentColor : Qt.rgba(pill.fgColor.r, pill.fgColor.g, pill.fgColor.b, 0.12)
          Text {
            id: optTxt
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: pill.engineLabel(modelData.id)
            color: modelData.id === pill.selectedEngine ? pill.bgSurface : pill.fgColor
            font.family: pill.uiFont
            font.pixelSize: pill.uiFontSmall
          }
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              pill.selectedEngine = modelData.id
              pill.enginePickerOpen = false
              if (host) host.searchImage(modelData.id)
            }
          }
        }
      }
    }

    // Inline picker for Gemini window mode
    Row {
      visible: pill.geminiMenuOpen
      spacing: 6
      Repeater {
        model: [
          { newWin: false, key: "gemini.openWindow" },
          { newWin: true, key: "gemini.newWindow" }
        ]
        delegate: Rectangle {
          required property var modelData
          height: 26
          width: winOptTxt.implicitWidth + 14
          radius: Math.min(6, pill.uiRadius)
          color: modelData.newWin === pill.openNewGeminiWindow ? pill.accentColor : Qt.rgba(pill.fgColor.r, pill.fgColor.g, pill.fgColor.b, 0.12)
          Text {
            id: winOptTxt
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: host ? host.strings.t(modelData.key) : ""
            color: modelData.newWin === pill.openNewGeminiWindow ? pill.bgSurface : pill.fgColor
            font.family: pill.uiFont
            font.pixelSize: pill.uiFontSmall
          }
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              pill.openNewGeminiWindow = modelData.newWin
              pill.geminiMenuOpen = false
            }
          }
        }
      }
    }

    // Expandable prompt input & presets
    Column {
      visible: pill.promptOpen
      width: Math.max(actionRow.implicitWidth, 400)
      spacing: 6

      Row {
        width: parent.width
        spacing: 6

        Rectangle {
          height: 30
          width: parent.width - sendAiBtn.width - 6
          radius: Math.min(7, pill.uiRadius)
          color: Qt.rgba(pill.fgColor.r, pill.fgColor.g, pill.fgColor.b, 0.08)
          border.width: 1
          border.color: promptInput.activeFocus ? pill.accentColor : Qt.rgba(pill.fgColor.r, pill.fgColor.g, pill.fgColor.b, 0.16)

          TextInput {
            id: promptInput
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: pill.fgColor
            font.family: pill.uiFont
            font.pixelSize: pill.uiFontBody
            clip: true
            Keys.onReturnPressed: pill.triggerGemini()
            Keys.onEnterPressed: pill.triggerGemini()

            Text {
              textFormat: Text.PlainText
              anchors.fill: parent
              verticalAlignment: Text.AlignVCenter
              text: (host && host.cfg && host.cfg.geminiDefaultPrompt) ? host.cfg.geminiDefaultPrompt : (host ? host.strings.t("gemini.defaultPrompt") : "")
              color: pill.mutedColor
              font.family: pill.uiFont
              font.pixelSize: pill.uiFontSmall
              elide: Text.ElideRight
              visible: !promptInput.text
            }
          }
        }

        Rectangle {
          id: sendAiBtn
          height: 30
          width: 34
          radius: Math.min(7, pill.uiRadius)
          color: pill.accentColor
          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: Commons.I18n.rightToLeft ? "←" : "→"
            color: pill.bgSurface
            font.family: pill.uiFont
            font.pixelSize: pill.uiFontSub
            font.weight: Font.Bold
          }
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.triggerGemini()
          }
        }
      }

      Row {
        spacing: 6
        Repeater {
          model: [
            { labelKey: "preset.explain.label", promptKey: "preset.explain.prompt" },
            { labelKey: "preset.what.label", promptKey: "preset.what.prompt" },
            { labelKey: "preset.translate.label", promptKey: "preset.translate.prompt" }
          ]
          delegate: Rectangle {
            required property var modelData
            height: 26
            width: preTxt.implicitWidth + 14
            radius: Math.min(6, pill.uiRadius)
            color: Qt.rgba(pill.fgColor.r, pill.fgColor.g, pill.fgColor.b, 0.09)
            Text {
              id: preTxt
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: host ? host.strings.t(modelData.labelKey) : ""
              color: pill.fgColor
              font.family: pill.uiFont
              font.pixelSize: pill.uiFontSmall
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (!host) return
                promptInput.text = host.strings.t(modelData.promptKey)
                pill.triggerGemini()
              }
            }
          }
        }
      }
    }
  }
}
