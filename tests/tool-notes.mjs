import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { dirname, join } from "node:path"
import test from "node:test"
import { fileURLToPath } from "node:url"
import { runInNewContext } from "node:vm"

const root = join(dirname(fileURLToPath(import.meta.url)), "..")
const source = readFileSync(join(root, "ToolNotes.js"), "utf8").replace(/^\.pragma library\s*/, "")
const sandbox = {}
runInNewContext(source + `
this.api = {
  MAGICK_MISSING,
  SUNSET_MISSING,
  SAMPLE_FAIL,
  knownMissing,
  wallpaperSectionNote,
  contrastSectionNote,
  nightSectionNote,
  sampleFailureNote
}
`, sandbox)
const api = sandbox.api

const MAGICK = "ImageMagick isn't installed, so wallpaper colors can't be read. Install the imagemagick package."
const SUNSET = "Night light needs hyprsunset. Install the hyprsunset package."
const GENERIC = "Couldn't read the wallpaper"

test("exact warning strings", () => {
  assert.equal(api.MAGICK_MISSING, MAGICK)
  assert.equal(api.SUNSET_MISSING, SUNSET)
  assert.equal(api.SAMPLE_FAIL, GENERIC)
})

test("knownMissing waits until the presence check has finished", () => {
  assert.equal(api.knownMissing(false, false), false)
  assert.equal(api.knownMissing(false, true), false)
  assert.equal(api.knownMissing(true, true), false)
  assert.equal(api.knownMissing(true, false), true)
})

test("follow wallpaper shows the package sentence before a sample fails", () => {
  assert.equal(api.wallpaperSectionNote(true, false, true, ""), MAGICK)
  assert.equal(api.contrastSectionNote(false, true), "")
})

test("auto contrast alone shows the package sentence, not only under follow", () => {
  assert.equal(api.wallpaperSectionNote(false, true, true, ""), MAGICK)
  assert.equal(api.contrastSectionNote(true, true), MAGICK)
})

test("either sampling toggle shows the package sentence", () => {
  assert.equal(api.wallpaperSectionNote(true, true, true, ""), MAGICK)
  assert.equal(api.contrastSectionNote(true, true), MAGICK)
})

test("other sample failures keep the generic sentence", () => {
  assert.equal(api.sampleFailureNote(true), GENERIC)
  assert.equal(api.sampleFailureNote(false), MAGICK)
  assert.equal(api.wallpaperSectionNote(true, true, false, GENERIC), GENERIC)
  assert.equal(api.contrastSectionNote(true, false), "")
  assert.equal(api.wallpaperSectionNote(false, false, false, GENERIC), GENERIC)
})

test("a manual sample names imagemagick when no sampling toggle is on", () => {
  assert.equal(api.wallpaperSectionNote(false, false, true, MAGICK), MAGICK)
  assert.equal(api.contrastSectionNote(false, true), "")
})

test("night light names hyprsunset only while that toggle is on", () => {
  assert.equal(api.nightSectionNote(true, true), SUNSET)
  assert.equal(api.nightSectionNote(false, true), "")
  assert.equal(api.nightSectionNote(true, false), "")
})

test("panel wires the captions and the service checks pinned paths", () => {
  const panel = readFileSync(join(root, "GlowPanel.qml"), "utf8")
  const service = readFileSync(join(root, "Service.qml"), "utf8")
  const contrastLabel = panel.indexOf('label: "Auto contrast"')
  const contrastCaption = panel.indexOf("panel.contrastCaption")
  const warm = panel.indexOf('label: "Warm with night light"')
  const nightCaption = panel.indexOf("panel.nightCaption")
  const tint = panel.indexOf('label: "Tint the bar icon"')
  assert.ok(contrastLabel !== -1 && contrastCaption > contrastLabel && contrastCaption < warm)
  assert.ok(warm !== -1 && nightCaption > warm && nightCaption < tint)
  assert.match(panel, /textFormat: Text\.PlainText/)
  assert.match(service, /\/usr\/bin\/test", "-x", "\/usr\/bin\/magick"/)
  assert.match(service, /\/usr\/bin\/test", "-x", "\/usr\/bin\/hyprsunset"/)
  assert.doesNotMatch(service, /bash", "-c"|sh", "-c"/)
})
