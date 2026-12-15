import SwiftUI

// MARK: - Desk theme
//
// Same bench as the rest of the Compile Errors series: black ground, thin
// rules, monospaced labels. Recompile runs violet — the subject is ink and
// torn paper, so knitted shards read cool and a whole page reads teal.

enum Ink {
    static let ground = Color(red: 0.021, green: 0.020, blue: 0.030)
    static let panel = Color(red: 0.055, green: 0.052, blue: 0.078)
    static let panelLift = Color(red: 0.098, green: 0.092, blue: 0.132)
    static let rule = Color.white.opacity(0.12)
    static let dim = Color.white.opacity(0.45)
    static let body = Color.white.opacity(0.82)
    static let accent = Color(red: 0.71, green: 0.60, blue: 1.0)
    static let latent = Color(red: 0.40, green: 0.86, blue: 0.79)
    static let alarm = Color(red: 1.0, green: 0.46, blue: 0.36)
    static let ok = Color(red: 0.56, green: 1.0, blue: 0.72)
    static let shield = Color(red: 0.71, green: 0.60, blue: 1.0)
}

enum Face {
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func label(_ size: CGFloat = 11) -> Font {
        .system(size: size, weight: .medium, design: .monospaced)
    }
}

// MARK: - Small parts

struct SheetRule: View {
    var body: some View {
        Rectangle().fill(Ink.rule).frame(height: 1)
    }
}

struct Caption: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(Face.label())
            .tracking(1.6)
            .foregroundStyle(Ink.dim)
    }
}

struct InstrumentButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Face.mono(15, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(enabled ? Ink.accent.opacity(0.14) : Ink.panel)
                .overlay(
                    RoundedRectangle(cornerRadius: 2)
                        .stroke(enabled ? Ink.accent.opacity(0.6) : Ink.rule, lineWidth: 1)
                )
                .foregroundStyle(enabled ? Ink.accent : Ink.dim)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct QuietButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Face.label(12))
                .foregroundStyle(Ink.dim)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

struct Meter: View {
    var value: Int
    var total: Int
    var tint: Color = Ink.accent
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().fill(Ink.rule)
                Rectangle()
                    .fill(tint)
                    .frame(width: geo.size.width * fraction)
            }
        }
        .frame(height: height)
    }

    private var fraction: CGFloat {
        guard total > 0 else { return 0 }
        return max(0, min(1, CGFloat(value) / CGFloat(total)))
    }
}

struct Chip: View {
    let text: String
    var tint: Color = Ink.dim

    var body: some View {
        Text(text)
            .font(Face.label(10))
            .tracking(1.2)
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .overlay(
                RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1)
            )
    }
}

// MARK: - Haptics

enum Tap {
    static func ok() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    static func settle() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }

    static func missed() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        #endif
    }
}
