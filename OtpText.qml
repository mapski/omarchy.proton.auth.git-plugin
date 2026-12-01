import QtQuick
import qs.Commons
import "Model.js" as Model

// Only the new value is rendered. Masking, closing and reduced motion cancel
// the fade immediately; no outgoing code is retained for a crossfade.
Text {
  id: root
  property string code: ""
  property string placeholder: "••• •••"
  property bool animateChanges: true
  property bool ready: false
  property bool hadCode: false

  text: code ? Model.formatCode(code) : placeholder
  textFormat: Text.PlainText
  horizontalAlignment: Text.AlignLeft
  LayoutMirroring.enabled: false
  Accessible.ignored: true

  function settle() { fade.stop(); opacity = 1 }
  onCodeChanged: {
    var animate = ready && hadCode && !!code && animateChanges && visible && Style.duration(180) > 0
    hadCode = !!code
    if (animate) fade.restart()
    else settle()
  }
  onAnimateChangesChanged: if (!animateChanges) settle()
  onVisibleChanged: if (!visible) settle()
  Component.onCompleted: { hadCode = !!code; ready = true }

  NumberAnimation {
    id: fade
    target: root; property: "opacity"
    from: 0.35; to: 1
    duration: Style.duration(180)
    easing.type: Easing.OutCubic
  }
  Connections {
    target: Style
    function onReduceMotionChanged() { if (Style.reduceMotion) root.settle() }
  }
}
