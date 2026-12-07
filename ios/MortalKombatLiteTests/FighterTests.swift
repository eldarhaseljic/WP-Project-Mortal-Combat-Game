import XCTest
@testable import MortalKombatLite

final class FighterSpecTests: XCTestCase {
    func testEveryFighterHasASheetForEveryState() {
        for kind in FighterKind.allCases {
            for side in [FighterSide.left, .right] {
                let spec = FighterSpec.make(kind: kind, side: side)
                for state in FighterState.allCases {
                    XCTAssertNotNil(spec.sheets[state], "\(kind) \(side) is missing \(state)")
                }
            }
        }
    }

    func testAttackHitFramesAreInsideTheAnimation() {
        for kind in FighterKind.allCases {
            let spec = FighterSpec.make(kind: kind, side: .left)
            for attack in FighterState.attacks {
                guard let sheet = spec.sheets[attack] else { return XCTFail("missing sheet \(attack)") }
                XCTAssertFalse(sheet.hitFrames.isEmpty, "\(kind) \(attack) never hits")
                XCTAssertTrue(sheet.hitFrames.allSatisfy { $0 < sheet.frameCount })
                XCTAssertLessThanOrEqual(sheet.frameCount, sheet.cols * sheet.rows)
                XCTAssertNotNil(spec.moves[attack], "\(kind) \(attack) has no move data")
            }
        }
    }

    func testReactionsAreStunStates() {
        for kind in FighterKind.allCases {
            let spec = FighterSpec.make(kind: kind, side: .right)
            for move in spec.moves.values {
                XCTAssertTrue(move.reaction.isStunned)
            }
        }
    }
}

final class FighterTests: XCTestCase {
    func testStartsInStanceWithFullHealth() {
        let fighter = Fighter(kind: .sonya, side: .left)
        XCTAssertEqual(fighter.state, .stance)
        XCTAssertEqual(fighter.hp, GameConstants.maxHP)
        XCTAssertFalse(fighter.isBusy)
    }

    func testPerformIsIgnoredWhileBusy() {
        let fighter = Fighter(kind: .scorpion, side: .left)
        fighter.perform(.legKick)
        fighter.perform(.comboKick)
        XCTAssertEqual(fighter.state, .legKick)
    }

    func testUnblockedHitDamagesAndStuns() {
        let fighter = Fighter(kind: .scorpion, side: .right)
        fighter.receiveHit(reaction: .knocked)
        XCTAssertEqual(fighter.hp, GameConstants.maxHP - GameConstants.hitDamage)
        XCTAssertEqual(fighter.state, .knocked)
        XCTAssertTrue(fighter.isStunned)
    }

    func testBlockedHitOnlyChips() {
        let fighter = Fighter(kind: .sonya, side: .right)
        fighter.perform(.block)
        fighter.receiveHit(reaction: .kicked)
        XCTAssertEqual(fighter.hp, GameConstants.maxHP - GameConstants.blockedDamage)
        XCTAssertEqual(fighter.state, .block)
    }

    func testStunnedFighterCannotWalk() {
        let fighter = Fighter(kind: .sonya, side: .left)
        fighter.receiveHit(reaction: .knocked)
        let before = fighter.x
        fighter.walk(GameConstants.walkSpeed)
        XCTAssertEqual(fighter.x, before)
    }

    func testWalkIsClampedToThePlayfield() {
        let fighter = Fighter(kind: .sonya, side: .left)
        for _ in 0..<500 { fighter.walk(-GameConstants.walkSpeed) }
        XCTAssertEqual(fighter.x, GameConstants.minX)
        for _ in 0..<500 { fighter.walk(GameConstants.walkSpeed) }
        XCTAssertEqual(fighter.x, GameConstants.maxX)
    }

    func testAttackReportsItsHitFrameAndReturnsToStance() {
        // Sonya's punch connects on its very first frame and is 20 frames long.
        let fighter = Fighter(kind: .sonya, side: .left)
        fighter.perform(.armKick)
        XCTAssertEqual(fighter.tick(), .armKick)
        for _ in 1..<20 { fighter.tick() }
        XCTAssertEqual(fighter.state, .stance)
    }

    func testHealthNeverGoesNegative() {
        let fighter = Fighter(kind: .scorpion, side: .left)
        for _ in 0..<100 { fighter.receiveHit(reaction: .knocked) }
        XCTAssertEqual(fighter.hp, 0)
        XCTAssertTrue(fighter.isDefeated)
    }
}

final class AIControllerTests: XCTestCase {
    func testBusyFighterDoesNothing() {
        let me = Fighter(kind: .scorpion, side: .right)
        let foe = Fighter(kind: .sonya, side: .left)
        me.perform(.block)
        let intent = AIController(difficulty: .hard).intent(me: me, foe: foe)
        XCTAssertNil(intent.action)
        XCTAssertEqual(intent.walk, 0)
    }

    func testNeverAttacksWhenOutOfRange() {
        let me = Fighter(kind: .scorpion, side: .right)
        let foe = Fighter(kind: .sonya, side: .left)
        for _ in 0..<(80) { foe.walk(-GameConstants.walkSpeed) } // push the player to the far left
        let ai = AIController(difficulty: .hard)
        for _ in 0..<300 {
            XCTAssertNil(ai.intent(me: me, foe: foe).action)
        }
    }
}
