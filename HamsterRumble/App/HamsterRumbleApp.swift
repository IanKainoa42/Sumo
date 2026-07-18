import SwiftUI

@main
struct HamsterRumbleApp: App {
    @State private var isPlaying = false
    @State private var selectedBuild: BallBuild = .wreckingRam

    var body: some Scene {
        WindowGroup {
            Group {
                if isPlaying {
                    GameView(playerBuild: selectedBuild) {
                        isPlaying = false
                    }
                } else {
                    HomeView(selectedBuild: $selectedBuild) {
                        isPlaying = true
                    }
                }
            }
            .animation(.snappy(duration: 0.34), value: isPlaying)
                .preferredColorScheme(.dark)
        }
    }
}
