/// System B: Checkpoint — the Launch Checkpoint.
/// Minimalist light-mode launchpad for rapid brief entry.

import SwiftUI

public struct Checkpoint: View {
    public let t: Token
    @State private var prompt = ""
    @State private var running = false

    static let recents = [
        "a counter with one button that adds one",
        "a restaurant menu with photos",
        "a portfolio with three projects",
        "a booking form with date picker",
    ]

    public init(t: Token) { self.t = t }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 8) {
                Text("Valoric")
                    .font(.system(size: t.display, weight: .bold))
                    .foregroundColor(t.text)
                Text("one user completes prompt → edit → agent → history → publish, on one document")
                    .font(.system(size: t.caption))
                    .foregroundColor(t.textFaint)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 48)
            .padding(.bottom, 32)

            // Recent prompts
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.recents, id: \.self) { recent in
                        Text(recent)
                            .font(.system(size: t.caption))
                            .foregroundColor(t.textDim)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(t.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: t.radius("pill")))
                            .onTapGesture { prompt = recent }
                    }
                }
                .padding(.horizontal, 32)
            }
            .padding(.bottom, 24)

            // Input
            HStack(spacing: 12) {
                Inp("Describe your app...", text: $prompt, t: t) { run() }
                    .frame(width: 480)
                Btn("run", kind: .primary, t: t) { run() }
            }
            .padding(.bottom, 48)

            if running {
                ProgressView()
                    .progressViewStyle(.linear)
                    .frame(width: 200)
                    .tint(t.accent)
            }

            Spacer()

            // Footer
            StatusStrip(left: "local", right: "offline", t: t)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(t.bg)
    }

    func run() {
        guard !prompt.isEmpty else { return }
        running = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            running = false
        }
    }
}
