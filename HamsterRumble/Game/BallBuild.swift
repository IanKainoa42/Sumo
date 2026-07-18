import UIKit

struct BallBuildModifiers: Equatable {
    let mass: Float
    let impactPower: Float
    let restitutionBonus: Float
    let steeringMultiplier: Float
    let speedMultiplier: Float
    let boostMultiplier: Float
    let boostCooldownMultiplier: Double
    let landingBounceMultiplier: Float
}

enum BallBuild: String, CaseIterable, Identifiable {
    case wreckingRam
    case pogoShell
    case gyroTank
    case chaosCoil

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wreckingRam: "WRECKING RAM"
        case .pogoShell: "POGO SHELL"
        case .gyroTank: "GYRO TANK"
        case .chaosCoil: "CHAOS COIL"
        }
    }

    var perk: String {
        switch self {
        case .wreckingRam: "HEAVY HITTER"
        case .pogoShell: "MAX REBOUND"
        case .gyroTank: "BANK LOCK"
        case .chaosCoil: "OVERCHARGED"
        }
    }

    var quirk: String {
        switch self {
        case .wreckingRam: "WIDE TURNS"
        case .pogoShell: "LIGHT CHASSIS"
        case .gyroTank: "SOFT BOOST"
        case .chaosCoil: "LONG FUSE"
        }
    }

    var summary: String {
        switch self {
        case .wreckingRam:
            "Wins head-on trades, but takes commitment to turn."
        case .pogoShell:
            "Springs off hits and landings, but gets launched farther."
        case .gyroTank:
            "Carves tight banks and holds its line with a weaker boost."
        case .chaosCoil:
            "Explosive boost hits with a slower recharge and loose handling."
        }
    }

    var icon: String {
        switch self {
        case .wreckingRam: "shield.lefthalf.filled"
        case .pogoShell: "arrow.up.and.down.circle.fill"
        case .gyroTank: "gyroscope"
        case .chaosCoil: "bolt.trianglebadge.exclamationmark.fill"
        }
    }

    var color: UIColor {
        switch self {
        case .wreckingRam: UIColor(red: 1, green: 0.55, blue: 0.16, alpha: 1)
        case .pogoShell: UIColor(red: 0.24, green: 0.95, blue: 0.76, alpha: 1)
        case .gyroTank: UIColor(red: 0.22, green: 0.72, blue: 1, alpha: 1)
        case .chaosCoil: UIColor(red: 0.92, green: 0.35, blue: 1, alpha: 1)
        }
    }

    var modifiers: BallBuildModifiers {
        switch self {
        case .wreckingRam:
            BallBuildModifiers(
                mass: 1.38,
                impactPower: 1.34,
                restitutionBonus: 0.04,
                steeringMultiplier: 0.78,
                speedMultiplier: 0.95,
                boostMultiplier: 1,
                boostCooldownMultiplier: 1.05,
                landingBounceMultiplier: 0.95
            )
        case .pogoShell:
            BallBuildModifiers(
                mass: 0.82,
                impactPower: 1.08,
                restitutionBonus: 0.20,
                steeringMultiplier: 1.04,
                speedMultiplier: 1.05,
                boostMultiplier: 1.05,
                boostCooldownMultiplier: 0.95,
                landingBounceMultiplier: 1.48
            )
        case .gyroTank:
            BallBuildModifiers(
                mass: 1.18,
                impactPower: 1.04,
                restitutionBonus: 0.07,
                steeringMultiplier: 1.36,
                speedMultiplier: 0.94,
                boostMultiplier: 0.78,
                boostCooldownMultiplier: 0.90,
                landingBounceMultiplier: 1
            )
        case .chaosCoil:
            BallBuildModifiers(
                mass: 1,
                impactPower: 1.48,
                restitutionBonus: 0.12,
                steeringMultiplier: 0.88,
                speedMultiplier: 1.08,
                boostMultiplier: 1.42,
                boostCooldownMultiplier: 1.38,
                landingBounceMultiplier: 1.12
            )
        }
    }
}
