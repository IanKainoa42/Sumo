import XCTest
@testable import HamsterRumble

final class ArenaRulesTests: XCTestCase {
    func testBallRemainsSafeUntilMostOfItLeavesTheArena() {
        XCTAssertFalse(
            ArenaRules.isEliminated(
                distanceFromCenter: 105,
                arenaRadius: 100,
                ballRadius: 30
            )
        )
    }

    func testBallIsEliminatedPastTheEdgeThreshold() {
        XCTAssertTrue(
            ArenaRules.isEliminated(
                distanceFromCenter: 110,
                arenaRadius: 100,
                ballRadius: 30
            )
        )
    }

    func testTimeoutWinnerIsClosestToCenter() {
        XCTAssertEqual(
            ArenaRules.winnerAtTimeout(playerDistance: 42, rivalDistance: 79),
            .player
        )
        XCTAssertEqual(
            ArenaRules.winnerAtTimeout(playerDistance: 81, rivalDistance: 33),
            .rival
        )
    }

    func testTimeoutTieFavorsPlayer() {
        XCTAssertEqual(
            ArenaRules.winnerAtTimeout(playerDistance: 50, rivalDistance: 50),
            .player
        )
    }
}

