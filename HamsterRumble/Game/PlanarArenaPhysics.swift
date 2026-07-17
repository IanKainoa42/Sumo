import Foundation

struct PlanarArenaBody {
    var position: SIMD2<Float>
    var velocity: SIMD2<Float> = .zero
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
}
