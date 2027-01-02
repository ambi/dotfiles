// Hammerspoon 2 configuration
//
// This file is loaded on startup, and reloaded whenever you choose "Reload Config"
// from the menu bar icon.
//
// Full API documentation: https://www.hammerspoon.org/2
// You can also browse it locally at any time with: hs.docs.show()
//
// See also:
// - https://www.hammerspoon.org/2/latest/js/getting-started.html
// - https://www.hammerspoon.org/2/latest/js/migration-guide.html

// Eisu / Kana
const CMD = { 55: 102, 54: 104 };
const T = hs.eventtap.eventTypes;
let down = null, other = false;
globalThis.eikanaTap = hs.eventtap.addWatcher([T.flagsChanged, T.keyDown], (e) => {
  if (e.type === T.keyDown) { other = true; return hs.eventtap.emit; }
  const k = e.keyCode;
  if (!(k in CMD)) { other = true; return hs.eventtap.emit; }
  if (down !== k) { down = k; other = false; return hs.eventtap.emit; }
  down = null;
  if (other) return hs.eventtap.emit;
  return [hs.eventtap.emit, [
    hs.eventtap.makeKeyEventWithCode(CMD[k], true, []),
    hs.eventtap.makeKeyEventWithCode(CMD[k], false, []),
  ]];
});
eikanaTap.start();

// Rectangle
const hyper = ["ctrl", "alt"];

function place(fx, fy, fw, fh) {
  const w = hs.window.focusedWindow(); if (!w) return;
  const s = w.screen.frame;
  w.frame = new HSRect(s.x + s.w * fx, s.y + s.h * fy, s.w * fw, s.h * fh);
}

function near(a, b) { return Math.abs(a - b) < 8; }
function isAt(w, s, fx, fw) {
  const f = w.frame;
  return near(f.x, s.x + s.w * fx) && near(f.w, s.w * fw) &&
    near(f.y, s.y) && near(f.h, s.h);
}

function half(side) {
  const w = hs.window.focusedWindow(); if (!w) return;
  const sc = w.screen, s = sc.frame;
  const fx = side === "left" ? 0 : 0.5;
  if (isAt(w, s, fx, 0.5)) {
    const next = side === "left" ? sc.toWest() : sc.toEast();
    if (next) {
      const n = next.frame, nx = side === "left" ? 0.5 : 0;
      w.frame = new HSRect(n.x + n.w * nx, n.y, n.w * 0.5, n.h);
      return;
    }
  }
  w.frame = new HSRect(s.x + s.w * fx, s.y, s.w * 0.5, s.h);
}

hs.hotkey.bind(hyper, "left", () => half("left"), null);
hs.hotkey.bind(hyper, "right", () => half("right"), null);
hs.hotkey.bind(hyper, "up", () => place(0, 0, 1, 0.5), null);
hs.hotkey.bind(hyper, "down", () => place(0, 0.5, 1, 0.5), null);
