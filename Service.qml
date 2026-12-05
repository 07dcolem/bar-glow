import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "Settings.js" as Settings
import "ToolNotes.js" as ToolNotes

// Full-width glow behind the stock Omarchy bar. Not a bar replacement.
// The published barConfig is the bar object only, so plugins[] is read from
// the user shell.json. findEntry lets the bar layout win when the chip is
// present. Glyph color is applied here, including when the chip is hidden.
Item {
  id: root

  property var shell: null
  property var manifest: null
  property string omarchyPath: ""

  readonly property string pluginId: (manifest && manifest.id) ? String(manifest.id) : "bar-glow"
  readonly property color white: Qt.rgba(1, 1, 1, 1)

  readonly property var bar: shell && shell.bar ? shell.bar : null

  // The panel pushes the new snapshot here in the same click. A shell.json
  // write can reload a stale copy and bounce barConfig; this override stays
  // until that published config catches up.
  property var liveOverride: null
  property bool userShellReady: false
  property var userShellConfig: null

  // barConfig is only the bar object, so a chip-less entry in plugins[] is
  // invisible there. Once shell.json has loaded, it is the only source:
  // findEntry lets the bar layout win when the chip is present.
  readonly property string shellConfigPath: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
  readonly property var configSource: {
    if (userShellReady && userShellConfig) return userShellConfig
    var barPart = shell && shell.barConfig ? shell.barConfig : null
    return barPart ? { bar: barPart, plugins: [] } : null
  }
  readonly property var configEntry: Settings.findEntry(configSource, pluginId)
  readonly property bool glyphsReady: userShellReady
    || (configEntry && String(configEntry.id || "") === pluginId)
  readonly property var pluginEntry: liveOverride ? liveOverride : configEntry
  readonly property var liveSettings: Settings.snapshot(pluginEntry)

  property real sampledLuma: -1
  property int sunsetKelvin: 0
  property bool sampleBusy: false
  property string sampleNote: ""
  property bool magickChecked: false
  property bool magickPresent: false
  property bool hyprsunsetChecked: false
  property bool hyprsunsetPresent: false
  property bool sampleAfterMagick: false
  property bool sampleAfterMagickApply: false
  property string sampleAfterMagickScreen: ""
  property string lastWallpaperPath: ""
  property bool sampleApply: false
  property bool sampleQueued: false
  property bool sampleApplyQueued: false
  property int sampleGeneration: 0
  property string sampleScreenName: ""
  property bool watchReady: false
  property bool followWasOn: false
  property bool contrastWasOn: false
  property bool nightWasOn: false
  property bool flourishArmed: false
  property bool bandReady: false

  readonly property string backgroundLink: Quickshell.env("HOME") + "/.local/state/omarchy/current/background"
  readonly property bool colorAnimated: bandReady && (followTheme || flourishArmed)

  signal settingsPushed(string json)

  function applyLive(entry) {
    liveOverride = Settings.snapshot(entry)
  }

  function ingestShellText(raw) {
    var parsed = null
    var text = String(raw || "")
    if (text.length > 2000000) {
      userShellConfig = null
      userShellReady = true
      return
    }
    try {
      parsed = JSON.parse(text)
    } catch (e) {
      parsed = null
    }
    userShellConfig = (parsed && typeof parsed === "object") ? parsed : null
    userShellReady = true
  }

  onConfigEntryChanged: {
    if (!liveOverride) return
    if (JSON.stringify(Settings.snapshot(configEntry)) === JSON.stringify(liveOverride))
      liveOverride = null
  }

  // Third-party widgets must not assign Commons.Color.bar.text: that breaks the theme
  // binding until the shell restarts. Copy shellValues and set "bar.text".
  // One owner, so the chip and this service cannot write the same override.
  property bool applyingGlyphs: false
  property bool releasingGlyphs: false
  property bool holdingBarText: false
  property string savedBarText: ""
  property string appliedGlyphHex: ""

  function forcedGlyphHex() {
    var snap = liveSettings
    if (!snap.enabled) return ""
    if (snap.autoContrast && sampledLuma >= 0)
      return Settings.contrastInkFromLuma(sampledLuma)
    if (!snap.forceWhite) return ""
    if (snap.followTheme || String(snap.contentColor) === "theme")
      return Settings.colorToHex(Commons.Color.foreground)
    return Settings.normalizeHex(snap.contentColor) || "#ffffff"
  }

  function sameColor(a, b) {
    var left = Settings.normalizeHex(a)
    var right = Settings.normalizeHex(b)
    if (left && right) return left === right
    return String(a || "") === String(b || "")
  }

  function copyShellValues() {
    var src = Commons.Color.shellValues || {}
    var next = {}
    for (var key in src) next[key] = src[key]
    return next
  }

  function restoreBarText() {
    if (!holdingBarText) return
    holdingBarText = false
    var restore = copyShellValues()
    if (savedBarText) restore["bar.text"] = savedBarText
    else delete restore["bar.text"]
    savedBarText = ""
    appliedGlyphHex = ""
    Commons.Color.shellValues = restore
  }

  function applyGlyphs() {
    if (!glyphsReady || applyingGlyphs || releasingGlyphs) return
    applyingGlyphs = true
    var hex = forcedGlyphHex()
    var src = Commons.Color.shellValues || {}
    var current = typeof src["bar.text"] === "string" ? src["bar.text"] : ""
    if (hex) {
      if (!holdingBarText) {
        savedBarText = current
        holdingBarText = true
      } else if (appliedGlyphHex && !sameColor(current, appliedGlyphHex) && !sameColor(current, hex)) {
        // A theme reload replaced bar.text under the override. Keep that
        // value so turning the force off restores the theme, not the old hex.
        savedBarText = current
      }
      appliedGlyphHex = hex
      if (!sameColor(current, hex)) {
        var next = copyShellValues()
        next["bar.text"] = hex
        Commons.Color.shellValues = next
      }
    } else {
      restoreBarText()
    }
    applyingGlyphs = false
  }

  onGlyphsReadyChanged: applyGlyphs()
  onLiveSettingsChanged: syncModes()
  onSampledLumaChanged: applyGlyphs()

  function syncModes() {
    applyGlyphs()
    if (!watchReady) return
    var follow = liveSettings.followWallpaper === true
    var contrast = liveSettings.autoContrast === true
    var night = liveSettings.nightLight === true
    if ((follow && !followWasOn) || (contrast && !contrastWasOn)) {
      if (!magickCheck.running && !sampleBusy) magickChecked = false
    }
    if (follow && !followWasOn) sampleWallpaper(true, "")
    else if (contrast && !contrastWasOn) sampleWallpaper(false, "")
    followWasOn = follow
    contrastWasOn = contrast
    if (night && !nightWasOn) {
      if (!hyprsunsetCheck.running) hyprsunsetChecked = false
      nightProbe.running = false
      refreshNight()
    }
    nightWasOn = night
    if (night && !nightTimer.running) refreshNight()
  }

  function flourish() {
    flourishArmed = true
    flourishTimer.restart()
  }

  function commitValues(values, animate) {
    var entry = Settings.snapshot(liveSettings)
    var key
    for (key in values) entry[key] = values[key]
    entry.id = pluginId
    var snap = Settings.snapshot(entry)
    if (animate) flourish()
    applyLive(snap)
    if (shell && typeof shell.updateEntryInline === "function")
      shell.updateEntryInline(pluginId, snap)
    settingsPushed(JSON.stringify(snap))
  }

  Connections {
    target: Commons.Color
    function onForegroundChanged() { root.applyGlyphs() }
    function onShellValuesChanged() { root.applyGlyphs() }
  }

  Component.onCompleted: Qt.callLater(function() {
    root.bandReady = true
    root.applyGlyphs()
    root.watchReady = true
    root.followWasOn = root.liveSettings.followWallpaper === true
    root.contrastWasOn = root.liveSettings.autoContrast === true
    root.nightWasOn = root.liveSettings.nightLight === true
    if (root.followWasOn) root.sampleWallpaper(true, "")
    else if (root.contrastWasOn) root.sampleWallpaper(false, "")
    if (root.nightWasOn) root.refreshNight()
  })
  Component.onDestruction: {
    releasingGlyphs = true
    restoreBarText()
    readlinkProc.running = false
    identifyProc.running = false
    averageProc.running = false
    watchLink.running = false
    nightProbe.running = false
    magickCheck.running = false
    hyprsunsetCheck.running = false
  }

  FileView {
    id: shellConfigFile
    path: root.shellConfigPath
    watchChanges: true
    atomicWrites: true
    printErrors: true
    onLoaded: root.ingestShellText(text())
    onLoadFailed: function(error) { root.ingestShellText("") }
    onFileChanged: reload()
  }

  function setting(name, fallback) {
    return Settings.readKey(root.pluginEntry, name, fallback)
  }

  function boolSetting(name, fallback) {
    return Settings.boolValue(setting(name, fallback), fallback)
  }

  function normalizePosition(value) {
    var edge = String(value || "top").toLowerCase()
    if (edge === "bottom" || edge === "left" || edge === "right") return edge
    return "top"
  }

  function parseColor(value, fallback) {
    var text = String(value || "").replace(/^\s+|\s+$/g, "")
    if (!text) return fallback
    if (text === "black") return Qt.rgba(0, 0, 0, 1)
    if (text === "white") return Qt.rgba(1, 1, 1, 1)

    var rgba = text.match(/^rgba?\(\s*([0-9.]+)\s*,\s*([0-9.]+)\s*,\s*([0-9.]+)(?:\s*[,\s]\s*([0-9.]+))?\s*\)$/i)
    if (rgba) {
      var r = Number(rgba[1]), g = Number(rgba[2]), b = Number(rgba[3])
      var a = rgba[4] !== undefined ? Number(rgba[4]) : 1
      if (!isFinite(r) || !isFinite(g) || !isFinite(b) || !isFinite(a)) return fallback
      if (r > 1 || g > 1 || b > 1) { r /= 255; g /= 255; b /= 255 }
      return Qt.rgba(r, g, b, a)
    }

    try {
      var parsed = Qt.color(text)
      if (parsed) return parsed
    } catch (e) {
    }
    return fallback
  }

  function colorHex(value) {
    if (!value) return "#000000"
    var c = value
    if (typeof c === "string") c = Qt.color(c)
    if (!c) return "#000000"
    function hexChannel(channel) {
      var s = Math.round(Util.clamp(channel, 0, 1) * 255).toString(16)
      return s.length < 2 ? "0" + s : s
    }
    return "#" + hexChannel(c.r) + hexChannel(c.g) + hexChannel(c.b)
  }

  readonly property bool settingsEnabled: liveSettings.enabled
  readonly property bool forceWhite: liveSettings.forceWhite
  readonly property bool followTheme: liveSettings.followTheme
    || String(liveSettings.color) === "theme"
    || String(liveSettings.contentColor) === "theme"
  readonly property int glowSize: liveSettings.size
  readonly property color parsedGlow: parseColor(liveSettings.color, Qt.rgba(0, 0, 0, 1))
  readonly property color storedGlow: followTheme
    ? Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 1)
    : Qt.rgba(parsedGlow.r, parsedGlow.g, parsedGlow.b, 1)
  readonly property color glowBase: {
    var hex = Settings.applyKelvin(Settings.colorToHex(storedGlow), liveSettings.nightLight ? sunsetKelvin : 0)
    var rgb = Settings.parseHexRgb(hex) || { r: storedGlow.r, g: storedGlow.g, b: storedGlow.b }
    return Qt.rgba(rgb.r, rgb.g, rgb.b, 1)
  }
  readonly property color contentColor: {
    if (liveSettings.autoContrast && sampledLuma >= 0) {
      var ink = Settings.parseHexRgb(Settings.contrastInkFromLuma(sampledLuma))
      if (ink) return Qt.rgba(ink.r, ink.g, ink.b, 1)
    }
    return followTheme ? Commons.Color.foreground : parseColor(liveSettings.contentColor, white)
  }
  readonly property real peakOpacity: Settings.effectiveOpacity(
    liveSettings.opacity, sampledLuma, liveSettings.autoContrast === true, sampledLuma >= 0)

  readonly property string configPosition: {
    if (bar && bar.position) return normalizePosition(bar.position)
    var barConfig = shell && shell.barConfig
    if (barConfig && barConfig.position) return normalizePosition(barConfig.position)
    return "top"
  }

  readonly property bool vertical: configPosition === "left" || configPosition === "right"
  readonly property int liveBarSize: {
    if (bar && bar.barSize > 0) return bar.barSize
    return vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal
  }

  readonly property bool barHidden: bar && bar.barHidden === true

  // The injected bar object is position, size, and barHidden only. It does
  // not carry clear or glassy. shell.json is the live source: the bar writes
  // bar.background there, and this FileView reloads on that write. "none" is
  // clear. Older files say transparent instead. Glassy is not clear.
  readonly property string barBackgroundName: {
    var source = null
    if (userShellReady && userShellConfig && userShellConfig.bar) source = userShellConfig.bar
    else if (shell && shell.barConfig) source = shell.barConfig
    if (!source) return ""
    var look = String(source.background || "")
    if (look === "none" || look === "glassy" || look === "opaque") return look
    if (source.transparent === true) return "none"
    return ""
  }
  readonly property bool barClear: barBackgroundName === "none"
  readonly property bool hideInClear: liveSettings.hideInClear === true

  readonly property bool glowShown: settingsEnabled && !barHidden
    && !(hideInClear && barClear)
    && liveBarSize > 0 && peakOpacity > 0

  function callPanel(method) {
    if (!shell) return false
    if (method === "open" && typeof shell.summon === "function")
      return shell.summon(pluginId, "") === true
    if (method === "close" && typeof shell.hide === "function")
      return shell.hide(pluginId) === true
    if (method === "toggle" && typeof shell.toggle === "function")
      return shell.toggle(pluginId, "") === true
    return false
  }

  IpcHandler {
    target: "bar-glow"

    function status(): string {
      return JSON.stringify({
        id: root.pluginId,
        enabled: root.settingsEnabled,
        shown: root.glowShown,
        hideInClear: root.hideInClear,
        barClear: root.barClear,
        followTheme: root.followTheme,
        forceWhite: root.forceWhite,
        glow: root.colorHex(root.glowBase),
        position: root.configPosition,
        barHidden: root.barHidden,
        barSize: root.liveBarSize,
        size: root.glowSize,
        opacity: root.peakOpacity,
        content: root.colorHex(root.contentColor),
        followWallpaper: root.liveSettings.followWallpaper === true,
        autoContrast: root.liveSettings.autoContrast === true,
        nightLight: root.liveSettings.nightLight === true,
        tintChip: root.liveSettings.tintChip === true,
        sampledLuma: root.sampledLuma,
        sunsetKelvin: root.sunsetKelvin,
        sampleNote: root.sampleNote,
        barText: Commons.Color.bar ? root.colorHex(Commons.Color.bar.text) : "",
        namespace: "omarchy-bar-glow"
      })
    }

    function open(): void { root.callPanel("open") }
    function close(): void { root.callPanel("close") }
    function show(): void { root.callPanel("open") }
    function hide(): void { root.callPanel("close") }
    function toggle(): void { root.callPanel("toggle") }
  }

  function acceptPath(value) {
    var text = String(value || "").replace(/[\r\n\0]/g, "")
    if (!text || text.length > 4096 || text.charAt(0) !== "/") return ""
    return text
  }

  function filePath(url) {
    var text = String(url || "")
    if (text.indexOf("file://") !== 0) return ""
    try {
      return decodeURIComponent(text.substring(7))
    } catch (e) {
      return ""
    }
  }

  // sample-still.py opens the path, admits one bounded still, and execs
  // magick on that copy. @still is the only image operand.
  function stillCommand(path, magickArgs) {
    var helper = filePath(Qt.resolvedUrl("sample-still.py"))
    if (!helper || !path || !magickArgs || !magickArgs.length) return []
    return ["/usr/bin/python3", "-I", "-S", helper, "--", path].concat(magickArgs)
  }

  function screenSize(name) {
    var screens = Quickshell.screens
    var chosen = null
    var wanted = String(name || "")
    if (!wanted) {
      var monitor = Hyprland.focusedMonitor
      wanted = monitor ? String(monitor.name || "") : ""
    }
    for (var i = 0; i < screens.length; i++) {
      var screen = screens[i]
      if (!screen) continue
      if (!chosen) chosen = screen
      if (wanted && String(screen.name || "") === wanted) {
        chosen = screen
        break
      }
    }
    if (!chosen) return null
    var w = Number(chosen.width || 0)
    var h = Number(chosen.height || 0)
    if (w < 2 || h < 2) return null
    return { width: w, height: h }
  }

  function sampleWallpaper(applyColors, screenName) {
    if (!magickChecked || !magickPresent) {
      beginSample(applyColors === true, String(screenName || ""))
      return
    }
    if (readlinkProc.running || identifyProc.running || averageProc.running) {
      sampleQueued = true
      if (applyColors) sampleApplyQueued = true
      return
    }
    beginSample(applyColors === true, String(screenName || ""))
  }

  // test -x does not run magick. A missing binary never reaches ImageMagick,
  // and the saved colors stay where they are.
  function noteMagickMissing() {
    sampleWatchdog.stop()
    sampleBusy = false
    sampleStage = ""
    sampleQueued = false
    sampleApplyQueued = false
    sampleAfterMagick = false
    sampleAfterMagickApply = false
    sampleAfterMagickScreen = ""
    readlinkProc.running = false
    identifyProc.running = false
    averageProc.running = false
    sampleNote = ToolNotes.MAGICK_MISSING
  }

  function finishMagickCheck(present) {
    magickChecked = true
    magickPresent = present === true
    if (!sampleAfterMagick) {
      if (!magickPresent && (liveSettings.followWallpaper === true || liveSettings.autoContrast === true))
        sampleNote = ToolNotes.MAGICK_MISSING
      return
    }
    var apply = sampleAfterMagickApply
    var screen = sampleAfterMagickScreen
    sampleAfterMagick = false
    sampleAfterMagickApply = false
    sampleAfterMagickScreen = ""
    sampleWallpaper(apply, screen)
  }

  function beginSample(applyColors, screenName) {
    if (!magickChecked || !magickPresent) {
      sampleAfterMagick = true
      if (applyColors) sampleAfterMagickApply = true
      sampleAfterMagickScreen = String(screenName || "")
      if (!magickChecked) {
        if (!magickCheck.running) magickCheck.running = true
        return
      }
      noteMagickMissing()
      return
    }
    sampleGeneration += 1
    sampleApply = applyColors
    sampleScreenName = screenName
    sampleQueued = false
    sampleApplyQueued = false
    sampleStage = "link"
    linkBuf = ""
    identifyBuf = ""
    averageBuf = ""
    sampleBusy = true
    sampleNote = ""
    sampleWatchdog.restart()
    readlinkProc.running = true
  }

  function finishSample(ok, note) {
    sampleWatchdog.stop()
    sampleBusy = false
    sampleStage = ""
    if (ok) sampleNote = ""
    else if (magickChecked && !magickPresent) sampleNote = ToolNotes.MAGICK_MISSING
    else sampleNote = note || ToolNotes.SAMPLE_FAIL
    if (!sampleQueued) return
    var apply = sampleApplyQueued
    var screen = sampleScreenName
    sampleQueued = false
    sampleApplyQueued = false
    sampleWallpaper(apply, screen)
  }

  function failSample(note) {
    if (!sampleBusy) return
    console.warn("bar-glow: wallpaper sample failed at", sampleStage || "idle")
    sampleBusy = false
    sampleStage = ""
    readlinkProc.running = false
    identifyProc.running = false
    averageProc.running = false
    finishSample(false, note)
  }

  function wallpaperChanged() {
    if (!watchReady) return
    if (liveSettings.followWallpaper) sampleWallpaper(true, "")
    else if (liveSettings.autoContrast) sampleWallpaper(false, "")
  }

  function sampleLimitArgs() {
    var edge = String(sampleMaxEdge)
    return [
      "-limit", "memory", "64MiB",
      "-limit", "map", "128MiB",
      "-limit", "disk", sampleDiskLimit,
      "-limit", "time", "2",
      "-limit", "width", edge,
      "-limit", "height", edge,
      "-limit", "listlength", "2"
    ]
  }

  function consumeLink(raw) {
    if (!sampleBusy || sampleStage !== "link") return
    var path = acceptPath(String(raw || "").trim())
    if (!path) {
      failSample(ToolNotes.SAMPLE_FAIL)
      return
    }
    var size = screenSize(sampleScreenName)
    if (!size) {
      failSample(ToolNotes.SAMPLE_FAIL)
      return
    }
    lastWallpaperPath = path
    identifyScreenW = size.width
    identifyScreenH = size.height
    sampleStage = "identify"
    // `identify` has to be the subcommand. `magick -quiet identify` treats
    // "identify" as an image filename and fails to read the wallpaper.
    // Limits sit after the subcommand. listlength 2 refuses a second frame.
    // The helper refuses a video before magick starts.
    identifyProc.running = false
    var identifyCommand = stillCommand(path, ["/usr/bin/magick", "identify"].concat(sampleLimitArgs(), [
      "-quiet", "-format", "%w %h", "@still"
    ]))
    if (!identifyCommand.length) {
      failSample(ToolNotes.SAMPLE_FAIL)
      return
    }
    identifyProc.command = identifyCommand
    Qt.callLater(function() {
      if (root.sampleStage === "identify") identifyProc.running = true
    })
  }

  function consumeSize(raw) {
    if (!sampleBusy || sampleStage !== "identify") return
    var text = String(raw || "")
    if (text.length > 80) text = text.substring(0, 80)
    var parts = text.trim().split(/\s+/)
    var imgW = parts.length === 2 ? parseInt(parts[0], 10) : 0
    var imgH = parts.length === 2 ? parseInt(parts[1], 10) : 0
    // A second frame, or an edge past the decoder cap, never reaches the average.
    if (!imgW || !imgH || imgW > sampleMaxEdge || imgH > sampleMaxEdge) {
      failSample(ToolNotes.SAMPLE_FAIL)
      return
    }
    var crop = Settings.cropRect(imgW, imgH, identifyScreenW, identifyScreenH, configPosition, liveBarSize)
    if (!crop) {
      failSample(ToolNotes.SAMPLE_FAIL)
      return
    }
    var geom = String(crop.w) + "x" + String(crop.h) + "+" + String(crop.x) + "+" + String(crop.y)
    sampleStage = "average"
    averageProc.running = false
    var averageCommand = stillCommand(lastWallpaperPath, ["/usr/bin/magick"].concat(sampleLimitArgs(), [
      "-quiet", "@still",
      "-crop", geom, "+repage", "-resize", "1x1!",
      "-format", "%[fx:int(r*255+0.5)],%[fx:int(g*255+0.5)],%[fx:int(b*255+0.5)]",
      "info:"
    ]))
    if (!averageCommand.length) {
      failSample(ToolNotes.SAMPLE_FAIL)
      return
    }
    averageProc.command = averageCommand
    Qt.callLater(function() {
      if (root.sampleStage === "average") averageProc.running = true
    })
  }

  function consumeAverage(raw) {
    if (!sampleBusy || sampleStage !== "average") return
    var text = String(raw || "")
    if (text.length > 80) text = text.substring(0, 80)
    var match = text.match(/(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})/)
    if (!match) {
      failSample(ToolNotes.SAMPLE_FAIL)
      return
    }
    var r = Number(match[1])
    var g = Number(match[2])
    var b = Number(match[3])
    var hex = Settings.colorToHex({ r: r / 255, g: g / 255, b: b / 255 })
    sampledLuma = Settings.relativeLuminance(r / 255, g / 255, b / 255)
    var apply = sampleApply
    if (apply) {
      commitValues({
        followTheme: false,
        forceWhite: true,
        color: hex,
        contentColor: Settings.contrastInk(hex)
      }, true)
    }
    finishSample(true, "")
  }

  function refreshNight() {
    if (liveSettings.nightLight !== true) return
    if (!hyprsunsetChecked) {
      if (!hyprsunsetCheck.running) hyprsunsetCheck.running = true
      return
    }
    if (!hyprsunsetPresent) {
      sunsetKelvin = 0
      return
    }
    if (!nightProbe.running) nightProbe.running = true
  }

  function finishSunsetCheck(present) {
    hyprsunsetChecked = true
    hyprsunsetPresent = present === true
    if (!hyprsunsetPresent) {
      sunsetKelvin = 0
      return
    }
    if (liveSettings.nightLight === true && !nightProbe.running)
      nightProbe.running = true
  }

  function pushLink(chunk) {
    var next = linkBuf + String(chunk || "")
    if (next.length > 4096) {
      linkBuf = ""
      failSample(ToolNotes.SAMPLE_FAIL)
      readlinkProc.running = false
      return
    }
    linkBuf = next
  }

  function pushIdentify(chunk) {
    var next = identifyBuf + String(chunk || "")
    if (next.length > 64) {
      identifyBuf = ""
      failSample(ToolNotes.SAMPLE_FAIL)
      identifyProc.running = false
      return
    }
    identifyBuf = next
  }

  function pushAverage(chunk) {
    var next = averageBuf + String(chunk || "")
    if (next.length > 32) {
      averageBuf = ""
      failSample(ToolNotes.SAMPLE_FAIL)
      averageProc.running = false
      return
    }
    averageBuf = next
  }

  function pushWatch(chunk) {
    var next = watchBuf + String(chunk || "")
    if (next.length > 4096) {
      watchBuf = ""
      watchLink.running = false
      return
    }
    watchBuf = next
  }

  function pushNight(chunk) {
    var next = nightBuf + String(chunk || "")
    if (next.length > 64) {
      nightBuf = ""
      nightProbe.running = false
      return
    }
    nightBuf = next
  }

  // One scene. ImageMagick 7.1 treats listlength as exclusive, and it
  // rejects the resource name "list". Disk 0 refuses the pixel cache.
  readonly property int sampleMaxEdge: 16384
  readonly property string sampleDiskLimit: "512MiB"

  property string sampleStage: ""
  property string linkBuf: ""
  property string identifyBuf: ""
  property string averageBuf: ""
  property string watchBuf: ""
  property string nightBuf: ""
  property real identifyScreenW: 0
  property real identifyScreenH: 0

  Timer {
    id: flourishTimer
    interval: 460
    onTriggered: root.flourishArmed = false
  }

  Timer {
    id: sampleWatchdog
    interval: 4000
    onTriggered: root.failSample(ToolNotes.SAMPLE_FAIL)
  }

  Timer {
    id: nightTimer
    interval: 20000
    repeat: true
    running: root.liveSettings.nightLight === true
    onTriggered: root.refreshNight()
  }

  Timer {
    id: wallpaperPoll
    interval: 3000
    repeat: true
    running: root.watchReady && (root.liveSettings.followWallpaper === true || root.liveSettings.autoContrast === true)
    onTriggered: if (!watchLink.running && !root.sampleBusy) watchLink.running = true
  }

  Process {
    id: readlinkProc
    command: ["/usr/bin/readlink", "-f", root.backgroundLink]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { root.pushLink(chunk) }
    }
    onExited: function(code) {
      var text = root.linkBuf
      root.linkBuf = ""
      if (root.sampleStage !== "link") return
      if (code !== 0) {
        root.failSample(ToolNotes.SAMPLE_FAIL)
        return
      }
      root.consumeLink(text)
    }
  }

  Process {
    id: identifyProc
    command: ["/usr/bin/magick", "-version"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { root.pushIdentify(chunk) }
    }
    onExited: function(code) {
      var text = root.identifyBuf
      root.identifyBuf = ""
      if (root.sampleStage !== "identify") return
      if (code !== 0) {
        root.failSample(ToolNotes.SAMPLE_FAIL)
        return
      }
      root.consumeSize(text)
    }
  }

  Process {
    id: averageProc
    command: ["/usr/bin/magick", "-version"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { root.pushAverage(chunk) }
    }
    onExited: function(code) {
      var text = root.averageBuf
      root.averageBuf = ""
      if (root.sampleStage !== "average") return
      if (code !== 0) {
        root.failSample(ToolNotes.SAMPLE_FAIL)
        return
      }
      root.consumeAverage(text)
    }
  }

  Process {
    id: watchLink
    command: ["/usr/bin/readlink", "-f", root.backgroundLink]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { root.pushWatch(chunk) }
    }
    onExited: function(code) {
      var text = root.watchBuf
      root.watchBuf = ""
      if (code !== 0) return
      var path = root.acceptPath(String(text || "").trim())
      if (path && path !== root.lastWallpaperPath) root.wallpaperChanged()
    }
  }

  Process {
    id: nightProbe
    command: ["/usr/bin/hyprctl", "hyprsunset", "temperature"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { root.pushNight(chunk) }
    }
    onExited: function(code) {
      var text = root.nightBuf
      root.nightBuf = ""
      if (root.hyprsunsetChecked && !root.hyprsunsetPresent) {
        root.sunsetKelvin = 0
        return
      }
      if (code !== 0) {
        root.sunsetKelvin = 0
        return
      }
      var match = String(text || "").match(/[0-9]+/)
      root.sunsetKelvin = match ? Number(match[0]) : 0
    }
  }

  // Presence only. These do not execute magick or hyprsunset.
  Process {
    id: magickCheck
    command: ["/usr/bin/test", "-x", "/usr/bin/magick"]
    onExited: function(code) { root.finishMagickCheck(code === 0) }
  }

  Process {
    id: hyprsunsetCheck
    command: ["/usr/bin/test", "-x", "/usr/bin/hyprsunset"]
    onExited: function(code) { root.finishSunsetCheck(code === 0) }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      PanelWindow {
        id: glowWindow

        required property var modelData

        screen: modelData
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        surfaceFormat.opaque: false

        readonly property string edge: root.configPosition
        readonly property bool edgeVertical: edge === "left" || edge === "right"
        readonly property int barPx: root.liveBarSize
        readonly property int bloomPx: root.glowSize
        readonly property int span: barPx + bloomPx

        // Hyprland 0.57 moves a mapped layer with its monitor. The old
        // qs.Ui.ScreenMoveRemap unmapped this window on every move, and
        // that type is gone, so naming it stopped the service from loading.
        visible: root.glowShown && span > 0
        implicitWidth: edgeVertical ? span : 0
        implicitHeight: edgeVertical ? 0 : span

        anchors {
          top: edge === "top" || edgeVertical
          bottom: edge === "bottom" || edgeVertical
          left: edge === "left" || !edgeVertical
          right: edge === "right" || !edgeVertical
        }

        // Bottom sits above the wallpaper and below the Top bar, so the wash
        // shows through the transparent bar without covering widgets.
        WlrLayershell.namespace: "omarchy-bar-glow"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {}

        GlowBand {
          anchors.fill: parent
          edge: glowWindow.edge
          barSpan: glowWindow.barPx
          glowSize: glowWindow.bloomPx
          base: root.glowBase
          peak: root.peakOpacity
          animateColor: root.colorAnimated
          opacity: root.glowShown ? 1 : 0
          Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
      }
    }
  }
}
