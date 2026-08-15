/// Wire format — JSON parsing and encoding for the IR.
/// Types use classes to handle recursive structures.

import Foundation

public final class WireNode: Codable, Sendable {
    public let id: String
    public let k: String
    public let dir: String?
    public let gap: String?
    public let kids: [WireNode]?
    public let content: String?
    public let label: String?
    public let act: WireAction?
    public let cell: String?
    public let placeholder: String?
    public let src: String?
    public let alt: String?
    public let cols: String?
    public let at: String?
    public let list: String?
    public let style: WireStyle?
    public let role: String?
    public let x: Int?
    public let y: Int?
    public let w: Int?
    public let h: Int?
}

public final class WireAction: Codable, Sendable {
    public let a: String
    public let cell: String?
    public let to: WireVal?
    public let root: String?
    public let steps: [WireStep]?
    public let list: String?
    public let seq: String?
    public let fields: [WireAField]?
    public let key: WireExpr?
    public let from: String?
    public let to_cell: String?
    public let before: String?
}

public struct WireStep: Codable, Sendable {
    public let k: String
    public let v: String
}

public final class WireAField: Codable, Sendable {
    public let name: String
    public let from: WireExpr
}

public final class WireVal: Codable, Sendable {
    public let t: String
    public let v: Int?
    public let s: String?
    public let b: Bool?
    public let of: WireTy?
    public let items: [WireVal]?
    public let fields: [WireFieldEntry]?
}

public struct WireFieldEntry: Codable, Sendable {
    public let k: String
    public let v: String
}

public final class WireTy: Codable, Sendable {
    public let t: String
    public let of: WireTy?
    public let fields: [WireTyField]?
}

public final class WireTyField: Codable, Sendable {
    public let name: String
    public let ty: WireTy
}

public final class WireExpr: Codable, Sendable {
    public let lit: WireVal?
    public let cell: String?
    public let field: String?
    public let op: String?
    public let l: WireExpr?
    public let r: WireExpr?
    public let fn: String?
    public let of: WireExpr?
}

public struct WireStyle: Codable, Sendable {
    public let align: String?
    public let bg: String?
    public let fg: String?
    public let family: String?
    public let weight: String?
    public let step: String?
    public let track: String?
    public let measure: String?
    public let pad: String?
    public let radius: String?
    public let shadow: String?
    public let border: WireBorder?
    public let motion: String?
}

public struct WireBorder: Codable, Sendable {
    public let w: String
    public let p: String
}

/// Decode JSON data into a WireNode tree.
public func decode(_ data: Data) throws -> WireNode {
    try JSONDecoder().decode(WireNode.self, from: data)
}

/// Encode a WireNode tree into JSON data.
public func encode(_ node: WireNode) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(node)
}
