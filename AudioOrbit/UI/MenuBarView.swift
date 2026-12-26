import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ZQState private var isVolumeExpanded = false
    @ZQState private var headerHeight: CGFloat = 0
    @ZQState private var bottomControlsHeight: CGFloat = 0

    private var volumeDevices: [AudioDeviceSnapshot] {
        model.devices.filter { $0.isAlive && $0.isVolumeSettable && $0.volumeScalar != nil }
    }

    var body: some View {
        ZStack {
            ZQBackdrop()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: ZQ.spaceGroup) {
                    if !model.accessibilityGranted {
                        permissionBanner
                    }

                    if let override = model.activeHeadphoneOverrideDevice {
                        Label(
                            L10n.f("Headphone Override · %@", override.name),
                            systemImage: "headphones"
                        )
                        .font(ZQ.fontLabelMedium)
                        .foregroundStyle(ZQ.accentSoftInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .zqCard(fill: ZQ.accentSoft, stroke: ZQ.accentBlue.opacity(0.25))
                    }

                    routesSection

                    if let lastError = model.lastError {
                        Label(lastError, systemImage: "exclamationmark.triangle.fill")
                            .font(ZQ.fontLabel)
                            .foregroundStyle(ZQ.stateError)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.trailing, 5)
            }
            .scrollIndicators(.visible)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .contentMargins(.top, headerHeight + 12, for: .scrollContent)
            .contentMargins(.bottom, bottomControlsHeight + 12, for: .scrollContent)
            .contentMargins(.top, headerHeight + 6, for: .scrollIndicators)
            .contentMargins(.bottom, bottomControlsHeight + 6, for: .scrollIndicators)
            .overlay(alignment: .top) {
                header
                    .background {
                        GeometryReader { proxy in
                            Color.clear.preference(
                                key: HeaderHeightPreferenceKey.self,
                                value: proxy.size.height
                            )
                        }
                    }
            }
            .overlay(alignment: .bottom) {
                bottomControls
                    .background {
                        GeometryReader { proxy in
                            Color.clear.preference(
                                key: BottomControlsHeightPreferenceKey.self,
                                value: proxy.size.height
                            )
                        }
                    }
            }
            .onPreferenceChange(HeaderHeightPreferenceKey.self) {
                headerHeight = $0
            }
            .onPreferenceChange(BottomControlsHeightPreferenceKey.self) {
                bottomControlsHeight = $0
            }
            .padding(16)
        }
        .frame(width: 410)
        .frame(maxHeight: .infinity)
    }

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: ZQ.spaceRelated) {
            Label("Window access is required", systemImage: "hand.raised.fill")
                .font(ZQ.fontLabelSemibold)
                .foregroundStyle(ZQ.stateWarn)
            Text("AudioOrbit needs Accessibility permission to see which display contains each application window.")
                .font(ZQ.fontLabel)
                .foregroundStyle(ZQ.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: ZQ.spaceRelated) {
                Button("Grant…") {
                    Task { await model.requestAccessibilityAccess() }
                }
                .buttonStyle(ZQPrimaryButtonStyle(compact: true))
                Button("Open Settings") {
                    model.openAccessibilitySettings()
                }
                .buttonStyle(ZQSecondaryButtonStyle(compact: true))
                Spacer()
            }
        }
        .padding(12)
        .zqCard(fill: ZQ.stateWarnBG, stroke: ZQ.stateWarn.opacity(0.3))
        .accessibilityElement(children: .contain)
    }

    private var header: some View {
        HStack(spacing: ZQ.spaceGroup) {
            Image(systemName: model.menuBarSymbol)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 34, height: 34)
                .foregroundStyle(
                    model.automaticRoutingEnabled ? ZQ.accentBlue : ZQ.inkTertiary
                )
                .background(
                    ZQ.surfaceSunken,
                    in: RoundedRectangle(cornerRadius: ZQ.radiusSM, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: ZQ.radiusSM, style: .continuous)
                        .strokeBorder(ZQ.line, lineWidth: 1)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "AudioOrbit")
                    .font(ZQ.fontTitle)
                    .foregroundStyle(ZQ.inkPrimary)
                Text(statusText)
                    .font(ZQ.fontLabel)
                    .foregroundStyle(ZQ.inkSecondary)
                    .lineLimit(1)
            }
            Spacer()
            if model.automaticRoutingEnabled {
                Button {
                    Task { await model.toggleAutomaticRouting() }
                } label: {
                    Label("Disable", systemImage: "pause.fill")
                }
                .buttonStyle(ZQSecondaryButtonStyle())
            } else {
                Button {
                    Task { await model.toggleAutomaticRouting() }
                } label: {
                    Label("Enable", systemImage: "play.fill")
                }
                .buttonStyle(ZQPrimaryButtonStyle())
                .disabled(
                    (!model.accessibilityGranted
                        && !(model.headphoneOverrideEnabled
                            && model.headphoneOverrideDeviceUID != nil))
                        || (!model.hasRoutedDisplayMapping
                            && model.headphoneOverrideDeviceUID == nil)
                )
            }
        }
        .padding(12)
        .zqPanel(cornerRadius: ZQ.radiusLG)
    }

    private var routesSection: some View {
        VStack(alignment: .leading, spacing: ZQ.spaceRelated) {
            Text("Routes")
                .font(ZQ.fontLabelSemibold)
                .foregroundStyle(ZQ.inkSecondary)

            if model.routes.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: model.automaticRoutingEnabled ? "waveform" : "pause.circle")
                        .font(.system(size: 16))
                        .foregroundStyle(ZQ.inkTertiary)
                    Text(model.automaticRoutingEnabled
                        ? "Play audio in an application to create a route."
                        : "AudioOrbit is disabled. Normal Mac audio is unchanged.")
                        .font(ZQ.fontLabel)
                        .foregroundStyle(ZQ.inkSecondary)
                    Spacer()
                }
                .padding(12)
                .zqCard()
            } else {
                ForEach(model.routes) { route in
                    routeRow(route)
                }
            }
        }
    }

    private func routeRow(_ route: ProbeRouteSnapshot) -> some View {
        HStack(spacing: 11) {
            applicationIcon(for: route)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(verbatim: route.sourceName)
                        .font(ZQ.fontBodyMedium)
                        .foregroundStyle(ZQ.inkPrimary)
                        .lineLimit(1)
                    ZQBadge(
                        text: routeStateLabel(route),
                        tint: route.isCached ? ZQ.inkTertiary : ZQ.inkSecondary
                    )
                }
                Text(routeDescription(route))
                    .font(ZQ.fontLabel)
                    .foregroundStyle(ZQ.inkSecondary)
                    .lineLimit(2)
            }
            Spacer()
            if route.requiresCleanupRetry {
                Button {
                    Task { await model.retryRouteCleanup(route.id) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.plain)
                .foregroundStyle(ZQ.stateWarn)
                .help("Retry restoring normal playback")
                .accessibilityLabel(L10n.f("Retry cleanup for %@", route.sourceName))
            }
            Button(role: .destructive) {
                Task { await model.ignoreRoute(route.id) }
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.plain)
            .foregroundStyle(ZQ.inkTertiary)
            .help(route.isCached
                ? "Ignore this application"
                : "Stop and ignore this application")
            .accessibilityLabel(L10n.f("Ignore %@", route.sourceName))
        }
        .padding(12)
        .zqCard()
        .contentShape(Rectangle())
        .contextMenu {
            if route.isAutomatic, !route.isCached, route.supportsManualReanchor {
                Button {
                    Task { await model.reanchorRouteToFocusedWindow(route.id) }
                } label: {
                    Label("Follow Focused Window", systemImage: "scope")
                }
                .help("Re-anchor this route to the focused window now")
            }
            if route.requiresCleanupRetry {
                Button {
                    Task { await model.retryRouteCleanup(route.id) }
                } label: {
                    Label("Retry Restoring Playback", systemImage: "arrow.clockwise")
                }
            }
            Divider()
            Button(role: .destructive) {
                Task { await model.ignoreRoute(route.id) }
            } label: {
                Label("Stop and Ignore", systemImage: "trash")
            }
        }
    }

    private func applicationIcon(for route: ProbeRouteSnapshot) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let icon = resolvedApplicationIcon(for: route) {
                    Image(nsImage: icon)
                        .resizable()
                        .scaledToFit()
                } else {
                    Image(systemName: "app.fill")
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(ZQ.inkTertiary)
                        .padding(4)
                }
            }
            .frame(width: 30, height: 30)

            Image(systemName: route.isCached ? "clock.fill" : routeSymbol(route))
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(route.isCached ? ZQ.inkTertiary : routeColor(route))
                .padding(2)
                .background(
                    ZQ.surfaceOverlay,
                    in: Circle()
                )
                .offset(x: 3, y: 3)
                .accessibilityHidden(true)
        }
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
    }

    /// Application icons are expensive LaunchServices lookups; re-resolving
    /// them on every SwiftUI re-render dominated playback CPU. Cache by
    /// bundle identifier (falling back to source PID).
    private static let applicationIconCache = NSCache<NSString, NSImage>()

    private func resolvedApplicationIcon(for route: ProbeRouteSnapshot) -> NSImage? {
        let cacheKey = route.applicationBundleIdentifier
            ?? "pid:\(route.sourcePID)"
        if let cached = Self.applicationIconCache.object(
            forKey: cacheKey as NSString
        ) {
            return cached
        }
        let resolved: NSImage?
        if let bundleIdentifier = route.applicationBundleIdentifier,
           let applicationURL = NSWorkspace.shared.urlForApplication(
               withBundleIdentifier: bundleIdentifier
           ) {
            resolved = NSWorkspace.shared.icon(forFile: applicationURL.path)
        } else {
            resolved = NSRunningApplication(
                processIdentifier: route.sourcePID
            )?.icon
        }
        if let resolved {
            Self.applicationIconCache.setObject(
                resolved,
                forKey: cacheKey as NSString
            )
        }
        return resolved
    }

    private var volumePanel: some View {
        DisclosureGroup(isExpanded: $isVolumeExpanded) {
            VStack(spacing: 10) {
                ForEach(Array(volumeDevices.enumerated()), id: \.element.id) { index, device in
                    if index > 0 {
                        Rectangle()
                            .fill(ZQ.lineSubtle)
                            .frame(height: 1)
                    }
                    volumeRow(device)
                }
            }
            .padding(.top, 10)
        } label: {
            Label("Output Volume", systemImage: "speaker.wave.2")
                .font(ZQ.fontLabelSemibold)
                .foregroundStyle(ZQ.inkPrimary)
        }
        .tint(ZQ.inkSecondary)
        .accessibilityHint(
            isVolumeExpanded
                ? "Collapse output volume controls"
                : "Expand output volume controls"
        )
    }

    private func volumeRow(_ device: AudioDeviceSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(
                    device.name,
                    systemImage: device.isWirelessHeadphone ? "headphones" : "speaker.wave.2"
                )
                .font(ZQ.fontLabelMedium)
                .foregroundStyle(ZQ.inkPrimary)
                Spacer()
                Text(Int((device.volumeScalar ?? 0) * 100), format: .number)
                    .font(ZQ.fontLabel.monospacedDigit())
                    .foregroundStyle(ZQ.inkSecondary)
            }
            HStack(spacing: 9) {
                Image(systemName: "speaker.fill")
                    .foregroundStyle(ZQ.inkTertiary)
                Slider(
                    value: Binding(
                        get: { Double(device.volumeScalar ?? 0) },
                        set: { value in
                            let snappedValue = snappedVolume(value)
                            Task {
                                await model.setDeviceVolume(
                                    deviceUID: device.uid,
                                    scalar: snappedValue
                                )
                            }
                        }
                    ),
                    in: 0...1
                )
                .controlSize(.regular)
                .frame(height: 26)
                .tint(ZQ.actionBG)
                .contentShape(Rectangle())
                .accessibilityLabel(L10n.f("%@ output volume", device.name))
                .accessibilityValue(
                    L10n.f("%ld percent", Int((device.volumeScalar ?? 0) * 100))
                )
                .accessibilityHint("Adjusts in 5 percent steps. Hold Shift for 1 percent steps.")
                .help("5% steps · Hold Shift for 1% precision")
                Image(systemName: "speaker.wave.3.fill")
                    .foregroundStyle(ZQ.inkTertiary)
            }
        }
    }

    private func snappedVolume(_ value: Double) -> Double {
        let isFineAdjustment = NSEvent.modifierFlags.contains(.shift)
        let step = isFineAdjustment ? 0.01 : 0.05
        return min(max((value / step).rounded() * step, 0), 1)
    }

    private var bottomControls: some View {
        VStack(spacing: ZQ.spaceGroup) {
            if !volumeDevices.isEmpty {
                volumePanel
                Rectangle()
                    .fill(ZQ.line)
                    .frame(height: 1)
            }
            footer
        }
        .padding(12)
        .zqPanel(cornerRadius: ZQ.radiusLG)
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.22),
            value: isVolumeExpanded
        )
    }

    private var footer: some View {
        HStack(spacing: ZQ.spaceRelated) {
            SettingsLink {
                Text("Settings…")
            }
            .buttonStyle(ZQSecondaryButtonStyle(compact: true))
            Spacer()
            Button("Quit AudioOrbit") {
                Task { await model.quit() }
            }
            .buttonStyle(ZQSecondaryButtonStyle(compact: true))
        }
    }

    private var statusText: String {
        if !model.automaticRoutingEnabled { return L10n.t("Disabled") }
        if let override = model.activeHeadphoneOverrideDevice {
            return L10n.f("All managed audio → %@", override.name)
        }
        let liveCount = model.routes.filter { !$0.isCached && $0.state == .running }.count
        if liveCount == 0 { return L10n.t("Ready for playing applications") }
        return liveCount == 1
            ? L10n.t("1 application routed")
            : L10n.f("%ld applications routed", liveCount)
    }

    private func routeDescription(_ route: ProbeRouteSnapshot) -> String {
        if route.isCached {
            return L10n.f(
                "%@ → %@",
                route.followedDisplayName ?? L10n.t("Last display"),
                route.destinationName
            )
        }
        if route.state == .running, let display = route.followedDisplayName {
            return L10n.f("%@ → %@", display, route.destinationName)
        }
        if let notice = route.notice { return notice }
        if let error = route.error { return error }
        return route.destinationName
    }

    private func routeSymbol(_ route: ProbeRouteSnapshot) -> String {
        switch route.state {
        case .running: "dot.radiowaves.left.and.right"
        case .waitingForDestination, .failed: "exclamationmark.triangle.fill"
        case .idle: "pause.circle"
        case .starting, .switching, .stopping, .reconnecting:
            "arrow.trianglehead.2.clockwise.rotate.90"
        }
    }

    private func routeColor(_ route: ProbeRouteSnapshot) -> Color {
        switch route.state {
        case .running: ZQ.accentMint
        case .waitingForDestination, .failed: ZQ.stateWarn
        case .idle: ZQ.inkTertiary
        case .starting, .switching, .stopping, .reconnecting: ZQ.accentBlue
        }
    }

    private func routeStateLabel(_ route: ProbeRouteSnapshot) -> String {
        if route.isCached { return L10n.t("REMEMBERED") }
        switch route.state {
        case .idle: return L10n.t("IDLE")
        case .starting: return L10n.t("STARTING")
        case .running: return L10n.t("ACTIVE")
        case .switching: return L10n.t("SWITCHING")
        case .stopping: return L10n.t("STOPPING")
        case .waitingForDestination: return L10n.t("WAITING")
        case .reconnecting: return L10n.t("RECONNECTING")
        case .failed: return L10n.t("NEEDS ATTENTION")
        }
    }
}

private struct HeaderHeightPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct BottomControlsHeightPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
