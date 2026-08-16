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
        ChildEntry(id: "name", pos: "1", k: .text(content: "Product")),
        ChildEntry(id: "price", pos: "2", k: .text(content: "$0")),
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
    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenSections, kids: [
        ChildEntry(id: "hero", pos: "0", k: .text(content: "Build faster")),
        ChildEntry(id: "sub", pos: "1", k: .text(content: "The workbench for shipped apps")),
        ChildEntry(id: "features", pos: "2", k: .grid(cols: .two, gap: .withinGroup, kids: [
            ChildEntry(id: "f1", pos: "0", k: .text(content: "Visual Editor")),
            ChildEntry(id: "f2", pos: "1", k: .text(content: "Native Stores")),
            ChildEntry(id: "f3", pos: "2", k: .text(content: "One Tap Ship")),
            ChildEntry(id: "f4", pos: "3", k: .text(content: "Offline First")),
        ])),
        ChildEntry(id: "cta", pos: "3", k: .button(label: "Start Free", act: .set(cell: "signedUp", to: .bool(true)))),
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
        ChildEntry(id: "title", pos: "0", k: .text(content: "Title")),
        ChildEntry(id: "excerpt", pos: "1", k: .text(content: "Excerpt")),
    ]))

    let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenGroups, kids: [
        ChildEntry(id: "header", pos: "0", k: .text(content: "Blog")),
        ChildEntry(id: "list", pos: "1", k: .each(src: "posts", kids: [card])),
    ]))

    return IrApp(v: 1, cells: [posts], edges: [], root: root)
}

// ── Store+ : multi-page with navigation ───────────────────────────────

func storeNavTemplate() -> IrApp {
    let routeCell = Cell(id: "view", ty: .str, initial: .str("home"))
    let cart = Cell(id: "cart", ty: .list(Ty.rec([Field(name: "name", ty: .str), Field(name: "price", ty: .int)])), initial: .list(.rec([]), []))

    let homeScreen = Node(id: "homeScreen", k: .screen(at: "view", kids: [
        ChildEntry(id: "header", pos: "0", k: .text(content: "Store")),
        ChildEntry(id: "products", pos: "1", k: .stack(dir: .v, gap: .withinGroup, kids: [
            ChildEntry(id: "p1", pos: "0", k: .text(content: "Cap — $25")),
            ChildEntry(id: "p2", pos: "1", k: .text(content: "Shoes — $89")),
            ChildEntry(id: "buy1", pos: "2", k: .button(label: "View Cap", act: .set(cell: "view", to: .str("detail")))),
        ])),
        ChildEntry(id: "cartBtn", pos: "2", k: .button(label: "Cart", act: .set(cell: "view", to: .str("cart")))),
    ]))

    let detailScreen = Node(id: "detailScreen", k: .screen(at: "view", kids: [
        ChildEntry(id: "title", pos: "0", k: .text(content: "Product Detail")),
        ChildEntry(id: "desc", pos: "1", k: .text(content: "A great product.")),
        ChildEntry(id: "add", pos: "2", k: .button(label: "Add to Cart", act: .append(list: "cart", seq: "cartSeq", fields: [AField(name: "name", from: .lit(.str("Cap"))), AField(name: "price", from: .lit(.int(25)))]))),
        ChildEntry(id: "back", pos: "3", k: .button(label: "Back", act: .set(cell: "view", to: .str("home")))),
    ]))

    let cartScreen = Node(id: "cartScreen", k: .screen(at: "view", kids: [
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

    return IrApp(v: 1, cells: [routeCell, cart, Cell(id: "cartSeq", ty: .int, initial: .int(0))], edges: [], root: root)
}
