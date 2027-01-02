// A small shop for trying Tapnaut on an iPhone simulator: search, a product page with sizes,
// a cart with a total, and an order confirmation. The same screens as Tapnaut's built-in
// Android sample app.
import SwiftUI
import UserNotifications

@main
struct SampleShopApp: App {
    @UIApplicationDelegateAdaptor(Notifications.self) private var notifications
    @StateObject private var cart = Cart()
    @State private var link: Link?

    var body: some Scene {
        WindowGroup {
            ShopView().environmentObject(cart).environmentObject(notifications)
                // sampleshop://device?from=... opens the Device screen (Tapnaut's open_link step), and
                // sampleshop://more and sampleshop://game the other test screens;
                // sampleshop://main?server=http://127.0.0.1:PORT sets the server to sync with.
                .onOpenURL { url in
                    let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
                    func value(_ name: String) -> String? { items.first(where: { $0.name == name })?.value }
                    switch url.host {
                    case "device": link = .device(from: value("from") ?? "yes")
                    case "more": link = .more
                    case "game": link = .game
                    case "main":
                        if let server = value("server") { Backend.server = server }
                        link = nil
                    default: break
                    }
                }
                .sheet(isPresented: Binding(get: { link != nil }, set: { if !$0 { link = nil } })) {
                    switch link {
                    case .device(let from): NavigationStack { DeviceView(from: from) }
                    case .more: NavigationStack { MoreView() }
                    case .game: GameView()
                    case nil: EmptyView()
                    }
                }
        }
    }
}

/// The screens opened by links.
enum Link: Equatable {
    case device(from: String), more, game
}

/// The tests' backend (ci/sample_backend.py), or a test's mock server in front of it.
enum Backend {
    static var server = "http://127.0.0.1:18765"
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
    @State private var videoPaused = false
    @State private var synced = "Not synced"

    /// GET the backend's message and show it.
    private func sync() {
        synced = "Syncing"
        guard let url = URL(string: Backend.server + "/message") else {
            synced = "Not a server address"
            return
        }
        URLSession.shared.dataTask(with: url) { data, response, _ in
            var shown = "Can't reach the server"
            if let code = (response as? HTTPURLResponse)?.statusCode {
                if code == 200, let data,
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    shown = "Message: \(json["text"] as? String ?? "")"
                } else {
                    shown = "Server error \(code)"
                }
            }
            NSLog("SampleShop sync: %@", shown)
            DispatchQueue.main.async { synced = shown }
        }.resume()
    }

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
                Section("Video") {
                    MovingVideo(paused: videoPaused)
                    Button(videoPaused ? "Play video" : "Pause video") { videoPaused.toggle() }
                }
                Section("Backend") {
                    Button("Sync") { sync() }
                    Text(synced)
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

/// A stand-in for a call's remote video: a square moving across a coloured background.
struct MovingVideo: View {
    var paused: Bool

    var body: some View {
        TimelineView(.animation(paused: paused)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.blue))
                let side = size.height / 3
                let x = (sin(t * 2) + 1) / 2 * (size.width - side)
                let y = (cos(t * 3) + 1) / 2 * (size.height - side)
                context.fill(Path(CGRect(x: x, y: y, width: side, height: side)), with: .color(.yellow))
            }
        }
        .frame(height: 180)
        .accessibilityElement()
        .accessibilityLabel("Remote video")
        .accessibilityIdentifier("remote_video")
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
