import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "components"

Panel {
  id: root
  moduleName: "community.isadora-radar"
  ipcTarget: "community.isadora-radar"
  manageIpc: false
  property var anchorItem: null
  property var hostWidget: null
  property string label: "Isadora Radar"
  readonly property string pluginDir: Quickshell.env("HOME") + "/.config/omarchy/plugins/community.isadora-radar"
  readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")
  property var data: ({})
  property var notifications: []
  property var timezonePoints: []
  property var coastlines: []
  property var timezoneBoundaries: []
  property var preferences: ({ monitorLives: true, monitorVideos: true, intervalSeconds: 300, referenceTimezone: "America/Belem", autoRotate: true, rotationSpeed: 4, initialZoom: 1, animationsEnabled: true, glassOpacity: 0.72 })
  property double nowMs: Date.now()
  property int page: 0
  property bool settingsVisible: false
  property string settingsError: ""
  property bool serviceActive: false
  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property color surface: Commons.Color.popups.background
  function openFromHotkey() { controller.show(); refresh(); probeMonitor() }
  function close() { controller.hide() }
  function toggle() { opened ? close() : openFromHotkey() }
  function refresh() { stateFile.reload(); notificationsFile.reload(); settingsFile.reload() }
  function probeMonitor() { if (!monitorStatusProcess.running) monitorStatusProcess.running = true }
  function safeUrl(url) { return /^https:\/\/www\.youtube\.com\/(watch\?v=[A-Za-z0-9_-]+|live\/|@)/.test(String(url || "")) }
  function openUrl(url) { if (safeUrl(url)) Quickshell.execDetached(["xdg-open", String(url)]) }
  function allLives() {
    var result = [], live = data.live && data.live.lives ? data.live.lives : {}
    for (var id in live) result.push(live[id])
    result.sort(function(a,b) { return String(a.scheduledStartTime || "").localeCompare(String(b.scheduledStartTime || "")) })
    return result
  }
  readonly property var upcoming: preferences.monitorLives === false ? [] : allLives().filter(function(x) { return x.status !== "live" && x.status !== "ended" && x.status !== "cancelled" })
  readonly property var currentLive: preferences.monitorLives === false ? null : allLives().filter(function(x) { return x.status === "live" || x.isLive })[0] || null
  readonly property var nextScheduled: upcoming.length > 0 ? upcoming[0] : null
  readonly property var videos: preferences.monitorVideos === false ? [] : (data.videos || [])
  function countdown(target) {
    var timestamp = new Date(target).getTime()
    if (!isFinite(timestamp)) return "—"
    var d = Math.max(0, Math.floor((timestamp - nowMs) / 1000))
    return String(Math.floor(d/86400)).padStart(2,"0") + ":" + String(Math.floor(d%86400/3600)).padStart(2,"0") + ":" + String(Math.floor(d%3600/60)).padStart(2,"0") + ":" + String(d%60).padStart(2,"0")
  }
  Timer { interval: 1000; running: root.opened; repeat: true; onTriggered: root.nowMs = Date.now() }
  FileView {
    id: stateFile
    path: root.stateDir + "/isadora-radar/state.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.data = JSON.parse(text()) }
      catch (e) { root.data = ({}) }
    }
    onLoadFailed: root.data = ({})
  }
  FileView {
    id: notificationsFile
    path: root.stateDir + "/isadora-radar/notifications.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.notifications = JSON.parse(text()) }
      catch (e) { root.notifications = [] }
    }
    onLoadFailed: root.notifications = []
  }
  FileView {
    id: settingsFile
    path: root.stateDir + "/isadora-radar/settings.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.preferences = Object.assign(root.preferences, JSON.parse(text())) }
      catch (e) {}
    }
  }
  FileView {
    id: timezoneFile
    path: root.pluginDir + "/data/timezone-points.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      try { root.timezonePoints = JSON.parse(text()) }
      catch (e) { root.timezonePoints = [] }
    }
    onLoadFailed: root.timezonePoints = []
  }
  FileView {
    id: coastlineFile
    path: root.pluginDir + "/data/world-coastlines.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.coastlines = JSON.parse(text()) }
      catch (e) { root.coastlines = []; console.warn("Isadora Radar: coastline data is invalid:", e) }
    }
    onLoadFailed: function(error) { root.coastlines = []; console.warn("Isadora Radar: cannot read coastline data:", error) }
  }
  FileView {
    id: timezoneBoundaryFile
    path: root.pluginDir + "/data/timezone-boundaries.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.timezoneBoundaries = JSON.parse(text()) }
      catch (e) { root.timezoneBoundaries = []; console.warn("Isadora Radar: timezone boundary data is invalid:", e) }
    }
    onLoadFailed: function(error) { root.timezoneBoundaries = []; console.warn("Isadora Radar: cannot read timezone boundary data:", error) }
  }
  NotificationHistory {
    id: historyStore
    path: root.stateDir + "/isadora-radar/history.json"
  }
  Process {
    id: configureProcess
    property string key: ""
    property string value: ""
    command: ["python3", "-m", "backend.configure", key, value]
    workingDirectory: root.pluginDir
    onExited: function(code) {
      if (code === 0) {
        root.settingsError = ""
        root.refresh()
        root.requestMonitorRefresh()
      }
      else root.settingsError = "Não foi possível salvar esse ajuste. Confira o valor e tente novamente."
    }
  }
  Process {
    id: monitorProcess
    command: ["systemctl", "--user", "restart", "isadora-radar.service"]
    onExited: function(code) {
      if (code === 0) {
        root.settingsError = ""
        root.refresh()
        root.probeMonitor()
      } else {
        root.settingsError = "Não foi possível iniciar uma verificação. Confira se o serviço Isadora Radar está ativo."
      }
    }
  }
  Process {
    id: monitorStatusProcess
    command: ["systemctl", "--user", "is-active", "isadora-radar.service"]
    stdout: StdioCollector {
      onStreamFinished: root.serviceActive = String(text || "").trim() === "active"
    }
    onExited: function(code) { if (code !== 0) root.serviceActive = false }
  }
  Timer {
    interval: 30000; repeat: true; running: root.opened
    onTriggered: root.probeMonitor()
  }
  function requestMonitorRefresh() {
    if (configureProcess.running || monitorProcess.running) return
    root.settingsError = ""
    monitorProcess.running = true
  }
  function setPreference(key, value) {
    if (configureProcess.running || monitorProcess.running) return
    root.settingsError = ""
    configureProcess.key = key
    configureProcess.value = String(value)
    configureProcess.running = true
  }

  KeyboardPanel {
    id: popup
    anchorItem: root.anchorItem; owner: root.hostWidget || root; bar: root.bar; open: root.opened; centerOnBar: false; focusTarget: popup.loadedContent
    contentWidth: fittedContentWidth(Style.space(450))
    contentHeight: fittedContentHeight(Style.space(670))
    content: PanelKeyCatcher {
      id: contentRoot; anchors.fill: parent; implicitHeight: body.implicitHeight
      onReturnRequested: root.refresh(); onCloseRequested: root.close(); onTabRequested: function(d) { root.page = (root.page + (d > 0 ? 1 : 2)) % 3 }
      Column {
        id: body; x: Style.space(14); width: parent.width - Style.space(28); spacing: Style.space(10)
        RowLayout {
          Layout.fillWidth: true
          Text { text: "◎"; color: root.fg; font.pixelSize: 20 }
          Text { text: root.settingsVisible ? "Configurações" : ["Mundo", "Lives", "Clipes"][root.page]; color: root.fg; font.family: Style.font.family; font.pixelSize: Style.font.title; font.bold: true; Layout.fillWidth: true }
          ToolButton { text: "↻"; Accessible.name: "Verificar os canais agora"; onClicked: root.requestMonitorRefresh(); display: AbstractButton.TextOnly }
          ToolButton { text: root.settingsVisible ? "‹" : "⚙"; Accessible.name: root.settingsVisible ? "Voltar ao painel" : "Configurações"; onClicked: root.settingsVisible = !root.settingsVisible; display: AbstractButton.TextOnly }
        }
        RowLayout {
          visible: !root.settingsVisible
          width: parent.width; spacing: 4
          Repeater {
            model: ["Mundo", "Lives", "Clipes"]
            delegate: Rectangle {
              required property int index
              required property string modelData
              Layout.fillWidth: true
              implicitHeight: Style.space(34)
              radius: Style.space(6)
              color: root.page === index ? Commons.Color.accent : root.surface
              border.color: Commons.Color.popups.border
              Text { anchors.centerIn: parent; text: modelData; color: root.fg; font.family: Style.font.family; font.pixelSize: Style.font.body }
              MouseArea { anchors.fill: parent; onClicked: root.page = parent.index }
            }
          }
        }
        StackLayout {
          id: pages; width: parent.width; currentIndex: root.settingsVisible ? 3 : root.page
          // Keep one stable viewport: some live/clip delegates report a tiny
          // implicitHeight before their data arrives, which clipped the page
          // down to only its first status label.
          height: Style.space(548)
          Column {
            id: worldPage
            spacing: Style.space(7); Layout.fillWidth: true
            Text { text: "Horários mundiais · referência " + (root.preferences.referenceTimezone || "America/Belem"); color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
            Globe {
              width: Math.min(body.width - Style.space(28), Style.space(330)); height: width
              live: root.currentLive || (root.upcoming.length ? root.upcoming[0] : null); active: root.opened && !root.settingsVisible && root.page === 0; autoRotate: root.preferences.autoRotate !== false
              timezonePoints: root.timezonePoints
              coastlines: root.coastlines; timezoneBoundaries: root.timezoneBoundaries
              rotationSpeed: root.preferences.rotationSpeed || 4; timezone: root.preferences.referenceTimezone || "America/Belem"
              initialZoom: Number(root.preferences.initialZoom) || 1
              countdownText: root.currentLive ? "AO VIVO" : (root.upcoming.length ? root.countdown(root.upcoming[0].scheduledStartTime) : "SEM LIVE AGENDADA")
            }
            Button {
              Layout.fillWidth: true
              text: root.currentLive ? "● ASSISTIR À LIVE AGORA" : (root.upcoming.length ? "◷ ABRIR A PRÓXIMA LIVE" : "ABRIR CANAL DE LIVES")
              onClicked: root.openUrl(root.currentLive ? root.currentLive.url : (root.upcoming.length ? root.upcoming[0].url : "https://www.youtube.com/@IsadoraGameOver/live"))
            }
            Repeater {
              model: root.videos.slice(0, 2)
              delegate: Rectangle {
                required property var modelData
                width: parent.width
                height: Style.space(52)
                radius: Style.space(6)
                color: root.surface
                border.color: Commons.Color.popups.border
                Row {
                  anchors.fill: parent
                  anchors.margins: Style.space(6)
                  spacing: Style.space(8)
                  Image { source: modelData.thumbnail || ""; width: Style.space(68); height: Style.space(40); asynchronous: true; cache: true; fillMode: Image.PreserveAspectCrop; anchors.verticalCenter: parent.verticalCenter }
                  Column {
                    width: parent.width - Style.space(80)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text { text: modelData.title; color: root.fg; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; elide: Text.ElideRight; width: parent.width; textFormat: Text.PlainText }
                    Text { text: modelData.publishedAt ? new Date(modelData.publishedAt).toLocaleDateString() : "Clipe recente"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
                  }
                }
                MouseArea { anchors.fill: parent; onClicked: root.openUrl(modelData.url) }
              }
            }
            Text { visible: root.videos.length === 0; text: root.data.videoError || "Os clipes recentes aparecerão aqui"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
          }
          Column {
            id: livesPage
            spacing: Style.space(8); Layout.fillWidth: true
            Rectangle {
              width: parent.width; height: liveColumn.implicitHeight + Style.space(24); radius: Style.space(8); color: root.surface; border.color: Commons.Color.popups.border
              Column { id: liveColumn; anchors.fill: parent; anchors.margins: Style.space(12); spacing: Style.space(8)
                Text { text: "ISADORAGAMEOVER · LIVES"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
                Text { text: root.preferences.monitorLives === false ? "MONITORAMENTO PAUSADO" : (root.currentLive ? "● AO VIVO" : (root.upcoming.length ? "◷ PRÓXIMA LIVE" : "AGUARDANDO PROGRAMAÇÃO")); color: root.currentLive ? "#ff6571" : root.fg; font.family: Style.font.family; font.pixelSize: Style.font.title; font.bold: true }
                Text { text: root.preferences.monitorLives === false ? "Ative o monitoramento nas configurações para consultar as lives." : (root.currentLive ? root.currentLive.title : (root.nextScheduled ? root.nextScheduled.title : (root.data.liveError || "Sem transmissão pública encontrada"))); color: root.fg; font.family: Style.font.family; wrapMode: Text.Wrap; width: parent.width; textFormat: Text.PlainText }
                Text { visible: !!root.nextScheduled && !root.currentLive; text: root.nextScheduled ? root.countdown(root.nextScheduled.scheduledStartTime) : ""; color: root.fg; font.family: Style.font.family; font.pixelSize: Style.font.display; font.bold: true }
                Text { visible: !!root.nextScheduled; text: root.nextScheduled ? "Horário: " + new Date(root.nextScheduled.scheduledStartTime).toLocaleString() : ""; color: Commons.Color.muted; font.family: Style.font.family; wrapMode: Text.Wrap }
                Text { visible: !!root.nextScheduled && !!root.nextScheduled.scheduledLocal; text: root.nextScheduled ? "No fuso de referência (" + (root.preferences.referenceTimezone || "America/Belem") + "): " + root.nextScheduled.scheduledLocal : ""; color: Commons.Color.muted; font.family: Style.font.family; wrapMode: Text.Wrap; textFormat: Text.PlainText }
                Button { visible: !!root.currentLive || !!root.nextScheduled; text: root.currentLive ? "Abrir transmissão" : "Abrir canal de lives"; onClicked: root.openUrl(root.currentLive ? root.currentLive.url : (root.nextScheduled ? root.nextScheduled.url : "https://www.youtube.com/@IsadoraGameOver/live")) }
                Text { text: "Alertas: 2h · 1h · 30min · 15min · 5min · início"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap }
              }
            }
            Text { text: "Monitor " + (root.data.online === false ? "offline" : "ativo") + " · verificado " + (root.data.lastUpdated ? new Date(root.data.lastUpdated).toLocaleTimeString() : "aguardando"); color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap }
            Text { visible: !!root.data.errors && root.data.errors.length > 0; text: root.data.errors ? root.data.errors.join(" · ") : ""; color: Commons.Color.urgent; wrapMode: Text.Wrap; width: parent.width; textFormat: Text.PlainText }
          }
          Column {
            id: clipsPage
            spacing: Style.space(6); Layout.fillWidth: true
            Text { text: "ISADORAGAMEOVERLIVES · VÍDEOS E CLIPES"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
            Repeater {
              model: root.videos.slice(0, 4)
              delegate: Rectangle {
                required property var modelData
                width: parent.width; height: Style.space(64); radius: Style.space(6); color: root.surface; border.color: Commons.Color.popups.border
                Row { anchors.fill: parent; anchors.margins: Style.space(8); spacing: Style.space(9)
                  Image { source: modelData.thumbnail || ""; width: 76; height: 46; asynchronous: true; cache: true; fillMode: Image.PreserveAspectCrop; anchors.verticalCenter: parent.verticalCenter }
                  Column { width: parent.width - 95; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Text { text: modelData.title; color: root.fg; font.family: Style.font.family; font.pixelSize: Style.font.body; elide: Text.ElideRight; width: parent.width; textFormat: Text.PlainText }
                    Text { text: modelData.publishedAt ? new Date(modelData.publishedAt).toLocaleDateString() : "Vídeo recente"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
                  }
                }
                MouseArea { anchors.fill: parent; onClicked: root.openUrl(modelData.url) }
              }
            }
            Text { visible: root.videos.length === 0; text: root.preferences.monitorVideos === false ? "Ative o monitoramento de clipes nas configurações." : (root.data.videoError || "Nenhum clipe recente encontrado"); color: Commons.Color.muted; font.family: Style.font.family }
          }
          Settings {
            id: settingsPage
            Layout.fillWidth: true
            implicitHeight: Style.space(548)
            values: root.preferences
            status: Object.assign({}, root.data, { history: historyStore.entries, monitorRunning: root.serviceActive })
            timezonePoints: root.timezonePoints
            saving: configureProcess.running || monitorProcess.running
            saveError: root.settingsError
            onChanged: function(key, value) { root.setPreference(key, value) }
            onRefreshRequested: root.requestMonitorRefresh()
          }
        }
      }
    }
  }
  Component.onCompleted: refresh()
}
