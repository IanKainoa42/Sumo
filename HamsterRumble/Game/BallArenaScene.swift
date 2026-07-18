import SceneKit
import simd
import UIKit

final class BallArenaScene: SCNScene, SCNSceneRendererDelegate {
    private let session: GameSession
    private let playerBuild: BallBuild
    private let rivalBuild: BallBuild = .gyroTank
    let cameraNode = SCNNode()

    private let arenaNode = SCNNode()
    private let terrainNode = SCNNode()
    private let rimNode = SCNNode()
    private let playerNameplate = SCNNode()
    private let rivalNameplate = SCNNode()
    private let ballRadius: Float = 0.55
    private let arenaSurfaceHeight: Float = 0.275
    private let baseArenaRadius: CGFloat = 6.4
    private let gravity: Float = 8.8

    private var player = SCNNode()
    private var rival = SCNNode()
    private var playerBody = PlanarArenaBody(position: SIMD2<Float>(0, 3.15))
    private var rivalBody = PlanarArenaBody(position: SIMD2<Float>(0, -3.15))
    private var ballsWereTouching = false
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

    init(session: GameSession, playerBuild: BallBuild = .wreckingRam) {
        self.session = session
        self.playerBuild = playerBuild
        super.init()
        background.contents = UIColor(red: 0.015, green: 0.022, blue: 0.055, alpha: 1)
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
    }

    func activateBoost() {
        guard roundIsActive, localBoostCharge >= 1, session.countdown == 0 else { return }

        var direction = groundDirection(from: combinedMovement)
        if direction.lengthXZ < 0.08 {
            direction = groundDirection(from: playerPosition, to: rivalPosition)
        }

        playerBody.velocity += SIMD2<Float>(direction.x, direction.z)
            * (3.9 * playerBuild.modifiers.boostMultiplier)
        localBoostCharge = 0
        boostReadyAt = lastUpdateTime + playerBoostCooldown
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
        ballsWereTouching = false
        playerBody = makeBody(at: SIMD2<Float>(0, 3.15), build: playerBuild)
        rivalBody = makeBody(at: SIMD2<Float>(0, -3.15), build: rivalBuild)

        player.removeFromParentNode()
        rival.removeFromParentNode()
        playerNameplate.removeFromParentNode()
        rivalNameplate.removeFromParentNode()

        rebuildArena(radius: currentArenaRadius)

        player = makeBall(
            shellColor: playerBuild.color,
            hamsterColor: UIColor(red: 0.96, green: 0.67, blue: 0.34, alpha: 1)
        )
        rival = makeBall(
            shellColor: rivalBuild.color,
            hamsterColor: UIColor(red: 0.68, green: 0.58, blue: 0.52, alpha: 1)
        )

        // The near/far pads are occupied in this prototype; the left/right pads
        // remain free, giving the arena real room for a four-player match.
        syncNodesToBodies()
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
        guard roundIsActive else { return }

        if currentTime < roundStartedAt {
            let countdown = max(Int(ceil(roundStartedAt - currentTime)), 1)
            publishCountdown(countdown)
            freezeBalls()
            updateNameplates()
            return
        }
        publishCountdown(0)

        applyPlayerMovement()
        applyRivalAI(currentTime: currentTime)
        playerBody.velocity = PlanarArenaPhysics.capVelocity(
            playerBody.velocity,
            maximum: 7.2 * playerBuild.modifiers.speedMultiplier
        )
        rivalBody.velocity = PlanarArenaPhysics.capVelocity(
            rivalBody.velocity,
            maximum: 6.8 * rivalBuild.modifiers.speedMultiplier
        )
        advanceBody(&playerBody, deltaTime: Float(deltaTime))
        advanceBody(&rivalBody, deltaTime: Float(deltaTime))
        resolveBallCollision()
        resolveGroundContact(&playerBody)
        resolveGroundContact(&rivalBody)
        syncNodesToBodies()
        updateRollingVisuals(deltaTime: Float(deltaTime))
        updateNameplates()
        updateRoundClock(currentTime: currentTime)
        updateArena(currentTime: currentTime)
        updateBoostCharge(currentTime: currentTime)
        evaluateWinner()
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
        keyLight.castsShadow = true
        keyLight.shadowRadius = 7
        keyLight.shadowColor = UIColor.black.withAlphaComponent(0.55)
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
        camera.usesOrthographicProjection = true
        camera.orthographicScale = 15.2
        camera.fieldOfView = 38
        camera.wantsHDR = true
        camera.wantsExposureAdaptation = true
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 19.5, 3.8)
        let lookAt = SCNLookAtConstraint(target: rootNode)
        lookAt.isGimbalLockEnabled = true
        cameraNode.constraints = [lookAt]
        rootNode.addChildNode(cameraNode)
    }

    private func configureArena() {
        arenaNode.position.y = 0
        rimNode.position.y = 0.35
        rootNode.addChildNode(arenaNode)
        rootNode.addChildNode(rimNode)
        arenaNode.addChildNode(terrainNode)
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
        terrainNode.geometry = makeTerrainGeometry(radius: Float(radius))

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

    private func makeTerrainGeometry(radius: Float) -> SCNGeometry {
        let rings = 28
        let segments = 96
        var vertices = [SCNVector3]()
        var normals = [SCNVector3]()
        var textureCoordinates = [CGPoint]()
        var indices = [Int32]()

        func appendVertex(at position: SIMD2<Float>) {
            let height = ArenaTerrain.height(at: position)
            let gradient = ArenaTerrain.gradient(at: position)
            let normalLength = sqrt(gradient.x * gradient.x + 1 + gradient.y * gradient.y)
            vertices.append(
                SCNVector3(position.x, arenaSurfaceHeight + height + 0.008, position.y)
            )
            normals.append(
                SCNVector3(-gradient.x / normalLength, 1 / normalLength, -gradient.y / normalLength)
            )
            textureCoordinates.append(
                CGPoint(
                    x: CGFloat(position.x / (radius * 2) + 0.5),
                    y: CGFloat(position.y / (radius * 2) + 0.5)
                )
            )
        }

        appendVertex(at: .zero)
        for ring in 1...rings {
            let ringRadius = radius * Float(ring) / Float(rings)
            for segment in 0..<segments {
                let angle = Float(segment) / Float(segments) * .pi * 2
                appendVertex(
                    at: SIMD2<Float>(cos(angle) * ringRadius, sin(angle) * ringRadius)
                )
            }
        }

        for segment in 0..<segments {
            let current = Int32(1 + segment)
            let next = Int32(1 + (segment + 1) % segments)
            indices.append(contentsOf: [0, next, current])
        }

        if rings > 1 {
            for ring in 1..<rings {
                let innerStart = 1 + (ring - 1) * segments
                let outerStart = 1 + ring * segments
                for segment in 0..<segments {
                    let nextSegment = (segment + 1) % segments
                    let inner = Int32(innerStart + segment)
                    let innerNext = Int32(innerStart + nextSegment)
                    let outer = Int32(outerStart + segment)
                    let outerNext = Int32(outerStart + nextSegment)
                    indices.append(contentsOf: [inner, outerNext, outer])
                    indices.append(contentsOf: [inner, innerNext, outerNext])
                }
            }
        }

        let geometry = SCNGeometry(
            sources: [
                SCNGeometrySource(vertices: vertices),
                SCNGeometrySource(normals: normals),
                SCNGeometrySource(textureCoordinates: textureCoordinates)
            ],
            elements: [
                SCNGeometryElement(indices: indices, primitiveType: .triangles)
            ]
        )
        let material = SCNMaterial()
        material.diffuse.contents = UIColor(red: 0.20, green: 0.12, blue: 0.40, alpha: 1)
        material.emission.contents = UIColor(red: 0.10, green: 0.035, blue: 0.21, alpha: 1)
        material.metalness.contents = 0.35
        material.roughness.contents = 0.32
        material.isDoubleSided = true
        geometry.materials = [material]
        return geometry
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
            let planarPosition = SIMD2<Float>(position.x, position.z)
            node.position = SCNVector3(
                position.x,
                arenaSurfaceHeight + ArenaTerrain.height(at: planarPosition) + 0.025,
                position.z
            )
            arenaNode.addChildNode(node)
        }

        let center = SCNCylinder(radius: 0.18, height: 0.06)
        let material = SCNMaterial()
        material.diffuse.contents = UIColor(red: 1, green: 0.8, blue: 0.24, alpha: 1)
        material.emission.contents = UIColor(red: 0.9, green: 0.62, blue: 0.08, alpha: 1)
        center.materials = [material]
        let centerNode = SCNNode(geometry: center)
        centerNode.position.y = arenaSurfaceHeight + ArenaTerrain.height(at: .zero) + 0.035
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

    private func makeBall(shellColor: UIColor, hamsterColor: UIColor) -> SCNNode {
        let ball = SCNNode()
        let shellAssembly = SCNNode()
        shellAssembly.name = "rollingShell"
        ball.addChildNode(shellAssembly)

        let shell = SCNSphere(radius: CGFloat(ballRadius))
        shell.segmentCount = 64
        let shellMaterial = SCNMaterial()
        shellMaterial.diffuse.contents = shellColor.withAlphaComponent(0.52)
        shellMaterial.emission.contents = shellColor.withAlphaComponent(0.24)
        shellMaterial.specular.contents = UIColor.white
        shellMaterial.metalness.contents = 0.68
        shellMaterial.roughness.contents = 0.18
        shellMaterial.transparency = 0.78
        shell.materials = [shellMaterial]
        shellAssembly.addChildNode(SCNNode(geometry: shell))

        for rotation in [
            SCNVector3(Float.pi / 2, 0, 0),
            SCNVector3(0, 0, Float.pi / 2),
            SCNVector3(Float.pi / 2, Float.pi / 2, 0)
        ] {
            let band = SCNTorus(ringRadius: CGFloat(ballRadius * 0.84), pipeRadius: 0.026)
            band.ringSegmentCount = 64
            let bandMaterial = SCNMaterial()
            bandMaterial.diffuse.contents = shellColor
            bandMaterial.emission.contents = shellColor.withAlphaComponent(0.72)
            bandMaterial.metalness.contents = 0.8
            bandMaterial.roughness.contents = 0.16
            band.materials = [bandMaterial]
            let bandNode = SCNNode(geometry: band)
            bandNode.eulerAngles = rotation
            shellAssembly.addChildNode(bandNode)
        }

        ball.addChildNode(makeHamster(color: hamsterColor))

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
        let response: Float
        if !playerBody.isGrounded {
            response = 0.018
        } else {
            response = strength > 0.03 ? 0.078 : 0.026
        }
        let tunedResponse = response * playerBuild.modifiers.steeringMultiplier
        playerBody.velocity = PlanarArenaPhysics.steer(
            velocity: playerBody.velocity,
            toward: SIMD2<Float>(movement.x, movement.z) * (5.35 * Float(strength)),
            response: tunedResponse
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

        rivalBody.velocity = PlanarArenaPhysics.steer(
            velocity: rivalBody.velocity,
            toward: SIMD2<Float>(direction.x, direction.z) * 4.55,
            response: (rivalBody.isGrounded ? 0.056 : 0.014)
                * rivalBuild.modifiers.steeringMultiplier
        )

        if currentTime >= rivalBoostReadyAt,
           distanceXZ(playerPosition, rivalPosition) < 4.6 {
            rivalBody.velocity += SIMD2<Float>(direction.x, direction.z)
                * (3.3 * rivalBuild.modifiers.boostMultiplier)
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
        let nextCharge = min(
            max(1 - CGFloat((boostReadyAt - currentTime) / playerBoostCooldown), 0),
            1
        )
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
        playerBody.velocity = .zero
        playerBody.verticalVelocity = 0
        rivalBody.velocity = .zero
        rivalBody.verticalVelocity = 0
        syncNodesToBodies()
    }

    private func advanceBody(_ body: inout PlanarArenaBody, deltaTime: Float) {
        PlanarArenaPhysics.advanceOverTerrain(
            &body,
            deltaTime: deltaTime,
            baseSurfaceHeight: arenaSurfaceHeight,
            radius: ballRadius,
            gravity: gravity
        )
    }

    private func resolveGroundContact(_ body: inout PlanarArenaBody) {
        PlanarArenaPhysics.resolveGroundContact(
            &body,
            baseSurfaceHeight: arenaSurfaceHeight,
            radius: ballRadius
        )
    }

    private func resolveBallCollision() {
        let horizontalSeparation = rivalBody.position - playerBody.position
        let verticalSeparation = rivalBody.height - playerBody.height
        let separation = sqrt(
            horizontalSeparation.x * horizontalSeparation.x
                + horizontalSeparation.y * horizontalSeparation.y
                + verticalSeparation * verticalSeparation
        )
        let touching = separation <= ballRadius * 2 + 0.02
        let collided = PlanarArenaPhysics.resolveSphereCollision(
            first: &playerBody,
            second: &rivalBody,
            radius: ballRadius,
            restitution: 1.08
        )
        if collided, !ballsWereTouching {
            DispatchQueue.main.async {
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 1)
            }
            pulseBall(player, color: .white)
            pulseBall(rival, color: UIColor(red: 1, green: 0.74, blue: 0.18, alpha: 1))
            cameraNode.runAction(
                .sequence([
                    .moveBy(x: 0.08, y: 0.03, z: 0, duration: 0.035),
                    .moveBy(x: -0.14, y: -0.05, z: 0, duration: 0.045),
                    .moveBy(x: 0.06, y: 0.02, z: 0, duration: 0.04)
                ])
            )
        }
        ballsWereTouching = touching
    }

    private func syncNodesToBodies() {
        player.position = SCNVector3(playerBody.position.x, playerBody.height, playerBody.position.y)
        rival.position = SCNVector3(rivalBody.position.x, rivalBody.height, rivalBody.position.y)
    }

    private func updateRollingVisuals(deltaTime: Float) {
        rollShell(of: player, velocity: playerBody.velocity, deltaTime: deltaTime)
        rollShell(of: rival, velocity: rivalBody.velocity, deltaTime: deltaTime)
    }

    private func rollShell(of ball: SCNNode, velocity: SIMD2<Float>, deltaTime: Float) {
        let speed = hypot(velocity.x, velocity.y)
        guard speed > 0.02,
              let shell = ball.childNode(withName: "rollingShell", recursively: false) else {
            return
        }
        let axis = simd_normalize(SIMD3<Float>(velocity.y, 0, -velocity.x))
        let rotation = simd_quatf(angle: speed * deltaTime / ballRadius, axis: axis)
        shell.simdOrientation = rotation * shell.simdOrientation
    }

    private func makeBody(at position: SIMD2<Float>, build: BallBuild) -> PlanarArenaBody {
        let modifiers = build.modifiers
        return PlanarArenaBody(
            position: position,
            height: groundCenterHeight(at: position),
            isGrounded: true,
            mass: modifiers.mass,
            impactPower: modifiers.impactPower,
            restitutionBonus: modifiers.restitutionBonus,
            landingBounceMultiplier: modifiers.landingBounceMultiplier
        )
    }

    private func groundCenterHeight(at position: SIMD2<Float>) -> Float {
        arenaSurfaceHeight + ArenaTerrain.height(at: position) + ballRadius
    }

    private var playerBoostCooldown: Double {
        2.2 * playerBuild.modifiers.boostCooldownMultiplier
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
        node.position = ball.position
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
        SCNVector3(playerBody.position.x, playerBody.height, playerBody.position.y)
    }

    private var rivalPosition: SCNVector3 {
        SCNVector3(rivalBody.position.x, rivalBody.height, rivalBody.position.y)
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
