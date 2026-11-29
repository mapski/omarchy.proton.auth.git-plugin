import QtQuick
import Quickshell.Io
import "Model.js" as Model

// Omarchy 4.5 public lock IPC. No access to the shell's private auth services.
Item {
  id: root
  property bool active: false
  property string state: "unknown"
  property string output: ""
  property bool failed: false
  property bool completed: true
  property int epoch: 0
  property int queryEpoch: 0
  signal checked()
  function query() {
    if (!active || queryProcess.running) return
    output = ""
    failed = false
    completed = false
    queryEpoch = epoch
    queryProcess.running = true
  }
  function finish(exitCode) {
    if (completed) return
    completed = true
    state = active && queryEpoch === epoch && !failed && exitCode === 0 ? Model.lockState(output) : "unknown"
    output = ""
    checked()
  }
  onActiveChanged: {
    epoch++
    state = "unknown"
    if (active) query()
    else { queryProcess.running = false; output = "" }
  }
  Process {
    id: queryProcess
    command: ["/usr/share/omarchy/bin/omarchy-shell", "lock", "isLocked"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(data) {
        if (root.output.length + data.length > 16) {
          root.failed = true; root.output = ""; queryProcess.running = false
        } else root.output += data
      }
    }
    onExited: function(exitCode) { root.finish(exitCode) }
    onRunningChanged: if (!running && !root.completed) Qt.callLater(function() {
      if (!queryProcess.running && !root.completed) root.finish(-1)
    })
  }
  Timer {
    interval: 750
    running: queryProcess.running
    onTriggered: { root.failed = true; root.state = "unknown"; queryProcess.running = false; root.checked() }
  }
  Timer { interval: 1000; running: root.active; repeat: true; onTriggered: root.query() }
}
