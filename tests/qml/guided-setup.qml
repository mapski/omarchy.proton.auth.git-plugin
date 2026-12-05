import QtQuick
import Quickshell
import QtTest
import "../../" as Plugin

ShellRoot {
  id: fixture
  property int phase: 0
  property var attempts: []
  QtObject {
    id: fakeService
    property bool ok: false
    property bool paused: false
    property bool refreshing: false
    property string sessionState: "unlocked"
    property string pauseReason: ""
    property string lastReadAt: ""
    property var error: ({code:"VAULT_UNREADABLE", message:"PRIVATE_HELPER_MESSAGE"})
    property var entries: []
    property var prefs: ({density:"comfortable", sortMode:"recommended", recent:[]})
    property bool prefsLoaded: true
    property string prefsError: ""
    property int generation: 0
    property int now: 0
    property var settings: ({})
    signal diagnosticsFinished(bool success)
    signal copyFinished(string accountId, bool success, bool usedNext, var owner)
    function panelOpened(owner, settings) {}
    function panelClosed(owner) {}
    function refresh(allowPrompt) { fixture.attempts = fixture.attempts.concat([allowPrompt === true]) }
  }
  QtObject {
    id: fakeBar
    property string position: "top"
    property color barForeground: "#c0caf5"
    property int barSize: 28
    property var activePopout: null
    property var shell: QtObject {
      function serviceFor(id) { return fakeService }
    }
    function requestPopout(key) { activePopout=key }
    function releasePopout(key) { if (activePopout===key) activePopout=null }
  }
  Plugin.Panel { id: plugin; bar:fakeBar; Component.onCompleted:open() }
  TestCase { id: input; name:"SetupKeys"; when:false }
  function objects() {
    var out=[]
    function visit(o) {
      if (!o || out.indexOf(o)>=0) return
      out.push(o)
      var kids=o.data || o.children || []
      for (var i=0;i<kids.length;i++) visit(kids[i])
    }
    visit(plugin)
    return out
  }
  function fail(message) { console.log("SETUP_FAIL " + message); Qt.quit() }
  function actions(expected) { return plugin.setupActions.join(",")===expected }
  function item(name) { return objects().find(o=>o.objectName===name) }
  Timer {
    interval:125; running:true; repeat:true
    onTriggered: {
      if (phase===0) {
        if (!actions("open,help,retry") || !item("setupAction-open")) return fail("missing first-run actions")
        if (objects().some(o=>typeof o.text==="string" && o.text.indexOf("PRIVATE_HELPER_MESSAGE")>=0))
          return fail("helper detail reached rendered text")
        item("setupAction-help").clicked()
        if (!item("setupHelpText").visible || !item("setupHelpText").text.includes("system keyring"))
          return fail("first-run help did not open")
        fakeService.error={code:"DEPS_MISSING"}
      } else if (phase===1) {
        if (!actions("help,retry") || plugin.setupHelpOpen) return fail("dependency recovery offered the wrong actions")
        item("setupAction-help").clicked()
        if (!item("setupHelpText").text.includes("does not install")) return fail("missing dependency guidance")
        fakeService.error={code:"KEYRING_LOCKED"}
      } else if (phase===2) {
        if (!actions("unlock,retry") || fixture.attempts.length) return fail("keyring guidance prompted before activation")
        var editor=objects().find(o=>o.preeditText!==undefined && o.cursorPosition!==undefined)
        if (!editor || !editor.activeFocus) return fail("search did not keep focus")
        input.parent=editor
        input.keyClick(Qt.Key_Return)
        if (fixture.attempts.join(",")!=="false") return fail("ordinary Enter was not a non-prompting retry")
        for (var i=0;i<12 && !item("setupAction-unlock").activeFocus;i++) input.keyClick(Qt.Key_Tab)
      } else if (phase===3) {
        if (!item("setupAction-unlock").activeFocus) return fail("unlock button could not get keyboard focus")
        input.keyClick(Qt.Key_Return)
        if (fixture.attempts.join(",")!=="false,true") return fail("explicit unlock did not request a prompt")
        fakeService.sessionState="locked"
        fakeService.paused=true
        plugin.runSetupAction("unlock")
        if (!actions("") || fixture.attempts.length!==2) return fail("workspace lock did not disable setup")
        fakeService.sessionState="unlocked"
        fakeService.paused=false
        fakeService.error=null; fakeService.ok=true
        plugin.searchText="missing"
      } else if (phase===4) {
        if (!actions("")) return fail("no-match search showed first-run guidance")
        plugin.searchText=""
      } else if (phase===5) {
        if (!actions("open,help,retry")) return fail("empty vault did not offer the official app")
        item("setupAction-open").clicked()
        if (plugin.opened || fixture.attempts.length!==2) return fail("official app action did not close the panel")
        console.log("SETUP_PASS"); Qt.quit()
      }
      phase++
    }
  }
  Timer { interval:7000; running:true; onTriggered:fixture.fail("timeout") }
}
