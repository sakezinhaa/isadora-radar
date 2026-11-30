import QtQuick
import Quickshell.Io

QtObject {
  id: root
  property string path: ""
  property var entries: []
  signal loaded()
  property var fileView: FileView {
    id: file
    path: root.path
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.entries = JSON.parse(text()) } catch (e) { root.entries = [] }
      root.loaded()
    }
    onLoadFailed: { root.entries = []; root.loaded() }
  }
}
