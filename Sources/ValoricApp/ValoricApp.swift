/// Valoric — the main application entry point.
/// One document, three verbs, no export step.

import SwiftUI
import ValoricGUI

@main
public struct ValoricApp: App {
    @StateObject private var appState = AppState()

    public init() {}

    public var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .preferredColorScheme(appState.themeMode == .dark ? .dark : .light)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1280, height: 800)
    }
}

/// Application state — the single source of truth for the shell.
public class AppState: ObservableObject {
    @Published var themeMode: ThemeMode = .dark
    @Published var surface: AppSurface = .workspace
    @Published var commandPaletteOpen = false

    public init() {}
}

public enum AppSurface: String, Sendable {
    case mediaFactory = "Media Factory"
    case checkpoint = "Checkpoint"
    case workspace = "Workspace"
}

/// Root view — switches between surfaces.
public struct RootView: View {
    @EnvironmentObject var state: AppState

    public init() {}

    public var body: some View {
        ZStack {
            let t = Token(mode: state.themeMode)

            switch state.surface {
            case .mediaFactory:
                MediaFactory(t: t)
            case .checkpoint:
                Checkpoint(t: t)
            case .workspace:
                Workspace(t: t)
            }

            CommandPalette(isOpen: $state.commandPaletteOpen, t: t)
        }
        .onKeyPress("k") {
            state.commandPaletteOpen.toggle()
            return .handled
        }
        .onKeyPress("1") {
            state.surface = .mediaFactory; return .handled
        }
        .onKeyPress("2") {
            state.surface = .checkpoint; return .handled
        }
        .onKeyPress("3") {
            state.surface = .workspace; return .handled
        }
    }
}
