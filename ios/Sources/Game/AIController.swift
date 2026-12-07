import Foundation

/// What the AI wants to do this tick.
struct AIIntent {
    /// -1 = walk left (towards the player), 1 = walk right (retreat), 0 = stay.
    var walk = 0
    var action: FighterState?
}

/// Simple reactive opponent for the right-hand fighter. Runs once per game tick (25 Hz).
final class AIController {
    private struct Tuning {
        let blockChance: Double      // per tick, while the player is mid-attack and close
        let attackChance: Double     // per tick, when in range and off cooldown
        let approachChance: Double   // per tick, when out of range
        let retreatChance: Double    // per tick, when in range and not attacking
        let cooldown: ClosedRange<Int>
    }

    private let tuning: Tuning
    private var cooldown = 20

    init(difficulty: Difficulty) {
        switch difficulty {
        case .easy:
            tuning = Tuning(blockChance: 0.03, attackChance: 0.08, approachChance: 0.7,
                            retreatChance: 0.02, cooldown: 25...50)
        case .normal:
            tuning = Tuning(blockChance: 0.08, attackChance: 0.15, approachChance: 0.85,
                            retreatChance: 0.03, cooldown: 15...30)
        case .hard:
            tuning = Tuning(blockChance: 0.18, attackChance: 0.30, approachChance: 0.95,
                            retreatChance: 0.04, cooldown: 8...18)
        }
    }

    func intent(me: Fighter, foe: Fighter) -> AIIntent {
        var intent = AIIntent()
        if cooldown > 0 { cooldown -= 1 }
        guard me.state == .stance else { return intent }

        let gap = me.x - foe.x
        let inRange = gap <= GameConstants.meleeRange

        if foe.state.isAttack, gap <= GameConstants.meleeRange + 20, roll(tuning.blockChance) {
            intent.action = .block
            cooldown = Int.random(in: tuning.cooldown)
            return intent
        }

        if inRange {
            if cooldown == 0, roll(tuning.attackChance), let move = FighterState.attacks.randomElement() {
                intent.action = move
                cooldown = Int.random(in: tuning.cooldown)
            } else if roll(tuning.retreatChance) {
                intent.walk = 1
            }
        } else if roll(tuning.approachChance) {
            intent.walk = -1
        }
        return intent
    }

    private func roll(_ chance: Double) -> Bool {
        Double.random(in: 0..<1) < chance
    }
}
