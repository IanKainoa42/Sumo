import SceneKit
import UIKit

final class BallArenaScene: SCNScene, SCNPhysicsContactDelegate, SCNSceneRendererDelegate {
    private enum PhysicsCategory {
        static let player = 1 << 0
        static let rival = 1 << 1
        static let arena = 1 << 2
    }

    private let session: GameSession
    let cameraNode = SCNNode()

    private let arenaNode = SCNNode()
    private let floorCollider = SCNNode()
    private let rimNode = SCNNode()
    private let playerNameplate = SCNNode()
    private let rivalNameplate = SCNNode()
    private let ballRadius: Float = 0.55
    private let arenaSurfaceHeight: Float = 0.275
    private let baseArenaRadius: CGFloat = 6.4

    private var player = SCNNode()
    private var rival = SCNNode()
    private var joystickVector = CGVector.zero
    private var tiltVector = CGVector.zero
    private var currentArenaRadius: CGFloat = 6.4
    private var roundStartedAt: TimeInterval = 0
    private var lastUpdateTime: TimeInterval = 0
    private var lastSecond = 45
    private var lastCountdown = -1
    private var boostReadyAt: TimeInterval = 0
    private var rivalBoostReadyAt: TimeInterval = 0
    private var localBoostCharge: CGFloat = 1
    private var roundIsActive = true
    private var isExternallyPaused = false

    init(session: GameSession) {
        self.session = session
        super.init()
        background.contents = UIColor(red: 0.015, green: 0.022, blue: 0.055, alpha: 1)
        // This is a top-down arena game. Keeping the physics world planar
        // preserves ball-to-ball impacts while making the visible platform
        // independent from SceneKit's unreliable floor collision on device.
        physicsWorld.gravity = .zero
        physicsWorld.contactDelegate = self

        configureLighting()
        configureCamera()
        configureArena()
        configureBackdrop()
        startRound()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setMovement(_ vector: CGVector) {
        joystickVector = vector
    }

    func setTiltMovement(_ vector: CGVector) {
        tiltVector = vector
    }

    func setPaused(_ paused: Bool) {
        isExternallyPaused = paused
        physicsWorld.speed = paused ? 0 : 1
    }

    func activateBoost() {
        guard roundIsActive, localBoostCharge >= 1, session.countdown == 0 else { return }

        var direction = groundDirection(from: combinedMovement)
        if direction.lengthXZ < 0.08 {
            direction = groundDirection(from: playerPosition, to: rivalPosition)
        }

        if let body = player.physicsBody {
            body.velocity = body.velocity + direction * 4.6
            body.velocity.y = 0
        }
        localBoostCharge = 0
        boostReadyAt = lastUpdateTime + 2.2
        updateSession { $0.boostCharge = 0 }
        pulseBall(player, color: UIColor(red: 0.22, green: 0.82, blue: 1, alpha: 1))
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 0.9)
    }

    func startRound() {
        session.resetRound()
        joystickVector = .zero
        currentArenaRadius = baseArenaRadius
        roundStartedAt = 0
        lastUpdateTime = 0
        lastSecond = 45
        lastCountdown = -1
        localBoostCharge = 1
        boostReadyAt = 0
        rivalBoostReadyAt = 0
        roundIsActive = true

        player.removeFromParentNode()
        rival.removeFromParentNode()
        playerNameplate.removeFromParentNode()
        rivalNameplate.removeFromParentNode()

        rebuildArena(radius: currentArenaRadius)

        player = makeBall(
            shellColor: UIColor(red: 0.18, green: 0.72, blue: 1, alpha: 1),
            hamsterColor: UIColor(red: 0.96, green: 0.67, blue: 0.34, alpha: 1),
            category: PhysicsCategory.player
        )
        rival = makeBall(
            shellColor: UIColor(red: 1, green: 0.29, blue: 0.39, alpha: 1),
            hamsterColor: UIColor(red: 0.68, green: 0.58, blue: 0.52, alpha: 1),
            category: PhysicsCategory.rival
        )

        // The near/far pads are occupied in this prototype; the left/right pads
        // remain free, giving the arena real room for a four-player match.
        player.position = SCNVector3(0, supportedBallHeight, 3.15)
        rival.position = SCNVector3(0, supportedBallHeight, -3.15)
        rootNode.addChildNode(player)
        rootNode.addChildNode(rival)

        configureNameplate(playerNameplate, title: "YOU", color: .white)
        configureNameplate(rivalNameplate, title: "RIVAL", color: .white)
        rootNode.addChildNode(playerNameplate)
        rootNode.addChildNode(rivalNameplate)
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime currentTime: TimeInterval) {
        guard !isExternallyPaused else { return }

        if roundStartedAt == 0 {
            roundStartedAt = currentTime + 3
            lastUpdateTime = currentTime
            boostReadyAt = roundStartedAt
            rivalBoostReadyAt = roundStartedAt + 2.6
        }

        let deltaTime = min(max(currentTime - lastUpdateTime, 0), 1.0 / 20.0)
        lastUpdateTime = currentTime
        updateNameplates()

        guard roundIsActive else { return }

        if currentTime < roundStartedAt {
            let countdown = max(Int(ceil(roundStartedAt - currentTime)), 1)
            publishCountdown(countdown)
            freezeBalls()
            return
        }
        publishCountdown(0)

        applyPlayerMovement()
        applyRivalAI(currentTime: currentTime)
        stabilizeBallHeights()
        capVelocity(of: player, maximum: 8.4)
        capVelocity(of: rival, maximum: 7.8)
        updateRoundClock(currentTime: currentTime)
        updateArena(currentTime: currentTime)
        updateBoostCharge(currentTime: currentTime)
        evaluateWinner()

        _ = deltaTime
    }

    func physicsWorld(_ world: SCNPhysicsWorld, didBegin contact: SCNPhysicsContact) {
        let categories = contact.nodeA.physicsBody!.categoryBitMask | contact.nodeB.physicsBody!.categoryBitMask
        guard categories == PhysicsCategory.player | PhysicsCategory.rival else { return }

        DispatchQueue.main.async {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.5)
        }
    }

    private func configureLighting() {
        let ambient = SCNNode()
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.color = UIColor(red: 0.28, green: 0.25, blue: 0.52, alpha: 1)
        ambientLight.intensity = 850
        ambient.light = ambientLight
        rootNode.addChildNode(ambient)

        let key = SCNNode()
        let keyLight = SCNLight()
        keyLight.type = .omni
        keyLight.color = UIColor.white
        keyLight.intensity = 1_250
        keyLight.attenuationStartDistance = 7
        keyLight.attenuationEndDistance = 22
        key.light = keyLight
        key.position = SCNVector3(-4, 9, 6)
        rootNode.addChildNode(key)

        let rim = SCNNode()
        let rimLight = SCNLight()
        rimLight.type = .omni
        rimLight.color = UIColor(red: 0.72, green: 0.28, blue: 1, alpha: 1)
        rimLight.intensity = 900
        rimLight.attenuationStartDistance = 6
        rimLight.attenuationEndDistance = 20
        rim.light = rimLight
        rim.position = SCNVector3(4, 5, -6)
        rootNode.addChildNode(rim)
    }

    private func configureCamera() {
        let camera = SCNCamera()
        camera.fieldOfView = 48
        camera.wantsHDR = true
        camera.wantsExposureAdaptation = true
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 12.8, 11.8)
        let lookAt = SCNLookAtConstraint(target: rootNode)
        lookAt.isGimbalLockEnabled = true
        cameraNode.constraints = [lookAt]
        rootNode.addChildNode(cameraNode)
    }

    private func configureArena() {
        arenaNode.position.y = 0
        floorCollider.position.y = 0.275
        rimNode.position.y = 0.35
        rootNode.addChildNode(arenaNode)
        rootNode.addChildNode(floorCollider)
        rootNode.addChildNode(rimNode)
        addSpawnPads()
    }

    private func rebuildArena(radius: CGFloat) {
        let platform = SCNCylinder(radius: radius, height: 0.55)
        platform.radialSegmentCount = 96
        let material = SCNMaterial()
        material.diffuse.contents = UIColor(red: 0.10, green: 0.08, blue: 0.21, alpha: 1)
        material.metalness.contents = 0.48
        material.roughness.contents = 0.28
        material.emission.contents = UIColor(red: 0.14, green: 0.07, blue: 0.28, alpha: 1)
        platform.materials = [material]
        arenaNode.geometry = platform

        // This is a planar arena. The visible platform is deliberately not a
        // physics collider; vertical position is locked in stabilizeBallHeights
        // and going past the glowing rim is resolved by evaluateWinner().
        floorCollider.geometry = nil
        floorCollider.physicsBody = nil

        let rim = SCNTorus(ringRadius: radius - 0.08, pipeRadius: 0.085)
        rim.ringSegmentCount = 120
        rim.pipeSegmentCount = 16
        let rimMaterial = SCNMaterial()
        rimMaterial.diffuse.contents = UIColor(red: 0.52, green: 0.15, blue: 0.95, alpha: 1)
        rimMaterial.emission.contents = UIColor(red: 0.54, green: 0.13, blue: 1, alpha: 1)
        rimMaterial.metalness.contents = 0.7
        rimMaterial.roughness.contents = 0.2
        rim.materials = [rimMaterial]
        rimNode.geometry = rim
    }

    private func addSpawnPads() {
        let positions = [
            SCNVector3(0, 0.31, 3.15),
            SCNVector3(0, 0.31, -3.15),
            SCNVector3(3.15, 0.31, 0),
            SCNVector3(-3.15, 0.31, 0)
        ]
        let colors = [
            UIColor(red: 0.2, green: 0.75, blue: 1, alpha: 1),
            UIColor(red: 1, green: 0.3, blue: 0.4, alpha: 1),
            UIColor(red: 0.96, green: 0.76, blue: 0.22, alpha: 1),
            UIColor(red: 0.45, green: 0.95, blue: 0.64, alpha: 1)
        ]

        for (position, color) in zip(positions, colors) {
            let pad = SCNCylinder(radius: 0.74, height: 0.035)
            pad.radialSegmentCount = 48
            let material = SCNMaterial()
            material.diffuse.contents = color.withAlphaComponent(0.2)
            material.emission.contents = color.withAlphaComponent(0.55)
            material.roughness.contents = 0.4
            pad.materials = [material]

            let node = SCNNode(geometry: pad)
            node.position = position
            arenaNode.addChildNode(node)
        }

        let center = SCNCylinder(radius: 0.18, height: 0.06)
        let material = SCNMaterial()
        material.diffuse.contents = UIColor(red: 1, green: 0.8, blue: 0.24, alpha: 1)
        material.emission.contents = UIColor(red: 0.9, green: 0.62, blue: 0.08, alpha: 1)
        center.materials = [material]
        let centerNode = SCNNode(geometry: center)
        centerNode.position.y = 0.33
        arenaNode.addChildNode(centerNode)
    }

    private func configureBackdrop() {
        for index in 0..<42 {
            let star = SCNSphere(radius: 0.025 + CGFloat(index % 3) * 0.012)
            let material = SCNMaterial()
            material.diffuse.contents = UIColor.white.withAlphaComponent(0.55)
            material.emission.contents = UIColor.white
            star.materials = [material]

            let node = SCNNode(geometry: star)
            let angle = Float(index) * 2.39996
            let radius = 10 + Float(index % 7) * 1.3
            node.position = SCNVector3(
                cos(angle) * radius,
                1.5 + Float((index * 17) % 13) * 0.75,
                sin(angle) * radius - 3
            )
            rootNode.addChildNode(node)
        }
    }

    private func makeBall(shellColor: UIColor, hamsterColor: UIColor, category: Int) -> SCNNode {
        let ball = SCNNode()

        let shell = SCNSphere(radius: CGFloat(ballRadius))
        shell.segmentCount = 64
        let shellMaterial = SCNMaterial()
        shellMaterial.diffuse.contents = shellColor.withAlphaComponent(0.33)
        shellMaterial.emission.contents = shellColor.withAlphaComponent(0.36)
        shellMaterial.specular.contents = UIColor.white
        shellMaterial.metalness.contents = 0.5
        shellMaterial.roughness.contents = 0.12
        shellMaterial.transparency = 0.86
        shell.materials = [shellMaterial]
        ball.addChildNode(SCNNode(geometry: shell))

        let equator = SCNTorus(ringRadius: CGFloat(ballRadius * 0.82), pipeRadius: 0.035)
        let equatorMaterial = SCNMaterial()
        equatorMaterial.diffuse.contents = shellColor
        equatorMaterial.emission.contents = shellColor.withAlphaComponent(0.65)
        equator.materials = [equatorMaterial]
        let equatorNode = SCNNode(geometry: equator)
        equatorNode.eulerAngles.x = .pi / 2
        ball.addChildNode(equatorNode)

        ball.addChildNode(makeHamster(color: hamsterColor))

        let shape = SCNPhysicsShape(geometry: SCNSphere(radius: CGFloat(ballRadius)), options: nil)
        let body = SCNPhysicsBody(type: .dynamic, shape: shape)
        body.mass = 0.85
        body.friction = 0.55
        body.rollingFriction = 0.22
        body.restitution = 0.74
        body.damping = 0.22
        body.angularDamping = 0.18
        body.allowsResting = false
        body.continuousCollisionDetectionThreshold = 0.08
        body.categoryBitMask = category
        body.collisionBitMask = PhysicsCategory.player | PhysicsCategory.rival
        body.contactTestBitMask = PhysicsCategory.player | PhysicsCategory.rival
        ball.physicsBody = body

        return ball
    }

    private func makeHamster(color: UIColor) -> SCNNode {
        let hamster = SCNNode()

        let head = SCNSphere(radius: 0.29)
        let headMaterial = SCNMaterial()
        headMaterial.diffuse.contents = color
        headMaterial.roughness.contents = 0.65
        head.materials = [headMaterial]
        hamster.addChildNode(SCNNode(geometry: head))

        for x: Float in [-0.2, 0.2] {
            let ear = SCNSphere(radius: 0.105)
            let material = SCNMaterial()
            material.diffuse.contents = color
            ear.materials = [material]
            let earNode = SCNNode(geometry: ear)
            earNode.position = SCNVector3(x, 0.21, 0.035)
            hamster.addChildNode(earNode)

            let innerEar = SCNSphere(radius: 0.052)
            let innerMaterial = SCNMaterial()
            innerMaterial.diffuse.contents = UIColor(red: 1, green: 0.55, blue: 0.62, alpha: 1)
            innerEar.materials = [innerMaterial]
            let innerNode = SCNNode(geometry: innerEar)
            innerNode.position = SCNVector3(x, 0.21, 0.105)
            hamster.addChildNode(innerNode)
        }

        let muzzle = SCNSphere(radius: 0.13)
        let muzzleMaterial = SCNMaterial()
        muzzleMaterial.diffuse.contents = UIColor(red: 1, green: 0.86, blue: 0.7, alpha: 1)
        muzzle.materials = [muzzleMaterial]
        let muzzleNode = SCNNode(geometry: muzzle)
        muzzleNode.scale = SCNVector3(1.1, 0.7, 0.55)
        muzzleNode.position = SCNVector3(0, -0.07, 0.25)
        hamster.addChildNode(muzzleNode)

        for x: Float in [-0.1, 0.1] {
            let eye = SCNSphere(radius: 0.038)
            let material = SCNMaterial()
            material.diffuse.contents = UIColor(red: 0.08, green: 0.06, blue: 0.1, alpha: 1)
            material.emission.contents = UIColor.black
            eye.materials = [material]
            let eyeNode = SCNNode(geometry: eye)
            eyeNode.position = SCNVector3(x, 0.045, 0.265)
            hamster.addChildNode(eyeNode)
        }

        let nose = SCNSphere(radius: 0.04)
        let noseMaterial = SCNMaterial()
        noseMaterial.diffuse.contents = UIColor(red: 0.38, green: 0.16, blue: 0.23, alpha: 1)
        nose.materials = [noseMaterial]
        let noseNode = SCNNode(geometry: nose)
        noseNode.position = SCNVector3(0, -0.07, 0.34)
        hamster.addChildNode(noseNode)

        return hamster
    }

    private func configureNameplate(_ node: SCNNode, title: String, color: UIColor) {
        let text = SCNText(string: title, extrusionDepth: 0.01)
        text.font = UIFont.systemFont(ofSize: 10, weight: .heavy)
        text.flatness = 0.15
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.emission.contents = color.withAlphaComponent(0.45)
        text.materials = [material]
        node.geometry = text
        let bounds = text.boundingBox
        node.pivot = SCNMatrix4MakeTranslation(
            (bounds.min.x + bounds.max.x) / 2,
            bounds.min.y,
            0
        )
        node.scale = SCNVector3(0.032, 0.032, 0.032)
        node.constraints = [SCNBillboardConstraint()]
    }

    private func applyPlayerMovement() {
        let movement = groundDirection(from: combinedMovement)
        let strength = min(max(combinedMovement.length, 0), 1)
        steer(
            player,
            toward: movement * (5.6 * Float(strength)),
            response: 0.24
        )
    }

    private func applyRivalAI(currentTime: TimeInterval) {
        let playerPosition = playerPosition
        let rivalPosition = rivalPosition
        let towardPlayer = groundDirection(from: rivalPosition, to: playerPosition)
        let towardCenter = groundDirection(from: rivalPosition, to: .zero)
        let edgeRatio = distanceXZ(rivalPosition, .zero) / Float(currentArenaRadius)

        let direction: SCNVector3
        if edgeRatio > 0.76 {
            direction = towardCenter
        } else {
            let centerWeight = max((edgeRatio - 0.58) * 1.9, 0)
            direction = (towardPlayer + towardCenter * centerWeight).normalizedXZ
        }

        steer(rival, toward: direction * 4.45, response: 0.16)

        if currentTime >= rivalBoostReadyAt,
           distanceXZ(playerPosition, rivalPosition) < 4.6 {
            if let body = rival.physicsBody {
                body.velocity = body.velocity + direction * 3.5
                body.velocity.y = 0
            }
            rivalBoostReadyAt = currentTime + 2.8
            pulseBall(rival, color: UIColor(red: 1, green: 0.3, blue: 0.4, alpha: 1))
        }
    }

    private func updateRoundClock(currentTime: TimeInterval) {
        let elapsed = max(currentTime - roundStartedAt, 0)
        let secondsLeft = max(45 - Int(elapsed), 0)
        if secondsLeft != lastSecond {
            lastSecond = secondsLeft
            updateSession { $0.timeRemaining = secondsLeft }
        }

        if elapsed >= 45 {
            let winner = ArenaRules.winnerAtTimeout(
                playerDistance: CGFloat(distanceXZ(playerPosition, .zero)),
                rivalDistance: CGFloat(distanceXZ(rivalPosition, .zero))
            )
            endRound(winner: winner)
        }
    }

    private func updateArena(currentTime: TimeInterval) {
        let elapsed = max(currentTime - roundStartedAt, 0)
        let progress = min(max((elapsed - 10) / 35, 0), 1)
        let nextRadius = baseArenaRadius * (1 - CGFloat(progress) * 0.16)
        guard abs(nextRadius - currentArenaRadius) > 0.06 else { return }

        currentArenaRadius = nextRadius
        rebuildArena(radius: nextRadius)
        updateSession { $0.arenaScale = nextRadius / self.baseArenaRadius }
    }

    private func updateBoostCharge(currentTime: TimeInterval) {
        guard localBoostCharge < 1 else { return }
        let nextCharge = min(max(1 - CGFloat((boostReadyAt - currentTime) / 2.2), 0), 1)
        guard abs(nextCharge - localBoostCharge) > 0.025 || nextCharge == 1 else { return }
        localBoostCharge = nextCharge
        updateSession { $0.boostCharge = nextCharge }
    }

    private func evaluateWinner() {
        let edgeAllowance = CGFloat(ballRadius) * 0.35
        let playerOut = CGFloat(distanceXZ(playerPosition, .zero)) > currentArenaRadius + edgeAllowance
        let rivalOut = CGFloat(distanceXZ(rivalPosition, .zero)) > currentArenaRadius + edgeAllowance

        if playerOut, rivalOut {
            let winner = ArenaRules.winnerAtTimeout(
                playerDistance: CGFloat(distanceXZ(playerPosition, .zero)),
                rivalDistance: CGFloat(distanceXZ(rivalPosition, .zero))
            )
            endRound(winner: winner)
        } else if playerOut {
            endRound(winner: .rival)
        } else if rivalOut {
            endRound(winner: .player)
        }
    }

    private func endRound(winner: Combatant) {
        guard roundIsActive else { return }
        roundIsActive = false
        let defeatedBall = winner == .player ? rival : player
        defeatedBall.physicsBody = nil
        defeatedBall.runAction(.moveBy(x: 0, y: -3.2, z: 0, duration: 0.42))
        pulseBall(
            defeatedBall,
            color: winner == .player
                ? UIColor(red: 1, green: 0.3, blue: 0.4, alpha: 1)
                : UIColor(red: 0.24, green: 0.82, blue: 1, alpha: 1)
        )

        updateSession { session in
            session.finishRound(winner: winner)
            UINotificationFeedbackGenerator().notificationOccurred(
                winner == .player ? .success : .warning
            )
        }
    }

    private func freezeBalls() {
        for ball in [player, rival] {
            ball.physicsBody?.velocity = .zero
            ball.physicsBody?.angularVelocity = SCNVector4Zero
        }
    }

    private func stabilizeBallHeights() {
        // The game intentionally uses planar physics: only x/z movement and
        // impacts are simulated. This prevents any ball from tunnelling
        // through the visual arena while preserving the knock-off-the-edge
        // gameplay handled in evaluateWinner().
        for ball in [player, rival] {
            guard let body = ball.physicsBody else { continue }
            body.velocity = SCNVector3(body.velocity.x, 0, body.velocity.z)
            ball.position.y = supportedBallHeight
        }
    }

    private func steer(_ node: SCNNode, toward targetVelocity: SCNVector3, response: Float) {
        guard let body = node.physicsBody else { return }
        let current = body.velocity
        body.velocity = SCNVector3(
            current.x + (targetVelocity.x - current.x) * response,
            0,
            current.z + (targetVelocity.z - current.z) * response
        )
    }

    private func capVelocity(of node: SCNNode, maximum: Float) {
        guard let body = node.physicsBody else { return }
        let horizontalSpeed = SCNVector3(body.velocity.x, 0, body.velocity.z).lengthXZ
        guard horizontalSpeed > maximum else { return }
        let scale = maximum / horizontalSpeed
        body.velocity = SCNVector3(body.velocity.x * scale, body.velocity.y, body.velocity.z * scale)
    }

    private func updateNameplates() {
        playerNameplate.position = playerPosition + SCNVector3(0, 0.95, 0)
        rivalNameplate.position = rivalPosition + SCNVector3(0, 0.95, 0)
    }

    private func publishCountdown(_ value: Int) {
        guard value != lastCountdown else { return }
        lastCountdown = value
        updateSession { $0.countdown = value }
    }

    private func pulseBall(_ ball: SCNNode, color: UIColor) {
        let pulse = SCNSphere(radius: CGFloat(ballRadius * 1.12))
        let material = SCNMaterial()
        material.diffuse.contents = color.withAlphaComponent(0.2)
        material.emission.contents = color
        material.transparency = 0.65
        pulse.materials = [material]
        let node = SCNNode(geometry: pulse)
        node.position = ball.presentation.position
        rootNode.addChildNode(node)
        node.runAction(.sequence([
            .group([
                .scale(to: 2.4, duration: 0.34),
                .fadeOut(duration: 0.34)
            ]),
            .removeFromParentNode()
        ]))
    }

    private func updateSession(_ changes: @escaping (GameSession) -> Void) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            changes(self.session)
        }
    }

    private var combinedMovement: CGVector {
        MovementInputMixer.combined(joystick: joystickVector, tilt: tiltVector)
    }

    private var playerPosition: SCNVector3 {
        player.presentation.position
    }

    private var supportedBallHeight: Float {
        arenaSurfaceHeight + ballRadius
    }

    private var rivalPosition: SCNVector3 {
        rival.presentation.position
    }

    private func groundDirection(from vector: CGVector) -> SCNVector3 {
        SCNVector3(Float(vector.dx), 0, -Float(vector.dy)).normalizedXZ
    }

    private func groundDirection(from origin: SCNVector3, to destination: SCNVector3) -> SCNVector3 {
        SCNVector3(destination.x - origin.x, 0, destination.z - origin.z).normalizedXZ
    }

    private func distanceXZ(_ first: SCNVector3, _ second: SCNVector3) -> Float {
        hypot(first.x - second.x, first.z - second.z)
    }
}

private extension SCNVector3 {
    static let zero = SCNVector3(0, 0, 0)

    static func + (lhs: SCNVector3, rhs: SCNVector3) -> SCNVector3 {
        SCNVector3(lhs.x + rhs.x, lhs.y + rhs.y, lhs.z + rhs.z)
    }

    static func * (lhs: SCNVector3, rhs: Float) -> SCNVector3 {
        SCNVector3(lhs.x * rhs, lhs.y * rhs, lhs.z * rhs)
    }

    var lengthXZ: Float {
        hypot(x, z)
    }

    var normalizedXZ: SCNVector3 {
        let length = lengthXZ
        guard length > 0.0001 else { return .zero }
        return SCNVector3(x / length, 0, z / length)
    }
}

private extension CGVector {
    var length: CGFloat {
        hypot(dx, dy)
    }
}
