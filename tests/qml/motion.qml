import QtQuick
import Quickshell
import qs.Commons
import "../../" as Plugin

ShellRoot {
  Plugin.Panel { id: plugin; settings: ({demoMode:true,closeOnCopy:false}); Component.onCompleted: open() }
  property int phase: 0
  property double changedAt: 0
  property var codeItem: null
  property var fixture: ({id:"motion-fixture",issuer:"Fixture",account:"example.invalid",kind:"totp",
    code:"123456",nextCode:"987654",remaining:24,period:30,digits:6})
  function descendants(o) {
    var out=[],seen=[]
    function visit(x) {
      if (!x || seen.indexOf(x)>=0) return
      seen.push(x);out.push(x)
      var children=x.data || x.children || []
      for (var i=0;i<children.length;i++) visit(children[i])
    }
    visit(o);return out
  }
  function check(ok, message) {
    if (!ok) { console.log("MOTION_FAIL " + message); Qt.quit() }
    return ok
  }
  function authorizeFixtureReveal() {
    plugin.svc.revealId = fixture.id
    plugin.svc.revealOwner = plugin
    plugin.localRevealId = fixture.id
  }
  function replaceCode(code) { plugin.svc.entries=[Object.assign({},fixture,{code:code})] }
  Timer { interval:30; running:true; repeat:true; onTriggered: {
    var svc=plugin.svc, all=descendants(plugin)
    if (!svc || svc.current || svc.pending.length) return
    if (phase===0) {
      if (!svc.entries.length) return
      svc.owners=[]
      all.filter(o=>o.repeat===true && o.interval===1000).forEach(o=>o.stop())
      svc.prefs=Object.assign({},svc.prefs,{density:Quickshell.env("PROTONAUTH_LAYOUT_DENSITY")})
      authorizeFixtureReveal()
      Style.reduceMotion=false
      replaceCode("123456"); phase++
    } else if (phase===1) {
      codeItem=all.find(o=>o.text==="123 456" && o.visible)
      if (!check(codeItem && codeItem.opacity===1,"initial visible code is fully readable")) return
      replaceCode("654321");changedAt=Date.now();phase++
    } else if (phase===2) {
      if (!check(codeItem.text==="654 321","new code replaces old text immediately")) return
      if (!check(codeItem.opacity>0 && codeItem.opacity<1,"rollover visibly animates the new code")) return
      if (!check(!all.some(o=>o.text==="123 456"),"no outgoing code text is retained")) return
      phase++
    } else if (phase===3 && Date.now()-changedAt>260) {
      if (!check(codeItem.opacity===1,"rollover settles within 300ms")) return
      svc.entries=[Object.assign({},fixture,{code:"654321",remaining:23})];phase++
    } else if (phase===4) {
      if (!check(codeItem.opacity===1,"countdown refresh does not restart code animation")) return
      replaceCode("246810");phase++
    } else if (phase===5) {
      plugin.hideCode();phase++
    } else if (phase===6) {
      if (!check(codeItem.text==="••• •••" && codeItem.opacity===1,"hiding masks immediately without fading the secret")) return
      if (!check(!all.some(o=>o.text==="246 810"),"hiding removes every exposed code text")) return
      authorizeFixtureReveal();replaceCode("123456");phase++
    } else if (phase===7) {
      if (!check(codeItem.opacity===1,"explicit reveal is immediately readable")) return
      Style.reduceMotion=true;replaceCode("654321");phase++
    } else if (phase===8) {
      if (!check(codeItem.text==="654 321" && codeItem.opacity===1,"reduced motion disables the rollover fade")) return
      Style.reduceMotion=false;replaceCode("246810");phase++
    } else if (phase===9) {
      Style.reduceMotion=true;phase++
    } else if (phase===10) {
      if (!check(codeItem.opacity===1,"enabling reduced motion cancels a running fade")) return
      svc.entries=[Object.assign({},fixture,{kind:"unsupported",code:null,nextCode:null,period:null,remaining:null,digits:null})];phase++
    } else if (phase===11) {
      var unsupported=all.find(o=>o.visible && o.text===plugin.tr("account.unsupported"))
      if (!check(unsupported,"unsupported account is explained at either density")) return
      if (!check(unsupported.x>=-1 && unsupported.x+unsupported.width<=unsupported.parent.width+1,
                 "unsupported explanation fits its column")) return
      Style.reduceMotion=false;replaceCode("123456");phase++
    } else if (phase===12) {
      replaceCode("246810");phase++
    } else if (phase===13) {
      plugin.togglePause();phase++
    } else if (phase===14) {
      if (!check(!all.some(o=>o.text==="246 810"),"Pause removes the code during an active fade")) return
      plugin.togglePause();authorizeFixtureReveal()
      replaceCode("123456");phase++
    } else if (phase===15) {
      replaceCode("246810");phase++
    } else if (phase===16) {
      plugin.close();phase++
    } else if (phase===17) {
      if (!check(!all.some(o=>o.text==="246 810"),"close removes the code during an active fade")) return
      console.log("MOTION_PASS");Qt.quit()
    }
  } }
  Timer { interval:10000;running:true;onTriggered:{console.log("MOTION_FAIL timeout phase="+phase);Qt.quit()} }
}
