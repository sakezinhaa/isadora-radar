import QtQuick

// Dimensional QML countdown styling without a second QtQuick3D viewport.
Item {
  id: root
  property string value: "--d --h --m --s"
  property bool active: false
  Rectangle {
    x: 2; y: 4; width: parent.width - 4; height: parent.height - 4
    radius: 10
    color: "#110710"
    visible: root.active
  }
  Rectangle {
    anchors.fill: parent
    radius: 10
    gradient: Gradient {
      GradientStop { position: 0; color: "#593c78" }
      GradientStop { position: 0.48; color: "#321d49" }
      GradientStop { position: 1; color: "#170d25" }
    }
    border.color: "#9f7aea"
    border.width: 1
    opacity: root.active ? 0.96 : 0
    Behavior on opacity { NumberAnimation { duration: 180 } }
  }
  Text {
    anchors.centerIn: parent
    text: root.value
    color: "white"
    font.bold: true
    font.pixelSize: 16
    style: Text.Outline
    styleColor: "#170d25"
  }
}
