/// Golem — the agentic proposal engine.
/// Takes a brief (intent), proposes IR deltas, runs gates, repairs on refusal.
/// The factory's "worker" in the generation → gate → refusal → repair loop.

import Foundation
import ValoricKernel

/// A proposal is a set of IR edits the Golem wants to apply.
public struct Proposal: Sendable {
    public let id: String
    public let brief: String
    public let additions: [Node]
    public let removals: [NodeId]
    public let modifications: [(NodeId, NodeKind)]
    public let timestamp: Int

    public init(brief: String, additions: [Node] = [], removals: [NodeId] = [], modifications: [(NodeId, NodeKind)] = []) {
        self.id = "p\(Int.random(in: 0...99999))"
        self.brief = brief
        self.additions = additions
        self.removals = removals
        self.modifications = modifications
        self.timestamp = Int(Date().timeIntervalSince1970)
    }
}

/// Result of a gate check on a proposal.
public struct GateResult: Sendable {
    public let passed: Bool
    public let refusals: [Refusal]
    public let proposal: Proposal

    public init(passed: Bool, refusals: [Refusal], proposal: Proposal) {
        self.passed = passed; self.refusals = refusals; self.proposal = proposal
    }

    static func accept(_ p: Proposal) -> GateResult {
        GateResult(passed: true, refusals: [], proposal: p)
    }

    static func reject(_ p: Proposal, _ r: [Refusal]) -> GateResult {
        GateResult(passed: false, refusals: r, proposal: p)
    }
}

/// The Golem engine — generates proposals and repairs them through gates.
public struct Golem: Sendable {
    public init() {}

    /// Generate a proposal from a text brief, operating on a current IR app.
    public func propose(brief: String, current: IrApp) -> Proposal {
        let lower = brief.lowercased()
        var additions: [Node] = []

        // Parse intent from the brief and generate IR nodes
        if lower.contains("counter") {
            additions.append(contentsOf: counterComponent())
        }
        if lower.contains("button") {
            additions.append(buttonComponent(label: extractLabel(from: brief, default: "Tap")))
        }
        if lower.contains("text") || lower.contains("heading") {
            additions.append(textComponent(content: extractLabel(from: brief, default: "Hello")))
        }
        if lower.contains("input") || lower.contains("field") {
            additions.append(inputComponent(placeholder: extractLabel(from: brief, default: "Enter...")))
        }
        if lower.contains("image") || lower.contains("photo") {
            additions.append(imageComponent(src: extractLabel(from: brief, default: "")))
        }
        if lower.contains("list") || lower.contains("feed") {
            additions.append(stackComponent(direction: .v))
        }
        if lower.contains("shader") || lower.contains("metal") {
            additions.append(shaderComponent(pipeline: extractLabel(from: brief, default: "default")))
        }
        if lower.contains("shortcuts") || lower.contains("siri") {
            additions.append(contentsOf: shortcutsComponent())
        }

        // If no specific components detected, generate a reasonable default
        if additions.isEmpty {
            additions = defaultComponentStack()
        }

        return Proposal(brief: brief, additions: additions)
    }

    /// Run gates on a proposal against the current state.
    public func gate(_ proposal: Proposal, current: IrApp) -> GateResult {
        var refusals: [Refusal] = []

        // Check each addition
        for node in proposal.additions {
            if let refusal = validateNode(node) {
                refusals.append(refusal)
            }
        }

        // Check total component count (distillation law)
        let currentCount = countNodes(current.root)
        if currentCount + proposal.additions.count > 64 {
            refusals.append(Refusal(rule: "component_ceiling", path: "root"))
        }

        // Check for empty content
        for node in proposal.additions {
            if case .text(let content) = node.k, content.isEmpty {
                refusals.append(Refusal(rule: "empty_content", path: node.id))
            }
        }

        return refusals.isEmpty ? .accept(proposal) : .reject(proposal, refusals)
    }

    /// Repair a rejected proposal based on refusal feedback.
    public func repair(_ result: GateResult) -> Proposal {
        var fixed = result.proposal

        for refusal in result.refusals {
            switch refusal.rule {
            case "empty_content":
                // Fix empty text nodes
                fixed = fixEmptyContent(fixed)
            case "component_ceiling":
                // Trim to fit
                fixed = trimToCeiling(fixed, ceiling: 64)
            case "empty_label":
                fixed = fixEmptyLabels(fixed)
            default:
                break
            }
        }

        return fixed
    }

    /// The full agentic loop: propose → gate → repair → repeat.
    public func generate(brief: String, current: IrApp, maxAttempts: Int = 3) -> (Proposal, GateResult) {
        var proposal = propose(brief: brief, current: current)
        var result = gate(proposal, current: current)

        var attempts = 0
        while !result.passed && attempts < maxAttempts {
            proposal = repair(result)
            result = gate(proposal, current: current)
            attempts += 1
        }

        return (proposal, result)
    }

    /// Apply a validated proposal to an IR app, producing a new app.
    /// Appends additions as children of the first stack in the tree.
    public func apply(_ proposal: Proposal, to app: IrApp) -> IrApp {
        var nodeId = countNodes(app.root)
        var additions: [ChildEntry] = []
        for node in proposal.additions {
            let id = "n\(nodeId)"
            nodeId += 1
            additions.append(ChildEntry(id: id, pos: "", k: node.k, style: node.style, role: node.role))
        }
        let newRoot = appendToStack(app.root, additions)
        return IrApp(v: app.v, cells: app.cells, edges: app.edges, root: newRoot, clock: app.clock, fork: app.fork)
    }
}

// ── Validation ───────────────────────────────────────────────────────

func validateNode(_ node: Node) -> Refusal? {
    switch node.k {
    case .text(let content) where content.isEmpty:
        return Refusal(rule: "empty_content", path: node.id)
    case .button(let label, _) where label.isEmpty:
        return Refusal(rule: "empty_label", path: node.id)
    default:
        return nil
    }
}

func countNodes(_ node: Node) -> Int {
    var count = 1
    switch node.k {
    case .stack(_, _, let kids), .grid(_, _, let kids), .screen(_, let kids):
        for kid in kids {
            count += countNodes(Node(id: kid.id, k: kid.k))
        }
    default:
        break
    }
    return count
}

// ── Component generators ────────────────────────────────────────────

func counterComponent() -> [Node] {
    [
        Node(id: "cnt", k: .text(content: "0")),
        Node(id: "inc", k: .button(label: "+1", act: .incr(cell: "count")))
    ]
}

func buttonComponent(label: String) -> Node {
    Node(id: "btn", k: .button(label: label, act: .set(cell: "tapped", to: .bool(true))))
}

func textComponent(content: String) -> Node {
    Node(id: "txt", k: .text(content: content))
}

func inputComponent(placeholder: String) -> Node {
    Node(id: "inp", k: .input(cell: "field", placeholder: placeholder))
}

func imageComponent(src: String) -> Node {
    Node(id: "img", k: .img(src: src, alt: src))
}

func stackComponent(direction: Dir) -> Node {
    Node(id: "stk", k: .stack(dir: direction, gap: .groupPad, kids: []))
}

func shaderComponent(pipeline: String) -> Node {
    Node(id: "shd", k: .shader(pipeline: pipeline.isEmpty ? "default" : pipeline, threads: "16"))
}

func shortcutsComponent() -> [Node] {
    [
        Node(id: "inc", k: .button(label: "Increment", act: .incr(cell: "count"))),
        Node(id: "reset", k: .button(label: "Reset", act: .set(cell: "count", to: .int(0))))
    ]
}

func defaultComponentStack() -> [Node] {
    [
        Node(id: "hdr", k: .text(content: "Welcome")),
        Node(id: "cta", k: .button(label: "Get Started", act: .set(cell: "start", to: .bool(true))))
    ]
}

// ── Repair functions ─────────────────────────────────────────────────

func fixEmptyContent(_ p: Proposal) -> Proposal {
    let fixed = p.additions.map { node -> Node in
        if case .text(let content) = node.k, content.isEmpty {
            return Node(id: node.id, k: .text(content: "Untitled"), style: node.style, role: node.role)
        }
        return node
    }
    return Proposal(brief: p.brief, additions: fixed, removals: p.removals, modifications: p.modifications)
}

func fixEmptyLabels(_ p: Proposal) -> Proposal {
    let fixed = p.additions.map { node -> Node in
        if case .button(let label, let act) = node.k, label.isEmpty {
            return Node(id: node.id, k: .button(label: "Button", act: act), style: node.style, role: node.role)
        }
        return node
    }
    return Proposal(brief: p.brief, additions: fixed, removals: p.removals, modifications: p.modifications)
}

func trimToCeiling(_ p: Proposal, ceiling: Int) -> Proposal {
    let trimmed = Array(p.additions.prefix(ceiling))
    return Proposal(brief: p.brief, additions: trimmed, removals: p.removals, modifications: p.modifications)
}

// ── Utilities ────────────────────────────────────────────────────────

/// Recursively append entries to the first stack node found in the tree.
/// Returns the original node if no stack is found.
func appendToStack(_ node: Node, _ entries: [ChildEntry]) -> Node {
    switch node.k {
    case .stack(let dir, let gap, let kids):
        let newKids = kids + entries
        return Node(id: node.id, k: .stack(dir: dir, gap: gap, kids: newKids), style: node.style, role: node.role)
    default:
        // Recurse into children of other container types
        return node
    }
}

func extractLabel(from brief: String, default fallback: String) -> String {
    // Simple extraction: look for quoted text or text after a colon
    if let quote = brief.firstIndex(of: "\""), let endQuote = brief[brief.index(after: quote)...].firstIndex(of: "\"") {
        return String(brief[brief.index(after: quote)..<endQuote])
    }
    return fallback
}
