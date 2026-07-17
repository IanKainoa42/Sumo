import CoreGraphics

enum MovementInputMixer {
    static let tiltWeight: CGFloat = 0.32

    static func combined(
        joystick: CGVector,
        tilt: CGVector,
        tiltWeight: CGFloat = MovementInputMixer.tiltWeight
    ) -> CGVector {
        let mixed = CGVector(
            dx: joystick.dx + tilt.dx * tiltWeight,
            dy: joystick.dy + tilt.dy * tiltWeight
        )
        let magnitude = hypot(mixed.dx, mixed.dy)
        guard magnitude > 1 else { return mixed }

        return CGVector(
            dx: mixed.dx / magnitude,
            dy: mixed.dy / magnitude
        )
    }
}
