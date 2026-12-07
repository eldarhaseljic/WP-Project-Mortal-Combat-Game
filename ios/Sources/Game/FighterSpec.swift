import CoreGraphics

enum FighterKind: String, CaseIterable {
    case scorpion
    case sonya

    var displayName: String {
        switch self {
        case .scorpion: return "SCORPION"
        case .sonya: return "SONYA"
        }
    }

    /// Folder prefix used by the converted sprite sheets (`warrior_p1`, `sonya_p2`, ...).
    var assetPrefix: String {
        switch self {
        case .scorpion: return "warrior"
        case .sonya: return "sonya"
        }
    }

    var nameSound: String { "\(rawValue)_name" }
    var winSound: String { "\(rawValue)_win" }
}

/// The human always fights on the left (the original "player one" sheets),
/// the AI on the right (the mirrored "player two" sheets).
enum FighterSide {
    case left
    case right

    var assetSuffix: String { self == .left ? "p1" : "p2" }
}

enum FighterState: CaseIterable {
    case stance
    case armKick
    case legKick
    case kneeKick
    case comboKick
    case flyKick
    case knocked
    case kicked
    case block

    var sheetName: String {
        switch self {
        case .stance: return "stance"
        case .armKick: return "arm"
        case .legKick: return "leg"
        case .kneeKick: return "knee"
        case .comboKick: return "combo"
        case .flyKick: return "fly"
        case .knocked: return "knocked"
        case .kicked: return "kicked"
        case .block: return "block"
        }
    }

    var isAttack: Bool {
        switch self {
        case .armKick, .legKick, .kneeKick, .comboKick, .flyKick: return true
        default: return false
        }
    }

    var isStunned: Bool { self == .knocked || self == .kicked }

    static let attacks: [FighterState] = [.comboKick, .armKick, .legKick, .kneeKick, .flyKick]
}

/// Layout of one sprite sheet. Offsets are relative to the fighter's base position, in the
/// original top-left / y-down pixel space.
struct SheetSpec {
    let cols: Int
    let rows: Int
    let frameCount: Int
    let offset: CGPoint
    /// Frame indices (row-major) on which an attack connects.
    let hitFrames: Set<Int>
}

/// What happens when an attack move lands.
struct MoveSpec {
    let reaction: FighterState
    let impactSound: String
    let voiceSound: String
    /// Where the hit spark appears, relative to the defender's x and the fighters' top y.
    let sparkOffset: CGPoint
}

struct FighterSpec {
    let kind: FighterKind
    let side: FighterSide
    let sheets: [FighterState: SheetSpec]
    let moves: [FighterState: MoveSpec]

    var assetDirectory: String { "fighters/\(kind.assetPrefix)_\(side.assetSuffix)" }

    func assetPath(for state: FighterState) -> String {
        "\(assetDirectory)/\(state.sheetName).png"
    }

    static func make(kind: FighterKind, side: FighterSide) -> FighterSpec {
        switch kind {
        case .scorpion: return scorpion(side: side)
        case .sonya: return sonya(side: side)
        }
    }

    // MARK: - Data ported from WarriorPlayer*.cpp / SonyaPlayer*.cpp / Input.cpp

    private static func sheet(_ cols: Int, _ rows: Int, frames: Int? = nil,
                              dx: CGFloat = 0, dy: CGFloat = 0,
                              hits: [(row: Int, col: Int)] = []) -> SheetSpec {
        SheetSpec(cols: cols, rows: rows, frameCount: frames ?? cols * rows,
                  offset: CGPoint(x: dx, y: dy),
                  hitFrames: Set(hits.map { $0.row * cols + $0.col }))
    }

    private static func scorpion(side: FighterSide) -> FighterSpec {
        let left = side == .left
        let sheets: [FighterState: SheetSpec] = [
            .stance: sheet(6, 4),
            .armKick: sheet(6, 4, dx: left ? 0 : -55, dy: -20, hits: [(0, 4), (1, 4), (2, 4)]),
            .legKick: sheet(6, 3, dx: left ? -55 : -110, dy: -15, hits: [(1, 0)]),
            .kneeKick: sheet(7, 3, dx: left ? 0 : -75, dy: 0, hits: [(0, 4)]),
            .comboKick: sheet(6, 9, dx: left ? -60 : -105, dy: -27, hits: [(1, 1), (4, 1), (6, 5)]),
            .flyKick: sheet(5, 5, dx: left ? 0 : -50, dy: -50, hits: [(0, 4)]),
            .knocked: sheet(7, 4),
            // The original stops this animation early, at column 3 of the last row.
            .kicked: sheet(6, 6, frames: 33, dx: left ? -110 : -30, dy: -30),
            .block: sheet(5, 4, dx: left ? -5 : 0, dy: 25)
        ]
        let moves: [FighterState: MoveSpec] = [
            .comboKick: MoveSpec(reaction: .knocked, impactSound: "scorpion_kick", voiceSound: "scorpion_attack1",
                                 sparkOffset: CGPoint(x: 15, y: 0)),
            .armKick: MoveSpec(reaction: .knocked, impactSound: "scorpion_kick", voiceSound: "scorpion_attack2",
                               sparkOffset: CGPoint(x: 15, y: 20)),
            .legKick: MoveSpec(reaction: .kicked, impactSound: "scorpion_kick", voiceSound: "scorpion_attack1",
                               sparkOffset: CGPoint(x: 15, y: 150)),
            .kneeKick: MoveSpec(reaction: .knocked, impactSound: "scorpion_kick", voiceSound: "scorpion_attack3",
                                sparkOffset: CGPoint(x: 15, y: 50)),
            .flyKick: MoveSpec(reaction: .kicked, impactSound: "scorpion_kick", voiceSound: "scorpion_attack1",
                               sparkOffset: CGPoint(x: 15, y: 30))
        ]
        return FighterSpec(kind: .scorpion, side: side, sheets: sheets, moves: moves)
    }

    private static func sonya(side: FighterSide) -> FighterSpec {
        let left = side == .left
        let sheets: [FighterState: SheetSpec] = [
            .stance: sheet(6, 4),
            .armKick: sheet(5, 4, dx: left ? 0 : -60, dy: 0, hits: [(0, 0), (1, 4), (3, 4)]),
            .legKick: sheet(9, 2, dx: left ? 0 : -65, dy: 0, hits: [(0, 8)]),
            .kneeKick: sheet(8, 3, dx: left ? 0 : -60, dy: 0, hits: [(1, 1)]),
            .comboKick: sheet(5, 5, dx: left ? 0 : -60, dy: left ? -25 : -20, hits: [(1, 4)]),
            .flyKick: sheet(9, 3, dx: left ? 0 : -60, dy: 0, hits: [(1, 1)]),
            .knocked: sheet(11, 4, dx: left ? 0 : 20, dy: 0),
            .kicked: sheet(5, 6, dx: left ? -50 : -30, dy: left ? -16 : -20),
            .block: sheet(7, 4, dx: left ? 0 : -30, dy: 0)
        ]
        let moves: [FighterState: MoveSpec] = [
            .comboKick: MoveSpec(reaction: .knocked, impactSound: "sonya_kick", voiceSound: "sonya_attack1",
                                 sparkOffset: CGPoint(x: 0, y: 0)),
            .armKick: MoveSpec(reaction: .knocked, impactSound: "sonya_kick", voiceSound: "sonya_attack2",
                               sparkOffset: CGPoint(x: -10, y: 10)),
            .legKick: MoveSpec(reaction: .kicked, impactSound: "sonya_kick", voiceSound: "sonya_attack3",
                               sparkOffset: CGPoint(x: 10, y: 5)),
            .kneeKick: MoveSpec(reaction: .knocked, impactSound: "sonya_kick", voiceSound: "sonya_attack4",
                                sparkOffset: CGPoint(x: -10, y: 50)),
            .flyKick: MoveSpec(reaction: .kicked, impactSound: "sonya_kick", voiceSound: "sonya_attack1",
                               sparkOffset: CGPoint(x: 15, y: 40))
        ]
        return FighterSpec(kind: .sonya, side: side, sheets: sheets, moves: moves)
    }
}

enum ArenaKind: String, CaseIterable {
    case volcano
    case moon
    case temple

    /// Animated background sheet: 5 columns x 12 rows (60 frames).
    var assetPath: String { "arenas/\(rawValue).jpg" }

    /// Music track played during the fight (theme1/2/3 in the original).
    var music: String {
        switch self {
        case .volcano: return "theme1"
        case .moon: return "theme2"
        case .temple: return "theme3"
        }
    }

    static let sheetColumns = 5
    static let sheetRows = 12
}

enum Difficulty: String, CaseIterable {
    case easy
    case normal
    case hard

    var title: String { rawValue.uppercased() }

    var next: Difficulty {
        let all = Difficulty.allCases
        let index = all.firstIndex(of: self) ?? 0
        return all[(index + 1) % all.count]
    }
}
