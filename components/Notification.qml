import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "." as Components

PanelWindow {
  id: root
  property var notice: ({})
  property int stackIndex: 0
  property int queuedCount: 0
  property var targetScreen: null
  property bool leaving: false
  property bool animationsEnabled: true
  property real glassOpacity: 0.72
  property real opacityLevel: 0
  property real slideOffset: Style.space(28)
  property real cardScale: 0.97
  property bool cardHovered: false
  property bool cardPressed: false
  signal dismissed(string id)
  readonly property bool videoNotice: notice.kind === "video"
  readonly property bool liveStarted: !videoNotice && String(notice.message || "").indexOf("A ISA TÁ AO VIVO!") === 0
  readonly property color accent: videoNotice ? palette.videoAccent : palette.liveAccent
  readonly property color glass: {
    var base = videoNotice ? palette.videoBackground : palette.liveBackground
    return Qt.rgba(base.r, base.g, base.b, Math.max(0.45, Math.min(0.95, glassOpacity)))
  }
  readonly property color borderColor: videoNotice ? palette.videoBorder : palette.liveBorder
  readonly property int cardBaseHeight: palette.cardHeight
  readonly property int stackStep: palette.cardHeight + palette.cardGap
  readonly property int topMargin: Style.space(18) + stackIndex * stackStep
  screen: targetScreen || (Quickshell.screens.length ? Quickshell.screens[0] : null)
  anchors { top: true; right: true }
  margins { top: root.topMargin; right: Style.space(20) }
  implicitWidth: Math.min(Style.space(450), Math.max(Style.space(220), (root.screen ? root.screen.width : 500) - Style.space(40)))
  implicitHeight: cardBaseHeight + (queuedCount > 0 ? 18 : 0)
  color: "transparent"
  WlrLayershell.namespace: "isadora-radar-notification"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  Behavior on margins.top {
    NumberAnimation { duration: root.animationsEnabled ? 190 : 0; easing.type: Easing.OutCubic }
  }

  function closeManually() {
    if (root.leaving) return
    root.leaving = true
    exitAnimation.start()
  }
  function openContent() {
    var u = String(root.notice.url || "")
    if (/^https:\/\/www\.youtube\.com\/(watch\?v=[A-Za-z0-9_-]+|live\/|@)/.test(u))
      Quickshell.execDetached(["xdg-open", u])
  }

  ParallelAnimation {
    id: enterAnimation
    NumberAnimation { target: root; property: "opacityLevel"; from: 0; to: 1; duration: root.animationsEnabled ? palette.animationDuration : 0; easing.type: Easing.OutCubic }
    NumberAnimation { target: root; property: "slideOffset"; from: Style.space(28); to: 0; duration: root.animationsEnabled ? palette.animationDuration : 0; easing.type: Easing.OutCubic }
    NumberAnimation { target: root; property: "cardScale"; from: 0.97; to: 1; duration: root.animationsEnabled ? palette.animationDuration : 0; easing.type: Easing.OutBack; easing.overshoot: 0.25 }
  }
  ParallelAnimation {
    id: exitAnimation
    NumberAnimation { target: root; property: "opacityLevel"; to: 0; duration: root.animationsEnabled ? 180 : 0; easing.type: Easing.InCubic }
    NumberAnimation { target: root; property: "slideOffset"; to: Style.space(32); duration: root.animationsEnabled ? 180 : 0; easing.type: Easing.InCubic }
    NumberAnimation { target: root; property: "cardScale"; to: 0.96; duration: root.animationsEnabled ? 180 : 0; easing.type: Easing.InCubic }
    onFinished: root.dismissed(String(root.notice.id || ""))
  }

  Component.onCompleted: enterAnimation.start()

  Components.NotificationStyle { id: palette }

  Item {
    id: cardHost
    anchors.fill: parent
    MultiEffect {
      anchors.fill: card
      source: card
      z: -1
      shadowEnabled: true
      shadowColor: root.accent
      shadowOpacity: 0.34
      shadowBlur: 0.48
      shadowVerticalOffset: 5
    }
    Rectangle {
      id: glow
      anchors.fill: card
      anchors.margins: -3
      radius: palette.radius + 3
      color: "transparent"
      border.width: 1
      border.color: root.videoNotice ? "#24c49cff" : "#24ff6270"
      opacity: 0.7
    }
    Rectangle {
      id: card
      anchors.fill: parent
      radius: palette.radius
      color: root.glass
      border.width: root.cardHovered ? 1.5 : 1
      border.color: root.cardHovered ? root.accent : root.borderColor
      opacity: root.opacityLevel
      scale: root.cardScale * (root.cardPressed ? 0.99 : 1)
      transformOrigin: Item.Center
      transform: Translate { x: root.slideOffset }
      Behavior on scale { NumberAnimation { duration: root.animationsEnabled ? 120 : 0; easing.type: Easing.OutCubic } }
      Behavior on border.color { ColorAnimation { duration: root.animationsEnabled ? 130 : 0 } }
      Behavior on border.width { NumberAnimation { duration: root.animationsEnabled ? 130 : 0 } }
      Behavior on color { ColorAnimation { duration: root.animationsEnabled ? 150 : 0 } }
      Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: palette.radius - 1
        color: "transparent"
        border.color: palette.glassHighlight
        border.width: 1
      }
      Rectangle {
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: 28
        radius: palette.radius
        color: "#12ffffff"
      }
      MouseArea {
        id: cardMouse
        anchors.fill: parent
        z: 0
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onEntered: root.cardHovered = true
        onExited: root.cardHovered = false
        onPressed: root.cardPressed = true
        onReleased: root.cardPressed = false
        onCanceled: root.cardPressed = false
        onClicked: root.openContent()
      }
      Row {
        z: 1
        anchors.fill: parent
        anchors.margins: 15
        spacing: 12
        Item {
          width: root.videoNotice ? 82 : 44
          height: 62
          anchors.verticalCenter: parent.verticalCenter
          Image {
            anchors.fill: parent
            visible: root.videoNotice && !!root.notice.thumbnail
            source: root.notice.thumbnail || ""
            asynchronous: true
            cache: true
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 164
            sourceSize.height: 124
          }
          Rectangle {
            anchors.fill: parent
            visible: root.videoNotice && !!root.notice.thumbnail
            color: "transparent"
            border.color: "#88ffffff"
            radius: 7
          }
          Column {
            visible: !root.videoNotice
            anchors.centerIn: parent
            spacing: 2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.liveStarted ? "LIVE" : "●"; color: root.accent; font.pixelSize: root.liveStarted ? 17 : 30; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.liveStarted ? "NO AR" : "TRANSMISSÃO"; color: palette.secondaryText; font.pixelSize: 8; font.bold: true }
          }
          Text {
            visible: root.videoNotice && !root.notice.thumbnail
            anchors.centerIn: parent
            text: "▶"
            color: root.accent
            font.pixelSize: 34
          }
        }
        Column {
          width: parent.width - (root.videoNotice ? 82 : 44) - 58
          anchors.verticalCenter: parent.verticalCenter
          spacing: 4
          Text {
            width: parent.width
            text: root.notice.channel || (root.videoNotice ? "IsadoraGameOverLives" : "IsadoraGameOver")
            color: palette.secondaryText
            font.family: Style.font.family
            font.pixelSize: 11
            font.bold: true
            elide: Text.ElideRight
            textFormat: Text.PlainText
          }
          Text {
            visible: root.videoNotice
            width: parent.width
            text: "ANUNCIO DA ISINHA:"
            color: palette.text
            font.family: Style.font.family
            font.pixelSize: 15
            font.bold: true
            textFormat: Text.PlainText
          }
          Text {
            width: parent.width
            text: root.videoNotice ? ("NOVO VIDEO: " + String(root.notice.title || "")) : String(root.notice.message || "")
            color: palette.text
            font.family: Style.font.family
            font.pixelSize: root.videoNotice ? 15 : 17
            font.bold: true
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
          }
          Text {
            visible: !root.videoNotice && !!root.notice.title
            width: parent.width
            text: root.notice.title || ""
            color: palette.secondaryText
            font.family: Style.font.family
            font.pixelSize: 11
            elide: Text.ElideRight
            textFormat: Text.PlainText
          }
        }
        Rectangle {
          id: closeButton
          width: 30
          height: 30
          radius: 15
          anchors.top: parent.top
          color: closeMouse.containsMouse ? "#44ffffff" : "transparent"
          border.color: closeMouse.containsMouse ? "#77ffffff" : "#33ffffff"
          Behavior on color { ColorAnimation { duration: root.animationsEnabled ? 120 : 0 } }
          Behavior on scale { NumberAnimation { duration: root.animationsEnabled ? 100 : 0; easing.type: Easing.OutCubic } }
          Text { anchors.centerIn: parent; text: "×"; color: palette.text; font.pixelSize: 22 }
          MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            onEntered: closeButton.scale = 1.08
            onExited: closeButton.scale = 1
            onPressed: closeButton.scale = 0.94
            onReleased: closeButton.scale = closeMouse.containsMouse ? 1.08 : 1
            onCanceled: closeButton.scale = 1
            onClicked: root.closeManually()
          }
        }
      }
      Text {
        visible: root.queuedCount > 0
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 15
        anchors.bottomMargin: 5
        text: "+ " + root.queuedCount + " aguardando · feche um aviso acima para revelar"
        color: palette.secondaryText
        font.family: Style.font.family
        font.pixelSize: 9
      }
    }
  }
}
