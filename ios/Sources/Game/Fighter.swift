import SpriteKit

/// One combatant: game state (hp, position, animation state machine) plus its sprite node.
///
/// The simulation is frame-stepped like the Windows original: every `tick()` shows the current
/// animation frame and advances to the next one.
final class Fighter {
    let kind: FighterKind
    let side: FighterSide
    let spec: FighterSpec
    let node = SKSpriteNode()

    private(set) var x: CGFloat
    private(set) var hp = GameConstants.maxHP
    private(set) var state: FighterState = .stance
    private(set) var frameIndex = 0

    private var sheets: [FighterState: SpriteSheet] = [:]

    var isBusy: Bool { state != .stance }
    var isStunned: Bool { state.isStunned }
    var isBlocking: Bool { state == .block }
    var isDefeated: Bool { hp <= 0 }

    init(kind: FighterKind, side: FighterSide) {
        self.kind = kind
        self.side = side
        spec = FighterSpec.make(kind: kind, side: side)
        x = side == .left ? GameConstants.leftStartX : GameConstants.rightStartX

        for (state, sheetSpec) in spec.sheets {
            sheets[state] = SpriteSheet(path: spec.assetPath(for: state),
                                        columns: sheetSpec.cols, rows: sheetSpec.rows,
                                        frameCount: sheetSpec.frameCount)
        }
        node.anchorPoint = CGPoint(x: 0, y: 1) // top-left, matching the original coordinates
        node.zPosition = 10
    }

    var allTextures: [SKTexture] { sheets.values.map(\.texture) }

    // MARK: - Actions

    func walk(_ delta: CGFloat) {
        guard !isStunned else { return }
        x = min(max(x + delta, GameConstants.minX), GameConstants.maxX)
    }

    /// Starts an attack or block. Ignored while another animation is playing.
    func perform(_ action: FighterState) {
        guard state == .stance, action != .stance, !action.isStunned else { return }
        enter(action)
    }

    /// Applies a landed attack. Blocking only chips; otherwise the fighter is interrupted.
    func receiveHit(reaction: FighterState) {
        if isBlocking {
            hp = max(hp - GameConstants.blockedDamage, 0)
        } else {
            hp = max(hp - GameConstants.hitDamage, 0)
            enter(reaction)
        }
    }

    // MARK: - Frame stepping

    /// Shows the current frame, advances the animation, and returns the attack move whose
    /// hit frame was just shown (nil when no attack connects on this frame).
    @discardableResult
    func tick() -> FighterState? {
        guard let sheet = sheets[state], let sheetSpec = spec.sheets[state], !sheet.frames.isEmpty else {
            return nil
        }
        let shown = min(frameIndex, sheet.frames.count - 1)
        node.texture = sheet.frames[shown]
        node.size = sheet.frameSize
        node.position = CGPoint(
            x: x + sheetSpec.offset.x,
            y: GameConstants.worldSize.height - (GameConstants.fighterTopY + sheetSpec.offset.y))

        let landedMove: FighterState? = (state.isAttack && sheetSpec.hitFrames.contains(shown)) ? state : nil

        frameIndex += 1
        if frameIndex >= sheet.frames.count {
            frameIndex = 0
            if state != .stance { state = .stance }
        }
        return landedMove
    }

    private func enter(_ newState: FighterState) {
        state = newState
        frameIndex = 0
    }
}
