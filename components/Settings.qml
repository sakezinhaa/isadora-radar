import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons

Item {
  id: root
  property var values: ({})
  property var status: ({})
  property var timezonePoints: []
  property bool saving: false
  property string saveError: ""
  signal changed(string key, var value)
  signal refreshRequested()
  implicitHeight: Style.space(548)

  function availableZones() {
    var zones = [], seen = ({})
    for (var i = 0; i < timezonePoints.length; ++i) {
      var item = timezonePoints[i], zone = String(item.timezone || "")
      if (!zone || seen[zone]) continue
      seen[zone] = true
      zones.push({ timezone: zone, name: String(item.name || zone) })
    }
    return zones
  }

  function currentZoneIndex() {
    var current = String(values.referenceTimezone || "America/Belem")
    var zones = availableZones()
    for (var i = 0; i < zones.length; ++i)
      if (zones[i].timezone === current) return i
    return -1
  }
  function zoneName() {
    var index = currentZoneIndex()
    var zones = availableZones()
    if (index >= 0) return String(zones[index].name || zones[index].timezone)
    return String(values.referenceTimezone || "America/Belem")
  }
  function changeZone(direction) {
    var zones = availableZones()
    if (!zones.length || saving) return
    var index = currentZoneIndex()
    if (index < 0) index = 0
    else index = (index + direction + zones.length) % zones.length
    changed("referenceTimezone", zones[index].timezone)
  }
  function adjustNumber(key, fallback, delta, minimum, maximum) {
    if (saving) return
    var current = Number(values[key])
    if (!isFinite(current)) current = fallback
    var next = Math.max(minimum, Math.min(maximum, current + delta))
    changed(key, Number(next.toFixed(2)))
  }
  function formatChecked(key, fallback) { return values[key] === undefined ? fallback : values[key] !== false }
  function formatLastChecked() {
    if (!status.lastUpdated) return "Ainda não verificado"
    var d = new Date(status.lastUpdated)
    return isNaN(d.getTime()) ? "Ainda não verificado" : d.toLocaleString()
  }

  Flickable {
    id: scroll
    anchors.fill: parent
    clip: true
    contentWidth: width
    contentHeight: sections.implicitHeight + Style.space(10)
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    Column {
      id: sections
      width: scroll.width - Style.space(8)
      spacing: Style.space(12)

      Rectangle {
        width: parent.width
        height: statusCard.implicitHeight + Style.space(22)
        radius: Style.space(10)
        color: root.status.monitorRunning === false || root.status.online === false ? "#26151b" : Commons.Color.popups.background
        border.color: root.status.monitorRunning === false || root.status.online === false ? "#66ff6571" : Commons.Color.popups.border
        Column {
          id: statusCard
          anchors.fill: parent
          anchors.margins: Style.space(11)
          spacing: Style.space(5)
          RowLayout {
            width: parent.width
            Text { text: "●"; color: root.status.monitorRunning === false || root.status.online === false ? "#ff6571" : "#8ed9a4"; font.pixelSize: 12 }
            Text { text: root.status.monitorRunning === false ? "Serviço parado" : (root.status.online === false ? "Consulta com erro" : "Monitor em execução"); color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true; Layout.fillWidth: true }
            Text { text: root.saving ? "APLICANDO…" : (root.saveError ? "ERRO" : "SALVO"); color: root.saving ? Commons.Color.accent : (root.saveError ? "#ff6571" : "#8ed9a4"); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true }
          }
          Text { text: "Última verificação · " + root.formatLastChecked(); color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap; width: parent.width }
          Text { visible: !!root.saveError; text: root.saveError; color: "#ff8b95"; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap; width: parent.width; textFormat: Text.PlainText }
          Text { visible: root.status.errors && root.status.errors.length > 0; text: root.status.errors ? root.status.errors.join(" · ") : ""; color: "#ff8b95"; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap; width: parent.width; textFormat: Text.PlainText }
          Button {
            text: root.saving ? "Aplicando e consultando…" : "Verificar os canais agora"
            enabled: !root.saving
            onClicked: root.refreshRequested()
          }
        }
      }

      Text { text: "MONITORAMENTO"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true; leftPadding: Style.space(2) }
      Column {
        width: parent.width
        spacing: 1
        ToggleRow { width: parent.width; title: "Lives da Isadora"; subtitle: "@IsadoraGameOver · agenda e início"; checked: root.formatChecked("monitorLives", true); enabled: !root.saving; onClicked: root.changed("monitorLives", !checked) }
        ToggleRow { width: parent.width; title: "Vídeos e clipes"; subtitle: "@IsadoraGameOverLives · novas publicações"; checked: root.formatChecked("monitorVideos", true); enabled: !root.saving; onClicked: root.changed("monitorVideos", !checked) }
      }

      Rectangle {
        width: parent.width
        height: intervalCard.implicitHeight + Style.space(22)
        radius: Style.space(10); color: Commons.Color.popups.background; border.color: Commons.Color.popups.border
        Column {
          id: intervalCard
          anchors.fill: parent; anchors.margins: Style.space(11); spacing: Style.space(9)
          Text { text: "INTERVALO DE CONSULTA"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true }
          RowLayout {
            width: parent.width
            Column {
              Layout.fillWidth: true; spacing: 2
              Text { text: "YouTube"; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true }
              Text { text: "Menor intervalo: 90 segundos"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
            }
            Stepper {
              valueText: Math.max(90, Number(root.values.intervalSeconds) || 300) + " s"
              enabled: !root.saving
              onDecrement: root.adjustNumber("intervalSeconds", 300, -30, 90, 3600)
              onIncrement: root.adjustNumber("intervalSeconds", 300, 30, 90, 3600)
            }
          }
        }
      }

      Rectangle {
        width: parent.width
        height: timezoneCard.implicitHeight + Style.space(22)
        radius: Style.space(10); color: Commons.Color.popups.background; border.color: Commons.Color.popups.border
        Column {
          id: timezoneCard
          anchors.fill: parent; anchors.margins: Style.space(11); spacing: Style.space(8)
          Text { text: "FUSO DE REFERÊNCIA"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true }
          RowLayout {
            width: parent.width
            Column {
              Layout.fillWidth: true; spacing: 2
              Text { text: root.zoneName(); color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true; elide: Text.ElideRight; width: parent.width }
              Text { text: String(root.values.referenceTimezone || "America/Belem"); color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; elide: Text.ElideRight; width: parent.width }
            }
            Row {
              spacing: Style.space(4)
              ToolButton { text: "‹"; enabled: !root.saving && root.timezonePoints.length > 0; Accessible.name: "Fuso anterior"; onClicked: root.changeZone(-1) }
              ToolButton { text: "›"; enabled: !root.saving && root.timezonePoints.length > 0; Accessible.name: "Próximo fuso"; onClicked: root.changeZone(1) }
            }
          }
          Text { text: "Use as setas para percorrer os fusos disponíveis. Isso define o horário de referência, não a localização da streamer."; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap; width: parent.width }
        }
      }

      Text { text: "GLOBO"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true; leftPadding: Style.space(2) }
      Column {
        width: parent.width
        spacing: 1
        ToggleRow { width: parent.width; title: "Rotação automática"; subtitle: "Pausa enquanto você arrasta o globo"; checked: root.formatChecked("autoRotate", true); enabled: !root.saving; onClicked: root.changed("autoRotate", !checked) }
        Rectangle {
          width: parent.width; height: zoomRow.implicitHeight + Style.space(20)
          color: Commons.Color.popups.background; border.color: Commons.Color.popups.border; radius: Style.space(9)
          Column {
            id: zoomRow; anchors.fill: parent; anchors.margins: Style.space(10); spacing: Style.space(7)
            RowLayout {
              width: parent.width
              Column { Layout.fillWidth: true; spacing: 2
                Text { text: "Velocidade de rotação"; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true }
                Text { text: "Graus por segundo"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
              }
              Stepper {
                valueText: String(Number(root.values.rotationSpeed) || 4)
                enabled: !root.saving && root.formatChecked("autoRotate", true)
                onDecrement: root.adjustNumber("rotationSpeed", 4, -1, 1, 20)
                onIncrement: root.adjustNumber("rotationSpeed", 4, 1, 1, 20)
              }
            }
            RowLayout {
              width: parent.width
              Column { Layout.fillWidth: true; spacing: 2
                Text { text: "Zoom inicial"; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true }
                Text { text: "Aplicado ao reabrir o painel"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
              }
              Stepper {
                valueText: (Number(root.values.initialZoom) || 1).toFixed(1) + "×"
                enabled: !root.saving
                onDecrement: root.adjustNumber("initialZoom", 1, -0.1, 0.8, 1.6)
                onIncrement: root.adjustNumber("initialZoom", 1, 0.1, 0.8, 1.6)
              }
            }
          }
        }
      }

      Text { text: "NOTIFICAÇÕES"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true; leftPadding: Style.space(2) }
      Column {
        width: parent.width
        spacing: 1
        ToggleRow { width: parent.width; title: "Animações suaves"; subtitle: "Entrada e fechamento dos avisos"; checked: root.formatChecked("animationsEnabled", true); enabled: !root.saving; onClicked: root.changed("animationsEnabled", !checked) }
        Rectangle {
          width: parent.width; height: glassRow.implicitHeight + Style.space(20)
          color: Commons.Color.popups.background; border.color: Commons.Color.popups.border; radius: Style.space(9)
          Column {
            id: glassRow; anchors.fill: parent; anchors.margins: Style.space(10); spacing: Style.space(7)
            RowLayout {
              width: parent.width
              Column { Layout.fillWidth: true; spacing: 2
                Text { text: "Opacidade do vidro"; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true }
                Text { text: "Ajusta a transparência sem remover o Glassmorphism"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap; width: parent.width }
              }
              Stepper {
                valueText: Math.round((Number(root.values.glassOpacity) || 0.72) * 100) + "%"
                enabled: !root.saving
                onDecrement: root.adjustNumber("glassOpacity", 0.72, -0.05, 0.45, 0.95)
                onIncrement: root.adjustNumber("glassOpacity", 0.72, 0.05, 0.45, 0.95)
              }
            }
          }
        }
        Rectangle {
          width: parent.width; height: appearanceRow.implicitHeight + Style.space(20)
          color: Commons.Color.popups.background; border.color: Commons.Color.popups.border; radius: Style.space(9)
          Column {
            id: appearanceRow; anchors.fill: parent; anchors.margins: Style.space(10); spacing: 3
            Text { text: "Vidro fosco · Glassmorphism"; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true }
            Text { text: "Lives em vermelho · vídeos em roxo · avisos ficam até você fechá-los"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap; width: parent.width }
          }
        }
      }

      Text { text: "HISTÓRICO DE AVISOS"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true; leftPadding: Style.space(2) }
      Column {
        width: parent.width; spacing: Style.space(5)
        Repeater {
          model: root.status.history || []
          delegate: Rectangle {
            required property var modelData
            width: parent.width; height: historyText.implicitHeight + Style.space(18)
            radius: Style.space(8); color: Commons.Color.popups.background; border.color: Commons.Color.popups.border
            Row {
              anchors.fill: parent; anchors.margins: Style.space(9); spacing: Style.space(8)
              Rectangle { width: 5; height: parent.height; radius: 3; color: modelData.kind === "video" ? "#bf8bff" : "#ff5968" }
              Text {
                id: historyText; width: parent.width - Style.space(25)
                text: (modelData.channel || "Isadora Radar") + " · " + (modelData.message || modelData.title || "")
                color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText
              }
            }
          }
        }
        Text { visible: !(root.status.history || []).length; text: "Nenhum aviso fechado ainda"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
      }
      Item { width: 1; height: Style.space(8) }
    }
  }

  component ToggleRow: Rectangle {
    id: toggleRoot
    property string title: ""
    property string subtitle: ""
    property bool checked: false
    signal clicked()
    implicitHeight: Style.space(60)
    radius: Style.space(9)
    color: Commons.Color.popups.background
    border.color: Commons.Color.popups.border
    opacity: enabled ? 1 : 0.55
    RowLayout {
      anchors.fill: parent; anchors.leftMargin: Style.space(11); anchors.rightMargin: Style.space(11)
      Column {
        Layout.fillWidth: true; spacing: 2
        Text { text: toggleRoot.title; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true; width: parent.width; elide: Text.ElideRight }
        Text { text: toggleRoot.subtitle; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; width: parent.width; elide: Text.ElideRight }
      }
      Rectangle {
        width: Style.space(42); height: Style.space(24); radius: height/2
        color: toggleRoot.checked ? Commons.Color.accent : "#554d5260"
        border.color: toggleRoot.checked ? Commons.Color.accent : Commons.Color.popups.border
        Rectangle {
          width: parent.height - Style.space(6); height: width; radius: width/2
          x: toggleRoot.checked ? parent.width - width - Style.space(3) : Style.space(3)
          anchors.verticalCenter: parent.verticalCenter; color: "#fffaff"
          Behavior on x { NumberAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
        }
      }
    }
    MouseArea { anchors.fill: parent; enabled: toggleRoot.enabled; cursorShape: Qt.PointingHandCursor; onClicked: toggleRoot.clicked() }
  }
  component Stepper: Row {
    id: stepRoot
    property string valueText: ""
    signal decrement()
    signal increment()
    spacing: Style.space(3)
    ToolButton { text: "−"; enabled: stepRoot.enabled; Accessible.name: "Diminuir"; onClicked: stepRoot.decrement() }
    Text { text: stepRoot.valueText; width: Style.space(58); anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true }
    ToolButton { text: "+"; enabled: stepRoot.enabled; Accessible.name: "Aumentar"; onClicked: stepRoot.increment() }
  }
}
