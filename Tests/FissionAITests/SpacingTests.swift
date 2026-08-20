import Testing
import FissionAI
import ValoricIR

// ── Spacing Tests ────────────────────────────────────────────────────

struct SpacingTests {

    @Test
    func testResponsiveSpacing() {
        let compact = LayoutContext(containerWidth: 320, containerHeight: 568, breakpoint: .compact)
        let regular = LayoutContext(containerWidth: 768, containerHeight: 1024, breakpoint: .regular)
        let wide = LayoutContext(containerWidth: 1440, containerHeight: 900, breakpoint: .wide)

        let compactPage = defaultSpacingRules[.page]?.resolve(compact) ?? 0
        let regularPage = defaultSpacingRules[.page]?.resolve(regular) ?? 0
        let widePage = defaultSpacingRules[.page]?.resolve(wide) ?? 0

        #expect(compactPage == 16)
        #expect(regularPage == 24)
        #expect(widePage == 32)
    }

    @Test
    func testResponsiveSpacingMonotonic() {
        let compact = LayoutContext(containerWidth: 320, containerHeight: 568, breakpoint: .compact)
        let regular = LayoutContext(containerWidth: 768, containerHeight: 1024, breakpoint: .regular)
        let wide = LayoutContext(containerWidth: 1440, containerHeight: 900, breakpoint: .wide)

        let c = defaultSpacingRules[.page]?.resolve(compact) ?? 0
        let r = defaultSpacingRules[.page]?.resolve(regular) ?? 0
        let w = defaultSpacingRules[.page]?.resolve(wide) ?? 0

        #expect(c < r)
        #expect(r < w)
    }

    @Test
    func testContentScaleAffectsSpacing() {
        let normal = LayoutContext(containerWidth: 375, containerHeight: 812, contentScale: 1.0)
        let large = LayoutContext(containerWidth: 375, containerHeight: 812, contentScale: 2.0)

        let normalSpacing = defaultSpacingRules[.betweenGroups]?.resolve(normal) ?? 0
        let largeSpacing = defaultSpacingRules[.betweenGroups]?.resolve(large) ?? 0

        #expect(largeSpacing > normalSpacing)
        #expect(largeSpacing == normalSpacing * 2)
    }

    @Test
    func testBreakpointDetection() {
        #expect(breakpoint(forWidth: 320) == .compact)
        #expect(breakpoint(forWidth: 768) == .regular)
        #expect(breakpoint(forWidth: 1440) == .wide)
    }

    @Test
    func testBreakpointBoundaries() {
        #expect(breakpoint(forWidth: 599) == .compact)
        #expect(breakpoint(forWidth: 600) == .regular)
        #expect(breakpoint(forWidth: 999) == .regular)
        #expect(breakpoint(forWidth: 1000) == .wide)
    }

    @Test
    func testFixedSpacingRanks() {
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        #expect(defaultSpacingRules[.micro]?.resolve(ctx) == 2)
        #expect(defaultSpacingRules[.inline]?.resolve(ctx) == 4)
        #expect(defaultSpacingRules[.withinGroup]?.resolve(ctx) == 8)
        #expect(defaultSpacingRules[.groupPad]?.resolve(ctx) == 12)
        #expect(defaultSpacingRules[.betweenGroups]?.resolve(ctx) == 16)
        #expect(defaultSpacingRules[.betweenSections]?.resolve(ctx) == 24)
    }

    @Test
    func testAdaptiveRule() {
        let compact = SpacingRule(.page) { _ in 16 }
        let regular = SpacingRule(.page) { _ in 24 }
        let wide = SpacingRule(.page) { _ in 32 }

        let rule = AdaptiveRule(compact: compact, regular: regular, wide: wide)

        let c = rule.resolve(for: LayoutContext(containerWidth: 320, containerHeight: 568, breakpoint: .compact))
        let r = rule.resolve(for: LayoutContext(containerWidth: 768, containerHeight: 1024, breakpoint: .regular))
        let w = rule.resolve(for: LayoutContext(containerWidth: 1440, containerHeight: 900, breakpoint: .wide))

        #expect(c == 16)
        #expect(r == 24)
        #expect(w == 32)
    }
}

// ── Intrinsic Size Tests ─────────────────────────────────────────────

struct IntrinsicSizeTests {

    @Test
    func testIntrinsicSizes() {
        let button = Node(id: "btn", k: .button(label: "Buy", act: .set(cell: "x", to: .bool(true))))
        let size = intrinsicSize(for: button)
        #expect(size.width == 88)
        #expect(size.height == 44)
    }

    @Test
    func testIntrinsicSizesFromRole() {
        let heading = Node(id: "h", k: .text(content: "Title"), role: .head)
        let size = intrinsicSize(for: heading)
        #expect(size.height == 28)
    }

    @Test
    func testIntrinsicImageSize() {
        let img = Node(id: "img", k: .img(src: "hero.png", alt: "Hero"))
        let size = intrinsicSize(for: img)
        #expect(size.width == 120)
        #expect(size.height == 120)
    }

    @Test
    func testIntrinsicInputSize() {
        let input = Node(id: "input", k: .input(cell: "name", placeholder: "Name"))
        let size = intrinsicSize(for: input)
        #expect(size.width == 200)
        #expect(size.height == 36)
    }

    @Test
    func testIntrinsicNavSize() {
        let nav = Node(id: "nav", k: .text(content: "Back"), role: .nav)
        let size = intrinsicSize(for: nav)
        #expect(size.width == 44)
        #expect(size.height == 44)
    }

    @Test
    func testIntrinsicUnknownNode() {
        let node = Node(id: "x", k: .divider)
        let size = intrinsicSize(for: node)
        #expect(size.height == 1)
    }
}
