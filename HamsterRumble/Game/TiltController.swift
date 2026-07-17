import CoreMotion
import CoreGraphics
import Observation

@Observable
final class TiltController {
    private let motionManager = CMMotionManager()
    private var baseline: CGVector?
    private var latestGravity = CGVector.zero
    private var filteredVector = CGVector.zero

    private(set) var vector = CGVector.zero
    private(set) var isAvailable = false
    private(set) var isRunning = false
    var isEnabled = true

    func start() {
        guard !isRunning else { return }

        isAvailable = motionManager.isDeviceMotionAvailable
        guard isAvailable else {
            vector = .zero
            return
        }

        isRunning = true
        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        motionManager.startDeviceMotionUpdates(
            using: .xArbitraryZVertical,
            to: .main
        ) { [weak self] motion, _ in
            guard let self, let gravity = motion?.gravity else { return }
            self.process(
                gravity: CGVector(
                    dx: CGFloat(gravity.x),
                    dy: CGFloat(gravity.y)
                )
            )
        }
    }

    func stop() {
        guard isRunning else { return }
        motionManager.stopDeviceMotionUpdates()
        isRunning = false
        filteredVector = .zero
        vector = .zero
    }

    func toggle() {
        isEnabled.toggle()
        if isEnabled {
            recenter()
        } else {
            filteredVector = .zero
            vector = .zero
        }
    }

    func recenter() {
        baseline = latestGravity
        filteredVector = .zero
        vector = .zero
    }

    private func process(gravity: CGVector) {
        latestGravity = gravity
        if baseline == nil {
            baseline = gravity
        }

        guard let baseline else { return }
        let target = CGVector(
            dx: normalizedAxis(gravity.dx - baseline.dx),
            dy: normalizedAxis(gravity.dy - baseline.dy)
        )

        filteredVector = CGVector(
            dx: filteredVector.dx * 0.82 + target.dx * 0.18,
            dy: filteredVector.dy * 0.82 + target.dy * 0.18
        )
        vector = isEnabled ? filteredVector : .zero
    }

    private func normalizedAxis(_ value: CGFloat) -> CGFloat {
        let deadZone: CGFloat = 0.025
        let maximumTilt: CGFloat = 0.22
        let magnitude = abs(value)
        guard magnitude > deadZone else { return 0 }

        let normalized = min((magnitude - deadZone) / (maximumTilt - deadZone), 1)
        return value < 0 ? -normalized : normalized
    }
}

