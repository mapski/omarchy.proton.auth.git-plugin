import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "plugin" as Plugin

ShellRoot {
  id: root
  property string scenario: Quickshell.env("PROTONAUTH_STARTUP_SCENARIO")
  property bool loaded: false
  property int before: -1
  property double started: Date.now()
  property var available: scenario === "late" ? null : shared
  Plugin.Service { id: shared }
  QtObject {
    id: fakeShell
    function serviceFor(id) { return root.available }
  }
  QtObject {
    id: bar
    property var shell: root.scenario === "fallback" ? null : fakeShell
    property color foreground: Commons.Color.foreground
    property color barForeground: foreground
    property string fontFamily: Style.font.family
    property string position: "top"
    property bool vertical: false
    property color urgent: Commons.Color.urgent
    property bool foregroundAnimationEnabled: false
    property int barSize: 28
    property var activePopout: null
    function requestPopout(key) { activePopout = key }
    function releasePopout(key) { if (activePopout === key) activePopout = null }
  }
  function objects(o) {
    var out = [], seen = []
    function visit(x) {
      if (!x || seen.indexOf(x) >= 0) return
      seen.push(x); out.push(x)
      var children = x.data || x.children || []
      for (var i = 0; i < children.length; i++) visit(children[i])
    }
    visit(o)
    return out
  }
  function localCount() { return objects(loader.item).filter(o => o.helperPath !== undefined).length }
  Loader {
    id: loader
    source: root.scenario === "widget" ? "plugin/BarWidget.qml"
      : root.scenario === "disposed" ? "plugin/Service.qml" : "plugin/Panel.qml"
    onLoaded: {
      root.loaded = true
      root.before = root.localCount()
      if (root.scenario === "disposed") { active = false; return }
      if (root.scenario === "demo") item.settings = ({demoMode:true})
      else if (root.scenario !== "no-host") item.bar = bar
    }
  }
  Timer {
    interval: 50; running: root.scenario === "late"
    onTriggered: root.available = shared
  }
  Timer {
    interval: 20; running: true; repeat: true
    onTriggered: {
      var panel = objects(loader.item).find(o => o.svc !== undefined)
      var svc = panel ? panel.svc : null
      var expectsService = root.scenario !== "no-host" && root.scenario !== "disposed"
      if (!shared.prefsLoaded || shared.current || shared.pending.length) return
      if (expectsService && (!svc || !svc.prefsLoaded || svc.current || svc.pending.length)) return
      if (Date.now() - root.started < 150) return
      console.log("STARTUP_RESULT " + JSON.stringify({loaded:root.loaded, before:root.before,
        local:root.localCount(), shared:!!svc && svc === shared, service:!!svc,
        ready:!!svc && svc.prefsLoaded && svc.ok, demo:!!svc && svc.demoMode}))
      Qt.quit()
    }
  }
  Timer { interval:4000; running:true; onTriggered:{console.log("STARTUP_FAIL timeout"); Qt.quit()} }
}
