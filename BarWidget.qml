import QtQuick
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "sid.circle-search"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function runIpc(method) {
    if (ipcProc.running) return
    ipcProc.command = ["omarchy-shell", "circlesearch", method]
    ipcProc.running = true
  }

  Process {
    id: ipcProc
    running: false
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    slotSize: Commons.Style.bar.iconSlot
    text: ""
    tooltipText: "Circle to Search (ЛКМ — выделить рамкой, ПКМ — настройки)"
    Accessible.role: Accessible.Button
    Accessible.name: "Circle to Search"
    Accessible.description: "Выделить область экрана рамкой для поиска, Gemini или QR"

    iconComponent: Component {
      Item {
        width: 16
        height: 16
        implicitWidth: 16
        implicitHeight: 16

        Rectangle {
          width: 11
          height: 11
          radius: 5.5
          x: 1.5
          y: 1.5
          color: "transparent"
          border.width: 1.6
          border.color: button.foreground
        }

        Rectangle {
          width: 4
          height: 4
          radius: 2
          x: 5
          y: 5
          color: Commons.Color.accent
        }

        Rectangle {
          width: 4.5
          height: 1.6
          radius: 0.8
          x: 10.2
          y: 11.4
          rotation: 45
          color: button.foreground
        }
      }
    }

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.runIpc("settings")
      else if (mouseButton === Qt.LeftButton) root.runIpc("start")
    }
  }
}
