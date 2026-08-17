/// Template system — app starters as data, IR as output.
/// Wix's core loop: pick a template, customize, ship.
/// Every template is a pure function () -> IrApp.

import ValoricIR

public struct Template: Sendable {
    public let id: String
    public let name: String
    public let description: String
    public let category: String
    public let build: () -> IrApp

    public init(id: String, name: String, description: String, category: String, build: @escaping () -> IrApp) {
        self.id = id
        self.name = name
        self.description = description
        self.category = category
        self.build = build
    }
}

public let templates: [Template] = [
    Template(id: "store", name: "Store", description: "Product catalog, cart, and checkout", category: "commerce", build: storeTemplate),
    Template(id: "storeNav", name: "Store+", description: "Multi-page store with product detail", category: "commerce", build: storeNavTemplate),
    Template(id: "portfolio", name: "Portfolio", description: "Hero, work grid, contact", category: "personal", build: portfolioTemplate),
    Template(id: "restaurant", name: "Restaurant", description: "Header, menu, order button", category: "commerce", build: restaurantTemplate),
    Template(id: "saas", name: "SaaS Landing", description: "Hero, features, pricing, CTA", category: "marketing", build: saasTemplate),
    Template(id: "blog", name: "Blog", description: "Post list with title and excerpt", category: "content", build: blogTemplate),
    Template(id: "dashboard", name: "Dashboard", description: "Metrics grid, chart placeholder, activity feed", category: "productivity", build: dashboardTemplate),
    Template(id: "chat", name: "Chat", description: "Message list, input, send button", category: "social", build: chatTemplate),
    Template(id: "fitness", name: "Fitness", description: "Workout list, timer, log button", category: "health", build: fitnessTemplate),
    Template(id: "doc", name: "Document", description: "Notion-style block editor with headings, todos, toggles, and more", category: "content", build: docTemplate),
]

public func template(id: String) -> Template? {
    templates.first { $0.id == id }
}

// ── Store: product catalog + cart + checkout ──────────────────────────

func storeTemplate() -> IrApp {
    let productTy = Ty.rec([
        Field(name: "name", ty: .str),
        Field(name: "price", ty: .int),
        Field(name: "image", ty: .str),
    ])

    let cartItemTy = Ty.rec([
        Field(name: "name", ty: .str),
        Field(name: "price", ty: .int),
        Field(name: "qty", ty: .int),
    ])

    let products = Cell(id: "products", ty: .list(productTy), initial: .list(productTy, [
        .rec(["name": .str("Cap"), "price": .int(25), "image": .str("cap.jpg")]),
        .rec(["name": .str("Shoes"), "price": .int(89), "image": .str("shoes.jpg")]),
        .rec(["name": .str("Bag"), "price": .int(45), "image": .str("bag.jpg")]),
        .rec(["name": .str("Watch"), "price": .int(120), "image": .str("watch.jpg")]),
    ]))

    let cart = Cell(id: "cart", ty: .list(cartItemTy), initial: .list(cartItemTy, []))
    let cartSeq = Cell(id: "cartSeq", ty: .int, initial: .int(0))

    let card = ChildEntry(id: "card", pos: "0", k: .stack(dir: .v, gap: .withinGroup, kids: [
        ChildEntry(id: "img", pos: "0", k: .img(src: "placeholder", alt: "")),
        ChildEntry(id: "name", pos: "1", k: .textExpr(expr: .field("name"))),
        ChildEntry(id: "price", pos: "2", k: .textExpr(expr: .fn(.showInt, .field("price")))),
        ChildEntry(id: "add", pos: "3", k: .button(label: "Add to Cart", act: .append(
            list: "cart", seq: "cartSeq", fields: [
                AField(name: "name", from: .field("name")),
                AField(name: "price", from: .field("price")),
                AField(name: "qty", from: .lit(.int(1))),
            ]
        ))),
    ]))

    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenGroups, kids: [
        ChildEntry(id: "header", pos: "0", k: .text(content: "Store")),
        ChildEntry(id: "catalog", pos: "1", k: .each(src: "products", kids: [card])),
        ChildEntry(id: "cartInfo", pos: "2", k: .text(content: "Cart: 0 items")),
        ChildEntry(id: "checkout", pos: "3", k: .checkout(label: "Checkout", list: "cart")),
    ]))

    return IrApp(v: 1, cells: [products, cart, cartSeq], edges: [], root: root)
}

// ── Portfolio ─────────────────────────────────────────────────────────

func portfolioTemplate() -> IrApp {
    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenGroups, kids: [
        ChildEntry(id: "hero", pos: "0", k: .text(content: "Jane Designer")),
        ChildEntry(id: "tagline", pos: "1", k: .text(content: "Product Design & Strategy")),
        ChildEntry(id: "work", pos: "2", k: .grid(cols: .two, gap: .withinGroup, kids: [
            ChildEntry(id: "p1", pos: "0", k: .text(content: "Project One")),
            ChildEntry(id: "p2", pos: "1", k: .text(content: "Project Two")),
            ChildEntry(id: "p3", pos: "2", k: .text(content: "Project Three")),
        ])),
        ChildEntry(id: "contact", pos: "3", k: .button(label: "Get in Touch", act: .set(cell: "msg", to: .str("Contacted")))),
    ]))
    return IrApp(v: 1, cells: [Cell(id: "msg", ty: .str)], edges: [], root: root)
}

// ── Restaurant ────────────────────────────────────────────────────────

func restaurantTemplate() -> IrApp {
    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenGroups, kids: [
        ChildEntry(id: "header", pos: "0", k: .text(content: "Bella Cuisine")),
        ChildEntry(id: "sub", pos: "1", k: .text(content: "Italian Restaurant")),
        ChildEntry(id: "menu", pos: "2", k: .stack(dir: .v, gap: .withinGroup, kids: [
            ChildEntry(id: "d1", pos: "0", k: .text(content: "Margherita Pizza")),
            ChildEntry(id: "d2", pos: "1", k: .text(content: "Carbonara")),
            ChildEntry(id: "d3", pos: "2", k: .text(content: "Tiramisu")),
        ])),
        ChildEntry(id: "order", pos: "3", k: .button(label: "Order Now", act: .set(cell: "orderCount", to: .int(1)))),
    ]))
    return IrApp(v: 1, cells: [Cell(id: "orderCount", ty: .int, initial: .int(0))], edges: [], root: root)
}

// ── SaaS landing ──────────────────────────────────────────────────────

func saasTemplate() -> IrApp {
    let heroStyle = IrStyle(fg: "accent", pad: .betweenSections)
    let subStyle = IrStyle(fg: "text-dim")
    let featureStyle = IrStyle(pad: .withinGroup)
    let ctaStyle = IrStyle(fg: "accent")

    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenSections, kids: [
        ChildEntry(id: "hero", pos: "0", k: .text(content: "Build faster"), style: heroStyle),
        ChildEntry(id: "sub", pos: "1", k: .text(content: "The workbench for shipped apps"), style: subStyle),
        ChildEntry(id: "features", pos: "2", k: .grid(cols: .two, gap: .withinGroup, kids: [
            ChildEntry(id: "f1", pos: "0", k: .text(content: "Visual Editor"), style: featureStyle),
            ChildEntry(id: "f2", pos: "1", k: .text(content: "Native Stores"), style: featureStyle),
            ChildEntry(id: "f3", pos: "2", k: .text(content: "One Tap Ship"), style: featureStyle),
            ChildEntry(id: "f4", pos: "3", k: .text(content: "Offline First"), style: featureStyle),
        ])),
        ChildEntry(id: "pricing", pos: "3", k: .grid(cols: .two, gap: .withinGroup, kids: [
            ChildEntry(id: "pro", pos: "0", k: .text(content: "Pro — $29/mo"), style: featureStyle),
            ChildEntry(id: "team", pos: "1", k: .text(content: "Team — $99/mo"), style: featureStyle),
        ])),
        ChildEntry(id: "cta", pos: "4", k: .button(label: "Start Free", act: .set(cell: "signedUp", to: .bool(true))), style: ctaStyle),
    ]))
    return IrApp(v: 1, cells: [Cell(id: "signedUp", ty: .bool, initial: .bool(false))], edges: [], root: root)
}

// ── Blog ──────────────────────────────────────────────────────────────

func blogTemplate() -> IrApp {
    let postTy = Ty.rec([Field(name: "title", ty: .str), Field(name: "excerpt", ty: .str)])
    let posts = Cell(id: "posts", ty: .list(postTy), initial: .list(postTy, [
        .rec(["title": .str("First Post"), "excerpt": .str("Getting started with Valoric")]),
        .rec(["title": .str("Building Stores"), "excerpt": .str("Full commerce in one document")]),
        .rec(["title": .str("Ship Faster"), "excerpt": .str("From idea to app in minutes")]),
    ]))

    let card = ChildEntry(id: "card", pos: "0", k: .stack(dir: .v, gap: .inline, kids: [
        ChildEntry(id: "title", pos: "0", k: .textExpr(expr: .field("title"))),
        ChildEntry(id: "excerpt", pos: "1", k: .textExpr(expr: .field("excerpt"))),
    ]))

    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenGroups, kids: [
        ChildEntry(id: "header", pos: "0", k: .text(content: "Blog")),
        ChildEntry(id: "list", pos: "1", k: .each(src: "posts", kids: [card])),
    ]))

    return IrApp(v: 1, cells: [posts], edges: [], root: root)
}

// ── Store+ : multi-page with navigation ───────────────────────────────

func storeNavTemplate() -> IrApp {
    let homeRoute = Cell(id: "homeRoute", ty: .str, initial: .str("home"))
    let detailRoute = Cell(id: "detailRoute", ty: .str, initial: .str("detail"))
    let cartRoute = Cell(id: "cartRoute", ty: .str, initial: .str("cart"))
    let view = Cell(id: "view", ty: .str, initial: .str("home"))
    let cart = Cell(id: "cart", ty: .list(Ty.rec([Field(name: "name", ty: .str), Field(name: "price", ty: .int)])), initial: .list(.rec([]), []))

    let homeScreen = Node(id: "homeScreen", k: .screen(at: "homeRoute", kids: [
        ChildEntry(id: "header", pos: "0", k: .text(content: "Store")),
        ChildEntry(id: "products", pos: "1", k: .stack(dir: .v, gap: .withinGroup, kids: [
            ChildEntry(id: "p1", pos: "0", k: .text(content: "Cap — $25")),
            ChildEntry(id: "p2", pos: "1", k: .text(content: "Shoes — $89")),
            ChildEntry(id: "buy1", pos: "2", k: .button(label: "View Cap", act: .set(cell: "view", to: .str("detail")))),
        ])),
        ChildEntry(id: "cartBtn", pos: "2", k: .button(label: "Cart", act: .set(cell: "view", to: .str("cart")))),
    ]))

    let detailScreen = Node(id: "detailScreen", k: .screen(at: "detailRoute", kids: [
        ChildEntry(id: "title", pos: "0", k: .text(content: "Product Detail")),
        ChildEntry(id: "desc", pos: "1", k: .text(content: "A great product.")),
        ChildEntry(id: "add", pos: "2", k: .button(label: "Add to Cart", act: .append(list: "cart", seq: "cartSeq", fields: [AField(name: "name", from: .lit(.str("Cap"))), AField(name: "price", from: .lit(.int(25)))]))),
        ChildEntry(id: "back", pos: "3", k: .button(label: "Back", act: .set(cell: "view", to: .str("home")))),
    ]))

    let cartScreen = Node(id: "cartScreen", k: .screen(at: "cartRoute", kids: [
        ChildEntry(id: "title", pos: "0", k: .text(content: "Cart")),
        ChildEntry(id: "items", pos: "1", k: .text(content: "0 items")),
        ChildEntry(id: "checkout", pos: "2", k: .checkout(label: "Checkout", list: "cart")),
        ChildEntry(id: "back", pos: "3", k: .button(label: "Back", act: .set(cell: "view", to: .str("home")))),
    ]))

    let root = Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [
        ChildEntry(id: "home", pos: "0", k: homeScreen.k),
        ChildEntry(id: "detail", pos: "1", k: detailScreen.k),
        ChildEntry(id: "cart", pos: "2", k: cartScreen.k),
    ]))

    return IrApp(v: 1, cells: [homeRoute, detailRoute, cartRoute, view, cart, Cell(id: "cartSeq", ty: .int, initial: .int(0))], edges: [], root: root)
}

// ── Dashboard ───────────────────────────────────────────────────────

func dashboardTemplate() -> IrApp {
    let metricTy = Ty.rec([Field(name: "label", ty: .str), Field(name: "value", ty: .str)])
    let metrics = Cell(id: "metrics", ty: .list(metricTy), initial: .list(metricTy, [
        .rec(["label": .str("Users"), "value": .str("1,234")]),
        .rec(["label": .str("Revenue"), "value": .str("$12k")]),
        .rec(["label": .str("Orders"), "value": .str("89")]),
        .rec(["label": .str("Conversion"), "value": .str("3.2%")]),
    ]))
    let featureStyle = IrStyle(pad: .withinGroup)
    let card = ChildEntry(id: "card", pos: "0", k: .stack(dir: .v, gap: .inline, kids: [
        ChildEntry(id: "label", pos: "0", k: .textExpr(expr: .field("label"))),
        ChildEntry(id: "value", pos: "1", k: .textExpr(expr: .field("value"))),
    ]))
    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenGroups, kids: [
        ChildEntry(id: "header", pos: "0", k: .text(content: "Dashboard")),
        ChildEntry(id: "metrics", pos: "1", k: .each(src: "metrics", kids: [card])),
        ChildEntry(id: "refresh", pos: "2", k: .button(label: "Refresh", act: .set(cell: "refreshCount", to: .int(1)))),
    ]))
    return IrApp(v: 1, cells: [metrics, Cell(id: "refreshCount", ty: .int, initial: .int(0))], edges: [], root: root)
}

// ── Chat ─────────────────────────────────────────────────────────────

func chatTemplate() -> IrApp {
    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenGroups, kids: [
        ChildEntry(id: "header", pos: "0", k: .text(content: "Chat")),
        ChildEntry(id: "messages", pos: "1", k: .stack(dir: .v, gap: .withinGroup, kids: [
            ChildEntry(id: "msg1", pos: "0", k: .text(content: "Hey!")),
            ChildEntry(id: "msg2", pos: "1", k: .text(content: "Hi there!")),
            ChildEntry(id: "msg3", pos: "2", k: .text(content: "How are you?")),
        ])),
        ChildEntry(id: "input", pos: "2", k: .input(cell: "msgInput", placeholder: "Type a message...")),
        ChildEntry(id: "send", pos: "3", k: .button(label: "Send", act: .set(cell: "msgCount", to: .int(1)))),
    ]))
    return IrApp(v: 1, cells: [Cell(id: "msgInput", ty: .str, initial: .str("")), Cell(id: "msgCount", ty: .int, initial: .int(0))], edges: [], root: root)
}

// ── Fitness ──────────────────────────────────────────────────────────

func fitnessTemplate() -> IrApp {
    let workoutTy = Ty.rec([Field(name: "name", ty: .str), Field(name: "duration", ty: .int)])
    let workouts = Cell(id: "workouts", ty: .list(workoutTy), initial: .list(workoutTy, [
        .rec(["name": .str("Push-ups"), "duration": .int(30)]),
        .rec(["name": .str("Squats"), "duration": .int(45)]),
        .rec(["name": .str("Plank"), "duration": .int(60)]),
    ]))

    let card = ChildEntry(id: "card", pos: "0", k: .stack(dir: .v, gap: .inline, kids: [
        ChildEntry(id: "name", pos: "0", k: .textExpr(expr: .field("name"))),
        ChildEntry(id: "duration", pos: "1", k: .textExpr(expr: .fn(.showInt, .field("duration")))),
    ]))

    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenGroups, kids: [
        ChildEntry(id: "header", pos: "0", k: .text(content: "Fitness")),
        ChildEntry(id: "list", pos: "1", k: .each(src: "workouts", kids: [card])),
        ChildEntry(id: "timer", pos: "2", k: .text(content: "Timer: 0:00")),
        ChildEntry(id: "log", pos: "3", k: .button(label: "Log Workout", act: .set(cell: "workoutCount", to: .int(1)))),
    ]))
    return IrApp(v: 1, cells: [workouts, Cell(id: "workoutCount", ty: .int, initial: .int(0))], edges: [], root: root)
}

// ── Document: Notion-style block editor ─────────────────────────────

func docTemplate() -> IrApp {
    let root = Node(id: "root", k: .doc(kids: [
        ChildEntry(id: "title", pos: "0", k: .heading(level: 1, text: "Project Brief")),
        ChildEntry(id: "sub", pos: "1", k: .paragraph(text: "A structured document with all block types.")),
        ChildEntry(id: "h2", pos: "2", k: .heading(level: 2, text: "Tasks")),
        ChildEntry(id: "t1", pos: "3", k: .todo(checked: true, text: "Define the IR")),
        ChildEntry(id: "t2", pos: "4", k: .todo(checked: false, text: "Build the editor surface")),
        ChildEntry(id: "t3", pos: "5", k: .todo(checked: false, text: "Ship and iterate")),
        ChildEntry(id: "h3", pos: "6", k: .heading(level: 2, text: "Notes")),
        ChildEntry(id: "bullets", pos: "7", k: .bullet(text: "Blocks are the unit of composition")),
        ChildEntry(id: "bullets2", pos: "8", k: .bullet(text: "Everything is a node in the IR")),
        ChildEntry(id: "toggle", pos: "9", k: .toggle(collapsed: false, text: "Details", kids: [
            ChildEntry(id: "tInner", pos: "0", k: .paragraph(text: "Hidden content inside a toggle.")),
        ])),
        ChildEntry(id: "div", pos: "10", k: .divider),
        ChildEntry(id: "callout", pos: "11", k: .callout(icon: "lightbulb", text: "Callouts highlight important information.")),
        ChildEntry(id: "code", pos: "12", k: .code(language: "swift", text: "let doc = Node(id: \"root\", k: .doc(kids: blocks))")),
        ChildEntry(id: "quote", pos: "13", k: .quote(text: "The IR is timeless; every frontend is a compilation target.")),
    ]))
    return IrApp(v: 1, cells: [], edges: [], root: root)
}
