import QtQuick

// Eased wheel scrolling for a Flickable whose own scrolling is off (interactive: false). A mouse notch
// glides `step` px over 180 ms, and notches during the glide add to where it is heading, so a fast spin
// reads as one continuous move. Touchpads (pixelDelta) scroll 1:1.
WheelHandler {
  id: h
  required property Flickable view
  property real step: 84
  property real goal: 0

  target: null
  acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

  function clamp(y: real): real {
    const v = h.view;
    const lo = v.originY - v.topMargin;
    const hi = Math.max(lo, v.originY + v.contentHeight + v.bottomMargin - v.height);
    return Math.max(lo, Math.min(hi, y));
  }

  onWheel: e => {
    if (e.pixelDelta.y !== 0) {
      h.glide.stop();
      h.view.contentY = h.clamp(h.view.contentY - e.pixelDelta.y);
    } else h.notch(e.angleDelta.y);
  }
  function notch(angleDelta: real): void {
    h.goal = h.clamp((h.glide.running ? h.goal : h.view.contentY) - angleDelta / 120 * h.step);
    h.glide.to = h.goal;
    h.glide.restart();
  }

  // A handler has no default property: hold the animation in one.
  readonly property NumberAnimation glide: NumberAnimation { target: h.view; property: "contentY"; duration: 180; easing.type: Easing.OutCubic }
}
