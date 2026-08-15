/// System A: Media Factory — the Launch Loop.
/// Dark-mode professional interface for continuous generative pipelines.

import SwiftUI

public struct MediaFactory: View {
    public let t: Token
    @State private var prompt = ""
    @State private var generating = false
    @State private var status = "VALID"
    @State private var stage = 0

    static let stages = ["Ingest", "Editorial", "Graphics", "Audio", "Review", "Playout", "Archive", "Rights", "QC"]

    public init(t: Token) { self.t = t }

    public var body: some View {
        HStack(spacing: 0) {
            // Left rail — pipeline stages
            pipelineRail

            // Main canvas
            mainCanvas

            // Right rail — document status
            statusRail
        }
        .background(t.bg)
    }

    var pipelineRail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Pipeline")
                .font(.system(size: t.label, weight: .semibold))
                .foregroundColor(t.textDim)
                .padding(12)
            Div(t: t)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(Self.stages.enumerated()), id: \.offset) { idx, name in
                        HStack(spacing: 8) {
                            Text("\(idx + 1)")
                                .font(.system(size: t.caption, weight: .medium))
                                .foregroundColor(idx == stage ? t.accent : t.textFaint)
                            Text(name)
                                .font(.system(size: t.label))
                                .foregroundColor(idx == stage ? t.text : t.textDim)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(idx == stage ? t.surface2 : .clear)
                    }
                }
            }
        }
        .frame(width: 180)
        .background(t.surface)
    }

    var mainCanvas: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                Text("Media Factory")
                    .font(.system(size: t.title, weight: .semibold))
                    .foregroundColor(t.text)
                Spacer()
                Lbl("production", size: .caption, t: t)
            }
            .padding(16)
            .background(t.surface)

            Div(t: t)

            // Canvas area
            VStack(spacing: 24) {
                Spacer()
                VStack(spacing: 16) {
                    Lbl("Describe your production", size: .heading, t: t)
                    HStack(spacing: 8) {
                        Inp("A restaurant menu with photos and prices...", text: $prompt, t: t) {
                            generate()
                        }
                        .frame(width: 400)
                        Btn("Propose", kind: .primary, t: t) { generate() }
                    }
                    if generating {
                        Lbl("Generating...", size: .caption, t: t)
                    }
                }
                .padding(32)
                .background(t.surface)
                .clipShape(RoundedRectangle(cornerRadius: t.radius("panel")))
                .overlay(
                    RoundedRectangle(cornerRadius: t.radius("panel"))
                        .stroke(t.border, lineWidth: 1)
                )
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(t.bg)
        }
    }

    var statusRail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Status")
                .font(.system(size: t.label, weight: .semibold))
                .foregroundColor(t.textDim)
                .padding(12)
            Div(t: t)
            VStack(alignment: .leading, spacing: 12) {
                statusRow("State", status)
                statusRow("Fold", "deterministic")
                statusRow("Seq", "42")
                statusRow("Writer", "human")
            }
            .padding(12)
            Spacer()
        }
        .frame(width: 180)
        .background(t.surface)
    }

    func statusRow(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: t.caption)).foregroundColor(t.textFaint)
            Text(value).font(.system(size: t.label, weight: .medium)).foregroundColor(t.text)
        }
    }

    func generate() {
        guard !prompt.isEmpty else { return }
        generating = true
        status = "GENERATING"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            generating = false
            status = "VALID"
            stage = (stage + 1) % Self.stages.count
        }
    }
}
