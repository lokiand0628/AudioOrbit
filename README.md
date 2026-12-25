# AudioOrbit

AudioOrbit is a native macOS menu-bar app that sends each application's audio to the output mapped to the display containing its window. Multiple applications can play through different physical outputs simultaneously without changing the system default output.

> **Community fork (`lokiand0628/AudioOrbit`)**
>
> Based on [snowzjx/AudioOrbit](https://github.com/snowzjx/AudioOrbit). This fork focuses on:
>
> - **Multi-window playback anchoring** for Chromium-based browsers such as Helium/Chrome, Electron apps, Firefox and native multi-window apps. Previously only Safari/helper routes kept a playback window anchor; clicking another window of the same app could steal the route and move audio to that display's output. Every application now anchors to the window where playback started, and re-seeds on a genuinely new playback session.
> - **Simplified Chinese localization** (`zh-Hans`, follows the system language) for the popover, onboarding, settings, notifications, permission prompts and AppKit menus.
> - **ZQuant Workbench visual language** adapted from `zquant-workbench-design`: white/inset surfaces, 1px hairlines, compact 11.5/12/13/14/18/24 type scale, `#0878d1` action accent, 20/26/32pt control heights, and no card shadows or glass blur.
> - **Self-contained distribution**: Sparkle auto-update is disabled so this build can never install an upstream binary over the localized UI. Builds are ad-hoc signed and published through this fork's [GitHub Releases](https://github.com/lokiand0628/AudioOrbit/releases). For local development, run the `AudioOrbit CI` workflow and download the `AudioOrbit-macOS` artifact, or `./scripts/build-release.sh`.

## Key features

- Automatic display-to-audio-output routing for multiple applications.
- Stable Safari and helper-process routing, including full-screen transitions, playback-window anchoring, and following a playing tab dragged to another window or display.
- Playback-window anchoring for every application: moving the playing window moves its audio; clicking another window of the same application (including another Helium/Chromium window on a different display) leaves the route with the playing window.
- Simplified Chinese and English UI following the system language.
- Smooth live destination switching with sample-rate conversion and adaptive clock correction.
- Persistent display mappings, remembered routes, and application-level ignore rules.
- Headphone Override sends all managed audio to one selected device and restores display routing when it disconnects.
- Physical-device volume controls when the output exposes a writable Core Audio volume control.
- Optional launch at login from Settings → General.
- Optional notification when an application's audio follows its window to a different output.
- Manual updates through the fork's GitHub Releases page (menu bar → right-click → GitHub Releases…).
- Safe pass-through when permission, capture, or destination failures occur.
- Private by design: audio stays in bounded volatile memory and is never stored, transmitted, transcribed, or analyzed.

## Requirements

- macOS 14.2 or later.
- Accessibility permission for window location and focus.
- System Audio Recording permission when the first route starts.

The bundle identifier remains `me.snowzjx.AudioOrbit` for data continuity with upstream. Community builds are ad-hoc signed so TCC permission entries may need to be removed and re-added after switching from the upstream Developer ID build.

## Use AudioOrbit

1. Download the latest ZIP from this fork's [GitHub Releases](https://github.com/lokiand0628/AudioOrbit/releases), move AudioOrbit to Applications, and open it. Community builds are ad-hoc signed (not notarized): on first launch use **Control-click → Open** if Gatekeeper prompts, and re-grant Accessibility + System Audio Recording permissions because the signature identity differs from the upstream notarized build.
2. Open **Settings → Displays** and map each display to a physical audio output. Choose **Use System Default** to leave a display unmanaged.
3. Grant and recheck Accessibility permission in **Settings → Permissions**.
4. Enable AudioOrbit from the menu-bar popover and start playback.

Moving the selected window to another mapped display moves its audio after a short stable delay. Removing a route permanently ignores that application until **Settings → General → Allow Again** is selected.

Safari media routes stay anchored to the window where playback began, so using another Safari window does not move established audio. Dragging the playing tab into another window — including tearing it off into a new window on another display — follows the audio to the destination window after a short dwell. Pausing and resuming the same video keeps the audio where it was. Safari does not expose reliable public per-tab audio ownership, so simultaneous tabs or background autoplay can remain ambiguous.

## Build and test

Open `AudioOrbit.xcodeproj` and run the **AudioOrbit** scheme with Xcode 27. CI tests and release builds use GitHub's `xcode-27` runner with Xcode 27.0. The fork no longer depends on Sparkle.

```sh
# Local ad-hoc build (Xcode 27)
./scripts/build-release.sh

# Or use GitHub Actions
# push any branch -> CI runs tests and uploads the AudioOrbit-macOS artifact
# push a v* tag    -> additionally creates a GitHub Release with the ZIP + SHA-256
```

```sh
xcodebuild -project AudioOrbit.xcodeproj -scheme AudioOrbit test
```

The app suite contains 77 tests, and the smoke framework has 19 Python checks; both suites are included in GitHub-hosted CI. A separate Safari smoke runner automates display-to-display drags and verifies the actual audio renderer output in software. Its first live A → B → A and silent-window focus run passed. Live smoke tests need a local or dedicated self-hosted Mac with two displays and outputs; see [setup, commands, and CI coverage](tools/e2e/README.md).

## Documentation

- [Product specification](PROJECT_SPEC.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Automated display-following test design](docs/AUTOMATED_TESTING.md)

## Credits

Original AudioOrbit by [Junxue Zhang (snowzjx)](https://github.com/snowzjx/AudioOrbit). Community fork maintained by [lokiand0628](https://github.com/lokiand0628).
