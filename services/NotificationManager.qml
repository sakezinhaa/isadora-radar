import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

Item {
  id: root
  property var notices: []
  property var dismissedIds: []
  property bool animationsEnabled: true
  property real glassOpacity: 0.72
  readonly property string home: Quickshell.env("HOME")
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")
  readonly property string pluginDir: home + "/.config/omarchy/plugins/community.isadora-radar"

  function applyDismissals() {
    root.notices = root.notices.filter(function(n) { return root.dismissedIds.indexOf(n.id) < 0 })
  }

  FileView {
    id: noticeFile
    path: root.stateHome + "/isadora-radar/notifications.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.notices = JSON.parse(text()) } catch (e) { root.notices = [] }
      root.applyDismissals()
    }
    onLoadFailed: root.notices = []
  }
  FileView {
    id: dismissFile
    path: root.stateHome + "/isadora-radar/dismissed.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.dismissedIds = JSON.parse(text()) } catch (e) { root.dismissedIds = [] }
      root.applyDismissals()
    }
  }
  FileView {
    id: settingsFile
    path: root.stateHome + "/isadora-radar/settings.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        var prefs = JSON.parse(text())
        root.animationsEnabled = prefs.animationsEnabled !== false
        var opacity = Number(prefs.glassOpacity)
        root.glassOpacity = isFinite(opacity) ? Math.max(0.45, Math.min(0.95, opacity)) : 0.72
      } catch (e) { root.animationsEnabled = true }
    }
    onLoadFailed: root.animationsEnabled = true
  }
  NotificationStack {
    anchors.fill: parent
    notices: root.notices
    pluginDir: root.pluginDir
    animationsEnabled: root.animationsEnabled
    glassOpacity: root.glassOpacity
  }
}
