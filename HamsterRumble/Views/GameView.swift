import SpriteKit
import SwiftUI

struct GameView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: GameSession
    @State private var scene: BallArenaScene
    @State private var boostFeedback = 0

    init() {
        let session = GameSession()
        _session = State(initialValue: session)
        _scene = State(initialValue: BallArenaScene(session: session))
    }

    var body: some View {
        ZStack {
            SpriteView(scene: scene, options: [.ignoresSiblingOrder])
                .ignoresSafeArea()

            LinearGradient(
                colors: [.black.opacity(0.42), .clear, .black.opacity(0.28)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                GameHeader(session: session)
                    .padding(.horizontal, 18)
                    .padding(.top, 10)

                Spacer()

                if session.roundState == .playing {
                    if session.countdown == 0, session.timeRemaining >= 41 {
                        Text("DRAG TO ROLL  •  TAP BOOST TO CHARGE")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .tracking(1.4)
                            .foregroundStyle(.white.opacity(0.64))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(.bottom, 12)
                            .transition(.opacity)
                    }

                    ControlsView(
                        boostCharge: session.boostCharge,
                        canBoost: session.canBoost,
                        onMovementChanged: scene.setMovement,
                        onBoost: boost
                    )
                    .padding(.horizontal, 22)
                    .padding(.bottom, 20)
                    .transition(.opacity)
                }
            }

            if session.roundState != .playing {
                RoundResultView(
                    state: session.roundState,
                    score: "\(session.playerScore) – \(session.rivalScore)",
                    onRematch: scene.startRound
                )
                .transition(.scale(scale: 0.82).combined(with: .opacity))
            }

            if session.roundState == .playing, session.countdown > 0 {
                CountdownView(value: session.countdown)
                    .transition(.scale(scale: 0.55).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.82), value: session.roundState)
        .animation(.spring(response: 0.28, dampingFraction: 0.68), value: session.countdown)
        .sensoryFeedback(.impact(weight: .heavy), trigger: boostFeedback)
        .onChange(of: scenePhase) { _, newPhase in
            scene.isPaused = newPhase != .active
        }
        .statusBarHidden()
    }

    private func boost() {
        guard session.canBoost else { return }
        boostFeedback += 1
        scene.activateBoost()
    }
}

private struct CountdownView: View {
    let value: Int

    var body: some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.system(size: 82, weight: .black, design: .rounded))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, Color(red: 1, green: 0.72, blue: 0.2)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: Color.purple.opacity(0.8), radius: 18)
            Text("GET READY")
                .font(.system(size: 13, weight: .black, design: .rounded))
                .tracking(3)
                .foregroundStyle(.white.opacity(0.68))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Round starts in \(value)")
        .allowsHitTesting(false)
    }
}

private struct GameHeader: View {
    let session: GameSession

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                ScoreBadge(
                    title: "YOU",
                    score: session.playerScore,
                    color: Color(red: 0.22, green: 0.78, blue: 1)
                )

                Spacer()

                VStack(spacing: 0) {
                    Text("HAMSTER")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .tracking(2.8)
                        .foregroundStyle(.white.opacity(0.62))
                    Text("RUMBLE")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .tracking(0.5)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, Color(red: 0.87, green: 0.76, blue: 1)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }

                Spacer()

                ScoreBadge(
                    title: "RIVAL",
                    score: session.rivalScore,
                    color: Color(red: 1, green: 0.3, blue: 0.4)
                )
            }

            HStack(spacing: 8) {
                Image(systemName: "timer")
                    .font(.system(size: 12, weight: .bold))
                Text("0:\(session.timeRemaining, format: .number.precision(.integerLength(2)))")
                    .font(.system(size: 15, weight: .black, design: .monospaced))
            }
            .foregroundStyle(session.timeRemaining <= 10 ? .red : .white)
            .padding(.horizontal, 13)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.16), lineWidth: 1))
            .accessibilityLabel("\(session.timeRemaining) seconds remaining")
        }
    }
}

private struct ScoreBadge: View {
    let title: String
    let score: Int
    let color: Color

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
                .shadow(color: color, radius: 5)
            VStack(alignment: .leading, spacing: -2) {
                Text(title)
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                Text("\(score)")
                    .font(.system(size: 22, weight: .black, design: .rounded))
            }
        }
        .frame(width: 74, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) score \(score)")
    }
}

private struct ControlsView: View {
    let boostCharge: CGFloat
    let canBoost: Bool
    let onMovementChanged: (CGVector) -> Void
    let onBoost: () -> Void

    var body: some View {
        HStack(alignment: .bottom) {
            JoystickView(onChanged: onMovementChanged)

            Spacer()

            Button(action: onBoost) {
                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.12), lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: boostCharge)
                        .stroke(
                            canBoost
                                ? Color(red: 1, green: 0.82, blue: 0.22)
                                : Color.white.opacity(0.38),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    canBoost
                                        ? Color(red: 1, green: 0.54, blue: 0.12)
                                        : Color(red: 0.28, green: 0.26, blue: 0.38),
                                    Color(red: 0.12, green: 0.1, blue: 0.2)
                                ],
                                center: .topLeading,
                                startRadius: 0,
                                endRadius: 60
                            )
                        )
                        .padding(9)
                    VStack(spacing: 1) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 20, weight: .black))
                        Text(canBoost ? "BOOST" : "CHARGE")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                    }
                    .foregroundStyle(canBoost ? .white : .white.opacity(0.48))
                }
                .frame(width: 94, height: 94)
                .shadow(
                    color: canBoost ? Color.orange.opacity(0.38) : .clear,
                    radius: 16
                )
            }
            .buttonStyle(.plain)
            .disabled(!canBoost)
            .accessibilityLabel(canBoost ? "Boost ready" : "Boost charging")
        }
    }
}

private struct JoystickView: View {
    let onChanged: (CGVector) -> Void
    @State private var offset = CGSize.zero

    private let controlSize: CGFloat = 116
    private let knobSize: CGFloat = 54

    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
            Circle()
                .stroke(.white.opacity(0.18), lineWidth: 2)
            Circle()
                .stroke(.white.opacity(0.06), lineWidth: 1)
                .padding(22)

            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.35, green: 0.84, blue: 1),
                            Color(red: 0.25, green: 0.35, blue: 0.85)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(Circle().stroke(.white.opacity(0.38), lineWidth: 2))
                .frame(width: knobSize, height: knobSize)
                .shadow(color: Color.blue.opacity(0.42), radius: 12)
                .offset(offset)
        }
        .frame(width: controlSize, height: controlSize)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let radius = (controlSize - knobSize) / 2
                    let vector = CGVector(
                        dx: value.location.x - controlSize / 2,
                        dy: -(value.location.y - controlSize / 2)
                    )
                    let length = hypot(vector.dx, vector.dy)
                    let scale = length > radius ? radius / length : 1
                    let clamped = CGVector(dx: vector.dx * scale, dy: vector.dy * scale)
                    offset = CGSize(width: clamped.dx, height: -clamped.dy)
                    onChanged(CGVector(dx: clamped.dx / radius, dy: clamped.dy / radius))
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) {
                        offset = .zero
                    }
                    onChanged(.zero)
                }
        )
        .accessibilityElement()
        .accessibilityLabel("Movement joystick")
        .accessibilityHint("Drag to roll your hamster ball")
    }
}

private struct RoundResultView: View {
    let state: GameSession.RoundState
    let score: String
    let onRematch: () -> Void

    private var playerWon: Bool {
        state == .playerWon
    }

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(
                        playerWon
                            ? Color(red: 0.22, green: 0.8, blue: 1).opacity(0.18)
                            : Color.red.opacity(0.16)
                    )
                    .frame(width: 82, height: 82)
                Image(systemName: playerWon ? "trophy.fill" : "arrow.counterclockwise")
                    .font(.system(size: 38, weight: .black))
                    .foregroundStyle(playerWon ? Color.yellow : Color.red)
            }

            VStack(spacing: 6) {
                Text(playerWon ? "RUMBLE WON!" : "ROLLED OUT!")
                    .font(.system(size: 29, weight: .black, design: .rounded))
                Text(playerWon ? "Perfect push. The arena is yours." : "The rival sent you flying.")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.66))
                    .multilineTextAlignment(.center)
            }

            Text(score)
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .accessibilityLabel("Score \(score)")

            Button(action: onRematch) {
                Label("REMATCH", systemImage: "arrow.clockwise")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 0.12, green: 0.08, blue: 0.2))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(
                        LinearGradient(
                            colors: [.white, Color(red: 0.79, green: 0.7, blue: 1)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("rematchButton")
        }
        .padding(26)
        .frame(maxWidth: 330)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.white.opacity(0.17), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.45), radius: 30, y: 18)
        .padding(24)
    }
}

#Preview {
    GameView()
}
