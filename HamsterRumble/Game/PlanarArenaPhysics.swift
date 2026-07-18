import Foundation

struct PlanarArenaBody {
    var position: SIMD2<Float>
    var velocity: SIMD2<Float> = .zero
    var height: Float = 0
    var verticalVelocity: Float = 0
    var isGrounded = true
    var mass: Float = 1
    var impactPower: Float = 1
    var restitutionBonus: Float = 0
    var landingBounceMultiplier: Float = 1
}

enum PlanarArenaPhysics {
    static func steer(
        velocity: SIMD2<Float>,
        toward targetVelocity: SIMD2<Float>,
        response: Float
    ) -> SIMD2<Float> {
        velocity + (targetVelocity - velocity) * response
    }

    static func advance(_ body: inout PlanarArenaBody, deltaTime: Float) {
        body.position += body.velocity * deltaTime
    }

    static func capVelocity(_ velocity: SIMD2<Float>, maximum: Float) -> SIMD2<Float> {
        let speed = hypot(velocity.x, velocity.y)
        guard speed > maximum else { return velocity }
        return velocity * (maximum / speed)
    }

    static func advanceOverTerrain(
        _ body: inout PlanarArenaBody,
        deltaTime: Float,
        baseSurfaceHeight: Float,
        radius: Float,
        gravity: Float
    ) {
        guard deltaTime > 0 else { return }
        let previousPosition = body.position
        let previousGround = baseSurfaceHeight + ArenaTerrain.height(at: previousPosition) + radius
        advance(&body, deltaTime: deltaTime)
        let nextGround = baseSurfaceHeight + ArenaTerrain.height(at: body.position) + radius
        let climb = nextGround - previousGround

        if body.isGrounded {
            if climb > 0.16 {
                body.position = previousPosition
                body.height = previousGround
                body.verticalVelocity = 0
                reflect(&body, against: ArenaTerrain.gradient(at: body.position))
                return
            }

            if nextGround < previousGround - 0.11 {
                body.isGrounded = false
                body.height = max(body.height, previousGround)
            } else {
                body.height = nextGround
                body.verticalVelocity = climb / deltaTime * 0.82
            }
        }

        if !body.isGrounded {
            body.verticalVelocity -= gravity * deltaTime
            body.height += body.verticalVelocity * deltaTime
            resolveGroundContact(
                &body,
                baseSurfaceHeight: baseSurfaceHeight,
                radius: radius
            )
        }
    }

    static func resolveGroundContact(
        _ body: inout PlanarArenaBody,
        baseSurfaceHeight: Float,
        radius: Float
    ) {
        let ground = baseSurfaceHeight + ArenaTerrain.height(at: body.position) + radius
        guard body.height < ground else { return }
        body.height = ground
        if body.verticalVelocity < -1.35 {
            let bounce = min(0.38 * body.landingBounceMultiplier, 0.68)
            body.verticalVelocity = -body.verticalVelocity * bounce
            body.isGrounded = false
        } else {
            body.verticalVelocity = 0
            body.isGrounded = true
        }
    }

    @discardableResult
    static func resolveCollision(
        first: inout PlanarArenaBody,
        second: inout PlanarArenaBody,
        radius: Float,
        restitution: Float
    ) -> Bool {
        let delta = second.position - first.position
        let distance = hypot(delta.x, delta.y)
        let diameter = radius * 2
        guard distance < diameter else { return false }

        let normal = distance > 0.0001 ? delta / distance : SIMD2<Float>(1, 0)
        let correction = normal * ((diameter - distance) / 2)
        first.position -= correction
        second.position += correction

        let relativeVelocity = second.velocity - first.velocity
        let closingSpeed = relativeVelocity.x * normal.x + relativeVelocity.y * normal.y
        if closingSpeed < 0 {
            let impulse = -(1 + restitution) * closingSpeed / 2
            first.velocity -= normal * impulse
            second.velocity += normal * impulse
        }

        return true
    }

    @discardableResult
    static func resolveSphereCollision(
        first: inout PlanarArenaBody,
        second: inout PlanarArenaBody,
        radius: Float,
        restitution: Float
    ) -> Bool {
        let delta = SIMD3<Float>(
            second.position.x - first.position.x,
            second.height - first.height,
            second.position.y - first.position.y
        )
        let distance = sqrt(delta.x * delta.x + delta.y * delta.y + delta.z * delta.z)
        let diameter = radius * 2
        guard distance < diameter else { return false }

        let normal = distance > 0.0001
            ? delta / distance
            : SIMD3<Float>(1, 0, 0)
        let firstInverseMass = 1 / max(first.mass, 0.1)
        let secondInverseMass = 1 / max(second.mass, 0.1)
        let inverseMassTotal = firstInverseMass + secondInverseMass
        let correction = normal * (diameter - distance)
        let firstCorrection = correction * (firstInverseMass / inverseMassTotal)
        let secondCorrection = correction * (secondInverseMass / inverseMassTotal)
        first.position -= SIMD2<Float>(firstCorrection.x, firstCorrection.z)
        first.height -= firstCorrection.y
        second.position += SIMD2<Float>(secondCorrection.x, secondCorrection.z)
        second.height += secondCorrection.y

        let firstVelocity = SIMD3<Float>(
            first.velocity.x,
            first.verticalVelocity,
            first.velocity.y
        )
        let secondVelocity = SIMD3<Float>(
            second.velocity.x,
            second.verticalVelocity,
            second.velocity.y
        )
        let relativeVelocity = secondVelocity - firstVelocity
        let closingSpeed = relativeVelocity.x * normal.x
            + relativeVelocity.y * normal.y
            + relativeVelocity.z * normal.z

        if closingSpeed < 0 {
            let effectiveRestitution = min(
                restitution + (first.restitutionBonus + second.restitutionBonus) / 2,
                1.32
            )
            let baseImpulse = -(1 + effectiveRestitution) * closingSpeed / inverseMassTotal
            let arcadeKick = closingSpeed < -0.35
                ? 0.48 * (first.impactPower + second.impactPower) / 2
                : 0
            let impulse = baseImpulse + arcadeKick
            let firstResult = firstVelocity - normal * (impulse * firstInverseMass)
            let secondResult = secondVelocity + normal * (impulse * secondInverseMass)
            first.velocity = SIMD2<Float>(firstResult.x, firstResult.z)
            first.verticalVelocity = firstResult.y
            second.velocity = SIMD2<Float>(secondResult.x, secondResult.z)
            second.verticalVelocity = secondResult.y
            if abs(normal.y) > 0.25 {
                first.isGrounded = false
                second.isGrounded = false
            }
        }

        return true
    }

    private static func reflect(
        _ body: inout PlanarArenaBody,
        against gradient: SIMD2<Float>
    ) {
        let length = hypot(gradient.x, gradient.y)
        guard length > 0.001 else {
            body.velocity *= -0.82
            return
        }
        let normal = gradient / length
        let towardSurface = body.velocity.x * normal.x + body.velocity.y * normal.y
        body.velocity = (body.velocity - normal * (2 * towardSurface)) * 0.88
    }
}

enum ArenaTerrain {
    static func height(at position: SIMD2<Float>) -> Float {
        max(
            centralDeck(at: position),
            outerTerrace(at: position),
            cardinalBridge(at: position)
        )
    }

    static func gradient(at position: SIMD2<Float>) -> SIMD2<Float> {
        let sample: Float = 0.04
        let dx = height(at: position + SIMD2<Float>(sample, 0))
            - height(at: position - SIMD2<Float>(sample, 0))
        let dz = height(at: position + SIMD2<Float>(0, sample))
            - height(at: position - SIMD2<Float>(0, sample))
        return SIMD2<Float>(dx, dz) / (sample * 2)
    }

    private static func centralDeck(at position: SIMD2<Float>) -> Float {
        let x4 = pow(abs(position.x), 4)
        let z4 = pow(abs(position.y), 4)
        let roundedSquareDistance = pow(x4 + z4, 0.25)
        return 0.62 * (1 - smoothstep(1.08, 1.62, roundedSquareDistance))
    }

    private static func outerTerrace(at position: SIMD2<Float>) -> Float {
        let radius = hypot(position.x, position.y)
        let rise = smoothstep(2.12, 2.42, radius)
        let outerEdge = 1 - smoothstep(3.58, 3.92, radius)
        return 0.24 * rise * outerEdge
    }

    private static func cardinalBridge(at position: SIMD2<Float>) -> Float {
        let alongAxis = max(abs(position.x), abs(position.y))
        let acrossAxis = min(abs(position.x), abs(position.y))
        let laneProfile = 1 - smoothstep(0.44, 0.84, acrossAxis)
        let descent = smoothstep(1.05, 2.58, alongAxis)
        let bridgeHeight = 0.62 + (0.24 - 0.62) * descent
        let outerFade = 1 - smoothstep(3.55, 3.92, alongAxis)
        return bridgeHeight * laneProfile * outerFade
    }

    private static func smoothstep(_ edge0: Float, _ edge1: Float, _ value: Float) -> Float {
        guard edge0 != edge1 else { return value < edge0 ? 0 : 1 }
        let t = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return t * t * (3 - 2 * t)
    }
}
