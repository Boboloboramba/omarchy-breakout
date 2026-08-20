import QtQuick

// A single particle: a glowing dot that flies out, slows under drag, falls
// under gravity, and fades out over its lifetime. Positions are advanced by
// the game loop (Game.qml) rather than by QML animations so hundreds of
// particles cost almost nothing.

Rectangle {
  id: root

  property real px: 0
  property real py: 0
  property real vx: 0
  property real vy: 0
  property real gravity: 900
  property real drag: 0.985
  property real life: 0.7
  property real age: 0
  property real size: 6
  property real fade: 0.55

  x: px - width / 2
  y: py - height / 2
  width: size
  height: size
  radius: size / 2
  color: "#ffffff"
  opacity: Math.max(0, 1 - (age / life) * fade)

  function step(dt) {
    var t = Math.min(dt, 0.05)
    age += t
    vx *= Math.pow(drag, t * 60)
    vy = vy * Math.pow(drag, t * 60) + gravity * t
    px += vx * t
    py += vy * t
  }
}