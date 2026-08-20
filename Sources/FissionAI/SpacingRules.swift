/// Spacing rules and layout context.
/// Rules are data — a theme is a rule set. Enables fluid/responsive spacing.

import Foundation
import ValoricIR

// ── Rect (cross-platform, no CGRect dependency) ─────────────────────

public struct Rect: Sendable {
    public let minX: Double
    public let minY: Double
    public let maxX: Double
    public let maxY: Double

    public init(minX: Double, minY: Double, maxX: Double, maxY: Double) {
        self.minX = minX; self.minY = minY; self.maxX = maxX; self.maxY = maxY
    }

    public init(origin: Point, size: Size) {
        self.minX = origin.x; self.minY = origin.y
        self.maxX = origin.x + size.width; self.maxY = origin.y + size.height
    }

    public var width: Double { maxX - minX }
    public var height: Double { maxY - minY }
}

public struct Point: Sendable {
    public let x: Double
    public let y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

public struct Size: Sendable {
    public let width: Double
    public let height: Double
    public init(width: Double, height: Double) { self.width = width; self.height = height }
}

// ── Layout Context ───────────────────────────────────────────────────

public struct LayoutContext: Sendable {
    public let containerWidth: Double
    public let containerHeight: Double
    public let contentScale: Double
    public let breakpoint: Breakpoint

    public enum Breakpoint: Sendable { case compact, regular, wide }

    public init(
        containerWidth: Double,
        containerHeight: Double,
        contentScale: Double = 1.0,
        breakpoint: Breakpoint = .regular
    ) {
        self.containerWidth = containerWidth
        self.containerHeight = containerHeight
        self.contentScale = contentScale
        self.breakpoint = breakpoint
    }
}

public func breakpoint(forWidth width: Double) -> LayoutContext.Breakpoint {
    switch width {
    case ..<600: return .compact
    case 600..<1000: return .regular
    default: return .wide
    }
}

// ── Spacing Rule ─────────────────────────────────────────────────────

public struct SpacingRule: Sendable {
    public let rank: SpaceRank
    public let resolve: @Sendable (LayoutContext) -> Double

    public init(_ rank: SpaceRank, _ resolve: @escaping @Sendable (LayoutContext) -> Double) {
        self.rank = rank
        self.resolve = resolve
    }
}

public let defaultSpacingRules: [SpaceRank: SpacingRule] = [
    .micro: SpacingRule(.micro) { _ in 2 },
    .inline: SpacingRule(.inline) { _ in 4 },
    .withinGroup: SpacingRule(.withinGroup) { ctx in 8 * ctx.contentScale },
    .groupPad: SpacingRule(.groupPad) { ctx in 12 * ctx.contentScale },
    .betweenGroups: SpacingRule(.betweenGroups) { ctx in 16 * ctx.contentScale },
    .betweenSections: SpacingRule(.betweenSections) { ctx in 24 * ctx.contentScale },
    .page: SpacingRule(.page) { ctx in
        switch ctx.breakpoint {
        case .compact: return 16
        case .regular: return 24
        case .wide: return 32
        }
    },
]

// ── Adaptive Rule ────────────────────────────────────────────────────

public struct AdaptiveRule: Sendable {
    public let compact: SpacingRule
    public let regular: SpacingRule
    public let wide: SpacingRule

    public init(compact: SpacingRule, regular: SpacingRule, wide: SpacingRule) {
        self.compact = compact; self.regular = regular; self.wide = wide
    }

    public func resolve(for context: LayoutContext) -> Double {
        switch context.breakpoint {
        case .compact: return compact.resolve(context)
        case .regular: return regular.resolve(context)
        case .wide: return wide.resolve(context)
        }
    }
}
