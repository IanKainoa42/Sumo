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

    func testTiltProvidesFineAdjustmentWithoutJoystickInput() {
        let mixed = MovementInputMixer.combined(
            joystick: .zero,
            tilt: CGVector(dx: 0.5, dy: -0.25)
        )

        XCTAssertEqual(mixed.dx, 0.16, accuracy: 0.001)
        XCTAssertEqual(mixed.dy, -0.08, accuracy: 0.001)
    }

    func testTiltAdjustsRatherThanOverpoweringJoystick() {
        let mixed = MovementInputMixer.combined(
            joystick: CGVector(dx: 0.6, dy: 0),
            tilt: CGVector(dx: -1, dy: 1)
        )

        XCTAssertEqual(mixed.dx, 0.28, accuracy: 0.001)
        XCTAssertEqual(mixed.dy, 0.32, accuracy: 0.001)
    }

    func testCombinedInputIsClampedToUnitLength() {
        let mixed = MovementInputMixer.combined(
            joystick: CGVector(dx: 1, dy: 1),
            tilt: CGVector(dx: 1, dy: 1)
        )

        XCTAssertEqual(hypot(mixed.dx, mixed.dy), 1, accuracy: 0.001)
    }
}
