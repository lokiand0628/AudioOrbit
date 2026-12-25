# AudioOrbit

[简体中文](README.md)

AudioOrbit is a macOS menu-bar utility that routes each application's audio to the output device mapped to the display containing its window. Several applications can play through different physical outputs at the same time without changing the system default output.

This repository is based on [snowzjx/AudioOrbit](https://github.com/snowzjx/AudioOrbit) 0.5.5 with the following changes.

## What this fork changes

### 1. Multi-window playback anchoring (core fix)

Previously only Safari and WebKit helper processes could anchor playback to a window via the renderer PID. Helium/Chromium, Electron apps, Firefox and native multi-window apps never adopted a window anchor and fell back to the focused window on every refresh.

**Scenario:** a Bilibili video plays in a Helium window on an external LG display while another Helium window is open on the MacBook display. Clicking the MacBook Helium window used to steal focus and move the audio to the built-in speakers. Now the route stays on the LG display while the playing window keeps its audio; dragging the playing window to another display still moves the audio with it.

**Implementation:**

- Every application adopts a playback-window anchor when playback starts, not only Safari/helper routes.
- Safari keeps renderer-PID tracking for tab teardown and full-screen transitions.
- Non-Safari windows prefer the unique Core Graphics window number as a stable identifier, avoiding duplicated AX identifiers such as `_NS:31`.
- A genuinely new playback session re-seeds the anchor; a vanished anchor window is released and re-selected on the next pass.
- Window titles that report active playback (for example Helium/Chromium’s localized “Playing audio” marker and `🔊`) are authoritative: an old anchor on another window of the same app is replaced by the window actually playing, while manual “Follow Focused Window” pins still win.
- Long silence releases the window anchor so playback resuming in another window re-seeds there.
- Ad-hoc signing now uses a stable designated requirement (`identifier` + `AudioOrbitLocalDevelopmentIdentity`) so future updates keep the granted Accessibility permission.
- Right-click → “Follow Focused Window” is available for all automatic routes.

Note: routing remains per application process, so one application still uses one output at a time.

### 2. Simplified Chinese localization

The UI follows the system language (Simplified Chinese / English). 195 localization keys cover the popover, onboarding, all five settings tabs, menu-bar context menu, notifications, errors and permission prompts. `InfoPlist.xcstrings` localizes the system permission descriptions.

### 3. ZQuant Workbench visual language

Replaces the Liquid Glass look with the `zquant-workbench-design` token system: white/inset surfaces, 1px hairlines, compact 11.5/12/13/14/18/24 type scale, a single `#0878d1` action accent, 20/26/32pt control heights, 8/12/16pt spacing, overlay-only shadows and dark-mode tokens.

### 4. Standalone distribution

Sparkle, the upstream appcast URL and EdDSA public key are removed so an upstream update can never overwrite this fork. Updates are distributed through this repository's GitHub Releases; the menu bar exposes a “GitHub Releases…” item and the About tab links to releases.

## Relationship to upstream

- Based on `snowzjx/AudioOrbit` v0.5.5 (build 29); version `0.6.1 (31)`.
- The Bundle ID stays `me.snowzjx.AudioOrbit` to keep existing configuration and display mappings.
- Builds are ad-hoc signed, not notarized (no Developer ID certificate). Right-click → Open on first launch if Gatekeeper blocks it.
- Because the signature identity differs from upstream, permissions must be re-granted after switching: remove the old AudioOrbit entry from System Settings → Privacy & Security → Accessibility, add `/Applications/AudioOrbit.app` again and enable it; allow Screen & System Audio Recording on the first route; then enable Follow Window in the menu-bar popover. If the UI still reports missing permission, reopen the app or press Recheck in Settings.

## Install

1. Download the latest `AudioOrbit-macOS.zip` from [GitHub Releases](https://github.com/lokiand0628/AudioOrbit/releases) and verify it against the `.sha256` file.
2. Move `AudioOrbit.app` to Applications.
3. Grant Accessibility and System Audio Recording permissions as above.
4. Map each display to its audio output in Settings → Displays.
5. Enable AudioOrbit from the menu bar and start playback.

Requires macOS 14.2 or later.

## Build and test

Requires Xcode 27.

```sh
python3 -m unittest discover -s tools/e2e/tests -v

TEST_INFO_PLIST="$TMPDIR/AudioOrbit-TestHost-Info.plist"
cp Config/Info.plist "$TEST_INFO_PLIST"
plutil -replace LSMultipleInstancesProhibited -bool NO "$TEST_INFO_PLIST"
xcodebuild \
  -project AudioOrbit.xcodeproj \
  -scheme AudioOrbit \
  -configuration Debug \
  -destination 'platform=macOS' \
  INFOPLIST_FILE="$TEST_INFO_PLIST" \
  test

./scripts/build-release.sh
```

CI (`.github/workflows/ci.yml`) runs tests and uploads the `AudioOrbit-macOS` artifact on every push/PR; `v*` tags publish a GitHub Release after tests pass.

## Documentation

- [简体中文 README](README.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Product specification](PROJECT_SPEC.md)
- [Automated display-following test design](docs/AUTOMATED_TESTING.md)
- [Changelog](CHANGELOG.md)

## Credits

Original AudioOrbit by Junxue Zhang (snowzjx). Fork maintained by lokiand0628.
