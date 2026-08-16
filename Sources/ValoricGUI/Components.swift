/// Reusable components — stateless, token-driven.
/// Every interactive piece is a block from one library.

import SwiftUI
import ValoricIR
#if canImport(AppKit)
import AppKit
#endif

// ── Block ─────────────────────────────────────────────────────────────

/// The fundamental building block. Sized by its slot, never its content.
public struct Block<Content: View>: View {
    public let content: Content
    public let t: Token

    public init(t: Token, @ViewBuilder content: () -> Content) {
        self.t = t
        self.content = content()
    }

    public var body: some View {
        content
            .background(t.surface)
            .clipShape(RoundedRectangle(cornerRadius: t.radius("card")))
            .overlay(
                RoundedRectangle(cornerRadius: t.radius("card"))
                    .stroke(t.border, lineWidth: 1)
            )
    }
}

// ── Button ────────────────────────────────────────────────────────────

public struct Btn: View {
    public let label: String
    public let action: () -> Void
    public let t: Token
    public let kind: Kind

    public enum Kind { case primary, secondary, ghost, danger }

    public init(_ label: String, kind: Kind = .secondary, t: Token, action: @escaping () -> Void) {
        self.label = label; self.kind = kind; self.t = t; self.action = action
    }

    @State private var pressed = false

    public var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: t.label, weight: .medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(backgroundColor)
                .foregroundColor(foregroundColor)
                .clipShape(RoundedRectangle(cornerRadius: t.radius("pill")))
                .scaleEffect(pressed ? 0.95 : 1.0)
                .animation(.easeOut(duration: t.motion("fast")), value: pressed)
        }
        .buttonStyle(.plain)
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity) {
            // press ended
            pressed = false
        } onPressingChanged: { pressing in
            pressed = pressing
        }
    }

    var backgroundColor: Color {
        switch kind {
        case .primary: return t.accent
        case .secondary: return t.surface2
        case .ghost: return .clear
        case .danger: return t.danger
        }
    }

    var foregroundColor: Color {
        switch kind {
        case .primary: return .white
        case .secondary: return t.text
        case .ghost: return t.textDim
        case .danger: return .white
        }
    }
}

// ── Input ─────────────────────────────────────────────────────────────

public struct Inp: View {
    public let placeholder: String
    @Binding public var text: String
    public let t: Token
    public let onSubmit: (() -> Void)?

    public init(_ placeholder: String, text: Binding<String>, t: Token, onSubmit: (() -> Void)? = nil) {
        self.placeholder = placeholder; self._text = text; self.t = t; self.onSubmit = onSubmit
    }

    public var body: some View {
        TextField(placeholder, text: $text)
            .font(.system(size: t.body))
            .foregroundColor(t.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(t.surface2)
            .clipShape(RoundedRectangle(cornerRadius: t.radius("control")))
            .overlay(
                RoundedRectangle(cornerRadius: t.radius("control"))
                    .stroke(t.border, lineWidth: 1)
            )
            .onSubmit { onSubmit?() }
    }
}

// ── Label ─────────────────────────────────────────────────────────────

public struct Lbl: View {
    public let text: String
    public let t: Token
    public let size: Size

    public enum Size { case display, title, heading, body, label, caption }

    public init(_ text: String, size: Size = .body, t: Token) {
        self.text = text; self.size = size; self.t = t
    }

    public var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: weight))
            .foregroundColor(color)
    }

    var fontSize: CGFloat {
        switch size {
        case .display: return t.display
        case .title: return t.title
        case .heading: return t.heading
        case .body: return t.body
        case .label: return t.label
        case .caption: return t.caption
        }
    }

    var weight: Font.Weight {
        switch size {
        case .display, .title: return .semibold
        case .heading: return .medium
        default: return .regular
        }
    }

    var color: Color {
        switch size {
        case .display, .title, .heading: return t.text
        case .body, .label: return t.textDim
        case .caption: return t.textFaint
        }
    }
}

// ── Divider ───────────────────────────────────────────────────────────

public struct Div: View {
    public let t: Token
    public var body: some View { Rectangle().fill(t.border).frame(height: 1) }
}

// ── Status strip ──────────────────────────────────────────────────────

public struct StatusStrip: View {
    public let t: Token
    public let left: String
    public let right: String

    public init(left: String, right: String, t: Token) {
        self.left = left; self.right = right; self.t = t
    }

    public var body: some View {
        HStack {
            Text(left).font(.system(size: t.caption)).foregroundColor(t.textFaint)
            Spacer()
            Text(right).font(.system(size: t.caption)).foregroundColor(t.textFaint)
        }
        .padding(.horizontal, 12)
        .frame(height: 24)
        .background(t.surface)
    }
}

// ── Rail ──────────────────────────────────────────────────────────────

public struct Rail: View {
    public let t: Token
    public let title: String
    public let items: [String]
    public let content: (() -> any View)?

    public init(title: String, items: [String] = [], t: Token, @ViewBuilder content: @escaping () -> any View) {
        self.title = title; self.items = items; self.t = t; self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: t.label, weight: .semibold))
                .foregroundColor(t.textDim)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            Div(t: t)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    if let content { AnyView(content()) }
                    ForEach(items, id: \.self) { item in
                        Text(item)
                            .font(.system(size: t.caption))
                            .foregroundColor(t.textFaint)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                    }
                }
                .padding(.vertical, 8)
            }
        }
        .frame(width: 200)
        .background(t.surface)
    }
}

// ── Stepper binding ─────────────────────────────────────────────────

public struct StepperBinding: View {
    public let t: Token
    public let label: String
    @State private var rank: SpaceRank
    public let onChange: (SpaceRank) -> Void

    public init(label: String, value: SpaceRank, t: Token, onChange: @escaping (SpaceRank) -> Void) {
        self.label = label
        self._rank = State(initialValue: value)
        self.t = t
        self.onChange = onChange
    }

    public var body: some View {
        HStack {
            Text(label)
                .font(.system(size: t.caption))
                .foregroundColor(t.textFaint)
            Spacer()
            Button("−") {
                if let newRank = shiftRank(-1) {
                    rank = newRank
                    onChange(newRank)
                }
            }
            .buttonStyle(.plain)
            .foregroundColor(t.textDim)
            Text("\(rankPoints(rank))")
                .font(.system(size: t.caption))
                .foregroundColor(t.text)
                .frame(width: 24)
            Button("+") {
                if let newRank = shiftRank(1) {
                    rank = newRank
                    onChange(newRank)
                }
            }
            .buttonStyle(.plain)
            .foregroundColor(t.textDim)
        }
    }

    func shiftRank(_ delta: Int) -> SpaceRank? {
        let all: [SpaceRank] = [.micro, .inline, .withinGroup, .groupPad, .betweenGroups, .betweenSections, .page]
        guard let idx = all.firstIndex(of: rank) else { return nil }
        let newIdx = idx + delta
        guard newIdx >= 0 && newIdx < all.count else { return nil }
        return all[newIdx]
    }

    func rankPoints(_ rank: SpaceRank) -> Int {
        switch rank {
        case .micro: return 2
        case .inline: return 4
        case .withinGroup: return 8
        case .groupPad: return 12
        case .betweenGroups: return 16
        case .betweenSections: return 24
        case .page: return 32
        }
    }
}

func colorValue(_ name: String) -> Color {
    switch name {
    case "accent": return Color(hex: 0x5C7CFF)
    case "danger": return Color(hex: 0xFF5C5C)
    case "text": return Color(hex: 0x111118)
    case "surface": return Color(hex: 0xE5E5E8)
    default: return .clear
    }
}

// ── Device frame ─────────────────────────────────────────────────────

public enum DeviceKind: String, Sendable { case iphone, mac }

public struct DeviceFrame<Content: View>: View {
    public let device: DeviceKind
    public let content: Content
    public let t: Token

    public init(device: DeviceKind = .iphone, t: Token, @ViewBuilder content: () -> Content) {
        self.device = device
        self.t = t
        self.content = content()
    }

    public var body: some View {
        Group {
            if device == .iphone {
                iphoneBody
            } else {
                macBody
            }
        }
        .shadow(color: .black.opacity(0.2), radius: 20, y: 8)
    }

    @ViewBuilder
    var iphoneBody: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28)
                .fill(t.surface2)
                .frame(width: 375, height: 767)
            RoundedRectangle(cornerRadius: 20)
                .fill(t.bg)
                .frame(width: 359, height: 651)
                .overlay(
                    ScrollView { content.frame(width: 359) }
                        .frame(width: 359, height: 651)
                )
            Capsule().fill(t.surface2).frame(width: 120, height: 28).offset(y: -310)
            Capsule().fill(t.border).frame(width: 100, height: 4).offset(y: 350)
        }
        .scaleEffect(0.85)
    }

    @ViewBuilder
    var macBody: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Circle().fill(Color(hex: 0xFF5F57)).frame(width: 10, height: 10)
                Circle().fill(Color(hex: 0xFEBC2E)).frame(width: 10, height: 10)
                Circle().fill(Color(hex: 0x28C840)).frame(width: 10, height: 10)
            }
            .padding(.horizontal, 12)
            .frame(height: 28)
            .frame(maxWidth: .infinity)
            .background(t.surface2)

            ScrollView { content.frame(maxWidth: .infinity) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(t.bg)

            Rectangle().fill(t.surface2).frame(width: 80, height: 12)
            Rectangle().fill(t.surface2).frame(width: 120, height: 6).clipShape(Capsule())
        }
        .frame(width: 600, height: 420)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.border, lineWidth: 1))
    }
}

/// Export emitted code to a file via save dialog.
public func export(code: String, target: Target) {
    #if canImport(AppKit)
    let panel = NSSavePanel()
    panel.nameFieldStringValue = "Generated\(target.name).\(fileExtension(target))"
    panel.allowedContentTypes = [.plainText]
    panel.begin { result in
        if result == .OK, let url = panel.url {
            try? code.write(to: url, atomically: true, encoding: .utf8)
        }
    }
    #endif
}

func fileExtension(_ target: Target) -> String {
    switch target {
    case .swiftUI: return "swift"
    case .react: return "tsx"
    case .flutter: return "dart"
    case .metal: return "metal"
    }
}
