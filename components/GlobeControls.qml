import QtQuick
import QtQuick.Controls
Row {
  property real zoom: 1
  signal zoomChanged(real value)
  spacing: 4
  Button { text: "−"; onClicked: parent.zoomChanged(Math.max(0.8,parent.zoom-0.1)) }
  Button { text: "+"; onClicked: parent.zoomChanged(Math.min(1.6,parent.zoom+0.1)) }
}
