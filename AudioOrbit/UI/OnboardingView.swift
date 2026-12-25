import AppKit
import SwiftUI

struct OnboardingView: View {
    @ObservedObject var model: AppModel
    let finish: () -> Void

    var body: some View {
        ZStack {
            ZQBackdrop()

            VStack(spacing: ZQ.spaceEmphasis) {
                HStack(spacing: ZQ.spaceEmphasis) {
                    Image(nsImage: NSApplication.shared.applicationIconImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 56, height: 56)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Welcome to AudioOrbit")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(ZQ.inkPrimary)
                        Text("Let application audio follow its window across your displays.")
                            .font(ZQ.fontProse)
                            .foregroundStyle(ZQ.inkSecondary)
                    }
                    Spacer()
                }
                .padding(ZQ.spaceEmphasis)
                .zqPanel(cornerRadius: ZQ.radiusLG)

                VStack(alignment: .leading, spacing: 0) {
                    onboardingStep(
                        number: 1,
                        title: "Map each display",
                        detail: "Choose the audio output that belongs to each screen. Screens without speakers can use another output or normal Mac audio.",
                        showsDivider: true
                    )
                    onboardingStep(
                        number: 2,
                        title: "Allow window location access",
                        detail: "Accessibility access lets AudioOrbit identify which display contains a window. Window titles and screen pixels are never read.",
                        showsDivider: true
                    )
                    onboardingStep(
                        number: 3,
                        title: "Enable AudioOrbit",
                        detail: "Use the menu-bar switch when setup is complete. The first route may also request System Audio Recording permission. AudioOrbit uses one output per application, so separate windows from the same app cannot play through different outputs.",
                        showsDivider: false
                    )
                }
                .zqPanel(cornerRadius: ZQ.radiusLG)

                statusRow

                HStack(spacing: ZQ.spaceRelated) {
                    SettingsLink {
                        Label("Open Settings", systemImage: "gearshape")
                    }
                    .buttonStyle(ZQSecondaryButtonStyle())

                    if !model.accessibilityGranted {
                        Button("Grant Window Access…") {
                            Task { await model.requestAccessibilityAccess() }
                        }
                        .buttonStyle(ZQSecondaryButtonStyle())
                    }

                    Spacer()

                    Button("Finish") { finish() }
                        .buttonStyle(ZQPrimaryButtonStyle())
                        .keyboardShortcut(.defaultAction)
                        .disabled(!model.accessibilityGranted)
                        .accessibilityHint(
                            model.accessibilityGranted
                                ? "Completes setup and closes this window"
                                : "Grant Window Access before completing setup"
                        )
                }
            }
            .padding(24)
        }
        .frame(width: 640)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var statusRow: some View {
        if model.accessibilityGranted {
            Label(
                "Window access granted — setup can be completed.",
                systemImage: "checkmark.circle.fill"
            )
            .font(ZQ.fontBodyMedium)
            .foregroundStyle(ZQ.accentMint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .zqCard(fill: ZQ.accentMintSoft, stroke: ZQ.accentMint.opacity(0.3))
            .accessibilityValue(L10n.t("Permission granted"))
        } else {
            Label(
                "Window access is required before setup can be completed.",
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(ZQ.fontBodyMedium)
            .foregroundStyle(ZQ.stateWarn)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .zqCard(fill: ZQ.stateWarnBG, stroke: ZQ.stateWarn.opacity(0.3))
            .accessibilityValue(L10n.t("Permission required"))
        }
    }

    private func onboardingStep(
        number: Int,
        title: String,
        detail: String,
        showsDivider: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: ZQ.spaceGroup) {
                Text(number, format: .number)
                    .font(ZQ.fontLabelSemibold)
                    .foregroundStyle(ZQ.inkSecondary)
                    .frame(width: 24, height: 24)
                    .background(
                        ZQ.surfaceSunken,
                        in: RoundedRectangle(cornerRadius: ZQ.radiusXS, style: .continuous)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.f("Step %ld: %@", number, L10n.t(title)))
                        .font(ZQ.fontBodySemibold)
                        .foregroundStyle(ZQ.inkPrimary)
                    Text(L10n.t(detail))
                        .font(ZQ.fontLabel)
                        .foregroundStyle(ZQ.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .padding(14)
            .accessibilityElement(children: .combine)

            if showsDivider {
                Rectangle()
                    .fill(ZQ.line)
                    .frame(height: 1)
                    .accessibilityHidden(true)
            }
        }
    }
}

@MainActor
final class OnboardingWindowController: NSWindowController, NSWindowDelegate {
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.t("Welcome to AudioOrbit")
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor.windowBackgroundColor
        window.center()
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
        window.contentViewController = NSHostingController(
            rootView: OnboardingView(model: model) { [weak self] in
                self?.model.completeOnboarding()
                self?.close()
            }
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func present() {
        ApplicationDockPresence.show()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        ApplicationDockPresence.hideIfNoOtherUserWindow(excluding: window)
    }
}
