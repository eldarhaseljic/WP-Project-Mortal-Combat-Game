import SpriteKit

/// Persisted user preferences.
enum Settings {
    private static let difficultyKey = "difficulty"

    static var difficulty: Difficulty {
        get {
            UserDefaults.standard.string(forKey: difficultyKey).flatMap(Difficulty.init(rawValue:)) ?? .normal
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: difficultyKey)
        }
    }
}

/// Title → fighter select → arena select, drawn on the original 960x540 menu artwork.
/// Tap targets are the original mouse hit-rectangles (in artwork pixels), padded for fingers.
final class MenuScene: SKScene {
    private enum Step { case title, fighter, arena }

    private static let artSize = CGSize(width: 960, height: 540)

    private static let newGameRect = CGRect(x: 140, y: 270, width: 430, height: 74)
    private static let exitRect = CGRect(x: 146, y: 401, width: 421, height: 77)
    private static let fighterTargets: [(kind: FighterKind, rect: CGRect)] = [
        (.scorpion, CGRect(x: 148, y: 437, width: 276, height: 70)),
        (.sonya, CGRect(x: 554, y: 441, width: 282, height: 63))
    ]
    private static let arenaTargets: [(arena: ArenaKind, rect: CGRect)] = [
        (.volcano, CGRect(x: 63, y: 85, width: 84, height: 24)),
        (.moon, CGRect(x: 450, y: 398, width: 84, height: 24)),
        (.temple, CGRect(x: 840, y: 250, width: 84, height: 24))
    ]

    private var step = Step.title
    private var isTransitioning = false
    private var chosenKind: FighterKind?
    private var difficulty = Settings.difficulty

    private let background = SKSpriteNode()
    private var difficultyCover: SKShapeNode?
    private var difficultyLabel: SKLabelNode?

    // MARK: - Lifecycle

    override func didMove(to view: SKView) {
        scaleMode = .aspectFill
        backgroundColor = .black

        let scale = size.height / MenuScene.artSize.height
        background.size = CGSize(width: MenuScene.artSize.width * scale, height: size.height)
        background.position = CGPoint(x: size.width / 2, y: size.height / 2)
        background.zPosition = 0
        addChild(background)

        SoundManager.shared.playMusic("theme")
        show(.title)
    }

    private func show(_ newStep: Step) {
        step = newStep
        isTransitioning = false

        switch newStep {
        case .title: background.texture = Assets.texture("menus/title.jpg")
        case .fighter: background.texture = Assets.texture("menus/player1.jpg")
        case .arena: background.texture = Assets.texture("menus/arena_select.jpg")
        }

        difficultyCover?.removeFromParent()
        difficultyCover = nil
        difficultyLabel = nil
        if newStep == .title { addDifficultyControl() }
    }

    // MARK: - Difficulty control (replaces the "EXIT" button — iOS apps don't quit themselves)

    private var artScale: CGFloat { background.size.height / MenuScene.artSize.height }

    private func scenePoint(forArt point: CGPoint) -> CGPoint {
        CGPoint(x: background.frame.minX + point.x * artScale,
                y: background.frame.maxY - point.y * artScale)
    }

    private func artPoint(forScene point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - background.frame.minX) / artScale,
                y: (background.frame.maxY - point.y) / artScale)
    }

    private func addDifficultyControl() {
        let center = scenePoint(forArt: CGPoint(x: 360, y: 438))
        let cover = SKShapeNode(rectOf: CGSize(width: 330 * artScale, height: 44 * artScale))
        cover.position = center
        cover.fillColor = UIColor(red: 0.04, green: 0.16, blue: 0.14, alpha: 1)
        cover.strokeColor = .clear
        cover.zPosition = 5

        let label = SKLabelNode(text: difficultyText)
        label.fontName = "AvenirNext-Bold"
        label.fontSize = 26 * artScale
        label.fontColor = UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.zPosition = 1
        cover.addChild(label)

        addChild(cover)
        difficultyCover = cover
        difficultyLabel = label
    }

    private var difficultyText: String { "DIFFICULTY: \(difficulty.title)" }

    private func cycleDifficulty() {
        difficulty = difficulty.next
        Settings.difficulty = difficulty
        difficultyLabel?.text = difficultyText
        SoundManager.shared.play("choose", volume: 0.5)
    }

    // MARK: - Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !isTransitioning, let touch = touches.first else { return }
        let point = artPoint(forScene: touch.location(in: self))

        switch step {
        case .title:
            if MenuScene.newGameRect.insetBy(dx: -20, dy: -20).contains(point) {
                SoundManager.shared.play("choose")
                show(.fighter)
            } else if MenuScene.exitRect.insetBy(dx: -20, dy: -10).contains(point) {
                cycleDifficulty()
            }

        case .fighter:
            guard let target = MenuScene.fighterTargets.first(where: { $0.rect.insetBy(dx: -30, dy: -40).contains(point) })
            else { return }
            chosenKind = target.kind
            SoundManager.shared.play(target.kind.nameSound)
            isTransitioning = true
            run(.sequence([.wait(forDuration: 0.5), .run { [weak self] in self?.show(.arena) }]))

        case .arena:
            guard let target = MenuScene.arenaTargets.first(where: { $0.rect.insetBy(dx: -45, dy: -35).contains(point) })
            else { return }
            startFight(in: target.arena)
        }
    }

    private func startFight(in arena: ArenaKind) {
        guard let kind = chosenKind else { return }
        isTransitioning = true
        let opponent = FighterKind.allCases.randomElement() ?? .sonya
        let fight = FightScene(size: size, playerKind: kind, opponentKind: opponent,
                               arena: arena, difficulty: difficulty)
        view?.presentScene(fight, transition: .fade(withDuration: 0.6))
    }
}
