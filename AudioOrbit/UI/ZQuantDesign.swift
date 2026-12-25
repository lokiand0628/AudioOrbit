import AppKit
import SwiftUI

/// Visual language adapted from the ZQuant Workbench design system
/// (`~/Desktop/archive/design/zquant-workbench-design`):
///
/// - White base surfaces, `#fafafa` inset cards, 1px hairline dividers.
/// - Ink scale (`#202125` / `#51545b` / `#686b73`) and a single blue action
///   accent (`#0878d1`).
/// - Compact type scale: micro 11.5, label 12, body 13, prose 14, title 18,
///   readout 24. Shadows are reserved for overlays, never for cards.
/// - 20 / 26 / 32pt control heights and 8 / 12 / 16pt spacing.
///
/// Dark tokens mirror the design system's dark palette and switch with the
/// system appearance.
enum ZQ {
    static let spaceRelated: CGFloat = 8
    static let spaceGroup: CGFloat = 12
    static let spaceEmphasis: CGFloat = 16

    static let radiusXS: CGFloat = 6
    static let radiusSM: CGFloat = 8
    static let radiusMD: CGFloat = 10
    static let radiusLG: CGFloat = 12
    static let radiusPill: CGFloat = 999

    static let surfaceBase = adaptive(light: "#FFFFFF", dark: "#0D0E11")
    static let surfaceInset = adaptive(light: "#FAFAFA", dark: "#13151A")
    static let surfaceSunken = adaptive(light: "#F4F4F5", dark: "#1A1D24")
    static let surfaceSunkenStrong = adaptive(light: "#E4E4E7", dark: "#272B36")
    static let surfaceOverlay = adaptive(light: "#FFFFFF", dark: "#15171E")

    static let inkPrimary = adaptive(light: "#202125", dark: "#F1F3F5")
    static let inkSecondary = adaptive(light: "#51545B", dark: "#A1A7B3")
    static let inkTertiary = adaptive(light: "#686B73", dark: "#858C9B")
    static let inkOnAccent = adaptive(light: "#FFFFFF", dark: "#0D0E11")

    static let line = adaptive(light: "#E9EAEC", dark: "#232730")
    static let lineStrong = adaptive(light: "#C8C8CF", dark: "#373D4C")
    static let lineSubtle = adaptive(light: "#F0F1F2", dark: "#191C23")

    static let actionBG = adaptive(light: "#0878D1", dark: "#F1F3F5")
    static let actionPress = adaptive(light: "#065AA4", dark: "#CFD4DC")
    static let actionHover = adaptive(light: "#036AC1", dark: "#E2E5EA")

    static let accentBlue = adaptive(light: "#0369A1", dark: "#38BDF8")
    static let accentBlueSoft = adaptive(light: "#0A90D21A", dark: "#38BDF826")
    static let accentSoft = adaptive(light: "#EAF5FF", dark: "#38BDF824")
    static let accentSoftInk = adaptive(light: "#155E99", dark: "#7DD3FC")
    static let accentMint = adaptive(light: "#15803D", dark: "#4ADE80")
    static let accentMintSoft = adaptive(light: "#E6F7EC", dark: "#4ADE8029")
    static let accentOrange = adaptive(light: "#C2410C", dark: "#FDBA74")

    static let rowHover = adaptive(light: "#FAFAFA", dark: "#F1F3F50A")
    static let rowSelected = adaptive(light: "#F6F6F7", dark: "#38BDF81F")

    static let stateError = adaptive(light: "#BE123C", dark: "#FDA4AF")
    static let stateErrorBG = adaptive(light: "#FFE4E6", dark: "#E11D482E")
    static let stateWarn = adaptive(light: "#B45309", dark: "#FCD34D")
    static let stateWarnBG = adaptive(light: "#FEF3C7", dark: "#D977062E")
    static let stateInfo = adaptive(light: "#0369A1", dark: "#7DD3FC")
    static let stateInfoBG = adaptive(light: "#E0F2FE", dark: "#0EA5E92E")
    static let focusRing = adaptive(light: "#1C6CB4", dark: "#38BDF8")

    // Type scale (ZQuant: 11.5/12/13/14/18/24).
    static let fontMicro = Font.system(size: 11.5, weight: .regular)
    static let fontMicroMedium = Font.system(size: 11.5, weight: .medium)
    static let fontMicroSemibold = Font.system(size: 11.5, weight: .semibold)
    static let fontLabel = Font.system(size: 12, weight: .regular)
    static let fontLabelMedium = Font.system(size: 12, weight: .medium)
    static let fontLabelSemibold = Font.system(size: 12, weight: .semibold)
    static let fontBody = Font.system(size: 13, weight: .regular)
    static let fontBodyMedium = Font.system(size: 13, weight: .medium)
    static let fontBodySemibold = Font.system(size: 13, weight: .semibold)
    static let fontProse = Font.system(size: 14, weight: .regular)
    static let fontTitle = Font.system(size: 18, weight: .semibold)
    static let fontReadout = Font.system(size: 24, weight: .medium).monospacedDigit()

    static func adaptive(light: String, dark: String) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hexString: isDark ? dark : light)
                ?? NSColor(labelColor: isDark ? .white : .black)
        })
    }
}

private extension NSColor {
    convenience init?(hexString: String) {
        var hex = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard hex.count == 6 || hex.count == 8,
              let value = UInt64(hex, radix: 16) else { return nil }
        let hasAlpha = hex.count == 8
        let components = (
            red: CGFloat((value >> (hasAlpha ? 24 : 16)) & 0xFF) / 255,
            green: CGFloat((value >> (hasAlpha ? 16 : 8)) & 0xFF) / 255,
            blue: CGFloat((value >> (hasAlpha ? 8 : 0)) & 0xFF) / 255,
            alpha: hasAlpha ? CGFloat(value & 0xFF) / 255 : 1
        )
        self.init(
            srgbRed: components.red,
            green: components.green,
            blue: components.blue,
            alpha: components.alpha
        )
    }

    convenience init(labelColor: NSColor) {
        self.init(srgbRed: labelColor.srgbRedComponent,
                  green: labelColor.srgbGreenComponent,
                  blue: labelColor.srgbBlueComponent,
                  alpha: 1)
    }
}

private extension NSColor {
    var srgbRedComponent: CGFloat { usingColorSpace(.sRGB)?.redComponent ?? 0 }
    var srgbGreenComponent: CGFloat { usingColorSpace(.sRGB)?.greenComponent ?? 0 }
    var srgbBlueComponent: CGFloat { usingColorSpace(.sRGB)?.blueComponent ?? 0 }
}

/// Solid workbench backdrop. ZQuant forbids blur veils and translucent glass
/// for ordinary panels; the base surface is plain white (dark in dark mode).
struct ZQBackdrop: View {
    var body: some View {
        ZQ.surfaceBase
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

struct ZQGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: ZQ.spaceGroup) {
            configuration.label
                .font(ZQ.fontLabelSemibold)
                .foregroundStyle(ZQ.inkSecondary)
            configuration.content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(ZQ.spaceEmphasis)
        .background(
            ZQ.surfaceBase,
            in: RoundedRectangle(cornerRadius: ZQ.radiusMD, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: ZQ.radiusMD, style: .continuous)
                .strokeBorder(ZQ.line, lineWidth: 1)
        }
    }
}

extension View {
    /// Inset row/card used for route rows, display rows, ignored apps.
    func zqCard(
        cornerRadius: CGFloat = ZQ.radiusSM,
        fill: Color = ZQ.surfaceInset,
        stroke: Color = ZQ.line
    ) -> some View {
        self
            .background(
                fill,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(stroke, lineWidth: 1)
            }
    }

    /// Floating/anchored panel (popover header, footer, onboarding blocks).
    func zqPanel(
        cornerRadius: CGFloat = ZQ.radiusMD,
        fill: Color = ZQ.surfaceBase,
        stroke: Color = ZQ.line,
        castsShadow: Bool = false
    ) -> some View {
        self
            .background(
                fill,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(stroke, lineWidth: 1)
            }
            .shadow(
                color: castsShadow ? Color.black.opacity(0.08) : .clear,
                radius: castsShadow ? 14 : 0,
                y: castsShadow ? 4 : 0
            )
    }

    func zqHairline() -> some View {
        self.overlay(alignment: .bottom) {
            Rectangle()
                .fill(ZQ.line)
                .frame(height: 1)
        }
    }
}

struct ZQPrimaryButtonStyle: ButtonStyle {
    var compact = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? ZQ.fontLabelSemibold : ZQ.fontBodyMedium)
            .foregroundStyle(ZQ.inkOnAccent)
            .padding(.horizontal, compact ? 10 : 12)
            .frame(minHeight: compact ? 26 : 32)
            .background(
                configuration.isPressed ? ZQ.actionPress : ZQ.actionBG,
                in: RoundedRectangle(cornerRadius: ZQ.radiusSM, style: .continuous)
            )
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(RoundedRectangle(cornerRadius: ZQ.radiusSM))
    }
}

struct ZQSecondaryButtonStyle: ButtonStyle {
    var compact = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? ZQ.fontLabelMedium : ZQ.fontBodyMedium)
            .foregroundStyle(ZQ.inkPrimary)
            .padding(.horizontal, compact ? 10 : 12)
            .frame(minHeight: compact ? 26 : 32)
            .background(
                configuration.isPressed ? ZQ.surfaceSunken : ZQ.surfaceBase,
                in: RoundedRectangle(cornerRadius: ZQ.radiusSM, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: ZQ.radiusSM, style: .continuous)
                    .strokeBorder(ZQ.lineStrong, lineWidth: 1)
            }
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(RoundedRectangle(cornerRadius: ZQ.radiusSM))
    }
}

struct ZQDestructiveButtonStyle: ButtonStyle {
    var compact = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? ZQ.fontLabelMedium : ZQ.fontBodyMedium)
            .foregroundStyle(ZQ.stateError)
            .padding(.horizontal, compact ? 10 : 12)
            .frame(minHeight: compact ? 26 : 32)
            .background(
                configuration.isPressed ? ZQ.stateErrorBG : ZQ.surfaceBase,
                in: RoundedRectangle(cornerRadius: ZQ.radiusSM, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: ZQ.radiusSM, style: .continuous)
                    .strokeBorder(ZQ.stateError.opacity(0.35), lineWidth: 1)
            }
            .opacity(isEnabled ? 1 : 0.45)
    }
}

/// Small status badge (11.5pt semibold, sunken surface, 6pt radius).
struct ZQBadge: View {
    let text: String
    var tint: Color = ZQ.inkSecondary
    var background: Color = ZQ.surfaceSunken

    var body: some View {
        Text(text)
            .font(ZQ.fontMicroSemibold)
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .frame(minHeight: 20)
            .background(
                background,
                in: RoundedRectangle(cornerRadius: ZQ.radiusXS, style: .continuous)
            )
    }
}
