/// Constraint generator — walks the IR tree and emits layout constraints.
/// This is where layout semantics live: each NodeKind defines how its children relate.

import Foundation
import ValoricIR

/// Generate constraints for an entire IR app.
public func generateConstraints(
    for app: IrApp,
    in context: LayoutContext,
    rules: [SpaceRank: SpacingRule] = defaultSpacingRules
) -> [LayoutConstraint] {
    collect(
        node: app.root,
        parentX: nil, parentY: nil, parentW: nil, parentH: nil,
        index: 0, siblings: [],
        context: context, rules: rules
    )
}

func collect(
    node: Node,
    parentX: LayoutVariable?, parentY: LayoutVariable?,
    parentW: LayoutVariable?, parentH: LayoutVariable?,
    index: Int,
    siblings: [ChildEntry],
    context: LayoutContext,
    rules: [SpaceRank: SpacingRule]
) -> [LayoutConstraint] {
    var acc: [LayoutConstraint] = []

    let x = LayoutVariable(node.id, .x)
    let y = LayoutVariable(node.id, .y)
    let w = LayoutVariable(node.id, .width)
    let h = LayoutVariable(node.id, .height)

    switch node.k {
    case .stack(let dir, let gap, let kids):
        acc.append(contentsOf: generateStack(
            dir: dir, gap: gap, kids: kids,
            parentX: x, parentY: y, parentW: w, parentH: h,
            context: context, rules: rules
        ))

    case .grid(let cols, let gap, let kids):
        acc.append(contentsOf: generateGrid(
            cols: cols, gap: gap, kids: kids,
            parentX: x, parentY: y, parentW: w, parentH: h,
            context: context, rules: rules
        ))

    case .screen(_, let kids):
        acc.append(contentsOf: generateScreen(
            kids: kids,
            screenX: x, screenY: y, screenW: w, screenH: h,
            context: context, rules: rules
        ))

    case .each(_, let kids):
        acc.append(contentsOf: generateStack(
            dir: .v, gap: .withinGroup, kids: kids,
            parentX: x, parentY: y, parentW: w, parentH: h,
            context: context, rules: rules
        ))

    case .doc(let kids):
        acc.append(contentsOf: generateStack(
            dir: .v, gap: .betweenSections, kids: kids,
            parentX: x, parentY: y, parentW: w, parentH: h,
            context: context, rules: rules
        ))

    default:
        acc.append(contentsOf: generateLeaf(
            node: node, x: x, y: y, w: w, h: h
        ))
    }

    return acc
}

func generateStack(
    dir: Dir,
    gap: SpaceRank,
    kids: [ChildEntry],
    parentX: LayoutVariable, parentY: LayoutVariable,
    parentW: LayoutVariable, parentH: LayoutVariable,
    context: LayoutContext,
    rules: [SpaceRank: SpacingRule]
) -> [LayoutConstraint] {
    var acc: [LayoutConstraint] = []

    guard !kids.isEmpty else { return acc }

    let gapPts = rules[gap]?.resolve(context) ?? 8

    acc.append(parentX == 0)
    acc.append(parentY == 0)
    acc.append(parentW >= context.containerWidth)
    acc.append(parentH >= 0)

    for (i, kid) in kids.enumerated() {
        let kx = LayoutVariable(kid.id, .x)
        let ky = LayoutVariable(kid.id, .y)
        let kw = LayoutVariable(kid.id, .width)
        let kh = LayoutVariable(kid.id, .height)

        if dir == .v {
            acc.append(kx == parentX)
            acc.append(kw >= 0)

            if i == 0 {
                acc.append(ky == parentY)
            } else {
                let prev = kids[i - 1]
                let prevY = LayoutVariable(prev.id, .y)
                let prevH = LayoutVariable(prev.id, .height)
                acc.append(ky >= prevY.expr + prevH.expr + gapPts)
            }
        } else {
            acc.append(ky == parentY)
            acc.append(kh >= 0)

            if i == 0 {
                acc.append(kx == parentX)
            } else {
                let prev = kids[i - 1]
                let prevX = LayoutVariable(prev.id, .x)
                let prevW = LayoutVariable(prev.id, .width)
                acc.append(kx >= prevX.expr + prevW.expr + gapPts)
            }
        }

        let childNode = Node(id: kid.id, k: kid.k, style: kid.style, role: kid.role)
        acc.append(contentsOf: collect(
            node: childNode,
            parentX: kx, parentY: ky, parentW: kw, parentH: kh,
            index: i, siblings: kids,
            context: context, rules: rules
        ))
    }

    return acc
}

func generateGrid(
    cols: Cols,
    gap: SpaceRank,
    kids: [ChildEntry],
    parentX: LayoutVariable, parentY: LayoutVariable,
    parentW: LayoutVariable, parentH: LayoutVariable,
    context: LayoutContext,
    rules: [SpaceRank: SpacingRule]
) -> [LayoutConstraint] {
    var acc: [LayoutConstraint] = []

    guard !kids.isEmpty else { return acc }

    let colCount = Int(cols.rawValue) ?? 3
    let gapPts = rules[gap]?.resolve(context) ?? 8
    let cellWidth = (context.containerWidth - Double(colCount + 1) * gapPts) / Double(colCount)
    let cellHeight = cellWidth

    acc.append(parentX == 0)
    acc.append(parentY == 0)
    acc.append(parentW >= context.containerWidth)
    acc.append(parentH >= 0)

    for (i, kid) in kids.enumerated() {
        let col = i % colCount
        let row = i / colCount

        let kx = LayoutVariable(kid.id, .x)
        let ky = LayoutVariable(kid.id, .y)
        let kw = LayoutVariable(kid.id, .width)
        let kh = LayoutVariable(kid.id, .height)

        let xOffset = gapPts + Double(col) * (cellWidth + gapPts)
        let yOffset = gapPts + Double(row) * (cellHeight + gapPts)

        acc.append(kx == parentX + xOffset)
        acc.append(ky == parentY + yOffset)
        acc.append(kw >= cellWidth)
        acc.append(kh >= cellHeight)

        let childNode = Node(id: kid.id, k: kid.k, style: kid.style, role: kid.role)
        acc.append(contentsOf: collect(
            node: childNode,
            parentX: kx, parentY: ky, parentW: kw, parentH: kh,
            index: i, siblings: kids,
            context: context, rules: rules
        ))
    }

    return acc
}

func generateScreen(
    kids: [ChildEntry],
    screenX: LayoutVariable, screenY: LayoutVariable,
    screenW: LayoutVariable, screenH: LayoutVariable,
    context: LayoutContext,
    rules: [SpaceRank: SpacingRule]
) -> [LayoutConstraint] {
    var acc: [LayoutConstraint] = []

    acc.append(screenX == 0)
    acc.append(screenY == 0)
    acc.append(screenW >= context.containerWidth)
    acc.append(screenH >= 0)

    let pageRule = rules[.betweenSections]?.resolve(context) ?? 24

    for (i, kid) in kids.enumerated() {
        let kx = LayoutVariable(kid.id, .x)
        let ky = LayoutVariable(kid.id, .y)
        let kw = LayoutVariable(kid.id, .width)
        let kh = LayoutVariable(kid.id, .height)

        acc.append(kx == screenX + pageRule)
        acc.append(kw >= context.containerWidth - 2 * pageRule)

        if i == 0 {
            acc.append(ky == screenY + pageRule)
        } else {
            let prev = kids[i - 1]
            let prevY = LayoutVariable(prev.id, .y)
            let prevH = LayoutVariable(prev.id, .height)
            acc.append(ky >= prevY.expr + prevH.expr + pageRule)
        }

        let childNode = Node(id: kid.id, k: kid.k, style: kid.style, role: kid.role)
        acc.append(contentsOf: collect(
            node: childNode,
            parentX: kx, parentY: ky, parentW: kw, parentH: kh,
            index: i, siblings: kids,
            context: context, rules: rules
        ))
    }

    return acc
}

func generateLeaf(
    node: Node,
    x: LayoutVariable, y: LayoutVariable,
    w: LayoutVariable, h: LayoutVariable
) -> [LayoutConstraint] {
    let minSize = intrinsicSize(for: node)
    return [w >= minSize.width, h >= minSize.height]
}

public func intrinsicSize(for node: Node) -> Size {
    if let role = node.role {
        switch role {
        case .head: return Size(width: 0, height: 28)
        case .sub: return Size(width: 0, height: 20)
        case .body: return Size(width: 0, height: 15)
        case .note: return Size(width: 0, height: 12)
        case .nav: return Size(width: 44, height: 44)
        case .media: return Size(width: 120, height: 120)
        case .item: return Size(width: 0, height: 44)
        case .val: return Size(width: 0, height: 16)
        case .none: break
        }
    }
    switch node.k {
    case .button: return Size(width: 88, height: 44)
    case .input: return Size(width: 200, height: 36)
    case .img: return Size(width: 120, height: 120)
    case .text, .textExpr: return Size(width: 0, height: 15)
    case .divider: return Size(width: 0, height: 1)
    case .heading: return Size(width: 0, height: 28)
    default: return Size(width: 0, height: 0)
    }
}
