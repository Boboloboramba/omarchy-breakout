import Quickshell
import Quickshell.Io
import QtMultimedia
import QtQuick
import "PixelFont.js" as PixelFont

// The Omarchy Breakout scene: one full-screen arcade game per monitor.
// The wall of bricks IS the level word, spelled out in a 5x7 bitmap font.
//
// States: title -> intro -> serve -> playing -> (clear | gameover) -> victory

Item {
  id: root

  property var shell: null
  property var onExit: null

  // ------------------------------------------------------------- state
  property string state: "title"
  property int level: 0
  property int score: 0
  property int lives: 3
  property int highScore: 0
  property int bricksLeft: 0
  property int nextLifeAt: 10000
  property bool paused: false
  property bool active: false

  // ------------------------------------------------------------- layout
  property real gridCols: 0
  property real gridRows: 0
  property real brickW: 0
  property real brickH: 0
  property real gridX: 0
  property real gridY: 0
  property real paddleW: 0
  property real paddleH: 0
  property real paddleX: 0
  property real paddleTargetX: 0
  property real ballR: 0
  property real ballX: 0
  property real ballY: 0
  property real ballVx: 0
  property real ballVy: 0
  property real ballSpeed: 0
  property bool ballStuck: true
  property var trail: []

  property int levelHits: 0
  property int lastPaddleBounce: 0
  property bool keyLeft: false
  property bool keyRight: false
  property int wallForLevel: -1
  property int builtForW: 0
  property int builtForH: 0

  // ------------------------------------------------------------- models
  ListModel {
    id: brickModel
  }

  ListModel {
    id: particleModel
  }

  Component {
    id: brickDelegate
    Item {
      required property int bx
      required property int by
      required property int bw
      required property int bh
      required property int hp
      required property color colorA
      required property color colorB
      required property int flash

      property real flashT: 0
      x: bx
      y: by
      width: bw
      height: bh
      visible: hp > 0

      onFlashChanged: {
        if (flash > 0) {
          flashAnim.stop()
          flashT = 0
          flashAnim.start()
        }
      }

      SequentialAnimation {
        id: flashAnim
        NumberAnimation { target: animRect; property: "opacity"; to: 0.9; duration: 50 }
        NumberAnimation { target: animRect; property: "opacity"; to: 0; duration: 160 }
      }

      Rectangle {
        id: animRect
        anchors.fill: parent
        radius: parent.radius
        color: "#ffffff"
        opacity: 0
        z: 2
      }

      Rectangle {
        id: body
        anchors.fill: parent
        radius: Math.max(2, bh * 0.12)
        gradient: Gradient {
          GradientStop { position: 0.0; color: colorA }
          GradientStop { position: 1.0; color: colorB }
        }
        border.color: Qt.darker(colorB, 1.7)
        border.width: Math.max(1, Math.round(bh * 0.05))

        Rectangle {
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: parent.height * 0.3
          radius: parent.radius
          gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(colorA, 1.55); }
            GradientStop { position: 1.0; color: "transparent" }
          }
        }

        Rectangle {
          anchors.bottom: parent.bottom
          anchors.left: parent.left
          anchors.right: parent.right
          height: parent.height * 0.18
          radius: parent.radius
          gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.darker(colorB, 1.8); }
          }
        }
      }

      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.color: Qt.rgba(1, 1, 1, 0.35)
        border.width: 1
        visible: hp > 1
      }
    }
  }

  Component {
    id: particleDelegate
    Particle {
      px: model.px
      py: model.py
      vx: model.vx
      vy: model.vy
      gravity: model.gravity
      drag: model.drag
      life: model.life
      age: model.age
      size: model.size
      color: model.color
    }
  }

  // ------------------------------------------------------------- sounds
  SoundEffect {
    id: sPaddle
    source: "sounds/paddle.wav"
    volume: 0.8
  }
  SoundEffect {
    id: sWall
    source: "sounds/wall.wav"
    volume: 0.55
  }
  SoundEffect {
    id: sLaunch
    source: "sounds/launch.wav"
    volume: 0.6
  }
  SoundEffect {
    id: sDeath
    source: "sounds/death.wav"
    volume: 0.75
  }
  SoundEffect {
    id: sLevel
    source: "sounds/level.wav"
    volume: 0.7
  }
  SoundEffect {
    id: sWin
    source: "sounds/win.wav"
    volume: 0.7
  }
  SoundEffect {
    id: sUi
    source: "sounds/ui.wav"
    volume: 0.4
  }
  SoundEffect {
    id: sLife
    source: "sounds/life.wav"
    volume: 0.6
  }
  SoundEffect {
    id: sGameOver
    source: "sounds/gameover.wav"
    volume: 0.7
  }
  SoundEffect {
    id: sHard
    source: "sounds/hard.wav"
    volume: 0.7
  }
  SoundEffect {
    id: sBricks
    source: "sounds/brick1.wav"
    volume: 0.75
  }

  function brickSound() {
    var n = 1 + Math.floor(Math.random() * 4)
    sBricks.source = "sounds/brick" + n + ".wav"
    sBricks.play()
  }

  // ------------------------------------------------------------- helpers
  function shade(hex, amt) {
    var c = Qt.darker(hex, 1)
    var r = c.r * 255, g = c.g * 255, b = c.b * 255
    r = Math.max(0, Math.min(255, r + amt * 255))
    g = Math.max(0, Math.min(255, g + amt * 255))
    b = Math.max(0, Math.min(255, b + amt * 255))
    return Qt.rgba(r / 255, g / 255, b / 255, 1)
  }

  function clamp(v, lo, hi) {
    return Math.max(lo, Math.min(hi, v))
  }

  function levelDef() {
    return PixelFont.LEVELS[Math.max(0, Math.min(root.level, PixelFont.LEVELS.length - 1))]
  }

  // ------------------------------------------------------------- particles
  function spawnParticle(x, y, vx, vy, gravity, life, size, color) {
    if (particleModel.count > 280) return
    particleModel.append({
      px: x, py: y, vx: vx, vy: vy, gravity: gravity,
      drag: 0.984, life: life, age: 0, size: size, color: color
    })
  }

  function burst(x, y, color, count, power) {
    for (var i = 0; i < count; i++) {
      var ang = Math.random() * Math.PI * 2
      var sp = (40 + Math.random() * power) * (0.4 + Math.random() * 0.9)
      spawnParticle(x, y, Math.cos(ang) * sp, Math.sin(ang) * sp - power * 0.25,
        600 + Math.random() * 500, 0.45 + Math.random() * 0.45,
        3 + Math.random() * 5, color)
    }
  }

  function spark(x, y, color) {
    for (var i = 0; i < 3; i++) {
      var ang = Math.random() * Math.PI * 2
      var sp = 30 + Math.random() * 90
      spawnParticle(x, y, Math.cos(ang) * sp, Math.sin(ang) * sp,
        300, 0.25 + Math.random() * 0.2, 2 + Math.random() * 2.5, color)
    }
  }

  function stepParticles(dt) {
    for (var i = particleModel.count - 1; i >= 0; i--) {
      var it = particleModel.get(i)
      it.age += dt
      if (it.age >= it.life) {
        particleModel.remove(i)
        continue
      }
      it.vx *= Math.pow(it.drag, dt * 60)
      it.vy = it.vy * Math.pow(it.drag, dt * 60) + it.gravity * dt
      it.px += it.vx * dt
      it.py += it.vy * dt
      particleModel.set(i, {
        px: it.px, py: it.py, vx: it.vx, vy: it.vy,
        gravity: it.gravity, drag: it.drag, life: it.life,
        age: it.age, size: it.size, color: it.color
      })
    }
  }

  // ------------------------------------------------------------- wall
  function buildWall() {
    if (root.width <= 4 || root.height <= 4) {
      // Window not sized yet; layoutPlayfield() rebuilds once it is.
      return
    }
    var def = root.levelDef()
    brickModel.clear()
    root.bricksLeft = 0

    var cols, rows, glyphs = null, shape = null
    if (def.shape) {
      shape = PixelFont.shapeGrid(def.shape)
      rows = shape.length
      cols = shape[0].length
    } else {
      glyphs = PixelFont.letterGlyphs(def.word)
      cols = PixelFont.wordCols(def.word)
      rows = 7
    }

    root.gridCols = cols
    root.gridRows = rows

    var availW = root.width * 0.94
    var budgetH = root.height * 0.40
    var wPer = Math.floor(availW / cols)
    var hPer = Math.floor(budgetH / rows)
    root.brickW = Math.max(8, Math.min(wPer, Math.round(hPer * 0.85)))
    root.brickH = Math.max(6, Math.round(root.brickW * 0.85))
    root.gridX = Math.round((root.width - cols * root.brickW) / 2)
    root.gridY = Math.round(root.height * 0.085)
    root.builtForW = root.width
    root.builtForH = root.height

    var palette = def.palette || null
    var cellColors = def.cellColors || null

    if (shape) {
      for (var r = 0; r < rows; r++) {
        var row = shape[r]
        for (var c = 0; c < row.length; c++) {
          var ch = row.charAt(c)
          if (ch === ".") continue
          var base = cellColors[ch] || palette[0]
          root.addBrick(r, c, base, 1, 0)
        }
      }
    } else {
      for (var l = 0; l < glyphs.length; l++) {
        var g = glyphs[l]
        var base2 = palette[l % palette.length]
        var hp = (l % 3 === 1) ? 2 : 1
        for (var r2 = 0; r2 < 7; r2++) {
          var row2 = g[r2]
          for (var c2 = 0; c2 < row2.length; c2++) {
            if (row2.charAt(c2) !== "1") continue
            root.addBrick(r2, c2, base2, hp, l)
          }
        }
      }
    }
  }

  function addBrick(row, col, base, hp, letterIdx) {
    var x = root.gridX + col * root.brickW
    var y = root.gridY + row * root.brickH
    var jitter = (letterIdx % 2 === 0) ? 0.0 : 0.02
    brickModel.append({
      bx: x, by: y, bw: root.brickW, bh: root.brickH,
      hp: hp, maxHp: hp,
      colorA: root.shade(base, 0.28 + jitter),
      colorB: root.shade(base, -0.22 - jitter),
      value: hp > 1 ? 25 : 10,
      flash: 0
    })
    root.bricksLeft++
  }

  // ------------------------------------------------------------- game flow
  function startTitle() {
    root.state = "title"
    root.paused = false
    root.ballStuck = true
  }

  function startGame() {
    root.level = 0
    root.score = 0
    root.lives = 3
    root.nextLifeAt = 10000
    sUi.play()
    root.startLevel(0)
  }

  function startLevel(n) {
    root.level = n
    root.state = "intro"
    root.ballStuck = true
    root.levelHits = 0
    root.wallForLevel = n
    root.layoutPlayfield()
    root.buildWall()
    introTimer.restart()
  }

  function goServe() {
    root.state = "serve"
    root.ballStuck = true
    root.layoutPlayfield()
    root.resetBallOnPaddle()
  }

  function resetBallOnPaddle() {
    root.ballX = root.paddleX + root.paddleW / 2
    root.ballY = root.paddleY() - root.ballR
  }

  function paddleY() {
    return root.height - root.paddleH - Math.round(root.height * 0.06)
  }

  function launch() {
    if (root.state !== "serve" && root.state !== "title") return
    if (root.state === "title") {
      root.startGame()
      return
    }
    root.state = "playing"
    root.ballStuck = false
    root.ballSpeed = 430 * root.levelDef().speed
    var ang = (Math.random() - 0.5) * 0.6
    root.ballVx = Math.sin(ang) * root.ballSpeed
    root.ballVy = -Math.cos(ang) * root.ballSpeed
    sLaunch.play()
  }

  function loseLife() {
    root.lives--
    sDeath.play()
    burst(root.ballX, root.ballY, "#ff5e7d", 26, 420)
    burst(root.ballX, root.ballY, "#ffffff", 12, 260)
    if (root.lives <= 0) {
      root.gameOver()
    } else {
      goServe()
    }
  }

  function gameOver() {
    root.state = "gameover"
    sGameOver.play()
    if (root.score > root.highScore) {
      root.highScore = root.score
      writeScoreProc.command = ["bash", "-c",
        "mkdir -p ~/.local/share/omarchy-breakout && echo " + root.score +
        " > ~/.local/share/omarchy-breakout/highscore"]
      writeScoreProc.running = true
    }
  }

  function levelCleared() {
    root.score += 500 + root.level * 100
    if (root.score >= root.nextLifeAt) root.awardLife()
    if (root.level + 1 >= PixelFont.LEVELS.length) {
      sWin.play()
      root.state = "victory"
      victoryFxTimer.restart()
      burst(root.width / 2, root.height / 2, "#ffd54f", 40, 500)
    } else {
      sLevel.play()
      root.state = "clear"
      clearTimer.restart()
    }
  }

  function awardLife() {
    root.lives++
    root.nextLifeAt += 10000
    sLife.play()
  }

  // ------------------------------------------------------------- layout
  function layoutPlayfield() {
    var w = root.width
    var h = root.height
    if (w <= 0 || h <= 0) return
    root.ballR = clamp(Math.min(w, h) * 0.009, 7, 14)
    root.paddleW = clamp(w * 0.18, 100, 220)
    root.paddleH = Math.max(10, Math.round(root.ballR * 1.7))
    root.paddleX = clamp(root.paddleX || (w - root.paddleW) / 2, 0, w - root.paddleW)
    root.paddleTargetX = root.paddleX
    if (root.ballStuck) root.resetBallOnPaddle()
    // Rebuild the wall if it was built at a different (or zero) size,
    // e.g. the player started the game before the window was laid out.
    if (root.wallForLevel >= 0 &&
        (root.builtForW !== root.width || root.builtForH !== root.height)) {
      root.buildWall()
    }
    starsCanvas.requestPaint()
  }

  // ------------------------------------------------------------- physics
  function tick() {
    if (!root.active) return
    var dt = 0.016
    stepParticles(dt)

    if (root.paused) return

    if (root.state === "playing" && !root.ballStuck) {
      root.ballX += root.ballVx * dt
      root.ballY += root.ballVy * dt
      root.collideBricks()
      root.collideWalls()
      root.collidePaddle()

      // trail
      root.trail.push({ x: root.ballX, y: root.ballY })
      if (root.trail.length > 14) root.trail.shift()
      trailCanvas.requestPaint()

      // fell off the bottom
      if (root.ballY - root.ballR > root.height) {
        root.trail = []
        root.loseLife()
      }
    }

    // paddle follow
    var py = root.paddleY()
    if (root.keyLeft || root.keyRight) {
      var spd = 640 * dt
      if (root.keyLeft) root.paddleX -= spd
      if (root.keyRight) root.paddleX += spd
      root.paddleTargetX = root.paddleX
    } else {
      root.paddleX += (root.paddleTargetX - root.paddleX) * 0.32
    }
    root.paddleX = clamp(root.paddleX, 0, root.width - root.paddleW)

    if (root.ballStuck && (root.state === "serve" || root.state === "title")) {
      root.ballX = root.paddleX + root.paddleW / 2
      root.ballY = py - root.ballR
    }
  }

  function collideWalls() {
    if (root.ballX - root.ballR < 0) {
      root.ballX = root.ballR
      root.ballVx = Math.abs(root.ballVx)
      sWall.play()
      spark(root.ballX, root.ballY, "#7ad8ff")
    } else if (root.ballX + root.ballR > root.width) {
      root.ballX = root.width - root.ballR
      root.ballVx = -Math.abs(root.ballVx)
      sWall.play()
      spark(root.ballX, root.ballY, "#7ad8ff")
    }
    if (root.ballY - root.ballR < 0) {
      root.ballY = root.ballR
      root.ballVy = Math.abs(root.ballVy)
      sWall.play()
    }
  }

  function collidePaddle() {
    var py = root.paddleY()
    var px = root.paddleX
    if (root.ballVy > 0 &&
        root.ballY + root.ballR >= py &&
        root.ballY + root.ballR <= py + root.paddleH + root.ballR &&
        root.ballX >= px - root.ballR &&
        root.ballX <= px + root.paddleW + root.ballR) {
      var rel = (root.ballX - (px + root.paddleW / 2)) / (root.paddleW / 2)
      rel = clamp(rel, -1, 1)
      var ang = rel * (Math.PI / 3) + (Math.random() - 0.5) * 0.1
      var cur = Math.sqrt(root.ballVx * root.ballVx + root.ballVy * root.ballVy)
      var ns = Math.min(cur * 1.012, 430 * root.levelDef().speed * 1.45)
      root.ballVx = Math.sin(ang) * ns
      root.ballVy = -Math.cos(ang) * ns
      if (Math.abs(root.ballVx) < ns * 0.22) {
        root.ballVx = (root.ballVx < 0 ? -1 : 1) * ns * 0.22
      }
      if (Math.abs(root.ballVy) < ns * 0.35) {
        root.ballVy = -ns * 0.35 * (root.ballVy < 0 ? 1 : -1)
      }
      root.ballY = py - root.ballR - 0.5
      sPaddle.play()
      spark(root.ballX, py, "#9ff3ff")
      root.lastPaddleBounce = root.levelHits
    }
  }

  function collideBricks() {
    var r = root.ballR
    var bL = root.ballX - r, bR = root.ballX + r
    var bT = root.ballY - r, bB = root.ballY + r
    for (var i = 0; i < brickModel.count; i++) {
      var it = brickModel.get(i)
      if (it.hp <= 0) continue
      if (bR < it.bx || bL > it.bx + it.bw || bB < it.by || bT > it.by + it.bh) continue

      // resolve: reflect on the axis of least overlap
      var oL = Math.min(bR, it.bx + it.bw) - Math.max(bL, it.bx)
      var oT = Math.min(bB, it.by + it.bh) - Math.max(bT, it.by)
      var cx = root.ballX - (it.bx + it.bw / 2)
      var cy = root.ballY - (it.by + it.bh / 2)
      if (oL < oT) {
        root.ballVx = (cx < 0 ? -1 : 1) * Math.abs(root.ballVx)
        root.ballX = cx < 0 ? (it.bx - r - 0.5) : (it.bx + it.bw + r + 0.5)
      } else {
        root.ballVy = (cy < 0 ? -1 : 1) * Math.abs(root.ballVy)
        root.ballY = cy < 0 ? (it.by - r - 0.5) : (it.by + it.bh + r + 0.5)
      }
      root.hitBrick(i, it)
      return
    }
  }

  function hitBrick(i, it) {
    var cx = it.bx + it.bw / 2
    var cy = it.by + it.bh / 2
    root.levelHits++
    var hp = it.hp - 1
    if (hp <= 0) {
      brickModel.setProperty(i, "hp", 0)
      root.bricksLeft--
      root.score += it.value
      if (root.score >= root.nextLifeAt) root.awardLife()
      if (it.value > 10) {
        sHard.play()
        burst(cx, cy, it.colorA, 20, 380)
      } else {
        root.brickSound()
        burst(cx, cy, it.colorA, 14, 330)
      }
      burst(cx, cy, "#ffffff", 4, 160)
      if (root.bricksLeft <= 0) root.levelCleared()
    } else {
      brickModel.setProperty(i, "hp", hp)
      brickModel.setProperty(i, "flash", 1)
      sHard.play()
      spark(cx, cy, "#ffffff")
    }
  }

  // ------------------------------------------------------------- input
  function handleKey(event) {
    switch (event.key) {
      case Qt.Key_Escape:
        if (root.onExit) root.onExit()
        event.accepted = true
        break
      case Qt.Key_Space:
        root.launch()
        if (root.state === "gameover" || root.state === "victory") root.startTitle()
        event.accepted = true
        break
      case Qt.Key_Return:
      case Qt.Key_Enter:
        if (root.state === "gameover" || root.state === "victory") {
          root.startTitle()
          event.accepted = true
        }
        break
      case Qt.Key_P:
        if (root.state === "playing") {
          root.paused = !root.paused
          sUi.play()
          event.accepted = true
        }
        break
      case Qt.Key_R:
        if (root.state === "playing" || root.state === "serve" || root.state === "clear" || root.state === "intro") {
          root.startLevel(root.level)
          event.accepted = true
        }
        break
      case Qt.Key_Left:
      case Qt.Key_A:
        root.keyLeft = true
        event.accepted = true
        break
      case Qt.Key_Right:
      case Qt.Key_D:
        root.keyRight = true
        event.accepted = true
        break
    }
  }

  function handleKeyUp(event) {
    switch (event.key) {
      case Qt.Key_Left:
      case Qt.Key_A:
        root.keyLeft = false
        event.accepted = true
        break
      case Qt.Key_Right:
      case Qt.Key_D:
        root.keyRight = false
        event.accepted = true
        break
    }
  }

  function handleClick() {
    if (root.state === "title") {
      root.startGame()
    } else if (root.state === "serve") {
      root.launch()
    } else if (root.state === "gameover" || root.state === "victory") {
      root.startTitle()
    }
  }

  // ------------------------------------------------------------- debug / IPC
  function debug() {
    var first = brickModel.count > 0 ? brickModel.get(0) : null
    return JSON.stringify({
      state: root.state, level: root.level, word: root.levelDef().word,
      score: root.score, lives: root.lives, highScore: root.highScore,
      bricksLeft: root.bricksLeft, ballX: Math.round(root.ballX),
      ballY: Math.round(root.ballY), paddleX: Math.round(root.paddleX),
      vx: Math.round(root.ballVx), vy: Math.round(root.ballVy),
      particles: particleModel.count, paused: root.paused,
      active: root.active, stuck: root.ballStuck, timerRunning: gameTimer.running,
      w: Math.round(root.width), h: Math.round(root.height),
      gridX: Math.round(root.gridX), gridY: Math.round(root.gridY),
      brickW: Math.round(root.brickW), brickH: Math.round(root.brickH),
      ballR: Math.round(root.ballR), brick0: first ? first.bx + "," + first.by : "none"
    })
  }

  // ------------------------------------------------------------- persistence
  Process {
    id: readScoreProc
    command: ["bash", "-c", "cat ~/.local/share/omarchy-breakout/highscore 2>/dev/null || echo 0"]
    stdout: StdioCollector {
      onStreamFinished: root.highScore = parseInt(String(text || "0").trim()) || 0
    }
  }

  Process {
    id: writeScoreProc
    command: ["bash", "-c", "true"]
  }

  // ------------------------------------------------------------- timers
  Timer {
    id: gameTimer
    interval: 16
    repeat: true
    running: root.active
    onTriggered: root.tick()
  }

  Timer {
    id: introTimer
    interval: 1300
    onTriggered: root.goServe()
  }

  Timer {
    id: clearTimer
    interval: 1400
    onTriggered: root.startLevel(root.level + 1)
  }

  Timer {
    id: victoryFxTimer
    interval: 550
    repeat: true
    running: root.state === "victory"
    onTriggered: {
      var palette = root.levelDef().palette || ["#ff5252", "#ffd54f", "#76ff03", "#40c4ff", "#7c4dff"]
      var col = palette[Math.floor(Math.random() * palette.length)]
      burst(30 + Math.random() * (root.width - 60), 30 + Math.random() * (root.height * 0.6),
        col, 16, 340)
      sUi.play()
    }
  }

  // ------------------------------------------------------------- lifecycle
  onActiveChanged: {
    if (root.active) {
      root.startTitle()
      root.layoutPlayfield()
      keyCatcher.forceActiveFocus()
      readScoreProc.running = true
    } else {
      root.paused = false
      root.keyLeft = false
      root.keyRight = false
    }
  }

  onWidthChanged: if (root.active) root.layoutPlayfield()
  onHeightChanged: if (root.active) root.layoutPlayfield()

  // =================================================================
  // VISUALS
  // =================================================================

  // dark arena backdrop
  Rectangle {
    anchors.fill: parent
    opacity: 0.97
    gradient: Gradient {
      GradientStop { position: 0.0; color: "#0a0f1e" }
      GradientStop { position: 0.55; color: "#0d1730" }
      GradientStop { position: 1.0; color: "#050810" }
    }
  }

  // starfield
  Canvas {
    id: starsCanvas
    anchors.fill: parent
    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      for (var i = 0; i < 90; i++) {
        var x = Math.random() * width
        var y = Math.random() * height
        var r = 0.6 + Math.random() * 1.4
        ctx.globalAlpha = 0.25 + Math.random() * 0.55
        ctx.fillStyle = "#bfe8ff"
        ctx.beginPath()
        ctx.arc(x, y, r, 0, Math.PI * 2)
        ctx.fill()
      }
    }
  }

  // ball trail
  Canvas {
    id: trailCanvas
    anchors.fill: parent
    visible: root.state === "playing" || root.state === "serve"
    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      var n = root.trail.length
      for (var i = 0; i < n; i++) {
        var t = root.trail[i]
        var f = (i + 1) / n
        ctx.globalAlpha = f * 0.28
        ctx.fillStyle = "#9ff3ff"
        ctx.beginPath()
        ctx.arc(t.x, t.y, root.ballR * f, 0, Math.PI * 2)
        ctx.fill()
      }
    }
  }

  // bricks
  Repeater {
    model: brickModel
    delegate: brickDelegate
  }

  // particles
  Repeater {
    model: particleModel
    delegate: particleDelegate
  }

  // ------------------------------------------------------------- paddle
  Item {
    id: paddle
    x: root.paddleX
    y: root.paddleY()
    width: root.paddleW
    height: root.paddleH

    Rectangle {
      anchors.fill: parent
      radius: height * 0.45
      gradient: Gradient {
        GradientStop { position: 0.0; color: "#9ff3ff" }
        GradientStop { position: 0.5; color: "#2ec4ff" }
        GradientStop { position: 1.0; color: "#0077d8" }
      }
      border.color: "#c8f6ff"
      border.width: Math.max(1, Math.round(height * 0.12))
      opacity: 0.95
    }
    Rectangle {
      anchors.fill: parent
      radius: height * 0.45
      color: "transparent"
      border.color: Qt.rgba(0, 0, 40, 0.4)
      border.width: Math.max(1, Math.round(height * 0.08))
    }
  }

  // ------------------------------------------------------------- ball
  Item {
    id: ball
    x: root.ballX - root.ballR
    y: root.ballY - root.ballR
    width: root.ballR * 2
    height: root.ballR * 2
    visible: root.state === "serve" || root.state === "playing" ||
             root.state === "intro" || root.state === "clear"

    Rectangle {
      anchors.fill: parent
      radius: width / 2
      color: Qt.rgba(120, 220, 255, 0.22)
      scale: 1.85
      z: -1
    }
    Rectangle {
      anchors.fill: parent
      radius: width / 2
      gradient: Gradient {
        GradientStop { position: 0.0; color: "#ffffff" }
        GradientStop { position: 0.55; color: "#bff2ff" }
        GradientStop { position: 1.0; color: "#38b6ff" }
      }
      border.color: "#0a2a4a"
      border.width: Math.max(1, Math.round(root.ballR * 0.14))
    }
    Rectangle {
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.topMargin: parent.width * 0.16
      anchors.leftMargin: parent.width * 0.18
      width: parent.width * 0.3
      height: parent.height * 0.22
      radius: width
      color: Qt.rgba(1, 1, 1, 0.85)
      rotation: -25
    }
  }

  // ------------------------------------------------------------- HUD
  Row {
    id: hudLeft
    anchors.top: parent.top
    anchors.topMargin: Math.round(parent.height * 0.02)
    anchors.left: parent.left
    anchors.leftMargin: Math.round(parent.width * 0.03)
    spacing: Math.round(parent.width * 0.015)
    visible: root.state !== "title"

    Column {
      spacing: 4
      PixelText {
        text: "SCORE"
        pixelScale: 2
        pixelColor: "#6fa8dc"
      }
      PixelText {
        text: ("000000" + root.score).slice(-6)
        pixelScale: 4
        pixelColor: "#ffffff"
      }
    }

    Column {
      anchors.verticalCenter: parent.verticalCenter
      spacing: 4
      PixelText {
        text: "LEVEL " + (root.level + 1)
        pixelScale: 2
        pixelColor: "#9ff3ff"
      }
      Row {
        spacing: 6
        Repeater {
          model: root.lives
          Rectangle {
            width: 12
            height: 12
            radius: 6
            color: "#ff5e7d"
            border.color: "#8a1230"
            border.width: 1
          }
        }
      }
    }
  }

  Column {
    anchors.top: parent.top
    anchors.topMargin: Math.round(parent.height * 0.02)
    anchors.right: parent.right
    anchors.rightMargin: Math.round(parent.width * 0.03)
    spacing: 4
    visible: root.state !== "title"

    PixelText {
      text: "HI " + ("000000" + root.highScore).slice(-6)
      pixelScale: 2
      pixelColor: "#ffd54f"
    }
    PixelText {
      text: root.levelDef().word
      pixelScale: 2
      pixelColor: "#6fa8dc"
      anchors.right: parent.right
    }
  }

  // ------------------------------------------------------------- overlays
  Rectangle {
    id: shade
    anchors.fill: parent
    color: "#04070f"
    opacity: root.state === "title" || root.state === "gameover" ||
             root.state === "victory" || root.paused ? 0.86 : 0
    Behavior on opacity { NumberAnimation { duration: 220 } }
  }

  // ---- title
  Column {
    id: titleCol
    anchors.centerIn: parent
    spacing: Math.max(10, Math.round(parent.height * 0.035))
    visible: root.state === "title" && !root.paused
    opacity: root.state === "title" ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 300 } }

    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "OMARCHY"
      pixelScale: 7
      pixelColor: "#2ec4ff"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "BREAKOUT"
      pixelScale: 7
      pixelColor: "#ffffff"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "SMASH THE WALL. SPELL THE WORD."
      pixelScale: 2
      pixelColor: "#9ff3ff"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.levelListText()
      pixelScale: 2
      pixelColor: "#5b7ea8"
      maxWidth: Math.round(parent.parent.width * 0.8)
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "MOVE: MOUSE OR ARROWS   LAUNCH: SPACE/CLICK   PAUSE: P   RESTART: R   EXIT: ESC"
      pixelScale: 2
      pixelColor: "#7a9cc2"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "PRESS SPACE OR CLICK TO PLAY"
      pixelScale: 3
      pixelColor: "#ffd54f"
    }
  }

  // ---- intro / clear
  Column {
    id: introCol
    anchors.centerIn: parent
    spacing: Math.max(8, Math.round(parent.height * 0.02))
    visible: (root.state === "intro" || root.state === "clear") && !root.paused

    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.state === "clear" ? "LEVEL CLEARED" : "LEVEL " + (root.level + 1)
      pixelScale: 3
      pixelColor: root.state === "clear" ? "#76ff03" : "#ffd54f"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.levelDef().word
      pixelScale: 5
      pixelColor: "#ffffff"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.state === "clear" ? "+" + (500 + root.level * 100) + " BONUS" : "GET READY..."
      pixelScale: 2
      pixelColor: "#9ff3ff"
    }
  }

  // ---- serve hint
  PixelText {
    id: serveHint
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Math.round(parent.height * 0.16)
    text: "CLICK OR SPACE TO LAUNCH"
    pixelScale: 2
    pixelColor: "#c9d8ea"
    visible: root.state === "serve" && !root.paused
    opacity: 0.75
  }

  // ---- paused
  PixelText {
    anchors.centerIn: parent
    text: "PAUSED"
    pixelScale: 6
    pixelColor: "#ffffff"
    visible: root.paused
  }

  // ---- game over
  Column {
    id: gameOverCol
    anchors.centerIn: parent
    spacing: Math.max(10, Math.round(parent.height * 0.03))
    visible: root.state === "gameover"

    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "GAME OVER"
      pixelScale: 6
      pixelColor: "#ff5e7d"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "FINAL SCORE " + ("000000" + root.score).slice(-6)
      pixelScale: 3
      pixelColor: "#ffffff"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "HI " + ("000000" + root.highScore).slice(-6)
      pixelScale: 2
      pixelColor: "#ffd54f"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "SPACE OR CLICK FOR MENU"
      pixelScale: 2
      pixelColor: "#7a9cc2"
    }
  }

  // ---- victory
  Column {
    id: victoryCol
    anchors.centerIn: parent
    spacing: Math.max(10, Math.round(parent.height * 0.03))
    visible: root.state === "victory"

    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "YOU WIN!"
      pixelScale: 7
      pixelColor: "#76ff03"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "ALL " + PixelFont.LEVELS.length + " WORDS SMASHED"
      pixelScale: 3
      pixelColor: "#ffffff"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "FINAL SCORE " + ("000000" + root.score).slice(-6)
      pixelScale: 3
      pixelColor: "#ffd54f"
    }
    PixelText {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "SPACE OR CLICK FOR MENU"
      pixelScale: 2
      pixelColor: "#7a9cc2"
    }
  }

  // ------------------------------------------------------------- input
  Item {
    id: keyCatcher
    anchors.fill: parent
    focus: true
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: function(event) { root.handleKey(event) }
    Keys.onReleased: function(event) { root.handleKeyUp(event) }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton

    onPositionChanged: function(mouse) {
      root.paddleTargetX = mouse.x - root.paddleW / 2
    }
    onPressed: function(mouse) {
      if (mouse.button === Qt.RightButton) {
        if (root.onExit) root.onExit()
        return
      }
      if (root.state === "serve") {
        root.launch()
      } else if (root.state === "title" || root.state === "gameover" || root.state === "victory") {
        root.handleClick()
      }
    }
    onDoubleClicked: function(mouse) {
      if (mouse.button === Qt.RightButton && root.onExit) root.onExit()
    }
  }

  function levelListText() {
    var parts = []
    for (var i = 0; i < PixelFont.LEVELS.length; i++) {
      parts.push("" + (i + 1) + "." + PixelFont.LEVELS[i].word)
    }
    return parts.join("  ")
  }

  Component.onCompleted: {
    root.trail = []
  }
}