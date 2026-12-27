// A small shop for trying Tapnaut on an iPhone simulator: search, a product page with sizes,
// a cart with a total, and an order confirmation. The same screens as Tapnaut's built-in
// Android sample app.
import SwiftUI
import UserNotifications

@main
struct SampleShopApp: App {
    @UIApplicationDelegateAdaptor(Notifications.self) private var notifications
    @StateObject private var cart = Cart()

    var body: some Scene {
        WindowGroup {
            ShopView().environmentObject(cart).environmentObject(notifications)
        }
    }
}

/// "Remind me" posts a local notification; opening the app from it shows a line on the shop screen.
/// (For trying Tapnaut's notification steps on iOS.)
final class Notifications: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    @Published var openedFrom: String?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func remind() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Reminder"
            content.body = "Your tee is waiting in the cart"
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
            center.add(UNNotificationRequest(identifier: "reminder", content: content, trigger: trigger))
        }
    }

    // Shown even while the app is in front, so it also lands in Notification Center.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler done: @escaping () -> Void) {
        let title = response.notification.request.content.title
        DispatchQueue.main.async { self.openedFrom = title }
        done()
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
    @EnvironmentObject private var notifications: Notifications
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
                Section {
                    Button("Remind me") { notifications.remind() }
                    if let title = notifications.openedFrom {
                        Text("Opened from the notification: \(title)")
                    }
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
                ForEach(Array(cart.items.enumerated()), id: \.offset) { index, size in
                    LabeledContent("Classic tee · \(size)", value: money(Cart.price))
                        .contextMenu {  // a long press opens it, as on Tapnaut's Android sample
                            Button("Remove", role: .destructive) { cart.items.remove(at: index) }
                        }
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
