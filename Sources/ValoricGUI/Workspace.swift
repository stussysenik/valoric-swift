/// System C: Workspace — the unified workspace.
/// Three modes (Design, Logic, Motion) with persistent bottom rail.

import SwiftUI
import ValoricIR

public enum WorkspaceMode: String, Sendable { case design, logic, motion }

public struct Workspace: View {
    public let t: Token
    @State private var mode: WorkspaceMode = .design
    @State private var zoom = 100
    @State private var themeMode: ThemeMode = .dark
    @State private var deviceKind: DeviceKind = .iphone
    @State private var showLeftPanel = true
    @State private var showRightPanel = true
    @StateObject private var factory = FactoryState()

    public init(t: Token) { self.t = t }

    public var body: some View {
        VStack(spacing: 0) {
            // Top toolbar
            topToolbar

            Div(t: t)

            // Main area
            HStack(spacing: 0) {
                if showLeftPanel {
                    leftPanel
                    Rectangle().fill(t.border).frame(width: 1)
                }

                // Canvas — live IR render or grid
                Group {
                    if let app = factory.irApp {
                        IrView(app: app, t: t)
                    } else {
                        canvas
                    }
                }

                // Factory panel (right)
                FactoryPanel(factory: factory, t: t)

                if showRightPanel {
                    Rectangle().fill(t.border).frame(width: 1)
                    rightPanel
                }
            }

            Div(t: t)

            // History scrubber (hypertime)
            if factory.historyCount > 1 {
                historyScrubber
            }

            // Bottom rail
            bottomRail

            // Status strip
            StatusStrip(left: mode.rawValue, right: "\(zoom)%", t: t)
        }
        .background(t.bg)
    }

    var topToolbar: some View {
        HStack(spacing: 16) {
            // Left cluster
            HStack(spacing: 8) {
                Text("Untitled")
                    .font(.system(size: t.label, weight: .semibold))
                    .foregroundColor(t.text)
                Btn("Insert", kind: .ghost, t: t) {}
            }

            Spacer()

            // Center cluster
            HStack(spacing: 4) {
                Btn("−", kind: .ghost, t: t) { zoom = max(25, zoom - 25) }
                Text("\(zoom)%")
                    .font(.system(size: t.caption))
                    .foregroundColor(t.textFaint)
                    .frame(width: 40)
                Btn("+", kind: .ghost, t: t) { zoom = min(400, zoom + 25) }
            }

            Spacer()

            // Right cluster
            HStack(spacing: 8) {
                Btn(themeMode == .dark ? "Mono" : "Theme", kind: .ghost, t: t) {
                    themeMode = themeMode == .dark ? .light : .dark
                }
                Btn(deviceKind == .iphone ? "iPhone" : "Mac", kind: .ghost, t: t) {
                    deviceKind = deviceKind == .iphone ? .mac : .iphone
                }
                Btn("Undo", kind: .ghost, t: t) { factory.undo() }
                    .disabled(!factory.canUndo)
                Btn("Golem", kind: .ghost, t: t) {}
                Btn("History", kind: .ghost, t: t) {}
                Btn("Publish", kind: .primary, t: t) {}
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 40)
        .background(t.surface)
    }

    var leftPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Layers")
                .font(.system(size: t.label, weight: .semibold))
                .foregroundColor(t.textDim)
                .padding(12)
            Div(t: t)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    layerRow("Screen", icon: "rectangle")
                    layerRow("Stack", icon: "rectangle.stack")
                    layerRow("Text", icon: "textformat")
                    layerRow("Button", icon: "rectangle.and.hand.point.up.left")
                }
                .padding(8)
            }
        }
        .frame(width: 200)
        .background(t.surface)
    }

    var rightPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Inspector")
                .font(.system(size: t.label, weight: .semibold))
                .foregroundColor(t.textDim)
                .padding(12)
            Div(t: t)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let nodeId = factory.selectedNodeId {
                        inspectorRow("ID", value: nodeId)
                        Div(t: t).padding(.vertical, 4)
                    }
                    // Spacing controls
                    Text("Spacing")
                        .font(.system(size: t.caption))
                        .foregroundColor(t.textFaint)
                    StepperBinding(
                        label: "Pad",
                        value: .withinGroup,
                        t: t
                    ) { newRank in
                        factory.mutate { app in
                            setNodeStyle(app, factory.selectedNodeId ?? "", IrStyle(pad: newRank))
                        }
                    }
                    // Color control
                    Text("Style")
                        .font(.system(size: t.caption, weight: .medium))
                        .foregroundColor(t.textFaint)
                        .padding(.top, 8)
                    HStack(spacing: 8) {
                        ForEach(["accent", "danger", "text", "surface"], id: \.self) { color in
                            Button(action: {
                                factory.mutate { app in
                                    setNodeStyle(app, factory.selectedNodeId ?? "", IrStyle(fg: color))
                                }
                            }) {
                                RoundedRectangle(cornerRadius: t.radius("control"))
                                    .fill(colorValue(color))
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: t.radius("control"))
                                            .stroke(t.border, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(12)
            }
        }
        .frame(width: 200)
        .background(t.surface)
    }

    var canvas: some View {
        ZStack {
            // Grid background
            t.bg

            // Infinite grid pattern
            Canvas { context, size in
                let gridSize: CGFloat = 16
                context.stroke(
                    Path { path in
                        for x in stride(from: 0, to: size.width, by: gridSize) {
                            path.move(to: CGPoint(x: x, y: 0))
                            path.addLine(to: CGPoint(x: x, y: size.height))
                        }
                        for y in stride(from: 0, to: size.height, by: gridSize) {
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: size.width, y: y))
                        }
                    },
                    with: .color(t.border.opacity(0.3)),
                    lineWidth: 0.5
                )
            }

            // Live IR render in device frame
            if let app = factory.irApp {
                DeviceFrame(device: deviceKind, t: t) {
                    IrView(app: app, t: t)
                        .onTapGesture {
                            factory.selectedNodeId = nil
                        }
                }
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.95).combined(with: .opacity),
                    removal: .opacity
                ))
                .animation(.easeOut(duration: t.motion("base")), value: factory.irApp)
            } else {
                // Placeholder
                DeviceFrame(device: deviceKind, t: t) {
                    VStack(spacing: 16) {
                        Text("Describe your app in the Factory")
                            .font(.system(size: t.title))
                            .foregroundColor(t.textDim)
                            .multilineTextAlignment(.center)
                        Btn("Load Sample", kind: .primary, t: t) {
                            factory.loadSample()
                        }
                    }
                    .padding(32)
                }
                .transition(.opacity)
            }
        }
    }

    var bottomRail: some View {
        HStack(spacing: 0) {
            ForEach([WorkspaceMode.design, .logic, .motion], id: \.self) { m in
                Button(action: { mode = m }) {
                    VStack(spacing: 4) {
                        Image(systemName: m.icon)
                            .font(.system(size: 16))
                        Text(m.label)
                            .font(.system(size: t.caption))
                    }
                    .foregroundColor(mode == m ? t.accent : t.textDim)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(height: 48)
        .background(t.surface)
    }

    var historyScrubber: some View {
        HStack(spacing: 8) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 12))
                .foregroundColor(t.textFaint)

            Slider(
                value: Binding(
                    get: { Double(factory.historyIndex) },
                    set: { factory.viewHistory(Int($0)) }
                ),
                in: 0...Double(max(factory.historyCount - 1, 1)),
                step: 1
            )
            .accentColor(t.accent)

            Text("\(factory.historyIndex + 1)/\(factory.historyCount)")
                .font(.system(size: t.caption, design: .monospaced))
                .foregroundColor(factory.isViewingHistory ? t.accent : t.textFaint)
                .frame(width: 44)

            if factory.isViewingHistory {
                Btn("Latest", kind: .ghost, t: t) {
                    factory.returnToLatest()
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(t.surface)
    }

    func layerRow(_ name: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundColor(t.textDim)
            Text(name)
                .font(.system(size: t.label))
                .foregroundColor(t.text)
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(t.surface2)
        .clipShape(RoundedRectangle(cornerRadius: t.radius("control")))
    }

    func inspectorRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: t.caption))
                .foregroundColor(t.textFaint)
            Spacer()
            Text(value)
                .font(.system(size: t.caption, weight: .medium))
                .foregroundColor(t.text)
        }
    }
}

extension WorkspaceMode {
    var icon: String {
        switch self {
        case .design: return "paintbrush"
        case .logic: return "arrow.triangle.branch"
        case .motion: return "waveform"
        }
    }
    var label: String {
        switch self {
        case .design: return "Design"
        case .logic: return "Logic"
        case .motion: return "Motion"
        }
    }
}
