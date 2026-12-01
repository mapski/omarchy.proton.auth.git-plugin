import QtQuick
import Quickshell
import qs.Commons
import "../../" as Plugin

// Synthetic, public demo only. Capture the entire panel, never the desktop.
// Use the same three accounts at each density so all cards fit naturally
// inside the production height cap; larger lists remain scrollable in use.
ShellRoot {
  Plugin.Panel { id: plugin; settings:({demoMode:true,closeOnCopy:false}); Component.onCompleted:open() }
  property int step: 0
  function descendants(o) {
    var out=[], seen=[]
    function visit(x) { if (!x || seen.indexOf(x)>=0) return; seen.push(x); out.push(x); var c=x.data || x.children || []; for(var i=0;i<c.length;i++) visit(c[i]) }
    visit(o);return out
  }
  Timer { interval:500; running:true; repeat:true; onTriggered: {
    if (!plugin.opened) { console.log("PREVIEW_FAIL dismissed"); Qt.quit(); return }
    var all=descendants(plugin), svc=plugin.svc
    if (!svc || svc.current || svc.pending.length || !svc.entries.length) return
    if (step===0) {
      svc.editPrefs("density", Quickshell.env("PROTONAUTH_LAYOUT_DENSITY") || "comfortable")
      svc.editPrefs("pin", "demo-0")
      step++
    } else if (step===1) {
      plugin.choose(0); step++
    } else if (step===2) {
      // Wait for the selected demo reveal, then own this small fixture. No
      // helper reload may replace it with the full six-account demo list.
      if (!svc.entries.some(e=>e.id===svc.revealId && e.code)) return
      svc.owners=[]
      all.filter(o=>o.repeat===true && o.interval===1000).forEach(o=>o.stop())
      svc.now=Math.floor(Date.now()/1000)
      plugin.clockMs=svc.now*1000
      svc.entries=svc.entries.slice(0,3).map(e=>Object.assign({},e,
        e.code ? {code:"123456",nextCode:"654321",period:30,remaining:24} : {}))
      step++
    } else if (step===3) {
      var surface=all.find(o=>o.contentTopInset!==undefined && o.width>200 && o.height>200)
      if (!surface) { console.log("PREVIEW_FAIL surface");Qt.quit();return }
      var viewport=all.find(o=>o.contentY!==undefined && o.flickableDirection!==undefined)
      var cards=all.filter(o=>o.modelData!==undefined && o.index!==undefined)
      if (!viewport || cards.length!==3 || cards.length!==svc.entries.length || cards.some(card=>{
        var p=card.mapToItem(viewport,0,0)
        return p.y < -1 || p.y+card.height > viewport.height+1
      })) { console.log("PREVIEW_FAIL clipped account card");Qt.quit();return }
      console.log("PREVIEW_GEOMETRY",JSON.stringify({density:svc.prefs.density,
        cards:cards.length,width:surface.width,height:surface.height,
        contentHeight:viewport.contentHeight,viewportHeight:viewport.height}))
      var scale=Number(Quickshell.env("PROTONAUTH_PREVIEW_SCALE") || "1")
      scale=Math.max(1,Math.min(3,scale))
      surface.grabToImage(result=>{
        var saved=result.saveToFile(Quickshell.env("PROTONAUTH_LAYOUT_PREVIEW"))
        console.log(saved ? "PREVIEW_PASS" : "PREVIEW_FAIL save");Qt.quit()
      },Qt.size(Math.round(surface.width*scale),Math.round(surface.height*scale)))
      step++
    }
  } }
  Timer { interval:6000; running:true; onTriggered:{console.log("PREVIEW_FAIL timeout");Qt.quit()} }
}
