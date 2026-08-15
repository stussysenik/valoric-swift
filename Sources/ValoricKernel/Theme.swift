/// Theme validation — the design token contract.
/// Closed sets. A new token is a decision, not a convenience.

public struct Theme {
    /// Validate a path references a legal token.
    public static func validate(_ path: String) throws {
        let legal = [
            "color:bg", "color:surface", "color:surface-2",
            "color:border", "color:border-strong",
            "color:text", "color:text-dim", "color:text-faint",
            "color:accent", "color:accent-hover", "color:accent-pressed",
            "color:danger",
            "type:display", "type:title", "type:heading",
            "type:body", "type:label", "type:caption",
            "radius:control", "radius:card", "radius:panel",
            "radius:dialog", "radius:pill",
            "motion:instant", "motion:fast", "motion:base",
            "motion:slow", "motion:deliberate",
        ]
        if !legal.contains(path) {
            throw Refusal(rule: "unknown_token", path: path)
        }
    }

    /// The spacing scale — strict 8-point grid.
    public static let spacing: [Int] = [2, 4, 8, 12, 16, 24, 32, 48, 64]

    /// Validate a spacing value is on the grid.
    public static func validateSpacing(_ value: Int) throws {
        if !spacing.contains(value) {
            throw Refusal(rule: "off_grid_spacing", path: String(value))
        }
    }

    /// Type scale values in px.
    public static let typeScale: [String: Int] = [
        "display": 28, "title": 20, "heading": 15,
        "body": 13, "label": 12, "caption": 11,
    ]

    /// Motion durations in ms.
    public static let motion: [String: Int] = [
        "instant": 0, "fast": 90, "base": 150,
        "slow": 240, "deliberate": 360,
    ]

    /// Dark theme color values.
    public static let dark: [String: UInt32] = [
        "color:bg": 0x0E0E10, "color:surface": 0x17171C,
        "color:surface-2": 0x1F1F26, "color:border": 0x2C2C35,
        "color:border-strong": 0x3A3A45, "color:text": 0xEDEDF0,
        "color:text-dim": 0x9A9AA6, "color:text-faint": 0x63636E,
        "color:accent": 0x5C7CFF, "color:accent-hover": 0x7192FF,
        "color:accent-pressed": 0x4665E0, "color:danger": 0xFF5C5C,
    ]

    /// Light theme color values.
    public static let light: [String: UInt32] = [
        "color:bg": 0xFFFFFF, "color:surface": 0xF7F7F8,
        "color:surface-2": 0xE5E5E8, "color:border": 0xD4D4D9,
        "color:border-strong": 0xC2C2CC, "color:text": 0x111118,
        "color:text-dim": 0x575766, "color:text-faint": 0x8E8E99,
        "color:accent": 0x5C7CFF, "color:accent-hover": 0x4665E0,
        "color:accent-pressed": 0x2C4299, "color:danger": 0xE53935,
    ]

    /// Working set — the tokens actively in use.
    public static let workingSet: [String] = [
        "color:bg", "color:surface", "color:text", "color:text-dim",
        "color:accent", "color:border", "type:body", "type:heading",
    ]

    /// Active path — the currently focused token.
    public static let activePath = "color:accent"
}
