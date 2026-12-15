import Foundation

// MARK: - Rules
//
// A residue — a build artifact that went feral — is a body of corruption. The
// crew does not shoot it. They isolate it, patch the parts that still answer,
// and either repair the whole thing or blow it apart. Between orders the body
// spits report errors down three lanes; only two lanes can be covered.

enum SalvageRules {
    static let crewCount = 3
    static let crewHP = 6
    static let stressMax = 10
    static let lanes = 3
    static let guardLanes = 2
    static let clamps = 4
    static let patchKits = 4
    static let bodies = 3
    static let corruptionByBody = [12, 16, 20]
    static let volleyRows = [5, 6, 7]

    static let isolateDrop = 2
    static let patchHeal = 3
    static let patchDrop = 1
    static let detonateDrop = 5
    static let detonateStress = 2
    static let rollbackStress = 1

    static let salvageScore = 40
    static let fragmentScore = 15
    static let hpScore = 3
    static let stressPenalty = 2
}

// MARK: - Crew

struct CrewMan: Equatable, Identifiable {
    let id: Int
    let name: String
    let role: String
    var hp: Int
    var stress: Int

    var burnt: Bool { stress >= SalvageRules.stressMax }
    var standing: Bool { hp > 0 && !burnt }
    var face: String {
        if burnt { return "×" }
        switch hp {
        case 0: return "·"
        case 1...2: return "▁"
        case 3...4: return "▄"
        default: return "█"
        }
    }
}

// MARK: - Body

struct VolleyRow: Equatable {
    let lanes: [Int]
}

struct ErrorBody: Equatable {
    let name: String
    let note: String
    var corruption: Int
    var volley: [VolleyRow]
}

// MARK: - Commands

enum Order: String, CaseIterable, Equatable {
    case isolate
    case patch
    case rollback
    case detonate
    case repair

    var title: String {
        switch self {
        case .isolate: return "ISOLATE"
        case .patch: return "PATCH"
        case .rollback: return "ROLLBACK"
        case .detonate: return "DETONATE"
        case .repair: return "REPAIR"
        }
    }

    var hint: String {
        switch self {
        case .isolate: return "−2 corruption · 1 clamp"
        case .patch: return "heal 3 · −1 corruption · 1 kit"
        case .rollback: return "undo the last hit · +1 stress"
        case .detonate: return "−5 corruption · +2 stress each"
        case .repair: return "salvage the body"
        }
    }

    var isResolving: Bool { self == .repair || self == .detonate }
}

enum SquadState: Equatable {
    case bench
    case report
}

enum SalvageVerdict: String, Equatable {
    case recovered
    case patchwork
    case fragmented

    var title: String {
        switch self {
        case .recovered: return "LINE SAVED"
        case .patchwork: return "PARTIAL SALVAGE"
        case .fragmented: return "LINE LOST"
        }
    }

    var line: String {
        switch self {
        case .recovered: return "Two of the three residues answer again. The crew walks out with a build that runs."
        case .patchwork: return "One body repaired, the rest scattered. A line that compiles is not the same as a line that is right."
        case .fragmented: return "Every residue blown apart. The archive logs another failed salvage and files the crew as material."
        }
    }
}

// MARK: - Deterministic random

struct SalvageRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &+ 0x2545F4914F6CDD1D }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func int(_ upper: Int) -> Int {
        guard upper > 0 else { return 0 }
        return Int(next() % UInt64(upper))
    }

    mutating func makeVolley(rows: Int, lanes: Int) -> [VolleyRow] {
        var out: [VolleyRow] = []
        for _ in 0..<rows {
            let width = int(100) < 70 ? 1 : 2
            var picked: [Int] = []
            while picked.count < min(width, lanes) {
                let lane = int(lanes)
                if !picked.contains(lane) { picked.append(lane) }
            }
            out.append(VolleyRow(lanes: picked.sorted()))
        }
        return out
    }
}

// MARK: - Text

enum SalvageText {
    static let names = [
        ("NELL", "isolator"),
        ("IVES", "rollback tech"),
        ("ORR", "patcher"),
    ]

    static let bodies = [
        ("TYPE MISMATCH", "A struct that insists it is three different structs. Holds together until something touches it."),
        ("NULL CASCADE", "Every null in the pipeline collapsed into one null and kept going. It reports itself as healthy."),
        ("RACE CONDITION", "Two threads disagreeing about which of them is the build. Both are right. Neither stops."),
    ]
}
