import QtQuick
import Quickshell
import Quickshell.Io
import "../../" as Plugin

ShellRoot {
  id: fixture
  property bool actualLock: Quickshell.env("PROTONAUTH_VM_ACTUAL_LOCK") === "1" &&
    Quickshell.env("USER") === "protonlab"
  property bool lockCase: Quickshell.env("PROTONAUTH_CANCEL_REASON") === "lock"
  property bool newer: Quickshell.env("PROTONAUTH_CANCEL_NEWER") === "1"
  property int step: 0
  property int outcome: -1
  property bool copied: false
  Plugin.Service {
    id: svc
    settings: ({demoMode: !fixture.actualLock})
    Component.onCompleted: panelOpened(fixture, settings)
    onCopyFinished: function(accountId, success, usedNext, caller) {
      if (caller === fixture) {
        if (!success) fixture.fail("copy did not acknowledge")
        else fixture.copied = true
      }
    }
  }
  function fail(reason) { console.log("CLIPBOARD_CANCEL_FAIL " + reason); Qt.quit() }
  function run(args) {
    outcome = -1
    operation.command = args
    operation.running = true
  }
  function readSelection(mode) {
    // Print no clipboard values. The fixture only uses public demo OTPs and
    // a literal nonsecret replacement on an isolated Wayland session.
    var code = "import re,subprocess,sys,time\n" +
      "def paste(*a): return subprocess.run(['/usr/bin/wl-paste',*a],capture_output=True,timeout=1)\n" +
      "for _ in range(20):\n" +
      " try:\n" +
      "  p=paste('-n'); types=paste('--list-types'); sensitive=b'x-kde-passwordManagerHint' in types.stdout.splitlines(); otp=p.returncode==0 and bool(re.fullmatch(rb'[0-9]{6}',p.stdout))\n" +
      "  m=sys.argv[1]\n" +
      "  if (m=='otp' and sensitive and otp) or (m=='gone' and not sensitive and not otp) or (m=='new' and p.returncode==0 and p.stdout==b'not-an-otp-replacement' and not sensitive): sys.exit(0)\n" +
      " except subprocess.TimeoutExpired: pass\n" +
      " time.sleep(.12)\n" +
      "sys.exit(1)"
    run(["/usr/bin/python3","-c",code,mode])
  }
  Process { id:operation; onExited: function(code) { fixture.outcome = code } }
  Timer {
    interval:50; running:true; repeat:true
    onTriggered: {
      if (fixture.step === 0 && svc.sessionState === "unlocked" && !svc.paused && svc.entries.length) {
        if (!svc.copy(svc.entries[0].id, 20, fixture)) return fixture.fail("copy request rejected")
        fixture.step = 1
      } else if (fixture.step === 1 && fixture.copied) {
        fixture.readSelection("otp")
        fixture.step = 2
      } else if (fixture.step === 2 && fixture.outcome >= 0) {
        if (fixture.outcome !== 0 || !svc.activeCopy || !svc.activeCopy.owned) return fixture.fail("initial sensitive selection unavailable")
        if (fixture.newer) {
          fixture.run(["/usr/bin/wl-copy","--type","text/plain","not-an-otp-replacement"])
          fixture.step = 3
        } else fixture.step = 5
      } else if (fixture.step === 3 && fixture.outcome >= 0) {
        if (fixture.outcome !== 0) return fixture.fail("replacement owner could not start")
        fixture.readSelection("new")
        fixture.step = 4
      } else if (fixture.step === 4 && fixture.outcome >= 0) {
        if (fixture.outcome !== 0) return fixture.fail("replacement was never selected")
        fixture.step = 5
      } else if (fixture.step === 5) {
        fixture.step = 6
        if (!fixture.lockCase) svc.pauseSensitive("manual")
        else if (fixture.actualLock) fixture.run(["/usr/share/omarchy/bin/omarchy-shell","lock","lock"])
        else svc.applySessionState("locked")
      } else if (fixture.step === 6 && svc.paused && !svc.activeCopy && !operation.running) {
        if (fixture.lockCase && svc.sessionState !== "locked") return fixture.fail("no actual locked state")
        fixture.readSelection(fixture.newer ? "new" : "gone")
        fixture.step = 7
      } else if (fixture.step === 7 && fixture.outcome >= 0) {
        if (fixture.outcome !== 0) return fixture.fail("clipboard did not follow cancellation")
        console.log("CLIPBOARD_CANCEL_PASS " + (fixture.lockCase ? "lock" : "pause") +
          (fixture.newer ? " newer-selection-preserved" : " owned-code-revoked") +
          (fixture.actualLock ? " real-session" : " synthetic-session"))
        Qt.quit()
      }
    }
  }
  Timer { interval:12500; running:true; onTriggered:fixture.fail("timeout at step " + fixture.step) }
}
