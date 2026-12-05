import QtQuick
import qs.Commons
import qs.Commons as Commons

// Glyph only: a bar pill and three glow bands. No tile, no text.
Item {
  id: root

  property color color: Commons.Color.foreground

  implicitWidth: Style.font.display * 2
  implicitHeight: Style.font.display * 2

  readonly property real ux: width / 256
  readonly property real uy: height / 256
  // The SVG stroke is centered on the rect. Qt draws a border inside it.
  readonly property real barStroke: 12 * Math.min(ux, uy)

  Rectangle {
    x: 58 * root.ux - root.barStroke / 2
    y: 80 * root.uy - root.barStroke / 2
    width: 140 * root.ux + root.barStroke
    height: 30 * root.uy + root.barStroke
    radius: 15 * Math.min(root.ux, root.uy) + root.barStroke / 2
    color: "transparent"
    border.width: root.barStroke
    border.color: root.color
    antialiasing: true
  }

  Rectangle {
    x: 72 * root.ux
    y: 126 * root.uy
    width: 112 * root.ux
    height: 14 * root.uy
    radius: 7 * Math.min(root.ux, root.uy)
    color: root.color
    opacity: 0.6
    antialiasing: true
  }

  Rectangle {
    x: 88 * root.ux
    y: 150 * root.uy
    width: 80 * root.ux
    height: 12 * root.uy
    radius: 6 * Math.min(root.ux, root.uy)
    color: root.color
    opacity: 0.35
    antialiasing: true
  }

  Rectangle {
    x: 104 * root.ux
    y: 172 * root.uy
    width: 48 * root.ux
    height: 10 * root.uy
    radius: 5 * Math.min(root.ux, root.uy)
    color: root.color
    opacity: 0.18
    antialiasing: true
  }
}
