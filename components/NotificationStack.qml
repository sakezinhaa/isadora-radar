import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import "." as Components

Item {
  id: root
  property var notices: []
  property string pluginDir: ""
  property bool animationsEnabled: true
  property real glassOpacity: 0.72
  readonly property var displayNames: Quickshell.screens.map(function(s) { return String(s.name) })
  readonly property string focusedDisplayName: {
    var focused = Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name || "") : ""
    return displayNames.indexOf(focused) >= 0 ? focused : (displayNames[0] || "")
  }
  readonly property var targetScreen: {
    for (var i = 0; i < Quickshell.screens.length; ++i)
      if (String(Quickshell.screens[i].name) === focusedDisplayName) return Quickshell.screens[i]
    return Quickshell.screens.length ? Quickshell.screens[0] : null
  }
  readonly property int maxVisible: targetScreen
    ? Math.max(1, Math.min(5, Math.floor((targetScreen.height - Style.space(48)) / Style.space(144)))) : 4
  readonly property int queuedCount: Math.max(0, notices.length - maxVisible)
  Instantiator {
    model: root.notices.slice(0, root.maxVisible)
    delegate: Components.Notification {
      required property var modelData
      required property int index
      notice: modelData
      stackIndex: index
      queuedCount: index === root.maxVisible - 1 ? root.queuedCount : 0
      targetScreen: root.targetScreen
      animationsEnabled: root.animationsEnabled
      glassOpacity: root.glassOpacity
      onDismissed: function(id) {
        Quickshell.execDetached(["python3", root.pluginDir + "/backend/dismiss.py", id])
      }
    }
  }
}
