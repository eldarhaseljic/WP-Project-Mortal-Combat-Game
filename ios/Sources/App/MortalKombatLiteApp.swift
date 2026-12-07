import SpriteKit
import SwiftUI

@main
struct MortalKombatLiteApp: App {
    var body: some Scene {
        WindowGroup {
            GameView()
                .ignoresSafeArea()
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
                .background(Color.black)
        }
    }
}

struct GameView: UIViewRepresentable {
    func makeUIView(context: Context) -> GameSKView {
        GameSKView()
    }

    func updateUIView(_ uiView: GameSKView, context: Context) {}
}

/// SKView that presents the menu once it knows its (landscape) size, so scenes can be sized
/// to exactly match the screen's aspect ratio.
final class GameSKView: SKView {
    private var hasPresented = false

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !hasPresented, bounds.height > 0, bounds.width > bounds.height else { return }
        hasPresented = true

        Layout.configure(viewSize: bounds.size)
        isMultipleTouchEnabled = true
        ignoresSiblingOrder = true
        presentScene(MenuScene(size: Layout.sceneSize))
    }
}
