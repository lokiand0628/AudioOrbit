import AppKit
import CoreAudio
import SwiftUI

struct AudioOrbitSettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var updateManager: UpdateManager
    @ZQState private var displayPendingRemoval: DisplayMappingRow?

    private let releasesURL = URL(
        string: "https://github.com/lokiand0628/AudioOrbit/releases"
    )!

    var body: some View {
        ZStack {
            ZQBackdrop()

            TabView {
                settingsPage { displayMappings }
                    .tabItem { Label("Displays", systemImage: "display.2") }

                settingsPage {
                    startup
                    headphoneOverride
                    ignoredApplications
                }
                .tabItem { Label("General", systemImage: "gearshape") }

                settingsPage { permissions }
                    .tabItem { Label("Permissions", systemImage: "hand.raised") }

                settingsPage { diagnostics }
                    .tabItem { Label("Support", systemImage: "stethoscope") }

                settingsPage { about }
                    .tabItem { Label("About", systemImage: "info.circle") }
            }
            .tint(ZQ.actionBG)
            .padding(12)
        }
        .frame(
            minWidth: 700,
            idealWidth: 760,
            minHeight: 540,
            idealHeight: 600
        )
        .background(SettingsWindowDockPresence())
    }

    private func settingsPage<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZQ.spaceEmphasis) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
        .scrollContentBackground(.hidden)
        .groupBoxStyle(ZQGroupBoxStyle())
    }

    private var about: some View {
        GroupBox("About") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: "AudioOrbit")
                            .font(ZQ.fontTitle)
                            .foregroundStyle(ZQ.inkPrimary)
                        Text(L10n.f("Version %@ (%@)", marketingVersion, buildNumber))
                            .font(ZQ.fontBody)
                            .foregroundStyle(ZQ.inkSecondary)
                        Text("Community fork of AudioOrbit by Junxue Zhang.")
                            .font(ZQ.fontLabel)
                            .foregroundStyle(ZQ.inkTertiary)
                    }
                }

                Text(copyrightNotice)
                    .font(ZQ.fontMicro)
                    .foregroundStyle(ZQ.inkTertiary)

                Rectangle()
                    .fill(ZQ.line)
                    .frame(height: 1)

                updateStatusView

                HStack(spacing: ZQ.spaceRelated) {
                    Link("Open GitHub Releases", destination: releasesURL)
                        .buttonStyle(ZQSecondaryButtonStyle(compact: true))

                    if updateManager.status == .checking {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var updateStatusView: some View {
        switch updateManager.status {
        case .idle, .communityBuild:
            Label(
                "Automatic updates are disabled in this community fork. Download the latest build from GitHub Releases.",
                systemImage: "shippingbox"
            )
            .font(ZQ.fontBody)
            .foregroundStyle(ZQ.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
        case .checking:
            Text("Checking for updates…")
                .font(ZQ.fontBody)
                .foregroundStyle(ZQ.inkSecondary)
        case .upToDate:
            Label("You're up to date.", systemImage: "checkmark.circle.fill")
                .font(ZQ.fontBody)
                .foregroundStyle(ZQ.accentMint)
        case .updateAvailable(let version):
            Label(
                L10n.f("Version %@ is available on GitHub Releases.", version),
                systemImage: "arrow.down.circle.fill"
            )
            .font(ZQ.fontBody)
            .foregroundStyle(ZQ.inkPrimary)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 4) {
                Label("Update check failed", systemImage: "exclamationmark.triangle.fill")
                    .font(ZQ.fontBody)
                    .foregroundStyle(ZQ.stateError)
                Text(message)
                    .font(ZQ.fontLabel)
                    .foregroundStyle(ZQ.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var marketingVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    private var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    }

    private var copyrightNotice: String {
        L10n.t("Copyright © 2026 Junxue Zhang. All rights reserved.")
    }

    private var displayMappings: some View {
        GroupBox("Display audio outputs") {
            VStack(alignment: .leading, spacing: ZQ.spaceGroup) {
                Text("Choose where applications should play when their windows are on each display.")
                    .font(ZQ.fontLabel)
                    .foregroundStyle(ZQ.inkSecondary)

                ForEach(model.mappingRows) { row in
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Label(
                                row.displayName,
                                systemImage: row.isBuiltIn ? "laptopcomputer" : "display"
                            )
                            .font(ZQ.fontBodyMedium)
                            .foregroundStyle(ZQ.inkPrimary)

                            Spacer()

                            if !row.isDisplayConnected {
                                Button(role: .destructive) {
                                    displayPendingRemoval = row
                                } label: {
                                    Label("Forget", systemImage: "trash")
                                }
                                .buttonStyle(ZQDestructiveButtonStyle(compact: true))
                                .help("Forget this disconnected display and its audio mapping")
                                .accessibilityLabel(L10n.f("Forget %@", row.displayName))
                            }
                        }

                        Picker("Audio output", selection: mappingBinding(for: row)) {
                            Text("Use System Default").tag(DisplayMappingSelection.passThrough)
                            if let unavailableName = row.unavailableDeviceName,
                               !hasListedDevice(for: row.selection) {
                                Text(L10n.f("%@ — unavailable", unavailableName)).tag(row.selection)
                            }
                            ForEach(model.devices) { device in
                                Text(verbatim: device.name)
                                    .tag(DisplayMappingSelection.device(uid: device.uid))
                            }
                        }
                        .accessibilityHint(L10n.f("Select the output used by applications on %@", row.displayName))

                        if !row.isDisplayConnected {
                            Label("This display is not connected. Its mapping is remembered until you forget it.", systemImage: "info.circle")
                                .font(ZQ.fontMicro)
                                .foregroundStyle(ZQ.inkTertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .zqCard()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .alert(item: $displayPendingRemoval) { row in
            Alert(
                title: Text(L10n.f("Forget %@?", row.displayName)),
                message: Text("Its saved audio output will be removed. If you reconnect this display, AudioOrbit will add it again using System Default."),
                primaryButton: .destructive(Text("Forget Display")) {
                    Task { await model.forgetDisplayMapping(for: row.displayUUID) }
                },
                secondaryButton: .cancel()
            )
        }
    }

    private var startup: some View {
        GroupBox("Startup") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(
                    "Launch AudioOrbit at login",
                    isOn: Binding(
                        get: { model.launchAtLoginEnabled },
                        set: { enabled in
                            Task { await model.setLaunchAtLoginEnabled(enabled) }
                        }
                    )
                )
                .tint(ZQ.actionBG)
                .accessibilityHint("Starts AudioOrbit automatically when you log in")

                Text("AudioOrbit can be removed at any time in System Settings → General → Login Items.")
                    .font(ZQ.fontLabel)
                    .foregroundStyle(ZQ.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Rectangle()
                    .fill(ZQ.lineSubtle)
                    .frame(height: 1)

                Toggle(
                    "Notify when audio follows a window",
                    isOn: Binding(
                        get: { model.followNotificationsEnabled },
                        set: { enabled in
                            Task { await model.setFollowNotificationsEnabled(enabled) }
                        }
                    )
                )
                .tint(ZQ.actionBG)
                .accessibilityHint("Shows a notification when a route switches to another output")

                Text("A notification appears whenever an application's audio follows its window to a different output. Notification permission is requested the first time this is enabled.")
                    .font(ZQ.fontLabel)
                    .foregroundStyle(ZQ.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var headphoneOverride: some View {
        GroupBox("Headphone Override") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(
                    "Send all managed audio to headphones when connected",
                    isOn: Binding(
                        get: { model.headphoneOverrideEnabled },
                        set: { enabled in
                            Task { await model.setHeadphoneOverrideEnabled(enabled) }
                        }
                    )
                )
                .tint(ZQ.actionBG)
                .disabled(model.headphoneOverrideDeviceUID == nil)
                .accessibilityHint("Temporarily sends all managed application audio to the selected headphones")

                Picker(
                    "Headphone output",
                    selection: Binding(
                        get: { model.headphoneOverrideDeviceUID },
                        set: { uid in
                            Task { await model.setHeadphoneOverrideDevice(uid) }
                        }
                    )
                ) {
                    Text("Choose headphones").tag(String?.none)
                    if let uid = model.headphoneOverrideDeviceUID,
                       !model.devices.contains(where: { $0.uid == uid }) {
                        Text("Previously selected output — unavailable").tag(Optional(uid))
                    }
                    ForEach(model.devices) { device in
                        Text(verbatim: device.name).tag(Optional(device.uid))
                    }
                }
                .accessibilityHint("Choose the output used for Headphone Override")

                Text("When the chosen output is connected, it temporarily overrides every display mapping. Disconnecting it restores normal window-following routes.")
                    .font(ZQ.fontLabel)
                    .foregroundStyle(ZQ.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var ignoredApplications: some View {
        GroupBox("Ignored applications") {
            VStack(alignment: .leading, spacing: 10) {
                Text("AudioOrbit never routes these applications, including during Headphone Override. Allow an application again to resume automatic routing.")
                    .font(ZQ.fontLabel)
                    .foregroundStyle(ZQ.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if model.ignoredApplications.isEmpty {
                    Text("No applications are ignored.")
                        .font(ZQ.fontLabel)
                        .foregroundStyle(ZQ.inkTertiary)
                } else {
                    ForEach(model.ignoredApplications) { application in
                        HStack(spacing: 10) {
                            ignoredApplicationIcon(application.applicationBundleIdentifier)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: application.applicationName)
                                    .font(ZQ.fontBodyMedium)
                                    .foregroundStyle(ZQ.inkPrimary)
                                Text(verbatim: application.applicationBundleIdentifier)
                                    .font(ZQ.fontMicro)
                                    .foregroundStyle(ZQ.inkTertiary)
                            }
                            Spacer()
                            Button("Allow Again") {
                                Task {
                                    await model.allowIgnoredApplication(
                                        application.applicationBundleIdentifier
                                    )
                                }
                            }
                            .buttonStyle(ZQSecondaryButtonStyle(compact: true))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .zqCard()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func ignoredApplicationIcon(_ bundleIdentifier: String) -> some View {
        Group {
            if let applicationURL = NSWorkspace.shared.urlForApplication(
                withBundleIdentifier: bundleIdentifier
            ) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: applicationURL.path))
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "app.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(ZQ.inkTertiary)
                    .padding(3)
            }
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }

    private var permissions: some View {
        VStack(alignment: .leading, spacing: ZQ.spaceEmphasis) {
            GroupBox("Window access") {
                VStack(alignment: .leading, spacing: ZQ.spaceGroup) {
                    if model.accessibilityGranted {
                        Label(
                            "Accessibility is enabled",
                            systemImage: "checkmark.circle.fill"
                        )
                        .font(ZQ.fontBodyMedium)
                        .foregroundStyle(ZQ.accentMint)
                        .accessibilityValue(L10n.t("Granted"))
                    } else {
                        Label(
                            "Accessibility is required",
                            systemImage: "hand.raised.fill"
                        )
                        .font(ZQ.fontBodyMedium)
                        .foregroundStyle(ZQ.stateWarn)
                        .accessibilityValue(L10n.t("Not granted"))
                    }

                    Text("AudioOrbit uses Accessibility only to determine which display contains an application's window. It does not read window titles or screen pixels.")
                        .font(ZQ.fontLabel)
                        .foregroundStyle(ZQ.inkSecondary)

                    HStack(spacing: ZQ.spaceRelated) {
                        Button("Recheck") {
                            Task { await model.recheckAccessibilityAccess() }
                        }
                        .buttonStyle(ZQSecondaryButtonStyle(compact: true))
                        if !model.accessibilityGranted {
                            Button("Open System Settings…") { model.openAccessibilitySettings() }
                                .buttonStyle(ZQSecondaryButtonStyle(compact: true))
                            Button("Grant Access…") {
                                Task { await model.requestAccessibilityAccess() }
                            }
                            .buttonStyle(ZQPrimaryButtonStyle(compact: true))
                        }
                    }

                    if let message = model.windowDiscoveryMessage {
                        Text(verbatim: message)
                            .font(ZQ.fontLabel)
                            .foregroundStyle(ZQ.inkSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            GroupBox("System audio access") {
                VStack(alignment: .leading, spacing: ZQ.spaceGroup) {
                    Label(
                        "Requested when the first route starts",
                        systemImage: "waveform.circle"
                    )
                    .font(ZQ.fontBodyMedium)
                    .foregroundStyle(ZQ.inkPrimary)

                    Text("macOS asks for Screen & System Audio Recording access when AudioOrbit creates its first route. Audio is kept only in short-lived memory while it is sent to the selected output; it is never recorded, saved or transmitted.")
                        .font(ZQ.fontLabel)
                        .foregroundStyle(ZQ.inkSecondary)

                    Text("If applications do not route after you answer the prompt, confirm that AudioOrbit is enabled in System Settings, then try playback again.")
                        .font(ZQ.fontLabel)
                        .foregroundStyle(ZQ.inkSecondary)

                    Button("Open System Audio Settings…") {
                        model.openSystemAudioRecordingSettings()
                    }
                    .buttonStyle(ZQSecondaryButtonStyle(compact: true))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var diagnostics: some View {
        GroupBox("Support report") {
            VStack(alignment: .leading, spacing: ZQ.spaceGroup) {
                Label(
                    "Safe to preview before sharing",
                    systemImage: "checkmark.shield"
                )
                .font(ZQ.fontBodyMedium)
                .foregroundStyle(ZQ.accentMint)

                Text("The report includes build, operating-system, resource, route-state and audio-buffer measurements. It excludes audio, application and device identities, display details, window titles, document paths and user file paths.")
                    .font(ZQ.fontLabel)
                    .foregroundStyle(ZQ.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: ZQ.spaceRelated) {
                    Button("Generate Preview") {
                        model.refreshSupportReportPreview()
                    }
                    .buttonStyle(ZQPrimaryButtonStyle(compact: true))

                    Button("Save Report…") {
                        model.exportSupportReport()
                    }
                    .buttonStyle(ZQSecondaryButtonStyle(compact: true))
                    .disabled(model.supportReportPreview.isEmpty)
                }

                if model.supportReportPreview.isEmpty {
                    ContentUnavailableView(
                        "No Preview Yet",
                        systemImage: "doc.text.magnifyingglass",
                        description: Text("Generate a report to inspect exactly what will be saved.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 220)
                } else {
                    ScrollView([.vertical, .horizontal]) {
                        Text(verbatim: model.supportReportPreview)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(ZQ.inkPrimary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                    }
                    .frame(height: 280)
                    .accessibilityLabel("Support report preview")
                    .background(
                        ZQ.surfaceInset,
                        in: RoundedRectangle(cornerRadius: ZQ.radiusSM, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: ZQ.radiusSM, style: .continuous)
                            .strokeBorder(ZQ.line, lineWidth: 1)
                    }
                }

                if let message = model.supportReportExportMessage {
                    Label(message, systemImage: "checkmark.circle")
                        .font(ZQ.fontLabel)
                        .foregroundStyle(ZQ.inkSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func mappingBinding(for row: DisplayMappingRow) -> Binding<DisplayMappingSelection> {
        Binding(
            get: {
                model.mappingRows.first(where: { $0.displayUUID == row.displayUUID })?.selection
                    ?? .passThrough
            },
            set: { selection in
                Task { await model.updateMapping(for: row.displayUUID, selection: selection) }
            }
        )
    }

    private func hasListedDevice(for selection: DisplayMappingSelection) -> Bool {
        guard case .device(let uid) = selection else { return false }
        return model.devices.contains { $0.uid == uid }
    }
}

private struct SettingsWindowDockPresence: NSViewRepresentable {
    func makeNSView(context: Context) -> SettingsWindowDockObserverView {
        SettingsWindowDockObserverView()
    }

    func updateNSView(
        _ nsView: SettingsWindowDockObserverView,
        context: Context
    ) {}

    static func dismantleNSView(
        _ nsView: SettingsWindowDockObserverView,
        coordinator: Void
    ) {
        nsView.stopObserving()
    }
}

@MainActor
private final class SettingsWindowDockObserverView: NSView {
    private weak var observedWindow: NSWindow?
    private var becameKeyObserver: NSObjectProtocol?
    private var closeObserver: NSObjectProtocol?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()

        guard let window else {
            if observedWindow != nil {
                stopObserving()
                restoreAccessoryMode()
            }
            return
        }
        guard observedWindow !== window else { return }

        stopObserving()
        observedWindow = window
        showDockIcon()

        becameKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.showDockIcon()
            }
        }

        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.restoreAccessoryMode()
            }
        }
    }

    func stopObserving() {
        if let becameKeyObserver {
            NotificationCenter.default.removeObserver(becameKeyObserver)
        }
        if let closeObserver {
            NotificationCenter.default.removeObserver(closeObserver)
        }
        becameKeyObserver = nil
        closeObserver = nil
        observedWindow = nil
    }

    private func showDockIcon() {
        ApplicationDockPresence.show()
    }

    private func restoreAccessoryMode() {
        ApplicationDockPresence.hideIfNoOtherUserWindow(excluding: observedWindow)
    }
}
