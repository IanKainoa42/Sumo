import CoreGraphics

enum Combatant: Equatable {
    case player
    case rival
}

enum ArenaRules {
    static func isEliminated(
        distanceFromCenter: CGFloat,
        arenaRadius: CGFloat,
        ballRadius: CGFloat
    ) -> Bool {
        distanceFromCenter - ballRadius * 0.28 > arenaRadius
    }

    static func winnerAtTimeout(
        playerDistance: CGFloat,
        rivalDistance: CGFloat
    ) -> Combatant {
        playerDistance <= rivalDistance ? .player : .rival
    }
}

