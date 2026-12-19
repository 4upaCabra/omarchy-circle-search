import QtQuick
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "sid.circle-search"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰍉"
    tooltipText: strings.t("bar.tooltip")
    Accessible.role: Accessible.Button
    Accessible.name: "Circle to Search"
    Accessible.description: strings.t("bar.a11yDescription")

    onPressed: function(mouseButton) {
      if (!root.bar) return
      if (mouseButton === Qt.RightButton) root.bar.run("omarchy-shell circlesearch settings")
      else if (mouseButton === Qt.LeftButton) root.bar.run("omarchy-shell circlesearch start")
    }
  }
}
