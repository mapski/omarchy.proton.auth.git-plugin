import QtQuick
import Quickshell
import Quickshell.Io
import "Model.js" as Model

// One shared state owner per plugin. The manifest service is used on the bar;
// a standalone panel may own a local instance (demo regression only).
Item {
  id: root
  property var shell: null
  property var manifest: null
  property var pluginRegistry: null
  property var settings: ({})
  property string pluginDir: decodeURIComponent(String(Qt.resolvedUrl(".")).replace(/^file:\/\//, ""))
  readonly property string helperPath: pluginDir.replace(/\/$/, "") + "/bin/protonauth-list"
  readonly property bool demoMode: settings && settings.demoMode === true
  property bool ok: false
  property var entries: []
  property var error: null
  property string updatedAt: ""
  property int now: 0
  property int vaultMtime: 0
  property string sourceRevision: ""
  property string lastReadAt: ""
  property double lastReadMs: 0
  property double refreshDueAt: 0
  property string refreshState: "idle"
  property bool refreshing: false
  property var prefs: Model.normalizePrefs({})
  property bool prefsLoaded: false
  property string prefsError: ""
  property string sessionState: demoMode ? "unlocked" : "unknown"
  property bool paused: !demoMode
  property string pauseReason: "session"
  property double revealUntil: 0
  property double lastTickMs: Date.now()
  property string revealId: ""
  property var revealOwner: null
  property int prefsRevision: 0
  // Preference persistence outlives a view. Only a real/demo context switch
  // invalidates its replies; closing a panel must not hide a failed save.
  property int prefsEpoch: 0
  property var owners: []
  property int generation: 0
  property int requestSerial: 0
  property var pending: []
  property var current: null
  property string _out: ""
  property bool _timedOut: false
  property bool _oversized: false
  property bool _started: false
  property var activeCopy: null
  property var queuedCopy: null
  signal copyFinished(string accountId, bool success, bool usedNext, var owner)
  signal diagnosticsFinished(bool success)

  function modeArgs(args) { return demoMode ? args.concat(["--demo"]) : args }
  function request(args, kind, input) {
    var call = { args: args, kind: kind, input: input || "",
                 generation: generation, serial: requestSerial, prefsRevision: prefsRevision, prefsEpoch: prefsEpoch }
    // One pending request per kind.
    pending = pending.filter(p => p.kind !== kind)
    pending = pending.concat([call])
    dispatch()
  }
  function dispatch() {
    // A process callback can run before the periodic timer after resume.
    // Invalidate first, before selecting any queued sensitive request.
    tick()
    if (current || listProcess.running || pending.length === 0) return
    var next = pending[0]
    pending = pending.slice(1)
    if (next.kind === "codes" && (paused || sessionState !== "unlocked" || next.generation !== generation || owners.length === 0)) {
      dispatch(); return
    }
    current = next
    _out = ""; _timedOut = false; _oversized = false; _started = false
    refreshing = next.kind === "codes"
    if (refreshing) { lastReadMs = Date.now(); refreshState = "reading" }
    else if (next.kind === "probe") refreshState = "checking"
    listProcess.command = [helperPath].concat(next.args)
    listProcess.stdinEnabled = next.input !== ""
    listProcess.running = true
  }
  function finish() {
    // Enforce clock gaps and reveal deadlines at the publication boundary.
    tick()
    if (!current) return
    var call = current
    var raw = _out
    _out = ""
    var reply = _timedOut ? {ok:false, entries:[], error:{code:"HELPER_TIMEOUT"}}
      : _oversized ? {ok:false, entries:[], error:{code:"OUTPUT_TOO_LARGE"}}
      : !_started ? {ok:false, entries:[], error:{code:"DEPS_MISSING"}}
      : Model.parseList(raw)
    raw = ""
    current = null
    refreshing = false
    var fresh = call.generation === generation
    if (call.kind === "codes" && fresh && call.serial === requestSerial && owners.length > 0) {
      // Both the request and the still-active owner must authorize the same
      // single reveal. A normal or late list cannot publish OTPs.
      var revealArg = call.args.indexOf("--reveal")
      var allowedReveal = revealArg >= 0 && call.args[revealArg + 1] === revealId &&
        revealOwner && owners.indexOf(revealOwner) >= 0 ? revealId : ""
      entries = reply.ok ? Model.hiddenEntries(reply.entries, allowedReveal) : []
      ok = reply.ok === true
      error = reply.error || null
      updatedAt = String(reply.updatedAt || "")
      now = Number(reply.now) || Math.floor(Date.now() / 1000)
      vaultMtime = Number(reply.vaultMtime) || vaultMtime
      refreshState = ok ? "idle" : "error"
      if (ok) {
        sourceRevision = reply.sourceRevision || ""
        lastReadAt = updatedAt
        if (revealId && Model.findIndexById(entries, revealId) < 0) { revealId = ""; revealOwner = null; revealUntil = 0 }
      }
    } else if (call.kind === "probe" && fresh && owners.length) {
      refreshState = reply.ok ? "idle" : "error"
      if (!reply.ok) { error = reply.error; ok = false }
      if ((!reply.ok || reply.sourceRevision !== sourceRevision) && !refreshDueAt) refreshDueAt = Date.now() + 200
    } else if (call.kind === "check" && fresh) {
      var wasOk = ok
      var previousMtime = vaultMtime
      ok = reply.ok === true
      error = reply.error || null
      vaultMtime = Number(reply.vaultMtime) || vaultMtime
      if (!ok) {
        generation++
        requestSerial++
        revealId = ""; revealOwner = null; revealUntil = 0
        entries = Model.hiddenEntries(entries, "")
      } else if (owners.length && (!wasOk || previousMtime !== vaultMtime || reply.sourceRevision !== sourceRevision)) refresh(false, true)
    } else if ((call.kind === "prefs-get" || call.kind === "prefs-set") && call.prefsEpoch === prefsEpoch) {
      if (reply.ok && reply.prefs && call.prefsRevision === prefsRevision) {
        prefsError = ""
        prefsLoaded = true
        prefs = Model.normalizePrefs(reply.prefs)
        if (owners.length) refresh()
      } else if (!reply.ok && call.prefsRevision === prefsRevision) {
        prefsError = prefsLoaded ? "prefs.saveFailed" : "prefs.unavailable"
      }
    } else if (call.kind === "diagnostics") {
      diagnosticsFinished(reply.ok === true && reply.diagnosticsExported === true)
    }
    if (paused) refreshState = "paused"
    Qt.callLater(dispatch)
  }
  function panelOpened(owner, panelSettings) {
    settings = panelSettings || ({})
    if (owners.indexOf(owner) < 0) owners = owners.concat([owner])
    refresh()
  }
  function panelClosed(owner) {
    owners = owners.filter(o => o !== owner)
    cancelCopy(true, owner)
    if (owners.length === 0) forget()
    else if (revealOwner === owner) {
      hideReveal()
      refresh()
    }
  }
  function forget() {
    generation++
    requestSerial++
    revealId = ""
    revealOwner = null
    revealUntil = 0
    entries = []
    _out = ""
    refreshDueAt = 0
    refreshState = "idle"
    pending = pending.filter(p => p.kind !== "codes" && p.kind !== "probe")
    cancelCopy(true)
    if (current && current.kind === "codes") listProcess.running = false
  }
  function pauseSensitive(reason) {
    cancelCopy(false)
    forget()
    paused = true
    if (pauseReason !== "manual" || reason === "manual") pauseReason = reason || "session"
    refreshState = "paused"
  }
  function resumeSensitive() {
    if (sessionState !== "unlocked") return
    paused = false
    pauseReason = ""
    refreshState = "idle"
    refresh()
  }
  function applySessionState(state) {
    sessionState = state === "unlocked" || state === "locked" ? state : "unknown"
    if (sessionState !== "unlocked") {
      cancelCopy(false)
      if (!paused || entries.length) pauseSensitive("session")
    } else if (paused && pauseReason !== "manual") resumeSensitive()
  }
  function hideReveal() {
    generation++; requestSerial++
    revealId = ""; revealOwner = null; revealUntil = 0
    entries = Model.hiddenEntries(entries, "")
    _out = ""
    pending = pending.filter(p => p.kind !== "codes")
    cancelCopy(true)
    if (current && current.kind === "codes") listProcess.running = false
  }
  function tick() {
    var time = Date.now()
    if (!demoMode && (time - lastTickMs > 3000 || time < lastTickMs)) {
      applySessionState("unknown")
    }
    lastTickMs = time
    if (revealUntil && time >= revealUntil) hideReveal()
  }
  function reveal(accountId, owner) {
    tick()
    if (!Model.validId(accountId) || !owner || owners.indexOf(owner) < 0 ||
        paused || sessionState !== "unlocked") return false
    // Clear the previous lease first, including if the same account moves
    // between two popup owners. Nothing old is shown under a new lease.
    if (revealId) hideReveal()
    revealOwner = owner
    revealId = accountId
    revealUntil = Date.now() + 30000
    refresh()
    return true
  }
  function refresh(allowPrompt, background) {
    if (!owners.length || paused || sessionState !== "unlocked") return
    if (background && ((current && current.kind === "codes") || pending.some(p => p.kind === "codes"))) return
    refreshDueAt = 0
    requestSerial++
    var args = ["--private"]
    if (revealId && revealOwner && owners.indexOf(revealOwner) >= 0)
      args = args.concat(["--reveal", revealId])
    if (allowPrompt === true) args.push("--allow-prompt")
    request(modeArgs(args), "codes", "", "")
  }
  function check() { request(modeArgs(["--check"]), "check", "", "") }
  function probe() { request(modeArgs(["--probe"]), "probe", "", "") }
  function poll() {
    if (!owners.length || paused) return
    if (Date.now() - lastReadMs >= 15000) refresh(false, true)
    else probe()
  }
  function runScheduledRefresh() {
    if (refreshDueAt && Date.now() >= refreshDueAt) refresh(false, true)
  }
  function copy(accountId, clearAfter, owner) {
    tick()
    if (!Model.validId(accountId) || !owner || owners.indexOf(owner) < 0 ||
        paused || sessionState !== "unlocked") return false
    if (queuedCopy || (activeCopy && !activeCopy.reported)) return false
    if (revealId) hideReveal()
    cancelCopy(false)
    queuedCopy = {accountId:accountId, owner:owner, generation:generation, reported:false, owned:false,
                  args:modeArgs(["--copy", accountId, "--clear-after", String(clearAfter), "--copy-lease"])}
    dispatchCopy()
    return true
  }
  function canCompleteCopy(call) {
    return call && call.generation === generation && !paused && sessionState === "unlocked" &&
      owners.indexOf(call.owner) >= 0
  }
  function cancelCopy(pendingOnly, owner) {
    if (queuedCopy && (!owner || queuedCopy.owner === owner)) queuedCopy = null
    if (activeCopy && (!owner || activeCopy.owner === owner) && (!pendingOnly || !activeCopy.owned)) {
      activeCopy = null
      clipboardProcess.stdinEnabled = false
      clipboardProcess.running = false
    }
  }
  function dispatchCopy() {
    if (!queuedCopy || clipboardProcess.running || activeCopy) return
    var call = queuedCopy
    queuedCopy = null
    if (!canCompleteCopy(call)) return
    activeCopy = call
    clipboardProcess.command = [helperPath].concat(call.args)
    clipboardProcess.stdinEnabled = true  // Lifetime only. The UI never writes OTP data.
    clipboardProcess.running = true
  }
  function clipboardReply(raw) {
    tick()
    var call = activeCopy
    if (!canCompleteCopy(call) || call.reported) return
    var reply = raw.length <= 4096 ? Model.parseList(raw) : {ok:false}
    var copied = reply.ok === true && reply.entries.length === 0 && !!reply.copy &&
      reply.copy.id === call.accountId && typeof reply.copy.usedNext === "boolean"
    activeCopy = Object.assign({}, call, {reported:true, owned:copied})
    copyFinished(call.accountId, copied, copied && reply.copy.usedNext, call.owner)
    if (copied) editPrefs("recent", call.accountId)
    else cancelCopy(false)
  }
  function clipboardExited() {
    if (clipboardProcess.running) return
    var call = activeCopy
    activeCopy = null
    if (canCompleteCopy(call) && !call.reported) copyFinished(call.accountId, false, false, call.owner)
    Qt.callLater(dispatchCopy)
  }
  function editPrefs(operation, value) {
    // Never overwrite unread preferences after a failed initial read.
    if (!prefsLoaded) return
    var next = Model.updatePrefs(prefs, operation, value)
    prefsRevision++
    prefs = next
    if (!demoMode) request(["--prefs-set"], "prefs-set", JSON.stringify(next), "")
    if (owners.length) refresh()
  }
  function retryPrefs() {
    if (demoMode) return
    if (prefsLoaded) request(["--prefs-set"], "prefs-set", JSON.stringify(prefs), "")
    else request(["--prefs-get"], "prefs-get", "", "")
  }
  function exportDiagnostics() {
    var report = {lastReadAt:lastReadAt, errorCode:error && error.code ? error.code : "",
                  sessionState:sessionState, refreshState:refreshState}
    request(["--diagnostics-export"], "diagnostics", JSON.stringify(report), "")
  }
  onDemoModeChanged: {
    prefsEpoch++
    cancelCopy(false)
    forget()
    pending = []
    prefsError = ""
    prefs = Model.normalizePrefs({})
    prefsLoaded = demoMode
    paused = !demoMode
    pauseReason = "session"
    sessionState = demoMode ? "unlocked" : "unknown"
    if (!demoMode) request(["--prefs-get"], "prefs-get", "", "")
    if (owners.length) refresh()
  }
  // Deferred startup belongs to this service and ends with its lifetime.
  Timer {
    interval: 0
    running: true
    onTriggered: {
      if (root.demoMode) { root.prefsLoaded = true; root.check() }
      else { root.request(["--prefs-get"], "prefs-get", "", ""); root.check() }
    }
  }
  SessionState {
    // Closing a view is not a session transition. Keep the public lock
    // observer alive so normal reopen preserves the user's privacy choice,
    // while locks and observer failures between openings still hide codes.
    active: !root.demoMode
    onStateChanged: if (!root.demoMode) root.applySessionState(state)
    onChecked: if (!root.demoMode) root.applySessionState(state)
  }
  Process {
    id: clipboardProcess
    running: false
    command: []
    stdout: SplitParser { onRead: function(data) { root.clipboardReply(data) } }
    onExited: root.clipboardExited()
    onRunningChanged: if (!running) Qt.callLater(root.clipboardExited)
  }
  Timer {
    interval: 30000
    running: clipboardProcess.running && root.activeCopy !== null && !root.activeCopy.reported
    onTriggered: root.clipboardReply("")
  }
  Process {
    id: listProcess
    running: false
    command: []
    stdinEnabled: false
    onStarted: {
      root._started = true
      if (root.current && root.current.input) write(root.current.input)
      if (root.current) root.current.input = ""
      stdinEnabled = false
    }
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(data) {
        if (!root.current) return
        if (root.current.kind === "codes" && root.current.generation !== root.generation) return
        if (root._out.length + data.length > 1024 * 1024) {
          root._out = ""; root._oversized = true; listProcess.running = false
        } else root._out += data
      }
    }
    onExited: root.finish()
    onRunningChanged: if (!running && root.current) Qt.callLater(function() {
      if (!listProcess.running && root.current) root.finish()
    })
  }
  Timer {
    interval: 250
    // Keep measuring elapsed time while closed: an ordinary closed interval
    // must not look like a suspend gap on the next request.
    running: !root.demoMode || root.owners.length > 0
    repeat: true
    onTriggered: root.tick()
  }
  Timer {
    interval: 1000
    running: root.owners.length > 0
    repeat: true
    onTriggered: root.poll()
  }
  Timer {
    interval: 200
    running: root.refreshDueAt > 0 && root.owners.length > 0
    repeat: true
    onTriggered: root.runScheduledRefresh()
  }
  Timer {
    interval: root.current && root.current.args.indexOf("--allow-prompt") >= 0 ? 125000 : 30000
    running: listProcess.running
    onTriggered: { root._timedOut = true; root._out = ""; listProcess.running = false }
  }
  Timer {
    interval: root.owners.length ? 5000 : 60000
    running: true
    repeat: true
    onTriggered: if (!root.current && !root.pending.length) {
      if (!root.prefsLoaded) root.retryPrefs()
      root.check()
    }
  }
}
