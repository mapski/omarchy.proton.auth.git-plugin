import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import qs.Commons
import QtTest
import "../../" as Plugin

// Run by layout.test.js against the installed Omarchy components, using only
// demo data. No vault reads, clipboard writes or desktop settings changes.
ShellRoot {
  QtObject {
    id: fixtureBar
    property string position: Quickshell.env("PROTONAUTH_LAYOUT_EDGE") || "top"
    property color foreground: Commons.Color.foreground
    property color barForeground: "#ff00ff"
    property bool transparent: false
    property string fontFamily: Style.font.family
    property int barSize: Style.space(28)
    property var shell: QtObject { property var barConfig: ({background:"opaque"}) }
    property var activePopout: null
    function requestPopout(key) { activePopout = key }
    function releasePopout(key) { if (activePopout === key) activePopout = null }
  }
  Plugin.Panel {
    id: plugin
    bar: fixtureBar
    settings: ({demoMode: true})
    Component.onCompleted: open()
    onOpenedChanged: if (!opened && phase > 0 && !intentionalClose) {
      console.log("LAYOUT_EXTERNAL_DISMISSAL phase=" + phase)
      failures.push("panel dismissed before intentional close")
    }
  }

  property bool intentionalClose: false
  property real crowdedHeight: 0
  property int phase: 0
  property var failures: []
  property var demo: []
  property real savedScroll: 0
  property int listCount: Math.max(1, Math.min(1000, parseInt(Quickshell.env("PROTONAUTH_LAYOUT_COUNT") || "16", 10)))
  property int rollovers: 0
  property real ltrCodeColumnX: 0
  property int expandedCount: Math.min(1000, listCount + 5)
  property int inputPhase: 0
  property int startupChecks: 0
  property int localeChecks: 0
  property int emptyLayoutChecks: 0
  FileView { id: fixtureLanguage; path: Quickshell.env("OMARCHY_LANGUAGE_FILE"); blockLoading:true }
  TestCase { id: inputProbe; when: false; name: "PluginInput" }

  function descendants(object) {
    var result = [], seen = []
    function visit(o) {
      if (!o || seen.indexOf(o) >= 0) return
      seen.push(o)
      result.push(o)
      var children = o.data || o.children || []
      for (var i = 0; i < children.length; i++) visit(children[i])
    }
    visit(object)
    return result
  }

  function check(condition, message) {
    if (!condition) failures.push(message)
  }

  function checkSurface() {
    var originalPalette = Commons.Color.shellValues
    var originalSettings = plugin.settings
    Commons.Color.shellValues = Object.assign({}, originalPalette, {
      "popups.background": "#17212b", "popups.background-alpha": "0.35", "popups.text": "#e0e6ec"
    })
    var objects = descendants(plugin)
    var matte = objects.find(o => o.objectName === "authenticatorContentMatte")
    var chrome = objects.find(o => o.objectName === "authenticatorFrostedChrome")
    check(matte && matte.color.a === 1 && matte.color.toString() === "#17212b",
          "popup content is opaque even under a translucent theme")
    check(plugin.foreground.toString() === "#e0e6ec", "popup uses popup text instead of the wallpaper-adaptive bar color")
    check(chrome && !chrome.visible, "Follow theme uses solid chrome on an opaque bar")
    fixtureBar.shell.barConfig = {background:"glassy"}
    check(chrome && chrome.visible, "Follow theme uses frosted chrome on a glassy bar")
    fixtureBar.shell.barConfig = {background:"opaque"}
    fixtureBar.transparent = true
    check(chrome && chrome.visible, "Follow theme uses frosted chrome on a clear bar")
    plugin.settings = {demoMode:true, panelSurface:"Solid"}
    check(chrome && !chrome.visible, "Solid overrides a clear bar immediately")
    fixtureBar.transparent = false
    plugin.settings = {demoMode:true, panelSurface:"Frosted"}
    check(chrome && chrome.visible && matte && matte.color.a === 1,
          "Frosted overrides an opaque bar without exposing the backing")
    fixtureBar.transparent = true
    plugin.settings = {demoMode:true, panelSurface:"unsupported"}
    check(chrome && !chrome.visible, "invalid surface settings fall back to solid")
    fixtureBar.transparent = false
    fixtureBar.shell.barConfig = {}
    plugin.settings = originalSettings
    check(chrome && !chrome.visible, "unknown host appearance falls back to solid")
    Commons.Color.shellValues = originalPalette
  }

  Timer {
    interval: 700
    running: true
    repeat: true
    onTriggered: {
      if (!plugin.opened && !intentionalClose && phase > 0) {
        console.log("LAYOUT_FAIL " + JSON.stringify(failures)); Qt.quit(); return
      }
      var objects = descendants(plugin)
      var service = objects.find(o => o.helperPath !== undefined)
      var popup = objects.find(o => o.fittedContentHeight !== undefined)
      var cards = objects.filter(o => o.modelData !== undefined && o.index !== undefined)
      var viewport = objects.find(o => o.contentY !== undefined && o.flickableDirection !== undefined)
      console.log("LAYOUT_PHASE", phase, "opened", plugin.opened, "cards", cards.length)
      if (phase === 0) {
        startupChecks++
        if (service && (service.refreshing || service.current || service.pending && service.pending.length)) return
        // A helper reply can settle before Loader/Repeater delegates have
        // appeared. Wait for observable demo readiness, not one timer tick.
        if (!cards.length && startupChecks < 8 && (!service || !service.error)) return
        check(service && service.demoMode && cards.length > 0, "demo panel loaded")
        if (!cards.length) { console.log("LAYOUT_FAIL " + JSON.stringify(failures)); Qt.quit(); return }
        if (inputPhase === 0) {
          checkSurface()
          var editor = objects.find(o => o.preeditText !== undefined && o.cursorPosition !== undefined)
          check(editor && editor.activeFocus, "search receives focus on open")
          inputProbe.parent = editor
          inputProbe.keyClick(Qt.Key_G)
          inputProbe.keyClick(Qt.Key_H)
          inputPhase++
          return
        } else if (inputPhase === 1) {
          check(plugin.searchText === "gh" && plugin.visibleEntries.length === 1,
                "real keyboard input uses fuzzy search")
          inputProbe.keyClick(Qt.Key_Escape)
          check(plugin.opened && plugin.searchText === "", "Escape first clears search")
          inputProbe.keyClick(Qt.Key_H, Qt.ControlModifier)
          check(!service.revealId && !plugin.revealing, "Ctrl+H cannot reveal codes")
          inputProbe.keyClick(Qt.Key_P, Qt.ControlModifier)
          check(service.prefs.pinned.indexOf(plugin.selectedId) >= 0, "Ctrl+P pins selected account")
          inputProbe.keyClick(Qt.Key_H, Qt.ControlModifier)
          inputPhase++
          return
        } else if (inputPhase === 2) {
          var search = objects.find(o => o.preeditText !== undefined && o.cursorPosition !== undefined)
          search.insert(0, "🔑é")
          check(plugin.searchText === "🔑é", "Unicode editor commit preserves supplementary characters")
          inputProbe.keyClick(Qt.Key_Escape)
          inputProbe.keyClick(Qt.Key_R, Qt.ControlModifier)
          check(service.current && service.current.kind === "codes" || service.pending.some(p => p.kind === "codes"), "Ctrl+R requests a fresh read")
          var original = service.prefs.sortMode
          plugin.cycleSort()
          check(service.prefs.sortMode !== original, "sort control changes preferences")
          service.editPrefs("sortMode", "recommended")
          plugin.toggleDensity()
          check(service.prefs.density === "compact", "density control changes preferences")
          plugin.toggleDensity()
          plugin.togglePause()
          check(service.paused && service.entries.length === 0, "Pause clears all account details")
          plugin.togglePause()
          check(!service.paused && !plugin.revealing, "Resume starts private")
          inputPhase++
          return
        } else if (inputPhase === 3) {
          // Exercise the real Connections signal without writing the clipboard.
          plugin.copyingId = "demo-cancelled"
          plugin.feedback = "fixture feedback"
          plugin.copiedKey = "demo-cancelled"
          service.applySessionState("locked")
          check(plugin.copyingId === "" && plugin.feedback === "" && plugin.copiedKey === "",
                "automatic lock clears panel copy/feedback state")
          service.applySessionState("unlocked")
          plugin.copyingId = "demo-expired"
          service.revealUntil = 1
          service.tick()
          check(plugin.copyingId === "" && service.revealId === "", "reveal expiry clears panel copy state")
          service.refresh()
          inputPhase++
          return
        }
        if (Quickshell.env("PROTONAUTH_LAYOUT_FONT")) Style.fontBaseSize = Number(Quickshell.env("PROTONAUTH_LAYOUT_FONT"))
        service.prefs = Object.assign({}, service.prefs, {density:Quickshell.env("PROTONAUTH_LAYOUT_DENSITY") || "comfortable"})
        demo = service.entries.slice()
        // Fixture rows below are test-owned. Keep navigation from starting a
        // real demo reload that would replace sixteen fixtures with six rows.
        if (service.owners !== undefined) service.owners = []
        // More accounts than fit in the popup, all copied from public demo data.
        var many = []
        for (var i = 0; i < listCount; i++) many.push(Object.assign({}, demo[i % demo.length], {
          id: "demo-" + i, kind: "totp", code: i % 2 ? "12345678" : "123456",
          nextCode: i % 2 ? "87654321" : "654321", period: 30, remaining: 24, digits: i % 2 ? 8 : 6
        }))
        service.entries = many
        // Stop periodic refresh without changing production code.
        objects.filter(o => o.repeat === true && o.interval === 1000).forEach(o => o.stop())
      } else if (phase === 1) {
        check(cards.length === listCount, "all requested demo cards rendered")
        check(viewport && viewport.clip && (listCount < 6 || viewport.contentHeight > viewport.height),
              "long account list must scroll inside a clipped viewport")
        check(listCount < 6 || objects.some(o => o.policy !== undefined && o.active === true),
              "long account list has a visibly active scrollbar")
        for (var card of cards) {
          var row = card.children[0]
          if (card.index === 0) console.log("LAYOUT_CARD_DIM", card.height, row.height, row.implicitHeight)
          check(row.height >= row.implicitHeight, "card border must enclose its text and countdown")
          var top = card.mapToItem(viewport, 0, 0).y
          if (top >= -1 && top < viewport.height - 1)
            check(top + card.height <= viewport.height + 1,
                  "resting viewport must end after a complete account card")
        }
        // Mixed six/eight-digit demo codes must share one countdown/Next column.
        var centers = cards.map(card => {
          var row = card.children[0]
          var next = row.children[1]
          return next.mapToItem(card, next.width / 2, 0).x
        })
        check(Math.max.apply(null, centers) - Math.min.apply(null, centers) <= 1,
              "Next codes and countdowns must align across mixed code lengths")
        check(popup.barPos === fixtureBar.position, "requested bar edge is used")
        check(popup.contentWidth > 0 && popup.contentWidth < popup.width && popup.contentHeight < popup.height, "panel fits the scaled output")
        check(popup.contentHeight <= Style.space(520), "popup respects screen/height cap")
        ltrCodeColumnX = cards[0].children[0].children[1].x
        crowdedHeight = popup.contentHeight
        var preview = Quickshell.env("PROTONAUTH_LAYOUT_PREVIEW")
        if (preview) {
          var surface = objects.find(o => o.contentTopInset !== undefined && o.width === popup.contentWidth)
          check(!!surface, "popup border surface exists")
          if (surface) surface.grabToImage(result => result.saveToFile(preview))
        }
        plugin.moveCursor(listCount - 1)
      } else if (phase === 2) {
        var selected = cards.find(o => o.index === plugin.selectedIndex)
        check(plugin.selectedIndex === listCount - 1, "keyboard selected the last card")
        check(!!selected, "selected delegate exists")
        if (viewport && selected) {
          var point = selected.mapToItem(viewport, 0, 0)
          check(point.y >= -1 && point.y + selected.height <= viewport.height + 1,
                "keyboard selection must scroll the last card into view")
        }
        savedScroll = viewport ? viewport.contentY : 0
        check(listCount < 6 || savedScroll > 0, "test actually scrolled away from the top")
        // Also exercise manual scrolling with an unrelated selection: refresh
        // must not helpfully reveal the first row and undo the user's scroll.
        plugin.cursorActive = false
        plugin.selectedId = plugin.visibleEntries[0].id
        // Replacing helper JSON with fresh codes used to destroy every Repeater
        // delegate and momentarily shrink its content, resetting contentY to zero.
        service.entries = service.entries.map(e => Object.assign({}, e, {code: e.digits === 8 ? "11223344" : "112233", remaining: 30}))
      } else if (phase === 3) {
        check(viewport && Math.abs(viewport.contentY - savedScroll) < 2,
              "OTP rollover preserves the scrolled viewport")
        if (rollovers++ < 3) {
          service.entries = service.entries.map(e => Object.assign({}, e, {remaining: 30 - rollovers}))
          return
        }
        var extra = service.entries.slice()
        for (var j = listCount; j < expandedCount; j++) extra.push(Object.assign({}, extra[j % listCount], {id: "demo-" + j}))
        service.entries = extra
      } else if (phase === 4) {
        check(cards.length === expandedCount, "adding five accounts renders every card")
        check(viewport && Math.abs(viewport.contentY - savedScroll) < 2,
              "adding accounts preserves the scrolled viewport")
        check(popup.contentHeight <= Style.space(520) && viewport.clip,
              "adding five accounts keeps the capped frame and scrolling")
        // These singleton writes affect only this fixture process.
        Commons.Color.accent = "#e6a346"
        Commons.Color.foreground = "#eff1f5"
        Style.reduceMotion = true
        check(Style.duration(200) === 0, "reduced-motion token disables native motion")
        // Give only the first fake row a deliberate reveal for the RTL assertion.
        service.revealId = plugin.visibleEntries[0].id
        service.revealOwner = plugin
        plugin.localRevealId = service.revealId
        fixtureLanguage.setText("ar\n")
      } else if (phase === 5) {
        // FileView writes and the host's catalog reload are asynchronous.
        // A crowded scene can delay both beyond a single timer interval.
        if ((!Commons.I18n.rightToLeft || cards[0].children[0].children[1].x >= ltrCodeColumnX) && localeChecks++ < 8) {
          console.log("LAYOUT_LOCALE_PENDING", Commons.I18n.language, cards[0].children[0].children[1].x, ltrCodeColumnX)
          return
        }
        check(Commons.I18n.rightToLeft && plugin.rtl, "live locale change applies RTL")
        check(String(plugin.accent) === "#e6a346", "live theme palette reaches panel")
        check(cards.length === expandedCount, "RTL keeps visible account rows")
        check(cards[0].children[0].children[1].x < ltrCodeColumnX, "RTL mirrors account and countdown geometry")
        var codes = descendants(cards[0]).filter(o => o.text !== undefined && o.text === "112 233")
        check(codes.length > 0 && codes.every(o => o.horizontalAlignment === Text.AlignLeft && o.textFormat === Text.PlainText), "RTL preserves ASCII OTP order and plain rendering")
        plugin.searchText = "no-demo-account-matches-this"
      } else if (phase === 6) {
        check(cards.length === 0, "search filters the cards")
        // Delegate removal and popup geometry polish may span frames under
        // the 1,000-row stress load. Wait for the observable result, bounded.
        if (popup.contentHeight >= crowdedHeight && emptyLayoutChecks++ < 5) {
          console.log("LAYOUT_EMPTY_PENDING", cards.length, popup.contentHeight, crowdedHeight)
          return
        }
        check(popup.contentHeight < crowdedHeight, "border shrinks for no matches")
        if (viewport) check(viewport.contentY === 0, "search resets scroll position")
        // Start a real demo helper request, then close before its exit signal.
        if (service.owners !== undefined) service.owners = [plugin]
        service.refresh()
        intentionalClose = true
        plugin.close()
      } else if (phase === 7) {
        check(service && service.entries.length === 0, "closed panel rejects in-flight code reply")
        check(service && service._out === "", "closed panel clears transient helper output")
        console.log((failures.length ? "LAYOUT_FAIL " : "LAYOUT_PASS ") + JSON.stringify(failures))
        Qt.quit()
      }
      phase++
    }
  }
}
