import SpriteKit
import UIKit

final class BallArenaScene: SKScene, SKPhysicsContactDelegate {
    private enum PhysicsCategory {
        static let player: UInt32 = 1 << 0
        static let rival: UInt32 = 1 << 1
    }

    private let session: GameSession
    private let arenaContainer = SKNode()
    private let effectsLayer = SKNode()
    private let ballRadius: CGFloat = 31

    private var player = SKNode()
    private var rival = SKNode()
    private var joystickVector = CGVector.zero
    private var tiltVector = CGVector.zero
    private var baseArenaRadius: CGFloat = 150
    private var currentArenaRadius: CGFloat = 150
    private var roundStartedAt: TimeInterval = 0
    private var lastUpdateTime: TimeInterval = 0
    private var lastSecond = 45
    private var boostReadyAt: TimeInterval = 0
    private var rivalBoostReadyAt: TimeInterval = 0
    private var arenaCenter = CGPoint.zero
    private var rivalStartPosition = CGPoint.zero
    private var configuredSize = CGSize.zero

    init(session: GameSession) {
        self.session = session
        super.init(size: CGSize(width: 390, height: 844))
        scaleMode = .resizeFill
        backgroundColor = UIColor(red: 0.025, green: 0.035, blue: 0.075, alpha: 1)
        physicsWorld.gravity = .zero
        physicsWorld.contactDelegate = self
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = true
        rebuildArenaIfNeeded(force: true)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        rebuildArenaIfNeeded(force: false)
    }

    func setMovement(_ vector: CGVector) {
        joystickVector = vector
    }

    func setTiltMovement(_ vector: CGVector) {
        tiltVector = vector
    }

    func activateBoost() {
        guard session.canBoost, session.roundState == .playing else { return }

        var direction = combinedMovement.normalized
        if direction.length < 0.1 {
            direction = CGVector(
                dx: rival.position.x - player.position.x,
                dy: rival.position.y - player.position.y
            ).normalized
        }

        player.physicsBody?.applyImpulse(direction * 155)
        session.boostCharge = 0
        boostReadyAt = lastUpdateTime + 2.2
        addBoostTrail(at: player.position, color: UIColor(red: 0.25, green: 0.86, blue: 1, alpha: 1))
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 0.9)
    }

    func startRound() {
        session.resetRound()
        joystickVector = .zero
        roundStartedAt = lastUpdateTime > 0 ? lastUpdateTime + 3 : 0
        boostReadyAt = lastUpdateTime
        rivalBoostReadyAt = lastUpdateTime + 10
        currentArenaRadius = baseArenaRadius
        arenaContainer.setScale(1)

        player.removeFromParent()
        rival.removeFromParent()

        player = makeBall(
            shellColor: UIColor(red: 0.18, green: 0.72, blue: 1, alpha: 1),
            hamsterColor: UIColor(red: 0.96, green: 0.67, blue: 0.34, alpha: 1),
            name: "player",
            category: PhysicsCategory.player,
            label: "YOU"
        )
        rival = makeBall(
            shellColor: UIColor(red: 1, green: 0.29, blue: 0.39, alpha: 1),
            hamsterColor: UIColor(red: 0.68, green: 0.58, blue: 0.52, alpha: 1),
            name: "rival",
            category: PhysicsCategory.rival,
            label: "RIVAL"
        )

        player.position = CGPoint(x: arenaCenter.x, y: arenaCenter.y - baseArenaRadius * 0.48)
        rival.position = CGPoint(x: arenaCenter.x, y: arenaCenter.y + baseArenaRadius * 0.48)
        rivalStartPosition = rival.position
        addChild(player)
        addChild(rival)

    }

    override func update(_ currentTime: TimeInterval) {
        if roundStartedAt == 0 {
            roundStartedAt = currentTime + 3
            lastUpdateTime = currentTime
            boostReadyAt = currentTime
            rivalBoostReadyAt = currentTime + 10
        }

        let deltaTime = min(max(currentTime - lastUpdateTime, 0), 1.0 / 20.0)
        lastUpdateTime = currentTime

        guard session.roundState == .playing else {
            dampAfterRound()
            keepHamstersUpright()
            return
        }

        if currentTime < roundStartedAt {
            session.countdown = max(Int(ceil(roundStartedAt - currentTime)), 1)
            keepHamstersUpright()
            return
        }
        session.countdown = 0

        applyPlayerMovement(deltaTime: deltaTime)
        applyRivalAI(currentTime: currentTime, deltaTime: deltaTime)
        capVelocity(of: player, maxSpeed: 315)
        capVelocity(of: rival, maxSpeed: 300)
        updateRoundClock(currentTime: currentTime)
        updateArena(currentTime: currentTime)
        updateBoostCharge(currentTime: currentTime)
        keepHamstersUpright()
        evaluateWinner()
    }

    func didBegin(_ contact: SKPhysicsContact) {
        guard contact.bodyA.categoryBitMask | contact.bodyB.categoryBitMask
                == PhysicsCategory.player | PhysicsCategory.rival else { return }

        let intensity = min(max(contact.collisionImpulse / 18, 0.25), 1)
        addImpact(at: contact.contactPoint, impulse: contact.collisionImpulse)
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: intensity)
    }

    private func rebuildArenaIfNeeded(force: Bool) {
        guard force || configuredSize != size, size.width > 0, size.height > 0 else { return }
        configuredSize = size
        removeAllChildren()

        arenaCenter = CGPoint(x: size.width / 2, y: size.height * 0.54)
        baseArenaRadius = min(size.width * 0.405, size.height * 0.255)
        currentArenaRadius = baseArenaRadius

        addBackdrop()
        addChild(arenaContainer)
        addChild(effectsLayer)
        buildArenaVisuals()
        startRound()
    }

    private func addBackdrop() {
        let stars = SKNode()
        stars.zPosition = -20
        var generator = SeededGenerator(seed: 0xA11CE)

        for _ in 0..<44 {
            let dot = SKShapeNode(circleOfRadius: CGFloat.random(in: 0.7...1.8, using: &generator))
            dot.fillColor = UIColor.white.withAlphaComponent(CGFloat.random(in: 0.16...0.5, using: &generator))
            dot.strokeColor = .clear
            dot.position = CGPoint(
                x: CGFloat.random(in: 0...size.width, using: &generator),
                y: CGFloat.random(in: 0...size.height, using: &generator)
            )
            stars.addChild(dot)
        }
        addChild(stars)
    }

    private func buildArenaVisuals() {
        arenaContainer.removeAllChildren()
        arenaContainer.position = arenaCenter
        arenaContainer.zPosition = -10

        let shadow = SKShapeNode(circleOfRadius: baseArenaRadius + 14)
        shadow.fillColor = UIColor.black.withAlphaComponent(0.5)
        shadow.strokeColor = UIColor(red: 0.18, green: 0.12, blue: 0.38, alpha: 0.8)
        shadow.lineWidth = 10
        shadow.glowWidth = 18
        shadow.position.y = -10
        arenaContainer.addChild(shadow)

        let platform = SKShapeNode(circleOfRadius: baseArenaRadius)
        platform.fillColor = UIColor(red: 0.13, green: 0.11, blue: 0.25, alpha: 1)
        platform.strokeColor = UIColor(red: 0.64, green: 0.31, blue: 1, alpha: 1)
        platform.lineWidth = 7
        platform.glowWidth = 7
        platform.name = "platform"
        arenaContainer.addChild(platform)

        let innerRing = SKShapeNode(circleOfRadius: baseArenaRadius * 0.72)
        innerRing.fillColor = .clear
        innerRing.strokeColor = UIColor.white.withAlphaComponent(0.07)
        innerRing.lineWidth = 2
        arenaContainer.addChild(innerRing)

        for spokeIndex in 0..<12 {
            let angle = CGFloat(spokeIndex) * .pi / 6
            let path = CGMutablePath()
            path.move(to: .zero)
            path.addLine(to: CGPoint(
                x: cos(angle) * baseArenaRadius * 0.95,
                y: sin(angle) * baseArenaRadius * 0.95
            ))
            let spoke = SKShapeNode(path: path)
            spoke.strokeColor = UIColor.white.withAlphaComponent(0.035)
            spoke.lineWidth = 2
            arenaContainer.addChild(spoke)
        }

        let centerMark = SKShapeNode(circleOfRadius: 9)
        centerMark.fillColor = UIColor(red: 0.97, green: 0.8, blue: 0.22, alpha: 0.28)
        centerMark.strokeColor = UIColor(red: 1, green: 0.86, blue: 0.32, alpha: 0.7)
        centerMark.lineWidth = 2
        arenaContainer.addChild(centerMark)
    }

    private func makeBall(
        shellColor: UIColor,
        hamsterColor: UIColor,
        name: String,
        category: UInt32,
        label: String
    ) -> SKNode {
        let root = SKNode()
        root.name = name
        root.zPosition = 5

        let shadow = SKShapeNode(ellipseOf: CGSize(width: ballRadius * 1.8, height: ballRadius * 0.68))
        shadow.fillColor = UIColor.black.withAlphaComponent(0.32)
        shadow.strokeColor = .clear
        shadow.position.y = -ballRadius * 0.76
        shadow.zPosition = -2
        root.addChild(shadow)

        let shell = SKShapeNode(circleOfRadius: ballRadius)
        shell.fillColor = shellColor.withAlphaComponent(0.28)
        shell.strokeColor = shellColor
        shell.lineWidth = 5
        shell.glowWidth = 5
        shell.name = "shell"
        root.addChild(shell)

        let innerShell = SKShapeNode(circleOfRadius: ballRadius - 6)
        innerShell.fillColor = UIColor.white.withAlphaComponent(0.05)
        innerShell.strokeColor = UIColor.white.withAlphaComponent(0.23)
        innerShell.lineWidth = 1.5
        root.addChild(innerShell)

        let shinePath = CGMutablePath()
        shinePath.addArc(
            center: .zero,
            radius: ballRadius - 8,
            startAngle: .pi * 0.58,
            endAngle: .pi * 0.92,
            clockwise: false
        )
        let shine = SKShapeNode(path: shinePath)
        shine.strokeColor = UIColor.white.withAlphaComponent(0.7)
        shine.lineWidth = 3
        shine.lineCap = .round
        root.addChild(shine)

        let hamster = makeHamster(color: hamsterColor)
        hamster.name = "hamster"
        hamster.zPosition = -1
        root.addChild(hamster)

        let nameLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        nameLabel.name = "nameLabel"
        nameLabel.text = label
        nameLabel.fontSize = 11
        nameLabel.fontColor = UIColor.white.withAlphaComponent(0.92)
        nameLabel.position = CGPoint(x: 0, y: ballRadius + 14)
        nameLabel.zPosition = 4
        root.addChild(nameLabel)

        let body = SKPhysicsBody(circleOfRadius: ballRadius)
        body.mass = 0.78
        body.linearDamping = 0.72
        body.angularDamping = 0.45
        body.friction = 0.15
        body.restitution = 0.9
        body.allowsRotation = true
        body.categoryBitMask = category
        body.collisionBitMask = PhysicsCategory.player | PhysicsCategory.rival
        body.contactTestBitMask = PhysicsCategory.player | PhysicsCategory.rival
        root.physicsBody = body

        return root
    }

    private func makeHamster(color: UIColor) -> SKNode {
        let hamster = SKNode()

        for x in [-12.0, 12.0] {
            let ear = SKShapeNode(circleOfRadius: 8)
            ear.fillColor = color
            ear.strokeColor = color.withAlphaComponent(0.9)
            ear.lineWidth = 2
            ear.position = CGPoint(x: x, y: 14)
            hamster.addChild(ear)

            let innerEar = SKShapeNode(circleOfRadius: 4)
            innerEar.fillColor = UIColor(red: 1, green: 0.55, blue: 0.62, alpha: 0.7)
            innerEar.strokeColor = .clear
            innerEar.position = CGPoint(x: x, y: 14)
            hamster.addChild(innerEar)
        }

        let head = SKShapeNode(ellipseOf: CGSize(width: 37, height: 34))
        head.fillColor = color
        head.strokeColor = color.withAlphaComponent(0.9)
        head.lineWidth = 2
        hamster.addChild(head)

        let muzzle = SKShapeNode(ellipseOf: CGSize(width: 19, height: 13))
        muzzle.fillColor = UIColor(red: 1, green: 0.88, blue: 0.72, alpha: 0.95)
        muzzle.strokeColor = .clear
        muzzle.position.y = -5
        hamster.addChild(muzzle)

        for x in [-7.0, 7.0] {
            let eye = SKShapeNode(circleOfRadius: 2.4)
            eye.fillColor = UIColor(red: 0.09, green: 0.07, blue: 0.1, alpha: 1)
            eye.strokeColor = .clear
            eye.position = CGPoint(x: x, y: 4)
            hamster.addChild(eye)
        }

        let nose = SKShapeNode(circleOfRadius: 2.8)
        nose.fillColor = UIColor(red: 0.39, green: 0.17, blue: 0.21, alpha: 1)
        nose.strokeColor = .clear
        nose.position.y = -5
        hamster.addChild(nose)

        return hamster
    }

    private func applyPlayerMovement(deltaTime: TimeInterval) {
        let movement = combinedMovement
        let force = movement.normalized * (movement.length * 215)
        player.physicsBody?.applyForce(force * CGFloat(deltaTime * 60))
    }

    private var combinedMovement: CGVector {
        MovementInputMixer.combined(
            joystick: joystickVector,
            tilt: tiltVector
        )
    }

    private func applyRivalAI(currentTime: TimeInterval, deltaTime: TimeInterval) {
        let towardPlayer = CGVector(
            dx: player.position.x - rival.position.x,
            dy: player.position.y - rival.position.y
        )
        let towardCenter = CGVector(
            dx: arenaCenter.x - rival.position.x,
            dy: arenaCenter.y - rival.position.y
        )
        let roundElapsed = currentTime - roundStartedAt
        if roundElapsed < 4 {
            rival.position = rivalStartPosition
            rival.physicsBody?.velocity = .zero
            rival.physicsBody?.angularVelocity = 0
            return
        }

        let edgeRatio = distance(from: rival.position, to: arenaCenter) / max(currentArenaRadius, 1)
        if edgeRatio > 0.78 {
            rival.physicsBody?.applyForce(towardCenter.normalized * CGFloat(230 * deltaTime * 60))
            return
        }

        let centerWeight = max((edgeRatio - 0.62) * 2.1, 0)
        let aim = (towardPlayer.normalized + towardCenter.normalized * centerWeight).normalized

        rival.physicsBody?.applyForce(aim * CGFloat(132 * deltaTime * 60))

        let separation = towardPlayer.length
        if currentTime >= rivalBoostReadyAt, separation < baseArenaRadius * 1.05 {
            rival.physicsBody?.applyImpulse(aim * 96)
            rivalBoostReadyAt = currentTime + 2.8
            addBoostTrail(
                at: rival.position,
                color: UIColor(red: 1, green: 0.3, blue: 0.4, alpha: 1)
            )
        }
    }

    private func updateRoundClock(currentTime: TimeInterval) {
        let elapsed = max(currentTime - roundStartedAt, 0)
        let secondsLeft = max(45 - Int(elapsed), 0)
        if secondsLeft != lastSecond {
            lastSecond = secondsLeft
            session.timeRemaining = secondsLeft
        }

        if elapsed >= 45 {
            let winner = ArenaRules.winnerAtTimeout(
                playerDistance: distance(from: player.position, to: arenaCenter),
                rivalDistance: distance(from: rival.position, to: arenaCenter)
            )
            endRound(winner: winner)
        }
    }

    private func updateArena(currentTime: TimeInterval) {
        let elapsed = max(currentTime - roundStartedAt, 0)
        let shrinkProgress = min(max((elapsed - 8) / 37, 0), 1)
        let scale = 1 - CGFloat(shrinkProgress) * 0.38
        currentArenaRadius = baseArenaRadius * scale
        arenaContainer.setScale(scale)
        session.arenaScale = scale
    }

    private func updateBoostCharge(currentTime: TimeInterval) {
        guard session.boostCharge < 1 else { return }
        session.boostCharge = min(CGFloat(1 - (boostReadyAt - currentTime) / 2.2), 1)
    }

    private func evaluateWinner() {
        let playerOut = ArenaRules.isEliminated(
            distanceFromCenter: distance(from: player.position, to: arenaCenter),
            arenaRadius: currentArenaRadius,
            ballRadius: ballRadius
        )
        let rivalOut = ArenaRules.isEliminated(
            distanceFromCenter: distance(from: rival.position, to: arenaCenter),
            arenaRadius: currentArenaRadius,
            ballRadius: ballRadius
        )

        if playerOut && rivalOut {
            let winner = ArenaRules.winnerAtTimeout(
                playerDistance: distance(from: player.position, to: arenaCenter),
                rivalDistance: distance(from: rival.position, to: arenaCenter)
            )
            endRound(winner: winner)
        } else if playerOut {
            endRound(winner: .rival)
        } else if rivalOut {
            endRound(winner: .player)
        }
    }

    private func endRound(winner: Combatant) {
        session.finishRound(winner: winner)
        addKnockoutBurst(
            at: winner == .player ? rival.position : player.position,
            color: winner == .player
                ? UIColor(red: 1, green: 0.3, blue: 0.4, alpha: 1)
                : UIColor(red: 0.25, green: 0.82, blue: 1, alpha: 1)
        )
        UINotificationFeedbackGenerator().notificationOccurred(
            winner == .player ? .success : .warning
        )
    }

    private func capVelocity(of node: SKNode, maxSpeed: CGFloat) {
        guard let body = node.physicsBody else { return }
        let speed = body.velocity.length
        if speed > maxSpeed {
            body.velocity = body.velocity.normalized * maxSpeed
        }
    }

    private func dampAfterRound() {
        player.physicsBody?.linearDamping = 3
        rival.physicsBody?.linearDamping = 3
    }

    private func keepHamstersUpright() {
        for ball in [player, rival] {
            ball.childNode(withName: "hamster")?.zRotation = -ball.zRotation
            ball.childNode(withName: "nameLabel")?.zRotation = -ball.zRotation
            ball.childNode(withName: "nameLabel")?.position = CGPoint(
                x: sin(ball.zRotation) * (ballRadius + 14),
                y: cos(ball.zRotation) * (ballRadius + 14)
            )
        }
    }

    private func addImpact(at point: CGPoint, impulse: CGFloat) {
        let ring = SKShapeNode(circleOfRadius: 8)
        ring.position = point
        ring.strokeColor = UIColor.white.withAlphaComponent(0.9)
        ring.lineWidth = 3
        ring.zPosition = 20
        effectsLayer.addChild(ring)
        ring.run(.sequence([
            .group([
                .scale(to: min(max(impulse / 3, 2), 5), duration: 0.25),
                .fadeOut(withDuration: 0.25)
            ]),
            .removeFromParent()
        ]))
    }

    private func addBoostTrail(at point: CGPoint, color: UIColor) {
        for index in 0..<3 {
            let ring = SKShapeNode(circleOfRadius: ballRadius * 0.8)
            ring.position = point
            ring.strokeColor = color.withAlphaComponent(0.72)
            ring.lineWidth = 4
            ring.zPosition = 3
            ring.setScale(0.4)
            effectsLayer.addChild(ring)
            ring.run(.sequence([
                .wait(forDuration: Double(index) * 0.05),
                .group([
                    .scale(to: 2.1, duration: 0.34),
                    .fadeOut(withDuration: 0.34)
                ]),
                .removeFromParent()
            ]))
        }
    }

    private func addKnockoutBurst(at point: CGPoint, color: UIColor) {
        for index in 0..<18 {
            let angle = CGFloat(index) / 18 * .pi * 2
            let particle = SKShapeNode(circleOfRadius: 3.5)
            particle.fillColor = color
            particle.strokeColor = .clear
            particle.position = point
            particle.zPosition = 30
            effectsLayer.addChild(particle)
            particle.run(.sequence([
                .group([
                    .move(by: CGVector(dx: cos(angle) * 88, dy: sin(angle) * 88), duration: 0.55),
                    .fadeOut(withDuration: 0.55),
                    .scale(to: 0.2, duration: 0.55)
                ]),
                .removeFromParent()
            ]))
        }
    }

    private func distance(from first: CGPoint, to second: CGPoint) -> CGFloat {
        hypot(first.x - second.x, first.y - second.y)
    }
}

private extension CGVector {
    var length: CGFloat {
        hypot(dx, dy)
    }

    var normalized: CGVector {
        let magnitude = length
        guard magnitude > 0.001 else { return .zero }
        return CGVector(dx: dx / magnitude, dy: dy / magnitude)
    }

    static func + (lhs: CGVector, rhs: CGVector) -> CGVector {
        CGVector(dx: lhs.dx + rhs.dx, dy: lhs.dy + rhs.dy)
    }

    static func * (lhs: CGVector, rhs: CGFloat) -> CGVector {
        CGVector(dx: lhs.dx * rhs, dy: lhs.dy * rhs)
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}
