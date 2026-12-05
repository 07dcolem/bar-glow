import QtQuick
import qs.Commons
import qs.Commons as Commons

// Glyph only: a bar pill and three glow bands. No tile, no text.
// fillContent and bandBoost default to the 1.4.5 drawing. The panel hero
// leaves both alone. The bar sets them so the ink can sit larger than the
// 12 px icon fit, with slightly thicker bands.
Item {
  id: root

  property color color: Commons.Color.foreground
  property bool fillContent: false
  property real bandBoost: 1

  implicitWidth: Style.font.display * 2
  implicitHeight: Style.font.display * 2

  // Pill, centered stroke included, plus the three bands, in the 256 viewBox.
  readonly property real inkLeft: 52
  readonly property real inkTop: 74
  readonly property real inkRight: 204
  readonly property real inkBottom: 172 + 10 * bandBoost
  readonly property real inkWidth: inkRight - inkLeft
  readonly property real inkHeight: inkBottom - inkTop

  readonly property real fit: fillContent && inkWidth > 0 && inkHeight > 0
    ? Math.min(width / inkWidth, height / inkHeight) : 0
  readonly property real ux: fillContent ? fit : width / 256
  readonly property real uy: fillContent ? fit : height / 256
  readonly property real ox: fillContent ? (width - inkWidth * fit) / 2 - inkLeft * fit : 0
  readonly property real oy: fillContent ? (height - inkHeight * fit) / 2 - inkTop * fit : 0
  // The SVG stroke is centered on the rect. Qt draws a border inside it.
  readonly property real barStroke: 12 * Math.min(ux, uy)

  Rectangle {
    x: root.ox + 58 * root.ux - root.barStroke / 2
    y: root.oy + 80 * root.uy - root.barStroke / 2
    width: 140 * root.ux + root.barStroke
    height: 30 * root.uy + root.barStroke
    radius: 15 * Math.min(root.ux, root.uy) + root.barStroke / 2
    color: "transparent"
    border.width: root.barStroke
    border.color: root.color
    antialiasing: true
  }

  Rectangle {
    x: root.ox + 72 * root.ux
    y: root.oy + 126 * root.uy
    width: 112 * root.ux
    height: 14 * root.uy * root.bandBoost
    radius: 7 * Math.min(root.ux, root.uy) * root.bandBoost
    color: root.color
    opacity: 0.6
    antialiasing: true
  }

  Rectangle {
    x: root.ox + 88 * root.ux
    y: root.oy + 150 * root.uy
    width: 80 * root.ux
    height: 12 * root.uy * root.bandBoost
    radius: 6 * Math.min(root.ux, root.uy) * root.bandBoost
    color: root.color
    opacity: 0.35
    antialiasing: true
  }

  Rectangle {
    x: root.ox + 104 * root.ux
    y: root.oy + 172 * root.uy
    width: 48 * root.ux
    height: 10 * root.uy * root.bandBoost
    radius: 5 * Math.min(root.ux, root.uy) * root.bandBoost
    color: root.color
    opacity: 0.18
    antialiasing: true
  }
}
