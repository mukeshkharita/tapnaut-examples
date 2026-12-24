// A small shop for trying Tapnaut on an iPhone simulator: search, a product page with sizes,
// a cart with a total, and an order confirmation. The same screens as Tapnaut's built-in
// Android sample app.
import SwiftUI

@main
struct SampleShopApp: App {
    @StateObject private var cart = Cart()

    var body: some Scene {
        WindowGroup {
            ShopView().environmentObject(cart)
        }
    }
}

final class Cart: ObservableObject {
    @Published var items: [String] = []   // the chosen sizes
    @Published var ordered = false
    static let price = 24.00
    static let shipping = 4.95

    // `tapnaut demo --platform ios --bug` launches the app with PLANTED_BUG=1: the total then leaves
    // out shipping, the same planted bug as Tapnaut's built-in Android sample.
    static let plantedBug = ProcessInfo.processInfo.environment["PLANTED_BUG"] == "1"

    var total: Double {
        if items.isEmpty { return 0 }
        return Double(items.count) * Cart.price + (Cart.plantedBug ? 0 : Cart.shipping)
    }
}

func money(_ value: Double) -> String { String(format: "$%.2f", value) }

struct ShopView: View {
    @EnvironmentObject private var cart: Cart
    @State private var query = ""

    private var showsTee: Bool {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return q.isEmpty || "classic tee".contains(q) || q.contains("shirt")
    }

    var body: some View {
        NavigationStack {
            List {
                if showsTee {
                    NavigationLink {
                        ProductView()
                    } label: {
                        VStack(alignment: .leading) {
                            Text("Classic tee").font(.headline)
                            Text("Organic cotton · \(money(Cart.price))").foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("product_card")
                } else {
                    Text("No products found")
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Search products")
            .navigationTitle("Sample Shop")
            .toolbar {
                NavigationLink {
                    CartView()
                } label: {
                    Image(systemName: "cart")
                }
                .accessibilityLabel(cart.items.isEmpty ? "Cart" : "Cart, \(cart.items.count) items")
                .accessibilityIdentifier("cart")
            }
        }
    }
}

struct ProductView: View {
    @EnvironmentObject private var cart: Cart
    @State private var size: String?
    private let sizes = ["S", "M", "L", "XL"]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Classic tee").font(.largeTitle).bold()
            Text("Organic cotton · \(money(Cart.price))").foregroundStyle(.secondary)
            HStack {
                ForEach(sizes, id: \.self) { s in
                    Button(s) { size = s }
                        .buttonStyle(.bordered)
                        .tint(size == s ? .accentColor : .gray)
                        .accessibilityAddTraits(size == s ? .isSelected : [])
                }
            }
            Button("Add to cart") {
                if let size { cart.items.append(size) }
            }
            .buttonStyle(.borderedProminent)
            .disabled(size == nil)
            .accessibilityIdentifier("add")
            Spacer()
        }
        .padding()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            NavigationLink {
                CartView()
            } label: {
                Image(systemName: "cart")
            }
            .accessibilityLabel(cart.items.isEmpty ? "Cart" : "Cart, \(cart.items.count) items")
        }
    }
}

struct CartView: View {
    @EnvironmentObject private var cart: Cart

    var body: some View {
        List {
            if cart.ordered {
                Text("Thanks! Order #A1042 is confirmed.")
            } else if cart.items.isEmpty {
                Text("Your cart is empty")
            } else {
                ForEach(Array(cart.items.enumerated()), id: \.offset) { _, size in
                    LabeledContent("Classic tee · \(size)", value: money(Cart.price))
                }
                LabeledContent("Shipping", value: money(Cart.shipping))
                LabeledContent("Total", value: money(cart.total))
                    .accessibilityIdentifier("total")
                Button("Place order") { cart.ordered = true }
            }
        }
        .navigationTitle("Your cart")
    }
}
