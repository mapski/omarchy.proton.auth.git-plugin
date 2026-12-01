import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import qs.Ui as Ui
import "Model.js" as Model

Panel {
  id: root
  readonly property string pluginId: "io.github.mapski.proton-authenticator"
  moduleName: pluginId
  ipcTarget: pluginId
  manageIpc: false
  property var anchorItem: null
  property var hostWidget: null
  readonly property var sharedService: bar && bar.shell && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor(pluginId) : null
  readonly property var svc: sharedService || localService.item
  readonly property bool healthy: svc ? svc.ok : false
  readonly property bool privacy: svc ? svc.privacy : true
  readonly property color foreground: bar && bar.foreground !== undefined ? bar.foreground : Commons.Color.foreground
  readonly property color dim: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.65)
  readonly property color accent: Commons.Color.accent
  readonly property color urgent: Commons.Color.urgent
  readonly property string fontFamily: bar && bar.fontFamily ? bar.fontFamily : Style.font.family
  readonly property int clipboardClearSec: Math.max(5, Math.min(120, Number(setting("clipboardClearSec", 20)) || 20))
  readonly property bool closeOnCopy: setting("closeOnCopy", true) !== false
  property string searchText: ""
  property string selectedId: ""
  property string localRevealId: ""
  readonly property int selectedIndex: Model.findIndexById(visibleEntries, selectedId)
  property bool cursorActive: false
  property var recentSnapshot: null
  property string copiedKey: ""
  property string feedback: ""
  property string copyingId: ""
  property int viewGeneration: 0
  property int copyGeneration: 0
  property int syncGeneration: 0
  property bool syncing: false
  property real clockMs: Date.now()
  readonly property var visibleEntries: Model.filterAndOrder(svc ? svc.entries : [], searchText,
    svc ? svc.prefs : {}, recentSnapshot)
  readonly property bool compact: svc && svc.prefs.density === "compact"
  readonly property bool paused: !svc || svc.paused
  readonly property bool rtl: Commons.I18n.rightToLeft
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  function tr(key) { return strings.t(key) }
  readonly property string statusLine: {
    if (paused) return svc && svc.pauseReason === "manual" ? tr("status.paused") : tr("status.session")
    if (!svc || (svc.refreshing && svc.entries.length === 0)) return tr("status.loading")
    if (!svc.ok && svc.error) return strings.t("error." + svc.error.code, tr("status.failed"))
    if (visibleEntries.length === 0) return searchText.length ? tr("status.noMatches") : tr("status.noAccounts")
    return strings.tn(searchText ? "status.matches" : "status.accounts", visibleEntries.length).arg(Commons.I18n.formatNumber(visibleEntries.length))
      + (setting("demoMode", false) === true ? " · " + tr("status.demo") : privacy ? " · " + tr("status.hidden") : "")
  }
  readonly property string nextPreview: {
    if (!compact || !svc || paused || selectedIndex < 0) return ""
    var entry = visibleEntries[selectedIndex]
    if (!entry.nextCode || (privacy && (svc.revealOwner !== root || svc.revealId !== entry.id || localRevealId !== entry.id))) return ""
    return tr("account.next") + "  " + Model.formatCode(entry.nextCode)
  }
  readonly property string freshness: {
    if (!svc || !svc.lastReadAt) return tr("status.notChecked")
    var age = Math.max(0, Math.floor((clockMs - Date.parse(svc.lastReadAt)) / 1000))
    return age < 2 ? tr("status.checkedNow") : tr("status.checkedAgo").arg(Commons.I18n.formatNumber(age))
  }
  Loader {
    id: localService
    // The host assigns bar after loading the panel. Wait for that assignment
    // before choosing a local fallback; standalone demo remains supported.
    active: {
      var hostBar = root.bar
      if (!hostBar) return root.setting("demoMode", false) === true
      var hostShell = hostBar.shell
      return !(hostShell && typeof hostShell.serviceFor === "function" && hostShell.serviceFor(root.pluginId))
    }
    sourceComponent: Component { Service { settings: root.settings } }
    onLoaded: if (root.opened) item.panelOpened(root, root.settings)
  }
  onSettingsChanged: if (svc) svc.settings = settings
  onSharedServiceChanged: if (opened && sharedService) sharedService.panelOpened(root, settings)
  Component.onDestruction: if (svc) svc.panelClosed(root)
  onOpenedChanged: {
    viewGeneration++
    copyingId = ""; feedback = ""; copiedKey = ""; localRevealId = ""
    if (opened) {
      searchText = ""; cursorActive = false; selectedId = ""
      recentSnapshot = svc && svc.prefsLoaded ? svc.prefs.recent.slice() : null
      viewport.contentY = 0
      if (svc) svc.panelOpened(root, settings)
      Qt.callLater(function() { if (root.opened) searchInput.forceActiveFocus() })
    } else {
      if (svc) svc.panelClosed(root)
      displayModel.clear()
      refreshTimer.stop()
    }
  }
  Connections {
    target: root.svc
    function onGenerationChanged() {
      root.viewGeneration++
      root.copyingId = ""; root.feedback = ""; root.copiedKey = ""; root.localRevealId = ""
      feedbackTimer.stop()
    }
    function onPrefsChanged() {
      if (root.opened && root.recentSnapshot === null && root.svc.prefsLoaded)
        root.recentSnapshot = root.svc.prefs.recent.slice()
    }
    function onDiagnosticsFinished(success) {
      root.feedback = root.tr(success ? "feedback.exported" : "feedback.exportFailed")
      root.copiedKey = ""
      feedbackTimer.restart()
    }
    function onCopyFinished(accountId, success, usedNext) {
      if (!root.opened || root.copyGeneration !== root.viewGeneration || root.copyingId !== accountId) return
      root.copyingId = ""
      root.copiedKey = success ? accountId : ""
      root.feedback = success ? (usedNext ? tr("feedback.nextCopied") : tr("feedback.copied")) : tr("feedback.copyFailed")
      feedbackTimer.restart()
    }
  }
  function switchPanel(direction) {
    return bar && typeof bar.switchPanelFrom === "function" ? bar.switchPanelFrom(hostWidget || root, direction) : false
  }
  function refresh() { if (svc) svc.refresh() }
  function cycleSort() {
    if (!svc) return
    var modes = ["recommended", "alphabetical", "vault"]
    svc.editPrefs("sortMode", modes[(modes.indexOf(svc.prefs.sortMode) + 1) % modes.length])
  }
  function toggleDensity() { if (svc) svc.editPrefs("density", compact ? "comfortable" : "compact") }
  function togglePause() {
    localRevealId = ""; copyingId = ""; feedback = ""; viewGeneration++
    if (!svc) return
    if (svc.paused) svc.resumeSensitive()
    else svc.pauseSensitive("manual")
  }
  function syncRows() {
    if (!opened) return
    // Update existing identities in place. Replacing the Repeater's array can
    // transiently shrink its height and clamp contentY during an OTP refresh.
    var y = viewport.contentY
    syncing = true
    for (var i = 0; i < visibleEntries.length; i++) {
      var e = visibleEntries[i]
      var found = -1
      for (var j = i; j < displayModel.count; j++) if (displayModel.get(j).rowData.id === e.id) { found = j; break }
      if (found < 0) displayModel.insert(i, {rowData:e})
      else {
        if (found !== i) displayModel.move(found, i, 1)
        displayModel.setProperty(i, "rowData", e)
      }
    }
    if (displayModel.count > visibleEntries.length) displayModel.remove(visibleEntries.length, displayModel.count - visibleEntries.length)
    selectedId = Model.selectionAfterRefresh(visibleEntries, selectedId)
    syncing = false
    var token = ++syncGeneration
    Qt.callLater(function() {
      if (token === root.syncGeneration) viewport.contentY = Math.max(0, Math.min(y, viewport.contentHeight - viewport.height))
    })
    scheduleRefresh()
  }
  onVisibleEntriesChanged: syncRows()
  onSearchTextChanged: {
    selectedId = ""
    viewport.contentY = 0
    syncRows()
  }
  function scheduleRefresh() {
    if (!svc || !opened) return
    var delay = Model.refreshDelayMs(svc.entries, svc.now, Date.now())
    refreshTimer.stop()
    if (delay >= 0) { refreshTimer.interval = Math.max(100, delay); refreshTimer.start() }
  }
  function revealSelection() {
    var card = cards.itemAt(selectedIndex)
    if (!card) return
    var y = card.y
    if (y < viewport.contentY) viewport.contentY = y
    else if (y + card.height > viewport.contentY + viewport.height)
      viewport.contentY = y + card.height - viewport.height
  }
  function choose(index) {
    if (!visibleEntries.length) return
    index = Math.max(0, Math.min(visibleEntries.length - 1, index))
    cursorActive = true
    selectedId = visibleEntries[index].id
    if (privacy && svc) {
      svc.reveal(selectedId, root)
      localRevealId = svc.revealOwner === root ? svc.revealId : ""
    }
    Qt.callLater(revealSelection)
  }
  function moveCursor(delta) { choose(Math.max(0, selectedIndex) + delta) }
  function copyEntry(entry) {
    if (!entry || entry.kind === "unsupported" || !svc || copyingId) return
    if (privacy && (!entry.code || localRevealId !== entry.id || svc.revealOwner !== root || svc.revealId !== entry.id)) {
      choose(Model.findIndexById(visibleEntries, entry.id)); return
    }
    selectedId = entry.id
    copyingId = entry.id
    copyGeneration = viewGeneration
    svc.copy(entry.id, clipboardClearSec)
  }
  function activateCursor() { if (selectedIndex >= 0) copyEntry(visibleEntries[selectedIndex]) }
  function pinSelected() { if (svc && selectedId) svc.editPrefs("pin", selectedId) }
  function togglePrivacy() { localRevealId = ""; if (svc) svc.editPrefs("privacy", !privacy) }
  function handleKey(event) {
    // Let an input method commit its preedit before Enter can reveal/copy.
    if (searchInput.inputMethodComposing || searchInput.preeditText.length) { event.accepted = false; return }
    var ctrl = event.modifiers & Qt.ControlModifier
    if (ctrl && event.key === Qt.Key_R) { refresh(); event.accepted = true }
    else if (ctrl && event.key === Qt.Key_P) { pinSelected(); event.accepted = true }
    else if (ctrl && event.key === Qt.Key_H) { togglePrivacy(); event.accepted = true }
    else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_J)) { moveCursor(1); event.accepted = true }
    else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_K)) { moveCursor(-1); event.accepted = true }
    else if (event.key === Qt.Key_PageDown) { moveCursor(5); event.accepted = true }
    else if (event.key === Qt.Key_PageUp) { moveCursor(-5); event.accepted = true }
    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (selectedIndex >= 0) activateCursor()
      else if (svc) svc.refresh(true)
      event.accepted = true
    } else if (event.key === Qt.Key_Escape) {
      if (searchText) searchText = ""; else close()
      event.accepted = true
    } else if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
      switchPanel(event.modifiers & Qt.ShiftModifier ? -1 : 1); event.accepted = true
    }
  }
  function openApp() {
    Quickshell.execDetached({command:["/usr/bin/uwsm-app", "--", "/usr/bin/env", "WEBKIT_DISABLE_DMABUF_RENDERER=1", "/usr/bin/proton-authenticator"]})
    close()
  }
  Timer { id: refreshTimer; repeat: false; onTriggered: root.refresh() }
  Timer { interval: 1000; repeat: true; running: root.opened; onTriggered: root.clockMs = Date.now() }
  Timer {
    id: feedbackTimer
    interval: 1200
    onTriggered: { if (root.copiedKey && root.closeOnCopy) root.close(); root.feedback = ""; root.copiedKey = "" }
  }
  IpcHandler {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): string { root.refresh(); return "ok" }
    // Safe runtime provenance only: never labels, IDs, codes or helper output.
    function status(): string { return JSON.stringify({version:"1.2.2", opened:root.opened, privacy:root.privacy, demo:root.setting("demoMode", false) === true}) }
  }
  TextMetrics { id: nextCodeMetrics; font.family: root.fontFamily; font.pixelSize: Style.font.bodySmall; font.bold:true; text: "8888 8888" }
  TextMetrics { id: unsupportedMetrics; font: nextCodeMetrics.font; text: root.tr("account.unsupported") }
  ListModel { id: displayModel; dynamicRoles: true }
  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.hostWidget || root
    bar: root.bar
    open: root.opened
    focusTarget: searchInput
    contentWidth: panel.fittedContentWidth(Style.space(480))
    readonly property real chromeHeight: header.implicitHeight + status.implicitHeight
      + footer.implicitHeight + Style.space(6) * 3
    readonly property real listBudget: Math.max(0, Math.min(Style.space(340),
      panel.fittedContentHeight(100000, Style.space(520)) - panel.verticalContentInset - chromeHeight))
    readonly property real listHeight: {
      // Keep the resting lower edge between cards, including when larger
      // text or a smaller screen leaves less than the usual list budget.
      var measured = column.implicitHeight
      if (measured <= listBudget) return measured
      var bottom = 0
      for (var i = 0; i < cards.count; i++) {
        var card = cards.itemAt(i)
        if (!card || card.y + card.height > listBudget) break
        bottom = card.y + card.height
      }
      // Extremely short outputs still allow scrolling through the first row.
      return bottom || Math.min(measured, listBudget)
    }
    contentHeight: panel.fittedContentHeight(chromeHeight + listHeight, Style.space(520))
    Item {
      id: keyCatcher
      anchors.fill: parent
      Keys.onPressed: event => root.handleKey(event)
      Column {
        id: header
        width: parent.width
        spacing: Style.space(6)
        RowLayout {
          width: parent.width
          spacing: Style.space(4)
          ProtonAuthIcon { iconSize:Style.space(20); color:root.accent; Layout.rightMargin:Style.space(4) }
          Text { text:root.tr("panel.title"); color:root.foreground; font.family:root.fontFamily; font.pixelSize:Style.font.body; font.bold:true; Layout.fillWidth:true; elide:Text.ElideRight }
          Ui.Button {
            text:root.privacy ? root.tr("action.hidden") : root.tr("action.visible")
            fontSize:Style.font.caption; focusable:true; foreground:root.accent
            tooltipText:root.tr("action.privacyTip"); onClicked:root.togglePrivacy()
            Accessible.role:Accessible.Button; Accessible.name:tooltipText; Accessible.onPressAction:root.togglePrivacy()
          }
          Ui.Button {
            text:"↻"; focusable:true; enabled:!root.paused
            tooltipText:root.tr("action.refresh"); onClicked:root.refresh()
            Accessible.role:Accessible.Button; Accessible.name:tooltipText; Accessible.onPressAction:root.refresh()
          }
          Ui.Button {
            text:"+"; focusable:true; tooltipText:root.tr("action.add"); onClicked:root.openApp()
            Accessible.role:Accessible.Button; Accessible.name:tooltipText; Accessible.onPressAction:root.openApp()
          }
        }
        Rectangle {
          width:parent.width; height:Style.space(28); radius:Style.space(6)
          color:Qt.rgba(root.foreground.r,root.foreground.g,root.foreground.b,0.05)
          border.width:1; border.color:root.accent
          TextInput {
            id: searchInput
            anchors.fill:parent; anchors.margins:Style.space(5)
            color:root.foreground; font.family:root.fontFamily; font.pixelSize:Style.font.bodySmall
            Accessible.role:Accessible.EditableText; Accessible.name:root.tr("search.placeholder")
            maximumLength:512
            clip:true; text:root.searchText; onTextChanged:root.searchText = text
            Keys.onPressed: event => root.handleKey(event)
            Text { text:root.tr("search.placeholder"); visible:!searchInput.text && !searchInput.preeditText; color:root.dim; font:searchInput.font }
          }
        }
        RowLayout {
          width:parent.width; spacing:Style.space(2)
          Ui.Button {
            text:root.tr("sort." + (root.svc ? root.svc.prefs.sortMode : "recommended")); fontSize:Style.font.caption; focusable:true
            tooltipText:root.tr("action.sort"); onClicked:root.cycleSort()
            Accessible.role:Accessible.Button; Accessible.name:tooltipText + ": " + text; Accessible.onPressAction:root.cycleSort()
          }
          Ui.Button {
            text:"ⓘ"; fontSize:Style.font.caption; focusable:true; tooltipText:root.tr("action.diagnostics")
            onClicked:if (root.svc) root.svc.exportDiagnostics()
            Accessible.role:Accessible.Button; Accessible.name:tooltipText; Accessible.onPressAction:if (root.svc) root.svc.exportDiagnostics()
          }
          Item { Layout.fillWidth:true }
          Ui.Button {
            text:root.tr(root.compact ? "density.compact" : "density.comfortable"); fontSize:Style.font.caption; focusable:true
            tooltipText:root.tr("action.density"); onClicked:root.toggleDensity()
            Accessible.role:Accessible.Button; Accessible.name:tooltipText + ": " + text; Accessible.onPressAction:root.toggleDensity()
          }
          Ui.Button {
            text:root.tr(root.paused ? "action.resume" : "action.pause"); fontSize:Style.font.caption; focusable:true
            enabled:!root.paused || (root.svc && root.svc.sessionState === "unlocked")
            onClicked:root.togglePause()
            Accessible.role:Accessible.Button; Accessible.name:text; Accessible.onPressAction:root.togglePause()
          }
        }
      }
      Text {
        id: status
        anchors.top:header.bottom; anchors.topMargin:Style.space(6)
        width:parent.width; text:root.statusLine; textFormat:Text.PlainText
        color:root.dim; font.family:root.fontFamily; font.pixelSize:Style.font.caption; wrapMode:Text.WordWrap
        MouseArea { anchors.fill:parent; enabled:root.svc && !root.svc.ok; cursorShape:Qt.PointingHandCursor; onClicked:root.svc.refresh(true) }
      }
      Flickable {
        id: viewport
        anchors.top:status.bottom; anchors.topMargin:Style.space(6)
        anchors.bottom:footer.top; anchors.bottomMargin:Style.space(6)
        width:parent.width
        contentWidth:width; contentHeight:column.implicitHeight
        clip:true; flickableDirection:Flickable.VerticalFlick; boundsBehavior:Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {
          width:Style.space(4)
          policy:ScrollBar.AsNeeded
          active:viewport.contentHeight > viewport.height
        }
        Column {
          id: column
          width:viewport.width; spacing:Style.space(root.compact ? 4 : 8)
          Repeater {
            id: cards
            model:displayModel
            delegate: Rectangle {
              required property var rowData
              required property int index
              readonly property var modelData: rowData
              readonly property bool hidden: root.privacy && (!root.svc || root.svc.revealOwner !== root || root.localRevealId !== modelData.id || root.svc.revealId !== modelData.id)
              readonly property var shown: hidden ? {code:null, nextCode:null, period:null, remaining:null} : modelData
              readonly property var remaining: shown.code ? Model.liveRemaining(shown, root.svc ? root.svc.now : 0, Math.floor(root.clockMs / 1000)) : null
              width:column.width
              height:Math.max(Style.space(root.compact ? 54 : 80), cardContent.implicitHeight + Style.space(8) * 2)
              radius:Style.space(8)
              color: root.copiedKey === modelData.id ? Qt.rgba(root.accent.r,root.accent.g,root.accent.b,0.18)
                : root.cursorActive && root.selectedId === modelData.id ? Qt.rgba(root.foreground.r,root.foreground.g,root.foreground.b,0.10)
                : Qt.rgba(root.foreground.r,root.foreground.g,root.foreground.b,0.04)
              border.width:1; border.color:root.cursorActive && root.selectedId === modelData.id ? root.accent : Qt.rgba(root.foreground.r,root.foreground.g,root.foreground.b,0.1)
              Accessible.role:Accessible.Button
              Accessible.name:Model.boundedLabel(modelData.issuer) + ", " + Model.boundedLabel(modelData.account)
              Accessible.description:root.tr(modelData.kind === "unsupported" ? "account.unsupported" : !shown.code ? "action.reveal" : "action.copy")
              Accessible.onPressAction:root.copyEntry(modelData)
              RowLayout {
                id: cardContent
                anchors.fill:parent; anchors.margins:Style.space(8); spacing:Style.space(8)
                Column {
                  Layout.fillWidth:true; Layout.minimumWidth:0; spacing:Style.space(2)
                  Text { width:parent.width; text:Model.issuerGlyph(modelData.issuer) + "  " + String(modelData.issuer || root.tr("account.unnamed"))
                      + (root.svc && root.svc.prefs.pinned.indexOf(modelData.id) >= 0 ? " ★" : "")
                    textFormat:Text.PlainText; color:root.foreground; font.family:root.fontFamily; font.pixelSize:Style.font.body; font.bold:true; elide:Text.ElideRight }
                  Text { width:parent.width; text:String(modelData.account || ""); textFormat:Text.PlainText
                    color:root.dim; font.family:root.fontFamily; font.pixelSize:Style.font.caption; elide:Text.ElideRight; visible:text.length > 0 }
                  OtpText { visible:!root.compact
                    code:shown.code || ""; placeholder:modelData.kind === "unsupported" ? root.tr("account.unsupported") : "••• •••"
                    animateChanges:root.opened && !root.paused
                    textFormat:Text.PlainText; color:remaining !== null && remaining <= 5 ? root.urgent : root.foreground
                    font.family:root.fontFamily; font.pixelSize:Style.font.subtitle; font.bold:true; LayoutMirroring.enabled:false; horizontalAlignment:Text.AlignLeft; Accessible.ignored:true }
                }
                Column {
                  Layout.preferredWidth:Math.ceil(Math.max(nextCodeMetrics.width, root.compact ? unsupportedMetrics.width : 0)); Layout.minimumWidth:Layout.preferredWidth
                  Layout.alignment:Qt.AlignVCenter; spacing:Style.space(2)
                  OtpText {
                    visible:root.compact
                    anchors.horizontalCenter:parent.horizontalCenter
                    code:shown.code || ""; placeholder:modelData.kind === "unsupported" ? root.tr("account.unsupported") : "••• •••"
                    animateChanges:root.opened && !root.paused
                    textFormat:Text.PlainText; color:root.foreground; font.family:root.fontFamily; font.pixelSize:Style.font.bodySmall; font.bold:true
                    LayoutMirroring.enabled:false; horizontalAlignment:Text.AlignLeft; Accessible.ignored:true
                  }
                  Item {
                    width:Style.space(20); height:Style.space(20); anchors.horizontalCenter:parent.horizontalCenter
                    Canvas {
                      id:ring
                      anchors.fill:parent
                      property real ratio: Model.remainingFraction(remaining, shown.period)
                      onRatioChanged:requestPaint()
                      onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        var r = Math.min(width,height) / 2 - 1
                        ctx.lineWidth = 2; ctx.strokeStyle = root.dim
                        ctx.beginPath(); ctx.arc(width/2,height/2,r,0,Math.PI*2); ctx.stroke()
                        ctx.strokeStyle = root.accent
                        ctx.beginPath(); ctx.arc(width/2,height/2,r,-Math.PI/2,-Math.PI/2+Math.PI*2*ratio); ctx.stroke()
                      }
                      Text { anchors.centerIn:parent; text:remaining === null ? "–" : Commons.I18n.formatNumber(remaining); textFormat:Text.PlainText
                        color:root.foreground; font.family:root.fontFamily; font.pixelSize:Style.font.caption }
                    }
                  }
                  Text { anchors.horizontalCenter:parent.horizontalCenter; visible:!root.compact; opacity:!!shown.code && (root.selectedId === modelData.id || remaining <= 5) ? 1 : 0; textFormat:Text.PlainText; text:root.tr("account.next"); color:root.dim; font.family:root.fontFamily; font.pixelSize:Style.font.caption }
                  Text { anchors.horizontalCenter:parent.horizontalCenter; visible:!root.compact; opacity:!!shown.code && (root.selectedId === modelData.id || remaining <= 5) ? 1 : 0; text:shown.nextCode ? Model.formatCode(shown.nextCode) : "••• •••"
                    textFormat:Text.PlainText; color:root.dim; font.family:root.fontFamily; font.pixelSize:Style.font.bodySmall; LayoutMirroring.enabled:false; horizontalAlignment:Text.AlignLeft; Accessible.ignored:true }
                }
              }
              MouseArea {
                anchors.fill:parent; cursorShape:Qt.PointingHandCursor; acceptedButtons:Qt.LeftButton | Qt.RightButton
                onClicked: function(mouse) {
                  root.cursorActive = true; root.selectedId = modelData.id
                  if (mouse.button === Qt.RightButton) root.pinSelected()
                  else root.copyEntry(modelData)
                }
              }
            }
          }
        }
      }
      Text {
        id: footer
        Accessible.ignored:root.nextPreview.length > 0
        anchors.bottom:parent.bottom; width:parent.width
        text:(root.feedback || (root.svc && root.svc.prefsError ? root.tr(root.svc.prefsError) : "") || root.freshness) + "\n" + (root.nextPreview || root.tr("footer.keys"))
        textFormat:Text.PlainText; color:root.dim; font.family:root.fontFamily; font.pixelSize:Style.font.caption; wrapMode:Text.WordWrap
        MouseArea { anchors.fill:parent; enabled:root.svc && !!root.svc.prefsError; cursorShape:Qt.PointingHandCursor; onClicked:root.svc.retryPrefs() }
      }
    }
  }
}
