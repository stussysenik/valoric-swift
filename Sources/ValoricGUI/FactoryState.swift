/// FactoryState — the orchestration layer for the vertical slice.
/// Owns the pipeline: spec → parse → propose → gate → emit → render.

import SwiftUI
import ValoricKernel
import ValoricIR

/// The current phase of the factory pipeline.
enum FactoryPhase: String, Sendable {
    case idle = "Idle"
    case parsing = "Parsing"
    case proposing = "Proposing"
    case gating = "Gating"
    case repairing = "Repairing"
    case emitting = "Emitting"
    case rendering = "Rendering"
    case done = "Done"
}

/// Errors that can occur during factory operation.
enum FactoryError: Error, Sendable {
    case parseFailed(String)
    case gateFailed([Refusal])
    case emitFailed(String)
    case repairExhausted
}

/// The observable factory state driving the Workspace canvas.
@MainActor
public final class FactoryState: ObservableObject {
    @Published var phase: FactoryPhase = .idle
    @Published var specText: String = ""
    @Published var brief: String = ""
    @Published var irApp: IrApp?
    @Published var emittedCode: String = ""
    @Published var target: Target = .swiftUI
    @Published var errorMessage: String?
    @Published var gateLog: [String] = []
    @Published var selectedNodeId: String?
    @Published var historyIndex: Int = 0

    private let golem = Golem()
    private var undoStack: [IrApp] = []

    public var canUndo: Bool { undoStack.count > 1 }
    public var historyCount: Int { undoStack.count }
    public var isViewingHistory: Bool { historyIndex < undoStack.count - 1 }

    public init() {}

    /// Select a node in the IR tree (Inspector target).
    public func select(_ nodeId: String) {
        selectedNodeId = nodeId
    }

    /// Apply a node style mutation and refresh the emitted code.
    public func mutate(_ mutation: (IrApp) -> IrApp) {
        guard let app = irApp else { return }
        undoStack.append(app)
        irApp = mutation(app)
        historyIndex = undoStack.count - 1
        // Re-emit with new IR
        let config = EmitConfig(target: target, includePreview: true)
        emittedCode = emit(irApp!, config: config)
    }

    /// Undo the last mutation.
    public func undo() {
        guard undoStack.count > 1 else { return }
        undoStack.removeLast()
        irApp = undoStack.last
        historyIndex = undoStack.count - 1
        let config = EmitConfig(target: target, includePreview: true)
        if let app = irApp {
            emittedCode = emit(app, config: config)
        }
    }

    /// View a specific point in history (hypertime).
    public func viewHistory(_ index: Int) {
        guard index >= 0 && index < undoStack.count else { return }
        historyIndex = index
        irApp = undoStack[index]
        let config = EmitConfig(target: target, includePreview: true)
        emittedCode = emit(irApp!, config: config)
    }

    /// Return to the latest state.
    public func returnToLatest() {
        guard !undoStack.isEmpty else { return }
        irApp = undoStack.last
        historyIndex = undoStack.count - 1
        let config = EmitConfig(target: target, includePreview: true)
        emittedCode = emit(irApp!, config: config)
    }

    /// Re-emit for the current target without re-running the pipeline.
    public func reEmit() {
        guard let app = irApp else { return }
        let config = EmitConfig(target: target, includePreview: true)
        emittedCode = emit(app, config: config)
    }

    /// Load a sample spec for demonstration.
    public func loadSample() {
        specText = SampleSpec.counter
        brief = "a counter with one button that adds one"
    }

    /// Run the full pipeline: spec → parse → propose → gate → emit.
    public func runPipeline() async {
        phase = .parsing
        errorMessage = nil
        gateLog = []

        // 1. Parse spec
        do {
            let spec = try parseSpec(specText)
            let ir = try specToIr(spec)
            irApp = ir
            gateLog.append("✓ Spec parsed: \(spec.sections.count) sections")
        } catch {
            errorMessage = "Parse failed: \(error)"
            phase = .idle
            return
        }

        // 2. Golem proposes
        phase = .proposing
        let proposal = golem.propose(brief: brief, current: irApp!)
        gateLog.append("✓ Golem proposed: \(proposal.additions.count) additions")

        // 3. Gate
        phase = .gating
        let result = golem.gate(proposal, current: irApp!)

        if !result.passed {
            gateLog.append("✗ Gate refused: \(result.refusals.map { $0.render }.joined(separator: ", "))")

            // 4. Repair
            phase = .repairing
            let (repaired, repairedResult) = golem.generate(brief: brief, current: irApp!)
            if repairedResult.passed {
                gateLog.append("✓ Repair accepted")
                irApp = golem.apply(repaired, to: irApp!)
            } else {
                errorMessage = "Repair exhausted after 3 attempts"
                phase = .idle
                return
            }
        } else {
            gateLog.append("✓ Gate accepted")
            irApp = golem.apply(proposal, to: irApp!)
        }

        // 5. Emit
        phase = .emitting
        let config = EmitConfig(target: target, includePreview: true)
        emittedCode = emit(irApp!, config: config)
        gateLog.append("✓ Emitted \(target) code: \(emittedCode.split(separator: "\n").count) lines")

        phase = .done
    }

    /// Run from a brief only (no spec).
    public func runFromBrief() async {
        phase = .proposing
        errorMessage = nil
        gateLog = []

        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [])))
        let (proposal, result) = golem.generate(brief: brief, current: empty)

        if result.passed {
            gateLog.append("✓ Proposal accepted")
            irApp = golem.apply(proposal, to: empty)
        } else {
            gateLog.append("✗ Refused: \(result.refusals.map { $0.render }.joined(separator: ", "))")
            errorMessage = "Proposal refused"
            phase = .idle
            return
        }

        phase = .emitting
        emittedCode = emit(irApp!, config: EmitConfig(target: target))
        gateLog.append("✓ Emitted \(target) code")
        phase = .done
    }
}

/// Sample specs for demonstration.
enum SampleSpec {
    static let counter = """
    # App Counter
    ## Display
    - Text: 0
    ## Actions
    - Button: +1
    """

    static let restaurant = """
    # App Menu
    ## Header
    - Text: Bella Cuisine
    - Text: Italian Restaurant
    ## Dishes
    - Text: Margherita Pizza
    - Text: Carbonara
    - Text: Tiramisu
    ## Order
    - Button: Order Now
    """

    static let portfolio = """
    # App Portfolio
    ## Hero
    - Text: Jane Designer
    - Text: Product Design & Strategy
    ## Work
    - Text: Project One
    - Text: Project Two
    - Text: Project Three
    ## Contact
    - Button: Get in Touch
    - Input: your@email.com
    """
}
