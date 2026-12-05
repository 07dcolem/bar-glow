.pragma library

// Panel copy for missing optional tools. Presence is decided by the caller.
var MAGICK_MISSING = "ImageMagick isn't installed, so wallpaper colors can't be read. Install the imagemagick package."
var SUNSET_MISSING = "Night light needs hyprsunset. Install the hyprsunset package."
var SAMPLE_FAIL = "Couldn't read the wallpaper"

function knownMissing(checked, present) {
  return checked === true && present !== true
}

// Sample-note slot. Either sampling toggle shows the package sentence here,
// including before a sample runs. Auto contrast also has its own row.
function wallpaperSectionNote(followWallpaper, autoContrast, magickMissing, sampleNote) {
  if (magickMissing && (followWallpaper === true || autoContrast === true)) return MAGICK_MISSING
  return String(sampleNote || "")
}

function contrastSectionNote(autoContrast, magickMissing) {
  if (autoContrast === true && magickMissing) return MAGICK_MISSING
  return ""
}

function nightSectionNote(nightLight, hyprsunsetMissing) {
  if (nightLight === true && hyprsunsetMissing) return SUNSET_MISSING
  return ""
}

// Missing magick replaces the generic sample failure. Every other failure stays generic.
function sampleFailureNote(magickPresent) {
  return magickPresent === true ? SAMPLE_FAIL : MAGICK_MISSING
}
