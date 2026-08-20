# Change: B2B Chargeable — StoreKit 2 Generation

## Why

The current `.checkout` node emits a toy `Product(id:title:)` struct — no pricing, no recurrence, no purchase flow, no entitlement gating. A Valoric-generated app cannot charge its users today.

The B2B chargeable spec makes every `checkout` node a real StoreKit 2 product: priced, subscribable, offer-bearing, verifiable on-device. The IR extends with product semantics; the emitter generates real StoreKit 2 code; the renderer shows a real paywall.

## What Changes

### 1. IR Extension — Product Definitions

Add `ProductDef`, `Recurrence`, `Offer` to `ValoricIR/IrTypes.swift`. Extend `.checkout` from `(label: String, list: CellId)` to `(product: ProductDef)`.

**New types:**

```swift
public enum Recurrence: String, Codable, Sendable, Equatable {
    case none        // one-time purchase
    case daily
    case weekly
    case monthly
    case annual
}

public enum OfferType: String, Codable, Sendable, Equatable {
    case freeTrial = "free-trial"
    case introPrice = "intro-price"
    case payAsYouGo = "pay-as-you-go"
}

public struct Offer: Codable, Sendable, Equatable {
    public let type: OfferType
    public let duration: Int       // days
    public let price: Decimal?     // nil = free
    public init(type: OfferType, duration: Int, price: Decimal? = nil) { ... }
}

public struct ProductDef: Codable, Sendable, Equatable {
    public let id: String           // "pro_monthly"
    public let title: String        // "Valoric Pro"
    public let tagline: String?     // "Unlimited everything"
    public let price: Decimal       // 9.99
    public let currency: String     // "USD"
    public let recurrence: Recurrence
    public let group: String        // "pro"
    public let tier: Int            // 0 = base, 1 = mid, 2 = top
    public let offer: Offer?
    public let features: [String]   // bullet list
    public init(...) { ... }
}
```

**Modified NodeKind case:**

```swift
// Before:
case checkout(label: String, list: CellId)

// After:
case checkout(product: ProductDef)
```

**Migration:** The existing `.checkout(label:list:)` is a pure subset — `ProductDef` with `recurrence: .none`, `price: 0`, `title: label`. The emitter maps old form to new form during a transition period (one release), then the old form is removed.

### 2. StoreKit 2 Emitter — Real Purchase Flow

Replace `ValoricStore/StoreKitB2B.swift` with a real StoreKit 2 code generator. Output targets iOS 16+, macOS 13+.

**New file: `ValoricStore/StoreKitEmitter.swift`**

Generated code structure for an app with checkout nodes:

```
import StoreKit

@available(iOS 16.0, macOS 13.0, *)
struct ValoricStore {
    static let products: [Product] = [
        Product(
            id: "pro_monthly",
            title: "Valoric Pro",
            tagline: "Unlimited everything",
            price: Decimal(9.99),
            currency: "USD",
            recurrence: .monthly,
            group: "pro",
            tier: 0,
            offer: Offer(type: .freeTrial, duration: 14, price: nil),
            features: ["All templates", "Live preview", "Export"]
        ),
        Product(
            id: "pro_annual",
            title: "Valoric Pro",
            tagline: "Save 40%",
            price: Decimal(99.99),
            currency: "USD",
            recurrence: .annual,
            group: "pro",
            tier: 1,
            offer: Offer(type: .introPrice, duration: 30, price: Decimal(4.99)),
            features: ["All templates", "Live preview", "Export", "Priority support"]
        ),
        Product(
            id: "team_monthly",
            title: "Valoric Team",
            tagline: "For teams",
            price: Decimal(29.99),
            currency: "USD",
            recurrence: .monthly,
            group: "team",
            tier: 0,
            offer: nil,
            features: ["Everything in Pro", "Team sync", "Admin console"]
        ),
    ]

    static var productIds: [String] { products.map(\.id) }
}
```

**New file: `ValoricStore/StoreViewModel.swift`**

Generated `@Observable` view model:

```swift
import StoreUI

@available(iOS 16.0, macOS 13.0, *)
@Observable
final class StoreViewModel {
    var products: [Product] = []
    var purchasedProductIDs: Set<String> = []
    var isLoading = false
    var errorMessage: String?

    /// Load products from the App Store.
    @MainActor
    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            products = try await Product.products(for: ValoricStore.productIds)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Purchase a product by id.
    @MainActor
    func purchase(_ product: Product) async -> Bool {
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .success(let transaction) = verification {
                    await transaction.finish()
                    purchasedProductIDs.insert(transaction.productId)
                    return true
                }
            case .userCancelled:
                return false
            case .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        return false
    }

    /// Restore previous purchases.
    @MainActor
    func restore() async {
        for await result in Transaction.currentEntitlements {
            if case .success(let transaction) = result {
                purchasedProductIDs.insert(transaction.productId)
            }
        }
    }

    /// Listen for transaction updates (refunds, family sharing, etc.).
    func listenForTransactions() -> Task<Void, Error> {
        Task.detached {
            for await result in Transaction.updates {
                if case .success(let transaction) = result {
                    await transaction.finish()
                    await MainActor.run {
                        if transaction.revocationDate == nil {
                            self.purchasedProductIDs.insert(transaction.productId)
                        } else {
                            self.purchasedProductIDs.remove(transaction.productId)
                        }
                    }
                }
            }
        }
    }

    /// Check if the user has an active entitlement.
    func isEntitled(to groupId: String) -> Bool {
        let groupIds = ValoricStore.products.filter { $0.group == groupId }.map(\.id)
        return !purchasedProductIDs.isDisjoint(with: groupIds)
    }

    /// Check if the user has a specific product.
    func hasProduct(_ productId: String) -> Bool {
        purchasedProductIDs.contains(productId)
    }
}
```

**New file: `ValoricStore/PaywallView.swift`**

Generated SwiftUI paywall:

```swift
import SwiftUI
import StoreKit

@available(iOS 16.0, macOS 13.0, *)
struct ValoricPaywall: View {
    @State private var vm = StoreViewModel()
    @State private var selectedId: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 8) {
                    Text("Unlock Pro")
                        .font(.largeTitle.bold())
                    Text("Choose your plan")
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 32)

                // Product cards
                ForEach(vm.products.sorted(by: { $0.price < $1.price })) { product in
                    ProductCard(
                        product: product,
                        isSelected: selectedId == product.id,
                        isPurchased: vm.hasProduct(product.id),
                        onTap: { selectedId = product.id },
                        onPurchase: { _ = await vm.purchase(product) }
                    )
                }

                // Restore + legal
                VStack(spacing: 12) {
                    Button("Restore Purchases") { await vm.restore() }
                        .font(.footnote)
                    HStack(spacing: 16) {
                        Link("Terms", destination: URL(string: "https://valoric.ai/terms")!)
                        Link("Privacy", destination: URL(string: "https://valoric.ai/privacy")!)
                    }
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                }
            }
            .padding(24)
        }
        .task {
            await vm.load()
            vm.listenForTransactions()
        }
    }
}

@available(iOS 16.0, macOS 13.0, *)
struct ProductCard: View {
    let product: Product
    let isSelected: Bool
    let isPurchased: Bool
    let onTap: () -> Void
    let onPurchase: () async -> Bool

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(product.displayName).font(.headline)
                        if let tagline = (product as? ValoricProduct)?.tagline {
                            Text(tagline).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text(product.displayPrice).font(.title2.bold())
                        if product.type == .autoRenewable {
                            Text(priceDescription).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                // Features
                if let features = (product as? ValoricProduct)?.features {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(features, id: \.self) { feature in
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint).font(.caption)
                                Text(feature).font(.caption)
                            }
                        }
                    }
                }

                // Purchase button
                if isPurchased {
                    Label("Active", systemImage: "checkmark.seal.fill")
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(Color.green.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    Label("Subscribe", systemImage: "arrow.right.circle.fill")
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(Color.accentColor)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(16)
            .background(isSelected ? Color.accentColor.opacity(0.08) : Color.gray.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.accentColor : Color.gray.opacity(0.2), lineWidth: isSelected ? 2 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    var priceDescription: String {
        switch product.subscription?.subscriptionPeriod {
        case .day(let count) where count == 7: return "per week"
        case .month(let count) where count == 1: return "per month"
        case .year(let count) where count == 1: return "per year"
        default: return ""
        }
    }
}
```

### 3. Renderer Integration — Paywall in the Canvas

Update `ValoricGUI/IrRenderer.swift` to render `.checkout` as a live paywall preview:

```swift
case checkout(let product):
    ValoricPaywallPreview(product: product, t: t)
```

The preview shows the product card with price, recurrence badge, and offer badge — all from the IR data, no StoreKit needed at design time.

### 4. Layout Engine — Progressive Enhancement

The renderer grows in four phases, each adding layout capability:

**Phase 1: Components (now)**
- Each component (button, card, badge, list row) uses `.frame(alignment:)` and `LayoutPriority`.
- `ViewThatFits` for responsive text truncation.
- Alignment guides for baseline alignment across HStack.

**Phase 2: Sections (next)**
- Section layouts with header + content + footer patterns.
- `safeAreaInset` for sticky headers/footers.
- `containerRelativeFrame` for fluid scaling.

**Phase 3: Views (after)**
- Custom `Layout` protocol for the main canvas layout.
- Two-column inspector: fixed left, flexible right.
- `LayoutPriority` driven re-flow on window resize.

**Phase 4: Apps (final)**
- Full page layout with `NavigationSplitView` or `TabView` depending on IR structure.
- Adaptive column count: 1 col < 600pt, 2 col 600–1000pt, 3 col > 1000pt.

Each phase is gated by a passing test before the next begins.

### 5. Entitlement Gating in Generated Apps

The emitter adds an `EntitlementGate` view modifier that gates content behind a product:

```swift
struct EntitlementGate: ViewModifier {
    @Bindable var vm: StoreViewModel
    let groupId: String
    let fallback: AnyView

    func body(content: Content) -> some View {
        Group {
            if vm.isEntitled(to: groupId) {
                content
            } else {
                fallback
            }
        }
    }
}

extension View {
    func requireEntitlement(_ groupId: String, @ViewBuilder fallback: () -> some View) -> some View {
        modifier(EntitlementGate(groupId: groupId, fallback: AnyView(fallback())))
    }
}
```

Generated apps use this to gate premium features:

```swift
PremiumFeatureView()
    .requireEntitlement("pro") {
        ValoricPaywall()
    }
```

## Impacted Files

| File | Change |
|---|---|
| `Sources/ValoricIR/IrTypes.swift` | Add `ProductDef`, `Recurrence`, `Offer`. Extend `.checkout`. |
| `Sources/ValoricStore/StoreKitB2B.swift` | Delete (replaced). |
| `Sources/ValoricStore/StoreKitEmitter.swift` | New — real StoreKit 2 code generation. |
| `Sources/ValoricStore/StoreViewModel.swift` | New — generated `@Observable` purchase VM. |
| `Sources/ValoricStore/PaywallView.swift` | New — generated SwiftUI paywall. |
| `Sources/ValoricGUI/IrRenderer.swift` | Update `.checkout` rendering + layout engine phases. |
| `Sources/ValoricTemplates/Templates.swift` | Update `storeTemplate` and `storeNavTemplate` to use `ProductDef`. |
| `Sources/ValoricTemplates/SaasTemplate.swift` | New — SaaS app with subscription tiers. |
| `Tests/ValoricStoreTests/StoreTests.swift` | Rewrite for new emitter. |
| `Tests/ValoricIRTests/IrTypesTests.swift` | New — product def tests. |
| `Tests/ValoricGUITests/RendererTests.swift` | New — paywall preview + layout tests. |
| `openspec/store.md` | Archive, replaced by this spec. |

## Decisions

| Decision | Choice | Rationale |
|---|---|---|
| StoreKit version | StoreKit 2 (iOS 16+) | Modern async/await, JWS verification, no receipt parsing |
| Purchase verification | On-device only (Phase 1) | StoreKit 2 JWS is cryptographically verified. No server needed until cross-device entitlement sync |
| Recurrence model | Enum (none, daily, weekly, monthly, annual) | Covers 99% of B2B cases. Custom periods added later if needed |
| Offer types | freeTrial, introPrice, payAsYouGo | Covers the three App Store Connect offer types. Custom offers via `Offer` struct extension |
| Layout progression | Components → Sections → Views → Apps | Natural complexity escalation. Each phase ships independently |
| Entitlement model | Group-based (`groupId`) | Subscription groups let users upgrade/downgrade within a group without losing access |

## Properties (Proofs)

1. **Every checkout generates a real StoreKit product** — `.checkout(product:)` → `Product.products(for:)` call in generated code.
2. **Entitlement state is reactive** — `StoreViewModel.purchasedProductIDs` is `@Observable`; `EntitlementGate` re-renders on change.
3. **Product ids are deterministic** — `ProductDef.id` is the node id; no hash or UUID involved.
4. **Offers map to App Store Connect** — `Offer.type` cases match ASC's three B2B offer types exactly.
5. **Empty checkout produces no paywall** — if no `.checkout` nodes, no StoreKit code emitted.
6. **Annual price > monthly price assertion** — `ProductDef` with `recurrence: .annual` must have `price > monthly equivalent` (test enforces sanity).

## Gates

- `swift test` → all tests pass
- `testProductDefEncoding` → ProductDef round-trips through JSON
- `testCheckoutEmitsStoreProducts` → each `.checkout` → one `Product.products(for:)` entry
- `testOfferMapping` → Offer types map to ASC identifiers
- `testStoreViewModelEntitlement` → `isEntitled(to:)` returns correct boolean for owned/non-owned
- `testPaywallRendersPrice` → rendered paywall shows correct price string
- `testLayoutPhase1Components` → components use LayoutPriority and ViewThatFits
- `valoric store saas` → emits StoreKit code with subscription tiers
- `valoric store store` → emits StoreKit code with one-time purchase
