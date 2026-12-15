import Foundation
import SwiftUI

@MainActor
final class SalvageGame: ObservableObject {
    @Published private(set) var crew: [CrewMan]
    @Published private(set) var body: ErrorBody
    @Published private(set) var bodyIndex: Int = 0
    @Published private(set) var clamps: Int = SalvageRules.clamps
    @Published private(set) var kits: Int = SalvageRules.patchKits
    @Published private(set) var salvaged: Int = 0
    @Published private(set) var fragments: Int = 0
    @Published private(set) var turn: Int = 0
    @Published private(set) var covered: [Int] = [0, 1]
    @Published private(set) var lastHit: (crew: Int, amount: Int)?
    @Published private(set) var logLine: String = "THREE RESIDUES IN THE BAY. COVER TWO LANES, THEN GIVE AN ORDER."
    @Published var phase: SquadState = .bench
    @Published var verdict: SalvageVerdict = .fragmented
    @Published private(set) var lineLost: Bool = false

    private var rng: SalvageRandom
    private let seedKey: String
    let isDaily: Bool

    // MARK: Setup

    init(seedKey: String, isDaily: Bool = false) {
        self.seedKey = seedKey
        self.isDaily = isDaily
        var seed = UInt64(bitPattern: Int64(seedKey.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }))
        seed = seed &* 0x100000001B3 &+ UInt64(seedKey.count)
        self.rng = SalvageRandom(seed: seed)
        self.crew = (0..<SalvageRules.crewCount).map { i in
            CrewMan(id: i, name: SalvageText.names[i].0, role: SalvageText.names[i].1,
                    hp: SalvageRules.crewHP, stress: 0)
        }
        let name = SalvageText.bodies[0]
        self.body = ErrorBody(name: name.0, note: name.1,
                              corruption: SalvageRules.corruptionByBody[0],
                              volley: rng.makeVolley(rows: SalvageRules.volleyRows[0], lanes: SalvageRules.lanes))
    }

    /// Fixture hook: build a game already in a given state without running turns.
    init(fixture crew: [CrewMan], body: ErrorBody, bodyIndex: Int, clamps: Int, kits: Int,
         salvaged: Int, fragments: Int, turn: Int, covered: [Int], lastHit: (crew: Int, amount: Int)?,
         logLine: String, lineLost: Bool = false) {
        self.seedKey = "FIXTURE"
        self.isDaily = false
        var seed: UInt64 = 7
        seed = seed &* 0x100000001B3 &+ 11
        self.rng = SalvageRandom(seed: seed)
        self.crew = crew
        self.body = body
        self.bodyIndex = bodyIndex
        self.clamps = clamps
        self.kits = kits
        self.salvaged = salvaged
        self.fragments = fragments
        self.turn = turn
        self.covered = covered
        self.lastHit = lastHit
        self.logLine = logLine
        self.lineLost = lineLost
        if lineLost { self.phase = .report; self.verdict = .fragmented }
    }

    // MARK: Reads

    var standing: [CrewMan] { crew.filter { $0.standing } }

    var volleyTelegraph: [VolleyRow] { body.volley }

    var score: Int {
        salvaged * SalvageRules.salvageScore
            + fragments * SalvageRules.fragmentScore
            + crew.reduce(0) { $0 + max(0, $1.hp) } * SalvageRules.hpScore
            - crew.reduce(0) { $0 + $1.stress } * SalvageRules.stressPenalty
    }

    var runEnded: Bool { phase == .report }

    func canUse(_ order: Order) -> Bool {
        if phase == .report || lineLost { return false }
        switch order {
        case .isolate: return clamps > 0 && body.corruption > 0
        case .patch: return kits > 0 && body.corruption > 0
        case .rollback: return lastHit != nil
        case .detonate: return body.corruption > 0
        case .repair: return body.corruption <= 0
        }
    }

    // MARK: Guard

    @discardableResult
    func setGuard(_ lanes: [Int]) -> Bool {
        let unique = Array(Set(lanes)).sorted()
        guard unique.count == lanes.count,
              unique.count == SalvageRules.guardLanes,
              unique.allSatisfy({ $0 >= 0 && $0 < SalvageRules.lanes }) else { return false }
        covered = unique
        return true
    }

    func toggleGuard(_ lane: Int) {
        guard lane >= 0, lane < SalvageRules.lanes else { return }
        if let at = covered.firstIndex(of: lane) {
            if covered.count > 1 { covered.remove(at: at) }
        } else if covered.count < SalvageRules.guardLanes {
            covered.append(lane)
            covered.sort()
        } else {
            covered.removeFirst()
            covered.append(lane)
            covered.sort()
        }
    }

    func isGuarded(_ lane: Int) -> Bool { covered.contains(lane) }

    // MARK: Orders

    func order(_ order: Order) {
        guard canUse(order) else {
            logLine = "THAT ORDER IS NOT AVAILABLE."
            Tap.missed()
            return
        }
        Tap.settle()
        let hitBeforeOrder = lastHit
        lastHit = nil

        switch order {
        case .isolate:
            clamps -= 1
            body.corruption = max(0, body.corruption - SalvageRules.isolateDrop)
            logLine = "ISOLATED · −\(SalvageRules.isolateDrop) CORRUPTION · \(clamps) CLAMPS LEFT"

        case .patch:
            kits -= 1
            body.corruption = max(0, body.corruption - SalvageRules.patchDrop)
            if let weakest = weakestStanding() {
                crew[weakest].hp = min(SalvageRules.crewHP, crew[weakest].hp + SalvageRules.patchHeal)
                logLine = "PATCHED \(crew[weakest].name) · −\(SalvageRules.patchDrop) CORRUPTION · \(kits) KITS LEFT"
            } else {
                logLine = "PATCHED · −\(SalvageRules.patchDrop) CORRUPTION"
            }

        case .rollback:
            if let hit = hitBeforeOrder, hit.crew >= 0, hit.crew < crew.count {
                crew[hit.crew].hp = min(SalvageRules.crewHP, crew[hit.crew].hp + hit.amount)
                crew[hit.crew].stress += SalvageRules.rollbackStress
                logLine = "ROLLED \(crew[hit.crew].name) BACK · +\(hit.amount) HP · STRESS +\(SalvageRules.rollbackStress)"
            }

        case .detonate:
            body.corruption = 0
            for i in crew.indices { crew[i].stress += SalvageRules.detonateStress }
            fragments += 1
            logLine = "DETONATED \(body.name) · FRAGMENTS \(fragments)"
            for i in crew.indices where crew[i].burnsOver() { crew[i].hp = 0 }
            advance()
            return

        case .repair:
            body.corruption = 0
            salvaged += 1
            logLine = "REPAIRED \(body.name) · SALVAGED \(salvaged)"
            advance()
            return
        }

        if body.corruption <= 0 {
            logLine = "\(body.name) IS QUIET. REPAIR IT OR BLOW IT APART."
            turn += 1
            burnCheck()
            return
        }

        volley()
    }

    // MARK: Volley

    private func volley() {
        var hits = 0
        var hitNames: [String] = []
        for row in body.volley {
            for lane in row.lanes where !isGuarded(lane) {
                if let target = nextUnhitCrew(skipping: hits) {
                    crew[target].hp = max(0, crew[target].hp - 1)
                    crew[target].stress += 1
                    lastHit = (target, 1)
                    hitNames.append(crew[target].name)
                }
                hits += 1
            }
        }
        turn += 1
        burnCheck()
        if hits == 0 {
            logLine = "VOLLEY COVERED · NOTHING LANDED"
            Tap.ok()
        } else {
            logLine = "VOLLEY HIT \(hitNames.joined(separator: ", ")) · \(hits) SHARD\(hits == 1 ? "" : "S")"
            Tap.missed()
        }
        if standing.isEmpty {
            lineLost = true
            verdict = computeVerdict()
            phase = .report
            logLine = "THE LINE IS LOST. NO ONE IS STANDING."
        }
    }

    private func nextUnhitCrew(skipping: Int) -> Int? {
        let alive = crew.indices.filter { crew[$0].standing }
        guard !alive.isEmpty else { return nil }
        return alive[skipping % alive.count]
    }

    private func weakestStanding() -> Int? {
        crew.indices.filter { crew[$0].standing }.min { crew[$0].hp < crew[$1].hp }
    }

    private func burnCheck() {
        for i in crew.indices where crew[i].burnsOver() {
            if crew[i].hp > 0 { crew[i].hp = 0 }
        }
    }

    // MARK: Advance

    private func advance() {
        if bodyIndex + 1 < SalvageRules.bodies {
            bodyIndex += 1
            let name = SalvageText.bodies[bodyIndex]
            body = ErrorBody(name: name.0, note: name.1,
                             corruption: SalvageRules.corruptionByBody[bodyIndex],
                             volley: rng.makeVolley(rows: SalvageRules.volleyRows[bodyIndex],
                                                    lanes: SalvageRules.lanes))
            turn += 1
            logLine = "NEXT RESIDUE · \(body.name) · \(body.corruption) CORRUPTION"
        } else {
            phase = .report
            verdict = computeVerdict()
            logLine = "BAY CLEAR."
        }
    }

    private func computeVerdict() -> SalvageVerdict {
        if lineLost { return .fragmented }
        if salvaged >= 2 { return .recovered }
        if salvaged >= 1 { return .patchwork }
        return .fragmented
    }

    func dismissReport() { /* host decides; kept for symmetry with other titles */ }

    // MARK: Keys

    static func todayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    func retryKey() -> String {
        isDaily ? seedKey : "BAY-\(Int.random(in: 1000...9999))"
    }
}

private extension CrewMan {
    func burnsOver() -> Bool { stress >= SalvageRules.stressMax }
}

// MARK: - Fixtures

extension SalvageGame {
    static func fixtureBody(_ index: Int) -> ErrorBody {
        let name = SalvageText.bodies[index]
        var rng = SalvageRandom(seed: 99)
        return ErrorBody(name: name.0, note: name.1,
                         corruption: SalvageRules.corruptionByBody[index],
                         volley: rng.makeVolley(rows: SalvageRules.volleyRows[index], lanes: SalvageRules.lanes))
    }

    static func previewBench() -> SalvageGame {
        SalvageGame(fixture: [
            CrewMan(id: 0, name: "NELL", role: "isolator", hp: 5, stress: 2),
            CrewMan(id: 1, name: "IVES", role: "rollback tech", hp: 4, stress: 3),
            CrewMan(id: 2, name: "ORR", role: "patcher", hp: 6, stress: 1),
        ], body: fixtureBody(1), bodyIndex: 1, clamps: 3, kits: 3, salvaged: 1, fragments: 0,
           turn: 6, covered: [0, 2], lastHit: (1, 1),
           logLine: "VOLLEY HIT IVES · 2 SHARDS")
    }

    static func previewQuiet() -> SalvageGame {
        var body = fixtureBody(1)
        body.corruption = 0
        return SalvageGame(fixture: [
            CrewMan(id: 0, name: "NELL", role: "isolator", hp: 6, stress: 1),
            CrewMan(id: 1, name: "IVES", role: "rollback tech", hp: 5, stress: 2),
            CrewMan(id: 2, name: "ORR", role: "patcher", hp: 6, stress: 0),
        ], body: body, bodyIndex: 1, clamps: 2, kits: 2, salvaged: 1, fragments: 0,
           turn: 8, covered: [1, 2], lastHit: nil,
           logLine: "RACE CONDITION IS QUIET. REPAIR IT OR BLOW IT APART.")
    }

    static func previewReport() -> SalvageGame {
        var game = SalvageGame(fixture: [
            CrewMan(id: 0, name: "NELL", role: "isolator", hp: 4, stress: 4),
            CrewMan(id: 1, name: "IVES", role: "rollback tech", hp: 3, stress: 5),
            CrewMan(id: 2, name: "ORR", role: "patcher", hp: 5, stress: 2),
        ], body: fixtureBody(2), bodyIndex: 2, clamps: 1, kits: 1, salvaged: 2, fragments: 1,
           turn: 14, covered: [0, 1], lastHit: nil,
           logLine: "BAY CLEAR.")
        game.phase = .report
        game.verdict = .recovered
        return game
    }

    static func previewLost() -> SalvageGame {
        SalvageGame(fixture: [
            CrewMan(id: 0, name: "NELL", role: "isolator", hp: 0, stress: 10),
            CrewMan(id: 1, name: "IVES", role: "rollback tech", hp: 0, stress: 8),
            CrewMan(id: 2, name: "ORR", role: "patcher", hp: 0, stress: 6),
        ], body: fixtureBody(2), bodyIndex: 2, clamps: 0, kits: 1, salvaged: 1, fragments: 2,
           turn: 19, covered: [1, 2], lastHit: nil,
           logLine: "THE LINE IS LOST. NO ONE IS STANDING.", lineLost: true)
    }
}
