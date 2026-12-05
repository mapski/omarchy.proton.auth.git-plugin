import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "../../" as Plugin

ShellRoot {
  id: test
  Plugin.Panel { id: plugin; settings:({demoMode:true,closeOnCopy:false}); Component.onCompleted: open() }
  TestCase { id: input; name: "CopyOnly"; when: false }
  Process {
    id: paste
    // Confirm only shape and presence. Never put clipboard text in the fixture log.
    command: ["/usr/bin/python3", "-c",
      "import re,subprocess,sys; p=subprocess.run(['/usr/bin/wl-paste','--no-newline'],capture_output=True,timeout=2);sys.exit(0 if p.returncode==0 and re.fullmatch(rb'[0-9]{6}',p.stdout) else 1)"]
    onExited: code => { test.pastePassed = code === 0; test.pasteDone = true }
  }
  property bool pasteDone: false
  property bool pastePassed: false
  property int phase: 0
  function objects() {
    var out=[];
    function add(o) {
      if (!o || out.indexOf(o)>=0) return
      out.push(o); var kids=o.data || o.children || []
      for (var i=0;i<kids.length;i++) add(kids[i])
    }
    add(plugin); return out
  }
  function fail(message) { console.log("COPY_ONLY_FAIL " + message); Qt.quit() }
  function noDigits(rows) { return rows.every(row => row.code === null && row.nextCode === null) }
  Timer {
    interval: 50; running: true; repeat: true
    onTriggered: {
      var svc=plugin.svc
      if (!svc || svc.current || svc.pending.length || !svc.entries.length) return
      if (phase<=2 && (!noDigits(svc.entries) || !noDigits(plugin.visibleEntries) || svc.revealId))
        return test.fail("a normal selection or copy exposed OTP material")
      if (phase===0 && plugin.selectedIndex>=0) {
        var editor=objects().find(o=>o.preeditText!==undefined && o.cursorPosition!==undefined)
        if (!editor || !editor.activeFocus) return
        input.parent=editor
        editor.insert(0,"github")
        phase++
      } else if (phase===1 && plugin.visibleEntries.length===1) {
        input.keyClick(Qt.Key_Return); phase++
      } else if (phase===2) {
        if (!plugin.copiedKey) return
        if (!pasteDone && !paste.running) { paste.running=true; return }
        if (!pasteDone) return
        if (!pastePassed || plugin.copiedKey !== "demo-0") return test.fail("Enter did not copy a synthetic code")
        input.keyClick(Qt.Key_R, Qt.ControlModifier|Qt.ShiftModifier); phase++
      } else if (phase===3) {
        var revealed=svc.entries.filter(row=>row.code!==null)
        if (revealed.length!==1 || revealed[0].id!=="demo-0") return test.fail("deliberate reveal did not stay on the selected account")
        input.keyClick(Qt.Key_H, Qt.ControlModifier); phase++
      } else if (phase===4) {
        if (!noDigits(svc.entries) || !noDigits(plugin.visibleEntries) || svc.revealId) return test.fail("hide left code material visible")
        console.log("COPY_ONLY_PASS"); Qt.quit()
      }
    }
  }
  Timer { interval:10000; running:true; onTriggered:test.fail("timeout at phase " + test.phase) }
}
