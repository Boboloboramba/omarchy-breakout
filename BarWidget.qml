import QtQuick
import qs.Ui

BarWidget {
  id: root
  moduleName: "local.breakout"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u25A0"
    horizontalMargin: 7.5
    tooltipText: "Omarchy Breakout"
    onPressed: function(button) {
      if (!root.bar) return
      root.bar.run("omarchy-shell shell toggle local.breakout '{}'")
    }
  }
}