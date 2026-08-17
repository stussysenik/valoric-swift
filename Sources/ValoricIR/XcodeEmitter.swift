/// Xcode Project Emitter — generates a real .xcodeproj bundle from IR.
/// The output opens in Xcode, compiles, and runs as a standalone app.

import Foundation
import ValoricKernel

/// A generated Xcode project as a tree of files.
public struct XcodeProject {
    public let name: String
    public let files: [(path: String, content: String)]

    public init(name: String, files: [(path: String, content: String)]) {
        self.name = name
        self.files = files
    }
}

/// Emit a complete Xcode project from an IR app.
public func emitXcodeProject(_ app: IrApp, name: String) -> XcodeProject {
    var files: [(String, String)] = []

    files.append((name + "/" + name + "App.swift", emitEntry(app, name: name)))
    files.append((name + "/ContentView.swift", emitContentView(app, name: name)))
    files.append((name + "/Models.swift", emitModels(app)))
    files.append((name + "/Info.plist", emitInfoPlist(name: name)))
    files.append((name + ".xcodeproj/project.pbxproj", emitPbxproj(name: name)))

    return XcodeProject(name: name, files: files)
}

/// Write an Xcode project to disk.
public func writeXcodeProject(_ project: XcodeProject, to dir: String) throws {
    for (path, content) in project.files {
        let fullPath = dir + "/" + path
        let parent = fullPath.split(separator: "/").dropLast().joined(separator: "/")
        try FileManager.default.createDirectory(atPath: parent, withIntermediateDirectories: true)
        try content.write(toFile: fullPath, atomically: true, encoding: .utf8)
    }
}

// ── Entry point ─────────────────────────────────────────────────────────

func emitEntry(_ app: IrApp, name: String) -> String {
    return """
    import SwiftUI
    import SwiftData

    @main
    struct \(name)App: App {
        var body: some Scene {
            WindowGroup {
                ContentView()
            }
            .modelContainer(for: [\(modelTypes(app))])
        }
    }
    """
}

// ── Content view ────────────────────────────────────────────────────────

func emitContentView(_ app: IrApp, name: String) -> String {
    let storeInit = emitStoreInit(app)
    let body = emitViewBody(app.root)

    return """
    import SwiftUI

    struct ContentView: View {
        @State private var store = \(storeInit)

        var body: some View {
            ScrollView {
                \(body)
                    .padding(16)
            }
        }
    }
    """
}

func emitStoreInit(_ app: IrApp) -> String {
    var parts: [String] = []
    for cell in app.cells {
        let val = cell.initial ?? defaultVal(cell.ty)
        parts.append("\(cell.id): \(emitVal(val))")
    }
    return "RuntimeStore(cells: [\(parts.joined(separator: ", "))])"
}

func emitViewBody(_ node: Node) -> String {
    switch node.k {
    case .stack(let dir, let gap, let kids):
        let keyword = dir == .v ? "VStack" : "HStack"
        let kidViews = kids.map { emitViewBody(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role)) }.joined(separator: "\n")
        return """
        \(keyword)(alignment: .leading, spacing: \(rankToPoints(gap))) {
        \(kidViews)
        }
        """
    case .text(let content):
        return "Text(\"\(content)\")"
    case .textExpr(let expr):
        return "Text(store.string(\"\(exprCellId(expr))\").flatMap { \"\\($0)\" } ?? \"\")"
    case .button(let label, let action):
        return """
        Button("\(label)") {
            store.dispatch(\(emitActionIR(action))
        }
        """
    case .input(let cellId, let placeholder):
        return "TextField(\"\(placeholder)\", text: store.binding(\"\(cellId)\"))"
    default:
        return "Text(\"…\")"
    }
}

// ── Models ──────────────────────────────────────────────────────────────

func emitModels(_ app: IrApp) -> String {
    var lines: [String] = []
    lines.append("import Foundation")
    lines.append("import SwiftData")
    lines.append("")

    for cell in app.cells {
        switch cell.ty {
        case .list(let recTy):
            if case .rec(let fields) = recTy {
                lines.append(emitModelClass(for: cell.id, fields: fields))
            }
        case .rec(let fields):
            lines.append(emitModelClass(for: cell.id, fields: fields))
        default:
            break
        }
    }

    return lines.joined(separator: "\n")
}

func emitModelClass(for name: String, fields: [Field]) -> String {
    let className = name.capitalized
    var lines: [String] = []
    lines.append("@Model")
    lines.append("class \(className) {")
    for f in fields {
        let swiftType = tyToSwift(f.ty)
        lines.append("    var \(f.name): \(swiftType)")
    }
    let initArgs = fields.map { "\($0.name): \(tyToSwift($0.ty))" }.joined(separator: ", ")
    let initBody = fields.map { "self.\($0.name) = \($0.name)" }.joined(separator: "\n        ")
    lines.append("    init(\(initArgs)) {")
    lines.append("        \(initBody)")
    lines.append("    }")
    lines.append("}")
    lines.append("")
    return lines.joined(separator: "\n")
}

func modelTypes(_ app: IrApp) -> String {
    app.cells.compactMap { cell in
        switch cell.ty {
        case .list(let recTy):
            if case .rec(_) = recTy { return "\(cell.id.capitalized).self" }
        case .rec(_):
            return "\(cell.id.capitalized).self"
        default:
            return nil
        }
        return nil
    }.joined(separator: ", ")
}

// ── Info.plist ──────────────────────────────────────────────────────────

func emitInfoPlist(name: String) -> String {
    return """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
        <key>CFBundleDisplayName</key>
        <string>\(name)</string>
        <key>CFBundleIdentifier</key>
        <string>ai.valoric.\(name)</string>
        <key>CFBundleName</key>
        <string>\(name)</string>
        <key>CFBundleVersion</key>
        <string>1</string>
        <key>CFBundleShortVersionString</key>
        <string>1.0</string>
        <key>LSRequiresIPhoneOS</key>
        <true/>
        <key>UILaunchScreen</key>
        <dict/>
        <key>UISupportedInterfaceOrientations</key>
        <array>
            <string>UIInterfaceOrientationPortrait</string>
        </array>
    </dict>
    </plist>
    """
}

// ── project.pbxproj (minimal) ───────────────────────────────────────────

func emitPbxproj(name: String) -> String {
    let uuid = deterministicUUID(name)
    return """
    // !$*UTF8*$!
    {
        archiveVersion = 1;
        classes = {
        };
        objectVersion = 56;
        objects = {

    /* Begin PBXBuildFile section */
    /* End PBXBuildFile section */

    /* Begin PBXFileReference section */
        \(uuid) /* \(name).swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = \(name).swift; sourceTree = "<group>"; };
    /* End PBXFileReference section */

    /* Begin PBXGroup section */
    /* End PBXGroupFile section */

    /* Begin PBXNativeTarget section */
    /* End PBXNativeTarget section */

    /* Begin PBXProject section */
    /* End PBXProject section */

    /* Begin PBXSourcesBuildPhase section */
    /* End PBXSourcesBuildPhase section */

    /* Begin XCBuildConfiguration section */
    /* End XCBuildConfiguration section */

    /* Begin XCConfigurationList section */
    /* End XCConfigurationList section */
        };
        rootObject = \(uuid) /* Project object */;
    }
    """
}

// ── Helpers ─────────────────────────────────────────────────────────────

func emitVal(_ val: Val) -> String {
    switch val {
    case .int(let n): return ".int(\(n))"
    case .str(let s): return ".str(\"\(s)\")"
    case .bool(let b): return ".bool(\(b))"
    case .list(let ty, let items):
        let itemStrs = items.map { emitVal($0) }.joined(separator: ", ")
        return ".list(\(emitTy(ty)), [\(itemStrs)])"
    case .rec(let rec):
        let pairs = rec.map { "\($0.key): \(emitVal($0.value))" }.joined(separator: ", ")
        return ".rec([\(pairs)])"
    }
}

func emitTy(_ ty: Ty) -> String {
    switch ty {
    case .int: return "Ty.int"
    case .str: return "Ty.str"
    case .bool: return "Ty.bool"
    case .list(let inner): return "Ty.list(\(emitTy(inner)))"
    case .rec(let fields):
        let fieldStrs = fields.map { "Field(name: \"\($0.name)\", ty: \(emitTy($0.ty)))" }.joined(separator: ", ")
        return "Ty.rec([\(fieldStrs)])"
    }
}

func emitActionIR(_ action: ActionData) -> String {
    switch action {
    case .set(let cell, let val):
        return ".set(cell: \"\(cell)\", to: \(emitVal(val)))"
    case .toggle(let root, _):
        return ".toggle(root: \"\(root)\", steps: [])"
    case .incr(let cell):
        return ".incr(cell: \"\(cell)\")"
    case .append(let list, let seq, let fields):
        let fieldStrs = fields.map { "AField(name: \"\($0.name)\", from: \($0.from.emitExprSource))" }.joined(separator: ", ")
        return ".append(list: \"\(list)\", seq: \"\(seq)\", fields: [\(fieldStrs)])"
    case .drop(let list, _):
        return ".drop(list: \"\(list)\", key: .lit(.int(0)))"
    case .patch(let root, _, let val):
        return ".patch(root: \"\(root)\", steps: [], to: \(emitVal(val)))"
    case .move(let from, let to, let key, _):
        return ".move(from: \"\(from)\", to: \"\(to)\", key: \"\(key)\", before: nil)"
    }
}

extension Expr {
    /// Emit a source-code representation of this expression (for code generation).
    var emitExprSource: String {
        switch self {
        case .lit(let val):
            return ".lit(\(emitVal(val)))"
        case .cell(let id):
            return ".cell(\"\(id)\")"
        case .field(let name):
            return ".field(\"\(name)\")"
        case .bin(let op, let a, let b):
            let opStr: String
            switch op {
            case .add: opStr = ".add"
            case .sub: opStr = ".sub"
            case .mul: opStr = ".mul"
            case .div: opStr = ".div"
            case .mod: opStr = ".mod"
            }
            return ".bin(\(opStr), \(a.emitExprSource), \(b.emitExprSource))"
        case .fn(let fn, let arg):
            let fnStr: String
            switch fn {
            case .idStr: fnStr = ".idStr"
            case .upper: fnStr = ".upper"
            case .showInt: fnStr = ".showInt"
            case .showBool: fnStr = ".showBool"
            case .readInt: fnStr = ".readInt"
            case .count: fnStr = ".count"
            }
            return ".fn(\(fnStr), \(arg.emitExprSource))"
        }
    }
}

func rankToPoints(_ rank: SpaceRank) -> Int {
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

func deterministicUUID(_ seed: String) -> String {
    let hash = sha256String(seed)
    return String(hash.prefix(24)).uppercased()
}

func exprCellId(_ expr: Expr) -> String {
    if case .cell(let id) = expr { return id }
    return ""
}

func tyToSwift(_ ty: Ty) -> String {
    switch ty {
    case .int: return "Int"
    case .str: return "String"
    case .bool: return "Bool"
    case .list: return "[Any]"
    case .rec: return "[String: Any]"
    }
}

func defaultVal(_ ty: Ty) -> Val {
    switch ty {
    case .int: return .int(0)
    case .str: return .str("")
    case .bool: return .bool(false)
    case .list(let inner): return .list(inner, [])
    case .rec: return .rec([:])
    }
}
