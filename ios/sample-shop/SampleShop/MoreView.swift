// Screens for Tapnaut's biometric, add_media, ocr and pinch steps, opened by links.
import LocalAuthentication
import Photos
import SwiftUI

/// sampleshop://more: Face ID, and the test photo in the gallery (tests/media/tapnaut-photo.png).
struct MoreView: View {
    @State private var unlocked = "Locked"

    private func unlock() {
        unlocked = "Asking"
        LAContext().evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                   localizedReason: "Unlock your orders") { ok, error in
            let shown = ok ? "Orders unlocked" : "Not unlocked (\((error as? LAError)?.code.rawValue ?? 0))"
            DispatchQueue.main.async { unlocked = shown }
        }
    }

    /// The test photo is found by its unusual size: the simulator renames the files it imports.
    private var testPhoto: String {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized else { return "not allowed (\(status.rawValue))" }
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "pixelWidth == 321 AND pixelHeight == 123")
        return PHAsset.fetchAssets(with: .image, options: options).count > 0 ? "found" : "none"
    }

    var body: some View {
        // Read again every second: the gallery changes from outside the app.
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            List {
                Button("Unlock with Face ID") { unlock() }
                Text(unlocked)
                Button("Use photos") { PHPhotoLibrary.requestAuthorization(for: .readWrite) { _ in } }
                Text("Test photo: \(testPhoto)")
            }
            .navigationTitle("More")
        }
    }
}

/// sampleshop://game: everything is drawn, so no element carries its text and Tapnaut finds PLAY only
/// with ocr: true. A tap on PLAY starts level 1, and a pinch (fingers apart) zooms in.
struct GameView: View {
    @State private var title = "READY"

    private func play(in size: CGSize) -> CGRect {
        CGRect(x: size.width * 0.25, y: size.height * 0.65, width: size.width * 0.5, height: size.height * 0.12)
    }

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)),
                             with: .color(Color(red: 0.08, green: 0.12, blue: 0.24)))
                let font = Font.system(size: size.width / 9, weight: .bold)
                context.draw(Text(title).font(font).foregroundColor(.white),
                             at: CGPoint(x: size.width / 2, y: size.height * 0.3))
                let button = play(in: size)
                context.fill(Path(button), with: .color(Color(red: 0.36, green: 0.3, blue: 1)))
                context.draw(Text("PLAY").font(font).foregroundColor(.white),
                             at: CGPoint(x: button.midX, y: button.midY))
            }
            .accessibilityHidden(true)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                if play(in: geo.size).contains(tap.location) { title = "LEVEL 1" }
            })
            .simultaneousGesture(MagnifyGesture().onEnded { pinch in
                if pinch.magnification > 1.2 { title = "ZOOMED" }
            })
        }
    }
}
