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
            PlanarArenaPhysics.resolveSphereCollision(
                first: &first,
                second: &second,
                radius: 0.55,
                restitution: 0.94
            )
        )
        XCTAssertEqual(second.position.x - first.position.x, 1.1, accuracy: 0.001)
        XCTAssertLessThan(first.velocity.x, 0)
        XCTAssertGreaterThan(second.velocity.x, 0)
        XCTAssertEqual(abs(first.velocity.x), 2.36, accuracy: 0.02)
        XCTAssertEqual(abs(second.velocity.x), 2.36, accuracy: 0.02)
    }

    func testKickerRampLaunchesSphereIntoAir() {
        let surfaceHeight: Float = 0.275
        let radius: Float = 0.55
        let start = SIMD2<Float>(0.25, 0.35)
        var body = PlanarArenaBody(
            position: start,
            velocity: SIMD2<Float>(5, 0),
            height: surfaceHeight + ArenaTerrain.height(at: start) + radius,
            isGrounded: true
        )
        var becameAirborne = false
        var maximumHeight = body.height

        for _ in 0..<36 {
            PlanarArenaPhysics.advanceOverTerrain(
                &body,
                deltaTime: 1 / 60,
                baseSurfaceHeight: surfaceHeight,
                radius: radius,
                gravity: 8.8
            )
            becameAirborne = becameAirborne || !body.isGrounded
            maximumHeight = max(maximumHeight, body.height)
        }

        XCTAssertTrue(becameAirborne)
        XCTAssertGreaterThan(maximumHeight, 1.5)
        XCTAssertGreaterThan(body.position.x, 2.5)
    }

    func testVerticalSphereImpactBouncesUpperBallAway() {
        var lower = PlanarArenaBody(
            position: .zero,
            height: 0.825,
            verticalVelocity: 2,
            isGrounded: false
        )
        var upper = PlanarArenaBody(
            position: .zero,
            height: 1.75,
            verticalVelocity: -0.5,
            isGrounded: false
        )

        XCTAssertTrue(
            PlanarArenaPhysics.resolveSphereCollision(
                first: &lower,
                second: &upper,
                radius: 0.55,
                restitution: 0.94
            )
        )
        XCTAssertLessThan(lower.verticalVelocity, 0)
        XCTAssertGreaterThan(upper.verticalVelocity, 1.8)
    }

    func testSmoothLumpHasRoundedHeightProfile() {
        let center = ArenaTerrain.height(at: SIMD2<Float>(-2.15, 0.25))
        let shoulder = ArenaTerrain.height(at: SIMD2<Float>(-1.4, 0.25))
        let outside = ArenaTerrain.height(at: SIMD2<Float>(-0.4, 0.25))

        XCTAssertGreaterThan(center, shoulder)
        XCTAssertGreaterThan(shoulder, outside)
        XCTAssertGreaterThan(center, 0.68)
    }

    func testArcadeCollisionAddsBounceBeyondIncomingSpeed() {
        var first = PlanarArenaBody(
            position: SIMD2<Float>(0, 0),
            velocity: SIMD2<Float>(2, 0)
        )
        var second = PlanarArenaBody(
            position: SIMD2<Float>(0.9, 0),
            velocity: SIMD2<Float>(-2, 0)
        )

        PlanarArenaPhysics.resolveSphereCollision(
            first: &first,
            second: &second,
            radius: 0.55,
            restitution: 1.08
        )

        XCTAssertLessThan(first.velocity.x, -2.5)
        XCTAssertGreaterThan(second.velocity.x, 2.5)
    }

    func testHeavyBuildTakesLessKnockbackThanLightBuild() {
        let heavy = BallBuild.wreckingRam.modifiers
        let light = BallBuild.pogoShell.modifiers
        var first = PlanarArenaBody(
            position: SIMD2<Float>(0, 0),
            velocity: SIMD2<Float>(2, 0),
            mass: heavy.mass,
            impactPower: heavy.impactPower,
            restitutionBonus: heavy.restitutionBonus
        )
        var second = PlanarArenaBody(
            position: SIMD2<Float>(0.9, 0),
            velocity: SIMD2<Float>(-2, 0),
            mass: light.mass,
            impactPower: light.impactPower,
            restitutionBonus: light.restitutionBonus
        )

        PlanarArenaPhysics.resolveSphereCollision(
            first: &first,
            second: &second,
            radius: 0.55,
            restitution: 1.08
        )

        XCTAssertLessThan(abs(first.velocity.x), abs(second.velocity.x))
    }

    func testEveryBallBuildHasARealTradeoff() {
        for build in BallBuild.allCases {
            XCTAssertFalse(build.perk.isEmpty)
            XCTAssertFalse(build.quirk.isEmpty)
            XCTAssertNotEqual(build.perk, build.quirk)
        }
        XCTAssertGreaterThan(
            BallBuild.wreckingRam.modifiers.mass,
            BallBuild.pogoShell.modifiers.mass
        )
        XCTAssertGreaterThan(
            BallBuild.gyroTank.modifiers.steeringMultiplier,
            BallBuild.chaosCoil.modifiers.steeringMultiplier
        )
        XCTAssertGreaterThan(
            BallBuild.chaosCoil.modifiers.boostCooldownMultiplier,
            BallBuild.gyroTank.modifiers.boostCooldownMultiplier
        )
    }
}
