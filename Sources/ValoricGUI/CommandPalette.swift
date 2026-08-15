/// ⌘K — the universal command doorway.
/// Alfred-class palette over the command registry.

import SwiftUI

public struct CommandPalette: View {
    public let t: Token
    @Binding var isOpen: Bool
    @State private var query = ""

    public static let commands: [Command] = [
        Command(name: "Insert Stack", shortcut: "⌘S"),
        Command(name: "Insert Text", shortcut: "⌘T"),
        Command(name: "Insert Button", shortcut: "⌘B"),
        Command(name: "Insert Input", shortcut: "⌘I"),
        Command(name: "Insert Image", shortcut: "⌘G"),
        Command(name: "Preview", shortcut: "⌘P"),
        Command(name: "Publish", shortcut: "⌘⇧P"),
        Command(name: "Reset", shortcut: "⌘R"),
        Command(name: "Share", shortcut: "⌘⇧S"),
        Command(name: "History", shortcut: "⌘H"),
        Command(name: "Theme", shortcut: "⌘L"),
    ]

    public init(isOpen: Binding<Bool>, t: Token) {
        self._isOpen = isOpen; self.t = t
    }

    var filtered: [Command] {
        query.isEmpty ? Self.commands : Self.commands.filter { $0.name.lowercased().contains(query.lowercased()) }
    }

    public var body: some View {
        ZStack {
            if isOpen {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture { isOpen = false }

                VStack(spacing: 0) {
                    // Search
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(t.textFaint)
                        Inp("Type a command...", text: $query, t: t) {}
                    }
                    .padding(12)
                    .background(t.surface)
                    .clipShape(RoundedRectangle(cornerRadius: t.radius("panel")))
                    .overlay(
                        RoundedRectangle(cornerRadius: t.radius("panel"))
                            .stroke(t.borderStrong, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
                    .frame(width: 560)

                    // Results
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(filtered) { cmd in
                                HStack {
                                    Text(cmd.name)
                                        .font(.system(size: t.body))
                                        .foregroundColor(t.text)
                                    Spacer()
                                    Text(cmd.shortcut)
                                        .font(.system(size: t.caption))
                                        .foregroundColor(t.textFaint)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(t.surface2)
                                        .clipShape(RoundedRectangle(cornerRadius: t.radius("control")))
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(t.surface)
                            }
                        }
                    }
                    .frame(width: 560, height: 360)
                    .background(t.surface)
                    .clipShape(RoundedRectangle(cornerRadius: t.radius("panel")))
                    .overlay(
                        RoundedRectangle(cornerRadius: t.radius("panel"))
                            .stroke(t.borderStrong, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
                }
                .padding(.top, 100)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: isOpen)
    }
}

public struct Command: Identifiable, Sendable {
    public let id = UUID()
    public let name: String
    public let shortcut: String
    public init(name: String, shortcut: String) { self.name = name; self.shortcut = shortcut }
}
