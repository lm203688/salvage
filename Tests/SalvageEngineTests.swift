import XCTest
@testable import Salvage

@MainActor
final class SalvageEngineTests: XCTestCase {

    private func makeGame(seed: String = "TEST") -> SalvageGame {
        SalvageGame(seedKey: seed)
    }

    private func crew(hp: [Int], stress: [Int] = [0, 0, 0]) -> [CrewMan] {
        (0..<3).map { i in
            CrewMan(id: i, name: SalvageText.names[i].0, role: SalvageText.names[i].1,
                    hp: hp[i], stress: stress[i])
        }
    }

    private func body(corruption: Int, rows: [VolleyRow], index: Int = 1) -> ErrorBody {
        let name = SalvageText.bodies[min(index, 2)]
        return ErrorBody(name: name.0, note: name.1, corruption: corruption, volley: rows)
    }

    // MARK: Setup

    func testFreshCrewIsFull() {
        let game = makeGame()
        XCTAssertEqual(game.crew.count, SalvageRules.crewCount)
        XCTAssertTrue(game.crew.allSatisfy { $0.hp == SalvageRules.crewHP && $0.stress == 0 })
    }

    func testFreshRunStartsOnFirstBody() {
        let game = makeGame()
        XCTAssertEqual(game.bodyIndex, 0)
        XCTAssertEqual(game.body.corruption, SalvageRules.corruptionByBody[0])
        XCTAssertEqual(game.body.volley.count, SalvageRules.volleyRows[0])
        XCTAssertEqual(game.clamps, SalvageRules.clamps)
        XCTAssertEqual(game.kits, SalvageRules.patchKits)
        XCTAssertFalse(game.runEnded)
    }

    func testSameSeedBuildsSameVolley() {
        let a = makeGame(seed: "LANE-TEST")
        let b = makeGame(seed: "LANE-TEST")
        XCTAssertEqual(a.body.volley, b.body.volley)
    }

    func testVolleyLanesAreInRangeAndNonEmpty() {
        for seed in ["A", "B", "C", "D"] {
            let game = makeGame(seed: seed)
            for row in game.body.volley {
                XCTAssertFalse(row.lanes.isEmpty)
                XCTAssertLessThanOrEqual(row.lanes.count, 2)
                XCTAssertTrue(row.lanes.allSatisfy { $0 >= 0 && $0 < SalvageRules.lanes })
            }
        }
    }

    // MARK: Guard

    func testDefaultGuardIsTwoLanes() {
        XCTAssertEqual(makeGame().covered.count, SalvageRules.guardLanes)
    }

    func testSetGuardAcceptsTwoDistinctLanes() {
        let game = makeGame()
        XCTAssertTrue(game.setGuard([0, 2]))
        XCTAssertEqual(game.covered, [0, 2])
    }

    func testSetGuardRejectsOneLaneThreeLanesAndOutOfRange() {
        let game = makeGame()
        XCTAssertFalse(game.setGuard([0]))
        XCTAssertFalse(game.setGuard([0, 1, 2]))
        XCTAssertFalse(game.setGuard([3, 1]))
        XCTAssertFalse(game.setGuard([-1, 1]))
    }

    func testSetGuardCollapsesDuplicates() {
        let game = makeGame()
        XCTAssertFalse(game.setGuard([1, 1]))
        XCTAssertFalse(game.setGuard([1, 1, 2]))
    }

    func testToggleGuardKeepsTwoLanes() {
        let game = makeGame()
        game.setGuard([0, 1])
        game.toggleGuard(2)
        XCTAssertEqual(game.covered.count, 2)
        XCTAssertTrue(game.covered.contains(2))
        game.toggleGuard(2)
        XCTAssertEqual(game.covered.count, 1)
    }

    // MARK: Orders

    func testIsolateSpendsClampAndCutsCorruption() {
        let game = makeGame()
        let before = game.body.corruption
        game.order(.isolate)
        XCTAssertEqual(game.clamps, SalvageRules.clamps - 1)
        XCTAssertEqual(game.turn, 1)
        XCTAssertLessThan(game.body.corruption, before)
    }

    func testIsolateUnavailableWithoutClamp() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 8, rows: [VolleyRow(lanes: [0])]),
                               bodyIndex: 0, clamps: 0, kits: 2, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        XCTAssertFalse(game.canUse(.isolate))
    }

    func testPatchHealsWeakestAndSpendsKit() {
        let game = SalvageGame(fixture: crew(hp: [6, 2, 6]), body: body(corruption: 8, rows: [VolleyRow(lanes: [0])]),
                               bodyIndex: 0, clamps: 2, kits: 2, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.patch)
        XCTAssertEqual(game.kits, 1)
        XCTAssertEqual(game.crew[1].hp, 2 + SalvageRules.patchHeal)
        XCTAssertEqual(game.body.corruption, 8 - SalvageRules.patchDrop)
    }

    func testPatchUnavailableWithoutKit() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 8, rows: [VolleyRow(lanes: [0])]),
                               bodyIndex: 0, clamps: 2, kits: 0, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        XCTAssertFalse(game.canUse(.patch))
    }

    func testPatchNeverHealsAboveMaximum() {
        let game = SalvageGame(fixture: crew(hp: [6, 5, 6]), body: body(corruption: 8, rows: [VolleyRow(lanes: [0])]),
                               bodyIndex: 0, clamps: 2, kits: 2, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.patch)
        XCTAssertEqual(game.crew[1].hp, SalvageRules.crewHP)
    }

    func testDetonateFragmentsAndAdvancesBody() {
        let game = makeGame()
        game.order(.detonate)
        XCTAssertEqual(game.fragments, 1)
        XCTAssertEqual(game.bodyIndex, 1)
        XCTAssertEqual(game.body.corruption, SalvageRules.corruptionByBody[1])
    }

    func testDetonateStressHitsEveryone() {
        let game = makeGame()
        game.order(.detonate)
        XCTAssertTrue(game.crew.allSatisfy { $0.stress >= SalvageRules.detonateStress })
    }

    func testRepairUnavailableWhileCorrupt() {
        XCTAssertFalse(makeGame().canUse(.repair))
    }

    func testRepairSalvagesQuietBody() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 0, rows: []),
                               bodyIndex: 1, clamps: 1, kits: 1, salvaged: 1, fragments: 0,
                               turn: 6, covered: [0, 1], lastHit: nil, logLine: "")
        XCTAssertTrue(game.canUse(.repair))
        game.order(.repair)
        XCTAssertEqual(game.salvaged, 2)
        XCTAssertEqual(game.bodyIndex, 2)
        XCTAssertFalse(game.runEnded)
    }

    func testRepairOnLastBodyEndsRun() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 0, rows: [], index: 2),
                               bodyIndex: 2, clamps: 1, kits: 1, salvaged: 1, fragments: 0,
                               turn: 9, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.repair)
        XCTAssertTrue(game.runEnded)
        XCTAssertEqual(game.verdict, .recovered)
    }

    func testIsolateToZeroSilencesBodyWithoutVolley() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 2, rows: [VolleyRow(lanes: [2])]),
                               bodyIndex: 0, clamps: 2, kits: 2, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.isolate)
        XCTAssertEqual(game.body.corruption, 0)
        XCTAssertEqual(game.crew.reduce(0) { $0 + $1.hp }, 18)
    }

    // MARK: Volley

    func testVolleyInGuardedLaneDealsNoDamage() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]),
                               body: body(corruption: 9, rows: [VolleyRow(lanes: [0]), VolleyRow(lanes: [1]), VolleyRow(lanes: [0, 1])]),
                               bodyIndex: 0, clamps: 2, kits: 2, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.isolate)
        XCTAssertEqual(game.crew.reduce(0) { $0 + $1.hp }, 18)
    }

    func testVolleyInOpenLaneDamagesCrew() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]),
                               body: body(corruption: 9, rows: [VolleyRow(lanes: [2]), VolleyRow(lanes: [2])]),
                               bodyIndex: 0, clamps: 2, kits: 2, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.isolate)
        XCTAssertEqual(game.crew.reduce(0) { $0 + $1.hp }, 16)
        XCTAssertEqual(game.crew.reduce(0) { $0 + $1.stress }, 2)
    }

    func testVolleyDamageRotatesAcrossCrew() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]),
                               body: body(corruption: 20, rows: [VolleyRow(lanes: [2]), VolleyRow(lanes: [2]), VolleyRow(lanes: [2])]),
                               bodyIndex: 0, clamps: 5, kits: 2, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.isolate)
        XCTAssertEqual(game.crew.filter { $0.hp < 6 }.count, 3)
    }

    func testRollbackRestoresLastHitAndCostsStress() {
        let game = SalvageGame(fixture: crew(hp: [6, 3, 6]),
                               body: body(corruption: 9, rows: [VolleyRow(lanes: [0])]),
                               bodyIndex: 0, clamps: 2, kits: 2, salvaged: 0, fragments: 0,
                               turn: 3, covered: [0, 1], lastHit: (1, 1), logLine: "")
        XCTAssertTrue(game.canUse(.rollback))
        game.order(.rollback)
        XCTAssertEqual(game.crew[1].hp, 4)
        XCTAssertEqual(game.crew[1].stress, SalvageRules.rollbackStress)
    }

    func testRollbackUnavailableWithNoHit() {
        XCTAssertFalse(makeGame().canUse(.rollback))
    }

    // MARK: Loss & stress

    func testStressTenBurnsCrewOut() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6], stress: [0, 9, 0]),
                               body: body(corruption: 9, rows: []),
                               bodyIndex: 0, clamps: 2, kits: 2, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.detonate)
        XCTAssertEqual(game.crew[1].stress, 11)
        XCTAssertEqual(game.crew[1].hp, 0)
        XCTAssertFalse(game.crew[1].standing)
    }

    func testAllCrewDownLosesTheLine() {
        let game = SalvageGame(fixture: crew(hp: [1, 1, 1]),
                               body: body(corruption: 9, rows: [VolleyRow(lanes: [2]), VolleyRow(lanes: [2]), VolleyRow(lanes: [2])]),
                               bodyIndex: 0, clamps: 2, kits: 2, salvaged: 1, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.isolate)
        XCTAssertTrue(game.runEnded)
        XCTAssertEqual(game.verdict, .fragmented)
    }

    // MARK: Score & verdict

    func testScoreFormula() {
        let game = SalvageGame(fixture: crew(hp: [4, 3, 5], stress: [4, 5, 2]),
                               body: body(corruption: 0, rows: [], index: 2),
                               bodyIndex: 2, clamps: 1, kits: 1, salvaged: 2, fragments: 1,
                               turn: 12, covered: [0, 1], lastHit: nil, logLine: "")
        XCTAssertEqual(game.score, 2 * 40 + 1 * 15 + 12 * 3 - 11 * 2)
    }

    func testVerdictTiers() {
        let recovered = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 0, rows: [], index: 2),
                                    bodyIndex: 2, clamps: 1, kits: 1, salvaged: 2, fragments: 1,
                                    turn: 12, covered: [0, 1], lastHit: nil, logLine: "")
        recovered.order(.repair)
        XCTAssertEqual(recovered.verdict, .recovered)

        let patchwork = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 0, rows: [], index: 2),
                                    bodyIndex: 2, clamps: 1, kits: 1, salvaged: 0, fragments: 2,
                                    turn: 12, covered: [0, 1], lastHit: nil, logLine: "")
        patchwork.order(.repair)
        XCTAssertEqual(patchwork.verdict, .patchwork)
    }

    func testThirdBodyDetonationEndsRunFragmenting() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 4, rows: [], index: 2),
                               bodyIndex: 2, clamps: 1, kits: 1, salvaged: 0, fragments: 1,
                               turn: 12, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.detonate)
        XCTAssertTrue(game.runEnded)
        XCTAssertEqual(game.verdict, .fragmented)
        XCTAssertEqual(game.fragments, 2)
    }

    func testRunCannotContinueAfterReport() {
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 4, rows: [], index: 2),
                               bodyIndex: 2, clamps: 1, kits: 1, salvaged: 0, fragments: 2,
                               turn: 12, covered: [0, 1], lastHit: nil, logLine: "")
        game.order(.detonate)
        XCTAssertTrue(game.runEnded)
        XCTAssertFalse(game.canUse(.isolate))
        XCTAssertFalse(game.canUse(.detonate))
    }

    // MARK: Pacing

    func testDayKeyHasISODateShape() {
        let key = SalvageGame.todayKey()
        XCTAssertEqual(key.count, 10)
        XCTAssertEqual(key.filter { $0 == "-" }.count, 2)
    }

    func testPreviewFixturesAreConsistent() {
        XCTAssertEqual(SalvageGame.previewBench().bodyIndex, 1)
        XCTAssertEqual(SalvageGame.previewQuiet().body.corruption, 0)
        XCTAssertTrue(SalvageGame.previewReport().runEnded)
        XCTAssertTrue(SalvageGame.previewLost().runEnded)
        XCTAssertTrue(SalvageGame.previewLost().lineLost)
    }

    func testIncomingCountMatchesVolley() {
        let rows = [VolleyRow(lanes: [0]), VolleyRow(lanes: [0, 2]), VolleyRow(lanes: [2])]
        let game = SalvageGame(fixture: crew(hp: [6, 6, 6]), body: body(corruption: 6, rows: rows),
                               bodyIndex: 0, clamps: 2, kits: 2, salvaged: 0, fragments: 0,
                               turn: 0, covered: [0, 1], lastHit: nil, logLine: "")
        let lane0 = game.volleyTelegraph.reduce(0) { $0 + ($1.lanes.contains(0) ? 1 : 0) }
        XCTAssertEqual(lane0, 2)
    }
}
