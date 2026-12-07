import CoreGraphics
import Foundation

/// Values ported from the Windows build (`include/Constants.h`, `Input.cpp`, `main.cpp`).
enum GameConstants {
    /// Playfield in the original window's pixel space (y grows downwards there).
    static let worldSize = CGSize(width: 600, height: 337)

    /// The original game loop ran at 25 fps (40 ms per tick); all animation is frame-stepped per tick.
    static let tickInterval: TimeInterval = 0.04

    static let roundSeconds = 90
    static let maxHP = 100
    static let hitDamage = 3
    static let blockedDamage = 1

    /// Fighters can only hit each other when `rightFighter.x - leftFighter.x <= meleeRange`.
    static let meleeRange: CGFloat = 130
    static let walkSpeed: CGFloat = 5
    static let minX: CGFloat = 5
    static let maxX: CGFloat = 498

    static let leftStartX: CGFloat = 200
    static let rightStartX: CGFloat = 320
    static let fighterTopY: CGFloat = 135

    /// Hit-spark effect sheet (`effects/punch`): 5 frames of 100x49.
    static let sparkFrames = 5
}

/// Scene sizing: the scene is `worldSize.height` tall and as wide as the screen needs, so the
/// (600 wide) playfield is centred and the extra width on tall/narrow phones is used for the HUD.
enum Layout {
    static var sceneSize = GameConstants.worldSize

    static func configure(viewSize: CGSize) {
        guard viewSize.width > 0, viewSize.height > 0 else { return }
        let aspect = viewSize.width / viewSize.height
        let width = max(GameConstants.worldSize.height * aspect, GameConstants.worldSize.width)
        sceneSize = CGSize(width: width, height: GameConstants.worldSize.height)
    }

    static var worldOriginX: CGFloat {
        (sceneSize.width - GameConstants.worldSize.width) / 2
    }
}
