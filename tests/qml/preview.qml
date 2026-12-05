import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../../" as Plugin

// Capture the real popup, never the desktop. Demo mode supplies public accounts
// and the real helper copy path writes only to the isolated fixture clipboard.
ShellRoot {
  id: fixture
  property int step: 0
  property var previewIds: ["demo-0", "demo-2", "demo-3"]
  Plugin.Panel {
    id: plugin
    settings: ({demoMode:true, closeOnCopy:false,
      panelSurface:Quickshell.env("PROTONAUTH_PREVIEW_SURFACE") || "Frosted"})
    Component.onCompleted: open()
  }
  function descendants(o) {
    var out=[]
    function visit(x) {
      if (!x || out.indexOf(x)>=0) return
      out.push(x)
      var kids=x.data || x.children || []
      for (var i=0;i<kids.length;i++) visit(kids[i])
    }
    visit(o); return out
  }
  function fail(message) { console.log("PREVIEW_FAIL " + message); Qt.quit() }
  function masked(rows) { return rows.every(row=>row.code===null && row.nextCode===null) }
  Timer {
    interval:60; running:true; repeat:true
    onTriggered: {
      if (!plugin.opened) return fixture.fail("panel dismissed")
      var svc=plugin.svc
      if (!svc || !svc.entries.length || !svc.prefsLoaded) return
      if (!masked(svc.entries) || !masked(plugin.visibleEntries) || plugin.revealing)
        return fixture.fail("copy-only preview received OTP digits")
      if (step===0 && !svc.current && !svc.pending.length) {
        if (String(Commons.Color.accent) !== "#7aa2f7") return
        // Headless Wayland cannot read the compositor's rounding option.
        Style.cornerRadius=12
        svc.editPrefs("density", Quickshell.env("PROTONAUTH_LAYOUT_DENSITY") || "comfortable")
        svc.editPrefs("pin", "demo-0")
        step++
      } else if (step===1 && !svc.current && !svc.pending.length) {
        // Use the ordinary "Code copied" confirmation. Rollover has its own test.
        if (Math.floor(Date.now()/1000)%30 >= 24) return
        var chosen=plugin.visibleEntries.findIndex(row=>row.id==="demo-0")
        if (chosen<0) return fixture.fail("missing synthetic account")
        plugin.choose(chosen)
        plugin.activateCursor()
        step++
      } else if (step===2 && plugin.copiedKey==="demo-0" && !svc.current && !svc.pending.length) {
        // Keep the production view and feedback, but show three complete
        // sample cards rather than a scrollable list in the gallery capture.
        svc.entries=svc.entries.filter(row=>fixture.previewIds.indexOf(row.id)>=0)
        step++
      } else if (step===3) {
        var all=fixture.descendants(plugin)
        var surface=all.find(o=>o.contentTopInset!==undefined && o.width>200 && o.height>200)
        var viewport=all.find(o=>o.contentY!==undefined && o.flickableDirection!==undefined)
        var cards=all.filter(o=>o.modelData!==undefined && o.index!==undefined)
        if (!surface || !viewport || cards.length!==3 || cards.some(card=>{
          var p=card.mapToItem(viewport,0,0)
          return !card.hidden || p.y < -1 || p.y + card.height > viewport.height + 1
        })) return fixture.fail("masked cards are missing or clipped")
        var chrome=all.find(o=>o.objectName==="authenticatorFrostedChrome")
        if (plugin.settings.panelSurface==="Frosted" && (!chrome || !chrome.visible))
          return fixture.fail("frosted styling is not visible")
        if (!plugin.feedback || !plugin.copiedKey || !plugin.statusLine.includes("Copy only"))
          return fixture.fail("missing copy confirmation or copy-only status")
        step++
        var scale=Math.max(1,Math.min(3, Number(Quickshell.env("PROTONAUTH_PREVIEW_SCALE") || "2")))
        surface.grabToImage(result=>{
          var saved=result.saveToFile(Quickshell.env("PROTONAUTH_LAYOUT_PREVIEW"))
          console.log(saved ? "PREVIEW_PASS" : "PREVIEW_FAIL save"); Qt.quit()
        },Qt.size(Math.round(surface.width*scale),Math.round(surface.height*scale)))
      }
    }
  }
  Timer { interval:12000; running:true; onTriggered:fixture.fail("timeout at step "+fixture.step) }
}
