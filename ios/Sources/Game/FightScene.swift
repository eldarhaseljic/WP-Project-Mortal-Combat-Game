import SpriteKit

/// The fight itself: animated arena, two fighters, HUD, touch controls and the end-of-round banner.
final class FightScene: SKScene {
    private enum Phase { case loading, fighting, over }
    private enum Outcome { case playerWins, opponentWins, draw }

    private let arenaKind: ArenaKind
    private let player: Fighter
    private let opponent: Fighter
    private let ai: AIController

    private let arenaSheet: SpriteSheet
    private let sparkSheet: SpriteSheet

    private let world = SKNode()
    private let arenaNode = SKSpriteNode()
    private let loadingLabel = SKLabelNode(text: "LOADING…")
    private let timerLabel = SKLabelNode(text: "\(GameConstants.roundSeconds)")
    private let playerFill = SKSpriteNode()
    private let opponentFill = SKSpriteNode()
    private var controls: TouchControls?

    private var phase = Phase.loading
    private var lastUpdate: TimeInterval = 0
    private var accumulator: TimeInterval = 0
    private var fightTicks = 0
    private var arenaFrame = 0
    private var canDismiss = false

    private static let hpColor = UIColor(red: 219 / 255, green: 1, blue: 118 / 255, alpha: 1)

    init(size: CGSize, playerKind: FighterKind, opponentKind: FighterKind,
         arena: ArenaKind, difficulty: Difficulty) {
        arenaKind = arena
        player = Fighter(kind: playerKind, side: .left)
        opponent = Fighter(kind: opponentKind, side: .right)
        ai = AIController(difficulty: difficulty)
        arenaSheet = SpriteSheet(path: arena.assetPath,
                                 columns: ArenaKind.sheetColumns, rows: ArenaKind.sheetRows)
        sparkSheet = SpriteSheet(path: "effects/punch.png", columns: GameConstants.sparkFrames, rows: 1)
        super.init(size: size)
        scaleMode = .aspectFill
        backgroundColor = .black
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Setup

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = true
        SoundManager.shared.stopMusic()
        buildScene(in: view)

        var textures = player.allTextures + opponent.allTextures
        textures.append(arenaSheet.texture)
        textures.append(sparkSheet.texture)
        SKTexture.preload(textures) { [weak self] in
            DispatchQueue.main.async { self?.beginFight() }
        }
    }

    private func buildScene(in view: SKView) {
        let insets = safeInsets(for: view)

        arenaNode.anchorPoint = .zero
        arenaNode.position = .zero
        arenaNode.size = size
        arenaNode.zPosition = 0
        if let first = arenaSheet.frames.first { arenaNode.texture = first }
        addChild(arenaNode)

        world.position = CGPoint(x: (size.width - GameConstants.worldSize.width) / 2, y: 0)
        addChild(world)
        world.addChild(player.node)
        world.addChild(opponent.node)

        buildHUD(insets: insets)

        let controls = TouchControls(sceneSize: size, safeInsets: insets)
        controls.isEnabled = false
        addChild(controls)
        self.controls = controls

        loadingLabel.fontName = "AvenirNext-Bold"
        loadingLabel.fontSize = 22
        loadingLabel.fontColor = .white
        loadingLabel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        loadingLabel.zPosition = 300
        addChild(loadingLabel)
    }

    private func buildHUD(insets: UIEdgeInsets) {
        let barWidth = CGFloat(GameConstants.maxHP) * 2
        let barY = size.height - 22
        let leftX = insets.left + 16
        let rightX = size.width - insets.right - 16

        func addBar(fill: SKSpriteNode, anchorX: CGFloat, edgeX: CGFloat, name: String) {
            let back = SKSpriteNode(color: UIColor(white: 0, alpha: 0.55),
                                    size: CGSize(width: barWidth + 4, height: 18))
            back.anchorPoint = CGPoint(x: anchorX, y: 0.5)
            back.position = CGPoint(x: edgeX + (anchorX == 0 ? -2 : 2), y: barY)
            back.zPosition = 100
            addChild(back)

            fill.color = FightScene.hpColor
            fill.size = CGSize(width: barWidth, height: 14)
            fill.anchorPoint = CGPoint(x: anchorX, y: 0.5)
            fill.position = CGPoint(x: edgeX, y: barY)
            fill.zPosition = 101
            addChild(fill)

            let label = SKLabelNode(text: name)
            label.fontName = "AvenirNext-DemiBold"
            label.fontSize = 12
            label.fontColor = .white
            label.horizontalAlignmentMode = anchorX == 0 ? .left : .right
            label.verticalAlignmentMode = .top
            label.position = CGPoint(x: edgeX, y: barY - 14)
            label.zPosition = 101
            addChild(label)
        }

        addBar(fill: playerFill, anchorX: 0, edgeX: leftX, name: player.kind.displayName)
        addBar(fill: opponentFill, anchorX: 1, edgeX: rightX, name: opponent.kind.displayName)

        timerLabel.fontName = "AvenirNext-Heavy"
        timerLabel.fontSize = 34
        timerLabel.fontColor = UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
        timerLabel.verticalAlignmentMode = .top
        timerLabel.position = CGPoint(x: size.width / 2, y: size.height - 8)
        timerLabel.zPosition = 101
        addChild(timerLabel)
    }

    private func safeInsets(for view: SKView) -> UIEdgeInsets {
        let scale = size.height / max(view.bounds.height, 1)
        let a = view.safeAreaInsets
        let b = view.window?.safeAreaInsets ?? .zero
        return UIEdgeInsets(top: max(a.top, b.top) * scale,
                            left: max(a.left, b.left) * scale,
                            bottom: max(a.bottom, b.bottom) * scale,
                            right: max(a.right, b.right) * scale)
    }

    private func beginFight() {
        guard phase == .loading else { return }
        loadingLabel.removeFromParent()
        phase = .fighting
        controls?.isEnabled = true
        SoundManager.shared.playMusic(arenaKind.music)
        SoundManager.shared.play("fight")
    }

    // MARK: - Game loop

    override func update(_ currentTime: TimeInterval) {
        defer { lastUpdate = currentTime }
        guard phase != .loading, lastUpdate > 0 else { return }

        // Clamp so a long pause (e.g. app backgrounded) doesn't fast-forward the fight.
        accumulator += min(currentTime - lastUpdate, 0.1)
        while accumulator >= GameConstants.tickInterval {
            accumulator -= GameConstants.tickInterval
            step()
        }
    }

    private func step() {
        advanceArena()

        if phase == .fighting {
            fightTicks += 1
            applyPlayerInput()
            applyAI()
        }

        let playerMove = player.tick()
        let opponentMove = opponent.tick()

        guard phase == .fighting else { return }
        if let move = playerMove { resolveHit(attacker: player, defender: opponent, move: move) }
        if let move = opponentMove { resolveHit(attacker: opponent, defender: player, move: move) }

        updateHUD()
        checkRoundEnd()
    }

    private func advanceArena() {
        guard !arenaSheet.frames.isEmpty else { return }
        arenaNode.texture = arenaSheet.frames[arenaFrame]
        arenaFrame = (arenaFrame + 1) % arenaSheet.frames.count
    }

    private var fightersInRange: Bool {
        opponent.x - player.x <= GameConstants.meleeRange
    }

    private func applyPlayerInput() {
        guard let held = controls?.poll() else { return }

        if !player.isStunned {
            if held.contains(.left) { player.walk(-GameConstants.walkSpeed) }
            // Like the original, you can't walk into the opponent.
            if held.contains(.right), !fightersInRange { player.walk(GameConstants.walkSpeed) }
        }

        if player.state == .stance {
            let priority: [ControlButton] = [.combo, .punch, .kick, .knee, .flying, .block]
            if let button = priority.first(where: { held.contains($0) }), let action = button.action {
                player.perform(action)
            }
        }
    }

    private func applyAI() {
        let intent = ai.intent(me: opponent, foe: player)
        if !opponent.isStunned {
            if intent.walk < 0, !fightersInRange { opponent.walk(-GameConstants.walkSpeed) }
            if intent.walk > 0 { opponent.walk(GameConstants.walkSpeed) }
        }
        if let action = intent.action { opponent.perform(action) }
    }

    private func resolveHit(attacker: Fighter, defender: Fighter, move: FighterState) {
        guard let spec = attacker.spec.moves[move] else { return }
        let gap = attacker.side == .left ? defender.x - attacker.x : attacker.x - defender.x

        guard gap <= GameConstants.meleeRange else {
            SoundManager.shared.play(spec.voiceSound) // whiff
            return
        }
        SoundManager.shared.play(spec.impactSound)
        SoundManager.shared.play(spec.voiceSound)
        spawnSpark(x: defender.x + spec.sparkOffset.x, y: GameConstants.fighterTopY + spec.sparkOffset.y)
        defender.receiveHit(reaction: spec.reaction)
    }

    private func spawnSpark(x: CGFloat, y: CGFloat) {
        guard let first = sparkSheet.frames.first else { return }
        let spark = SKSpriteNode(texture: first, size: sparkSheet.frameSize)
        spark.anchorPoint = CGPoint(x: 0, y: 1)
        spark.position = CGPoint(x: x, y: GameConstants.worldSize.height - y)
        spark.zPosition = 20
        world.addChild(spark)
        spark.run(.sequence([
            .animate(with: sparkSheet.frames, timePerFrame: GameConstants.tickInterval, resize: false, restore: false),
            .removeFromParent()
        ]))
    }

    // MARK: - HUD & round end

    private var secondsRemaining: Int {
        let elapsed = Int(Double(fightTicks) * GameConstants.tickInterval)
        return max(GameConstants.roundSeconds - elapsed, 0)
    }

    private func updateHUD() {
        playerFill.size.width = CGFloat(max(player.hp, 0)) * 2
        opponentFill.size.width = CGFloat(max(opponent.hp, 0)) * 2
        timerLabel.text = "\(secondsRemaining)"
    }

    private func checkRoundEnd() {
        guard player.isDefeated || opponent.isDefeated || secondsRemaining == 0 else { return }
        let outcome: Outcome
        if player.hp > opponent.hp {
            outcome = .playerWins
        } else if player.hp < opponent.hp {
            outcome = .opponentWins
        } else {
            outcome = .draw
        }
        finish(outcome)
    }

    private func finish(_ outcome: Outcome) {
        phase = .over
        controls?.isEnabled = false

        let bannerPath: String
        switch outcome {
        case .playerWins:
            bannerPath = "effects/win1.png"
            SoundManager.shared.play(player.kind.winSound)
        case .opponentWins:
            bannerPath = "effects/win2.png"
            SoundManager.shared.play(opponent.kind.winSound)
        case .draw:
            bannerPath = "effects/nowin.png"
        }

        let banner = SKSpriteNode(texture: Assets.texture(bannerPath))
        banner.position = CGPoint(x: size.width / 2, y: size.height / 2 + 20)
        banner.zPosition = 200
        banner.setScale(0.2)
        banner.run(.scale(to: 1.5, duration: 0.35))
        addChild(banner)

        let prompt = SKLabelNode(text: "TAP TO CONTINUE")
        prompt.fontName = "AvenirNext-Bold"
        prompt.fontSize = 16
        prompt.fontColor = .white
        prompt.position = CGPoint(x: size.width / 2, y: size.height / 2 - 40)
        prompt.zPosition = 200
        prompt.alpha = 0
        prompt.run(.sequence([
            .wait(forDuration: 0.8),
            .run { [weak self] in self?.canDismiss = true },
            .repeatForever(.sequence([.fadeAlpha(to: 1, duration: 0.5), .fadeAlpha(to: 0.3, duration: 0.5)]))
        ]))
        addChild(prompt)
    }

    private func returnToMenu() {
        Assets.clearCache()
        view?.presentScene(MenuScene(size: size), transition: .fade(withDuration: 0.5))
    }

    // MARK: - Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if phase == .over {
            if canDismiss { returnToMenu() }
            return
        }
        controls?.touchesBegan(touches, in: self)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        controls?.touchesMoved(touches, in: self)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        controls?.touchesEnded(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        controls?.touchesEnded(touches)
    }
}
