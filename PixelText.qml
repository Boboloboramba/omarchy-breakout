import QtQuick
import "PixelFont.js" as PixelFont

// Pixel text rendered from the 5x7 bitmap font in PixelFont.js. Scaled up
// for chunky, crisp, arcade-style lettering (matches the brick walls).
// Wraps at maxWidth when set.

Canvas {
  id: root

  property string text: ""
  property color pixelColor: "#ffffff"
  property real pixelScale: 6
  property real letterSpacing: 1
  property real maxWidth: 100000
  property var lines: []

  implicitWidth: root.width
  implicitHeight: root.height

  function glyphArray(str) {
    var out = []
    var u = str.toUpperCase()
    for (var i = 0; i < u.length; i++) {
      var ch = u.charAt(i)
      out.push(PixelFont.FONT[ch] ? PixelFont.FONT[ch] : PixelFont.FONT["?"])
    }
    return out
  }

  function linePixelWidth(glyphs) {
    var total = 0
    for (var i = 0; i < glyphs.length; i++) {
      if (i > 0) total += root.letterSpacing
      total += glyphs[i][0].length
    }
    return total * root.pixelScale
  }

  function reflow() {
    var words = root.text.split(" ")
    var result = []
    var cur = ""
    for (var i = 0; i < words.length; i++) {
      var trial = cur.length ? cur + " " + words[i] : words[i]
      if (root.linePixelWidth(root.glyphArray(trial)) > root.maxWidth && cur.length) {
        result.push(cur)
        cur = words[i]
      } else {
        cur = trial
      }
    }
    if (cur.length) result.push(cur)
    if (result.length === 0 && root.text.length === 0) result = [""]
    root.lines = result
    root.requestPaint()
  }

  width: Math.min(root.maxWidth, root.widestLine())
  height: root.lines.length * 7 * root.pixelScale

  function widestLine() {
    var w = 0
    for (var i = 0; i < root.lines.length; i++) {
      w = Math.max(w, root.linePixelWidth(root.glyphArray(root.lines[i])))
    }
    return w
  }

  onTextChanged: root.reflow()
  onPixelColorChanged: requestPaint()
  onPixelScaleChanged: root.reflow()
  onMaxWidthChanged: root.reflow()
  Component.onCompleted: root.reflow()

  onPaint: {
    var ctx = getContext("2d")
    ctx.clearRect(0, 0, width, height)
    ctx.fillStyle = root.pixelColor
    var scale = root.pixelScale
    var spacing = root.letterSpacing
    for (var li = 0; li < root.lines.length; li++) {
      var glyphs = root.glyphArray(root.lines[li])
      var x = 0
      for (var g = 0; g < glyphs.length; g++) {
        var rows = glyphs[g]
        for (var r = 0; r < rows.length; r++) {
          var row = rows[r]
          for (var c = 0; c < row.length; c++) {
            if (row.charAt(c) === "1") {
              ctx.fillRect((x + c) * scale, (li * 7 + r) * scale, scale, scale)
            }
          }
        }
        x += rows[0].length + spacing
      }
    }
  }
}