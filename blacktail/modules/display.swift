import AppKit

// Include scaled HiDPI modes even when a low-resolution mode has the same size.
func matches(_ mode: CGDisplayMode) -> Bool {
    mode.width == 2560 && mode.height == 1440 &&
    mode.pixelWidth == 5120 && mode.pixelHeight == 2880 &&
    abs(mode.refreshRate - 60) < 0.1
}

for screen in NSScreen.screens where screen.localizedName == "HP Z27" {
    guard let id = screen.deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID,
          CGDisplayIsInMirrorSet(id) == 0 else { continue }
    if let current = CGDisplayCopyDisplayMode(id), matches(current) { continue }

    let options = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
    guard let modes = CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode],
          let mode = modes.first(where: matches) else {
        print("HP Z27 has no 2560 × 1440 HiDPI mode at 60 Hz. Keeping the current mode.")
        continue
    }
    if CGDisplaySetDisplayMode(id, mode, nil) != .success {
        print("Could not apply the HP Z27 display mode.")
    }
}
