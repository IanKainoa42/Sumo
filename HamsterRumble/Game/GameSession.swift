import CoreGraphics
import Observation

@Observable
final class GameSession {
    enum RoundState: Equatable {
        case playing
        case playerWon
        case rivalWon
    }

    var playerScore = 0
    var rivalScore = 0
    var timeRemaining = 45
    var roundState: RoundState = .playing
    var boostCharge: CGFloat = 1
    var arenaScale: CGFloat = 1
    var announcement = "KNOCK THEM OFF!"
    var countdown = 3

    var canBoost: Bool {
        roundState == .playing && countdown == 0 && boostCharge >= 1
    }

    func finishRound(winner: Combatant) {
        guard roundState == .playing else { return }

        switch winner {
        case .player:
            playerScore += 1
            roundState = .playerWon
            announcement = "RIVAL ROLLED OUT!"
        case .rival:
            rivalScore += 1
            roundState = .rivalWon
            announcement = "YOU ROLLED OUT!"
        }
    }

    func resetRound() {
        timeRemaining = 45
        roundState = .playing
        boostCharge = 1
        arenaScale = 1
        announcement = "KNOCK THEM OFF!"
        countdown = 3
    }
}
