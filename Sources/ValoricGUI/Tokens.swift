/// Design token system — closed sets, exact values.
/// Every pixel is a token resolved from a named scale, never a literal.

import SwiftUI
import ValoricKernel

public enum ThemeMode: String, Sendable { case dark, light }

/// Resolves tokens for the current theme.
public struct Token {
    public let mode: ThemeMode

    public init(mode: ThemeMode) { self.mode = mode }

    // ── Color ─────────────────────────────────────────────────────────

    func color(_ key: String) -> Color {
        let palette = mode == .dark ? Theme.dark : Theme.light
        guard let hex = palette[key] else { return .clear }
        return Color(hex: hex)
    }

    public var bg: Color { color("color:bg") }
    public var surface: Color { color("color:surface") }
    public var surface2: Color { color("color:surface-2") }
    public var border: Color { color("color:border") }
    public var borderStrong: Color { color("color:border-strong") }
    public var text: Color { color("color:text") }
    public var textDim: Color { color("color:text-dim") }
    public var textFaint: Color { color("color:text-faint") }
    public var accent: Color { color("color:accent") }
    public var accentHover: Color { color("color:accent-hover") }
    public var accentPressed: Color { color("color:accent-pressed") }
    public var danger: Color { color("color:danger") }

    // ── Typography ────────────────────────────────────────────────────

    public func fontSize(_ key: String) -> CGFloat {
        CGFloat(Theme.typeScale[key] ?? 13)
    }

    public var display: CGFloat { fontSize("display") }
    public var title: CGFloat { fontSize("title") }
    public var heading: CGFloat { fontSize("heading") }
    public var body: CGFloat { fontSize("body") }
    public var label: CGFloat { fontSize("label") }
    public var caption: CGFloat { fontSize("caption") }

    // ── Spacing ───────────────────────────────────────────────────────

    public func spacing(_ value: Int) -> CGFloat { CGFloat(value) }
    public func spacing(_ value: CGFloat) -> CGFloat { value }

    // ── Radius ────────────────────────────────────────────────────────

    public func radius(_ key: String) -> CGFloat {
        switch key {
        case "control": return 2
        case "card": return 4
        case "panel": return 6
        case "dialog": return 8
        case "pill": return 999
        default: return 4
        }
    }

    // ── Motion ────────────────────────────────────────────────────────

    public func motion(_ key: String) -> Double {
        Double(Theme.motion[key] ?? 150) / 1000.0
    }
}

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
