import QtQuick
import qs.Commons
import qs.Commons as Commons
Rectangle {
  property string timezone: "America/Belem"
  property string timeText: "--:--"
  color: "#cc190e28"; border.color: "#88b596e8"; radius: 10
  Column { anchors.centerIn: parent; Text { text: parent.parent.timeText; color: "white"; font.bold: true }; Text { text: "FUSO · " + parent.parent.timezone; color: Commons.Color.muted; font.pixelSize: 10 } }
}
