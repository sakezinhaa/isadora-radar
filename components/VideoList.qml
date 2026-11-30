import QtQuick
import qs.Commons
import qs.Commons as Commons
Column {
  property var videos: []
  signal activated(string url)
  spacing: 6
  Repeater { model: parent.videos
    delegate: Rectangle {
      required property var modelData
      width: parent.width; height: 48; radius: Style.space(6); color: Commons.Color.popups.background
      Text { anchors.fill: parent; anchors.margins: 10; text: modelData.title; color: Commons.Color.foreground; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter; textFormat: Text.PlainText }
      MouseArea { anchors.fill: parent; onClicked: parent.parent.parent.activated(modelData.url) }
    }
  }
}
