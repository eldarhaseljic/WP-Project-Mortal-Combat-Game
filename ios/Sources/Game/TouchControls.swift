import SpriteKit

enum ControlButton: CaseIterable {
    case left, right
    case combo, punch, kick, knee, flying, block

    var title: String {
        switch self {
        case .left: return "◀"
        case .right: return "▶"
        case .combo: return "COMBO"
        case .punch: return "PUNCH"
        case .kick: return "KICK"
        case .knee: return "KNEE"
        case .flying: return "FLY"
        case .block: return "BLOCK"
        }
    }

    /// Attack / block this button triggers (nil for walk buttons).
    var action: FighterState? {
        switch self {
        case .combo: return .comboKick
        case .punch: return .armKick
        case .kick: return .legKick
        case .knee: return .kneeKick
        case .flying: return .flyKick
        case .block: return .block
        case .left, .right: return nil
        }
    }
}

/// On-screen d-pad and action buttons with multi-touch support. Input is polled once per game
/// tick (like the original `GetAsyncKeyState` loop); taps shorter than a tick are remembered.
final class TouchControls: SKNode {
    private struct Entry {
        let node: SKShapeNode
        let radius: CGFloat
    }

    private var entries: [ControlButton: Entry] = [:]
    private var touchTargets: [UITouch: ControlButton] = [:]
    private var held: [ControlButton: Int] = [:]   // reference count of touches on a button
    private var tapped: Set<ControlButton> = []

    var isEnabled = true {
        didSet {
            if !isEnabled { releaseAll() }
            alpha = isEnabled ? 1 : 0.35
        }
    }

    init(sceneSize: CGSize, safeInsets: UIEdgeInsets) {
        super.init()
        zPosition = 110
        build(sceneSize: sceneSize, safeInsets: safeInsets)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func build(sceneSize: CGSize, safeInsets: UIEdgeInsets) {
        let margin: CGFloat = 14
        let leftEdge = safeInsets.left + margin
        let rightEdge = sceneSize.width - safeInsets.right - margin

        // D-pad (bottom-left)
        let walkRadius: CGFloat = 32
        add(.left, at: CGPoint(x: leftEdge + walkRadius, y: margin + walkRadius), radius: walkRadius)
        add(.right, at: CGPoint(x: leftEdge + walkRadius * 3 + 12, y: margin + walkRadius), radius: walkRadius)

        // Action buttons (bottom-right), two rows of three
        let radius: CGFloat = 27
        let spacing = radius * 2 + 8
        let topRow: [ControlButton] = [.combo, .punch, .kick]
        let bottomRow: [ControlButton] = [.block, .knee, .flying]
        for (column, button) in bottomRow.enumerated() {
            let x = rightEdge - radius - CGFloat(2 - column) * spacing
            add(button, at: CGPoint(x: x, y: margin + radius), radius: radius)
        }
        for (column, button) in topRow.enumerated() {
            let x = rightEdge - radius - CGFloat(2 - column) * spacing
            add(button, at: CGPoint(x: x, y: margin + radius + spacing), radius: radius)
        }
    }

    private func add(_ button: ControlButton, at point: CGPoint, radius: CGFloat) {
        let circle = SKShapeNode(circleOfRadius: radius)
        circle.position = point
        circle.fillColor = UIColor(white: 0, alpha: 0.35)
        circle.strokeColor = UIColor(white: 1, alpha: 0.55)
        circle.lineWidth = 2

        let label = SKLabelNode(text: button.title)
        label.fontName = "AvenirNext-Bold"
        label.fontSize = button.action == nil ? 22 : 11
        label.fontColor = .white
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.zPosition = 1
        circle.addChild(label)

        addChild(circle)
        entries[button] = Entry(node: circle, radius: radius)
    }

    // MARK: - Polling

    /// Buttons currently held plus any tapped since the last poll. Clears the tap memory.
    func poll() -> Set<ControlButton> {
        guard isEnabled else { return [] }
        var result = tapped
        for (button, count) in held where count > 0 { result.insert(button) }
        tapped.removeAll()
        return result
    }

    // MARK: - Touch handling (forwarded from the scene)

    func touchesBegan(_ touches: Set<UITouch>, in scene: SKScene) {
        guard isEnabled else { return }
        for touch in touches {
            guard let button = button(at: touch.location(in: self)) else { continue }
            press(button, for: touch)
        }
    }

    func touchesMoved(_ touches: Set<UITouch>, in scene: SKScene) {
        guard isEnabled else { return }
        for touch in touches {
            let newButton = button(at: touch.location(in: self))
            let oldButton = touchTargets[touch]
            guard newButton != oldButton else { continue }
            if oldButton != nil { release(touch) }
            // Only slide between the walk buttons; attacks fire on the initial press.
            if let newButton, newButton.action == nil { press(newButton, for: touch) }
        }
    }

    func touchesEnded(_ touches: Set<UITouch>) {
        for touch in touches { release(touch) }
    }

    private func press(_ button: ControlButton, for touch: UITouch) {
        touchTargets[touch] = button
        held[button, default: 0] += 1
        tapped.insert(button)
        entries[button]?.node.fillColor = UIColor(white: 1, alpha: 0.35)
    }

    private func release(_ touch: UITouch) {
        guard let button = touchTargets.removeValue(forKey: touch) else { return }
        let remaining = max((held[button] ?? 1) - 1, 0)
        held[button] = remaining
        if remaining == 0 { entries[button]?.node.fillColor = UIColor(white: 0, alpha: 0.35) }
    }

    private func releaseAll() {
        touchTargets.removeAll()
        held.removeAll()
        tapped.removeAll()
        for entry in entries.values { entry.node.fillColor = UIColor(white: 0, alpha: 0.35) }
    }

    private func button(at point: CGPoint) -> ControlButton? {
        var best: (button: ControlButton, distance: CGFloat)?
        for (button, entry) in entries {
            let slop: CGFloat = 8 // forgiving hit area for thumbs
            let distance = hypot(point.x - entry.node.position.x, point.y - entry.node.position.y)
            if distance <= entry.radius + slop, best == nil || distance < best!.distance {
                best = (button, distance)
            }
        }
        return best?.button
    }
}
