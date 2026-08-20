import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Omarchy Breakout plugin entry point: one full-screen game per monitor.
//
// Trigger it with:
//   omarchy-shell shell toggle local.breakout
//   click the bar button, or the SUPER+ALT+G keybinding.

Item {
  id: root

  property var shell: null

  property bool opened: false
  property var scene: null
  function registerScene(win) { root.scene = win }

  function open(payloadJson) { root.opened = true }
  function close() { root.opened = false }
  function ping() { return "ok" }
  function state() { return root.opened ? "open" : "closed" }
  function debug() {
    var s = root.scene
    if (!s || !s.game) return "{}"
    return s.game.debug()
  }

  function startGame() {
    var s = root.scene
    if (!s || !s.game) return "no-scene"
    s.game.startGame()
    return "ok"
  }

  function launchBall() {
    var s = root.scene
    if (!s || !s.game) return "no-scene"
    s.game.launch()
    return "ok"
  }

  function restartLevel() {
    var s = root.scene
    if (!s || !s.game) return "no-scene"
    s.game.startLevel(s.game.level)
    return "ok"
  }

  IpcHandler {
    target: "breakout"

    function show(): string { root.opened = true; return "ok" }
    function close(): string { root.opened = false; return "ok" }
    function toggle(): string { root.opened = !root.opened; return root.opened ? "open" : "closed" }
    function state(): string { return root.opened ? "open" : "closed" }
    function debug(): string { return root.debug() }
    function start(): string { return root.startGame() }
    function launch(): string { return root.launchBall() }
    function restart(): string { return root.restartLevel() }
    function ping(): string { return "ok" }
  }

  Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
      id: panel
      required property var modelData

      screen: modelData
      anchors.top: true
      anchors.bottom: true
      anchors.left: true
      anchors.right: true
      visible: root.opened
      color: "transparent"

      WlrLayershell.namespace: "omarchy-breakout"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
      exclusionMode: ExclusionMode.Ignore

      property alias game: game

      Game {
        id: game
        anchors.fill: parent
        active: panel.visible
        shell: root.shell
        onExit: root.close()
      }

      onVisibleChanged: {
        if (panel.visible) {
          game.forceActiveFocus()
        }
      }

      Component.onCompleted: root.registerScene(panel)
    }
  }
}