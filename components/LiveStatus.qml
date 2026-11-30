import QtQuick
import qs.Commons
import qs.Commons as Commons
Rectangle {
  property string state: "idle"
  property string title: ""
  property string detail: ""
  radius: Style.space(12); color: Commons.Color.popups.background; border.color: Commons.Color.popups.border
  Column { anchors.fill: parent; anchors.margins: 14; spacing: 6
    Text { text: parent.parent.state === "live" ? "● AO VIVO" : "◷ LIVE AGENDADA"; color: parent.parent.state === "live" ? "#fa5968" : Commons.Color.foreground; font.bold: true }
    Text { text: parent.parent.title; color: Commons.Color.foreground; wrapMode: Text.Wrap; width: parent.width }
    Text { text: parent.parent.detail; color: Commons.Color.muted; wrapMode: Text.Wrap; width: parent.width }
  }
}
