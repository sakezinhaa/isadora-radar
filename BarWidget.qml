import QtQuick
import Quickshell
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "community.isadora-radar"
  function inject() {
    if (!panelLoader.item) return
    panelLoader.item.bar = bar
    panelLoader.item.settings = settings
    panelLoader.item.anchorItem = button
    panelLoader.item.hostWidget = root
  }
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened : false
  function open() { if (panelLoader.item) panelLoader.item.openFromHotkey() }
  function close() { if (panelLoader.item) panelLoader.item.close() }
  function togglePanel() { if (panelLoader.item) panelLoader.item.toggle() }
  function closeForPopoutSwitch() { close() }
  readonly property bool popoutSwitchClosing: false
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  onBarChanged: inject()
  onSettingsChanged: inject()
  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: { root.inject(); Qt.callLater(root.inject) }
  }
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    iconComponent: globeIcon
    text: ""
    labelText: ""
    slotSize: Style.bar.statusSlot
    tooltipText: "Isadora Radar — lives e vídeos"
    onPressed: function(b) { if (b === Qt.LeftButton) root.togglePanel(); else if (b === Qt.MiddleButton && panelLoader.item) panelLoader.item.refresh() }
  }
  Component {
    id: globeIcon
    Item {
      implicitWidth: 17
      implicitHeight: 17
      Canvas {
        anchors.fill: parent
        onPaint: {
          var c = getContext("2d"); c.clearRect(0, 0, width, height)
          c.strokeStyle = root.bar ? root.bar.foreground : "white"; c.lineWidth = 1.25
          c.beginPath(); c.arc(width/2, height/2, 7, 0, Math.PI*2); c.stroke()
          c.beginPath(); c.ellipse(width/2-3, height/2-7, 6, 14, 0, 0, Math.PI*2); c.stroke()
          c.beginPath(); c.moveTo(1.5, height/2); c.lineTo(width-1.5, height/2); c.stroke()
          c.beginPath(); c.ellipse(width/2, height/2-3, 14, 5, 0, 0, Math.PI*2); c.stroke()
        }
      }
    }
  }
}
