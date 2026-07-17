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

    func testPlanarBodiesLeaveTheirStartingPadsAfterCountdown() {
        var player = PlanarArenaBody(position: SIMD2<Float>(0, 3.15))
        var rival = PlanarArenaBody(position: SIMD2<Float>(0, -3.15))

        for _ in 0..<60 {
            player.velocity = PlanarArenaPhysics.steer(
                velocity: player.velocity,
                toward: SIMD2<Float>(3.2, 0),
                response: 0.24
            )
            rival.velocity = PlanarArenaPhysics.steer(
                velocity: rival.velocity,
                toward: SIMD2<Float>(0, 4.45),
                response: 0.16
            )
            PlanarArenaPhysics.advance(&player, deltaTime: 1 / 60)
            PlanarArenaPhysics.advance(&rival, deltaTime: 1 / 60)
        }

        XCTAssertGreaterThan(player.position.x, 2.5)
        XCTAssertGreaterThan(rival.position.y, -0.2)
    }

    func testPlanarCollisionSeparatesOverlappingBalls() {
        var first = PlanarArenaBody(
            position: SIMD2<Float>(0, 0),
            velocity: SIMD2<Float>(2, 0)
        )
        var second = PlanarArenaBody(
            position: SIMD2<Float>(0.9, 0),
            velocity: SIMD2<Float>(-2, 0)
        )

        XCTAssertTrue(
            PlanarArenaPhysics.resolveCollision(
                first: &first,
                second: &second,
                radius: 0.55,
                restitution: 0.74
            )
        )
        XCTAssertEqual(second.position.x - first.position.x, 1.1, accuracy: 0.001)
        XCTAssertLessThan(first.velocity.x, 0)
        XCTAssertGreaterThan(second.velocity.x, 0)
    }
}
