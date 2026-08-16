/// FactoryPanel — the control surface for the vertical slice.
/// Spec input → brief → target → run → gate log → emitted code → live preview.

import SwiftUI
import ValoricKernel
import ValoricIR

public struct FactoryPanel: View {
    @ObservedObject var factory: FactoryState
    public let t: Token

    public init(factory: FactoryState, t: Token) {
        self.factory = factory
        self.t = t
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("Factory")
                    .font(.system(size: t.label, weight: .semibold))
                    .foregroundColor(t.textDim)
                Spacer()
                Text(factory.phase.rawValue)
                    .font(.system(size: t.caption))
                    .foregroundColor(t.accent)
            }
            .padding(12)
            Div(t: t)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // Spec input
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DESIGN.md")
                            .font(.system(size: t.caption))
                            .foregroundColor(t.textFaint)
                        TextEditor(text: $factory.specText)
                            .font(.system(size: 11, design: .monospaced))
                            .frame(height: 120)
                            .background(t.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: t.radius("control")))
                    }

                    // Brief input
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Brief")
                            .font(.system(size: t.caption))
                            .foregroundColor(t.textFaint)
                        Inp("Describe your app...", text: $factory.brief, t: t)
                    }

                    // Target selector
                    HStack(spacing: 8) {
                        ForEach([Target.swiftUI, .react, .flutter], id: \.self) { tgt in
                            Button(action: {
                                factory.target = tgt
                                factory.reEmit()
                            }) {
                                Text(tgt.name)
                                    .font(.system(size: t.caption, weight: .medium))
                                    .foregroundColor(factory.target == tgt ? .white : t.textDim)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(factory.target == tgt ? t.accent : t.surface2)
                                    .clipShape(RoundedRectangle(cornerRadius: t.radius("control")))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Run button
                    Btn("Run Pipeline", kind: .primary, t: t) {
                        Task { await factory.runPipeline() }
                    }

                    // Export
                    if !factory.emittedCode.isEmpty {
                        Btn("Export", kind: .secondary, t: t) {
                            export(code: factory.emittedCode, target: factory.target)
                        }
                    }

                    // Load sample
                    Btn("Load Sample", kind: .ghost, t: t) {
                        factory.loadSample()
                    }

                    // Gate log
                    if !factory.gateLog.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(factory.gateLog, id: \.self) { log in
                                Text(log)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(log.hasPrefix("✓") ? t.text : t.danger)
                            }
                        }
                        .padding(8)
                        .background(t.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: t.radius("control")))
                    }

                    // Error
                    if let err = factory.errorMessage {
                        Text(err)
                            .font(.system(size: t.caption))
                            .foregroundColor(t.danger)
                    }

                    // Emitted code
                    if !factory.emittedCode.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Emitted \(factory.target.name)")
                                .font(.system(size: t.caption))
                                .foregroundColor(t.textFaint)
                            ScrollView {
                                Text(factory.emittedCode)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(t.text)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(8)
                            }
                            .frame(height: 160)
                            .background(t.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: t.radius("control")))
                        }
                    }
                }
                .padding(12)
            }
        }
        .frame(width: 320)
        .background(t.surface)
    }
}

extension Target {
    var name: String {
        switch self {
        case .swiftUI: return "SwiftUI"
        case .react: return "React"
        case .flutter: return "Flutter"
        case .metal: return "Metal"
        }
    }
}
