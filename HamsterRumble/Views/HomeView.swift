import SwiftUI

struct HomeView: View {
    @Binding var selectedBuild: BallBuild
    let onPlay: () -> Void
    @State private var showingHowToPlay = false

    var body: some View {
        ZStack {
            HomeBackdrop()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    HomeBrand()
                    ArenaPreview()
                    FeaturedMatchCard()
                    BallWorkshopPicker(selectedBuild: $selectedBuild)
                    HomeActions(onPlay: onPlay, showingHowToPlay: $showingHowToPlay)
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 26)
            }
        }
        .sheet(isPresented: $showingHowToPlay) {
            HowToPlayView()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }
}

private struct BallWorkshopPicker: View {
    @Binding var selectedBuild: BallBuild

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("BOT LAB")
                        .font(.system(size: 17, weight: .black, design: .rounded))
                    Text("Pick a perk. Accept its quirk.")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.58))
                }
                Spacer()
                Text("\(selectedIndex + 1) / \(BallBuild.allCases.count)")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(BallBuild.allCases) { build in
                        BallBuildCard(
                            build: build,
                            isSelected: selectedBuild == build
                        ) {
                            withAnimation(.snappy(duration: 0.24)) {
                                selectedBuild = build
                            }
                        }
                    }
                }
            }
            .contentMargins(.horizontal, 1, for: .scrollContent)
        }
    }

    private var selectedIndex: Int {
        BallBuild.allCases.firstIndex(of: selectedBuild) ?? 0
    }
}

private struct BallBuildCard: View {
    let build: BallBuild
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Image(systemName: build.icon)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color(uiColor: build.color))
                        .frame(width: 42, height: 42)
                        .background(
                            Color(uiColor: build.color).opacity(0.16),
                            in: RoundedRectangle(cornerRadius: 13)
                        )

                    Spacer()

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(
                            isSelected
                                ? Color(uiColor: build.color)
                                : .white.opacity(0.22)
                        )
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(build.title)
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text(build.summary)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(2)
                        .frame(height: 30, alignment: .top)
                }

                HStack(spacing: 6) {
                    BuildTrait(label: build.perk, icon: "plus", color: .green)
                    BuildTrait(label: build.quirk, icon: "minus", color: .orange)
                }
            }
            .padding(14)
            .frame(width: 224, alignment: .leading)
            .background(
                Color(uiColor: build.color).opacity(isSelected ? 0.16 : 0.07),
                in: RoundedRectangle(cornerRadius: 21, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 21, style: .continuous)
                    .stroke(
                        Color(uiColor: build.color).opacity(isSelected ? 0.82 : 0.22),
                        lineWidth: isSelected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            "\(build.title). Perk \(build.perk). Quirk \(build.quirk)"
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct BuildTrait: View {
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        Label(label, systemImage: icon)
            .font(.system(size: 8, weight: .black, design: .rounded))
            .lineLimit(1)
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(color.opacity(0.11), in: Capsule())
    }
}

private struct HomeBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.035, green: 0.025, blue: 0.12),
                    Color(red: 0.10, green: 0.04, blue: 0.22),
                    Color(red: 0.018, green: 0.025, blue: 0.075)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color(red: 0.36, green: 0.18, blue: 0.9).opacity(0.32))
                .blur(radius: 70)
                .frame(width: 270)
                .offset(x: 120, y: -270)

            Circle()
                .fill(Color(red: 0.08, green: 0.66, blue: 1).opacity(0.18))
                .blur(radius: 80)
                .frame(width: 240)
                .offset(x: -130, y: 320)
        }
        .ignoresSafeArea()
    }
}

private struct HomeBrand: View {
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("HAMSTER")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .tracking(4.2)
                    .foregroundStyle(.white.opacity(0.62))
                Text("RUMBLE")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, Color(red: 0.73, green: 0.58, blue: 1)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }

            Spacer()

            Label("ARENA 01", systemImage: "circle.hexagongrid.fill")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(.white.opacity(0.09), in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Hamster Rumble, Arena 01")
    }
}

private struct ArenaPreview: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.19, green: 0.08, blue: 0.42), Color(red: 0.05, green: 0.07, blue: 0.20)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .stroke(
                    AngularGradient(
                        colors: [.cyan, .purple, .pink, .cyan],
                        center: .center
                    ),
                    lineWidth: 8
                )
                .frame(width: 208, height: 208)
                .shadow(color: .purple.opacity(0.7), radius: 18)

            Circle()
                .fill(Color(red: 0.08, green: 0.06, blue: 0.18))
                .frame(width: 186, height: 186)
                .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))

            BallAvatar(color: Color(red: 0.2, green: 0.75, blue: 1), hamsterColor: Color(red: 0.96, green: 0.68, blue: 0.35))
                .offset(x: -48, y: 30)
            BallAvatar(color: Color(red: 1, green: 0.28, blue: 0.39), hamsterColor: Color(red: 0.7, green: 0.59, blue: 0.53))
                .offset(x: 48, y: -31)

            Text("4-PAD ARENA")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .tracking(1.6)
                .foregroundStyle(.white.opacity(0.72))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.black.opacity(0.28), in: Capsule())
                .offset(y: 112)
        }
        .frame(height: 286)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.17), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.3), radius: 22, y: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Four pad hamster ball arena preview")
    }
}

private struct BallAvatar: View {
    let color: Color
    let hamsterColor: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.28))
                .overlay(Circle().stroke(color, lineWidth: 3))
                .shadow(color: color.opacity(0.72), radius: 10)
            Circle()
                .fill(hamsterColor)
                .frame(width: 31, height: 31)
            HStack(spacing: 8) {
                Circle().fill(Color.pink.opacity(0.92))
                Circle().fill(Color.pink.opacity(0.92))
            }
            .frame(width: 28, height: 8)
            .offset(y: -17)
            HStack(spacing: 7) {
                Circle().fill(.black).frame(width: 3, height: 3)
                Circle().fill(.black).frame(width: 3, height: 3)
            }
            .offset(y: -1)
        }
        .frame(width: 62, height: 62)
    }
}

private struct FeaturedMatchCard: View {
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "bolt.shield.fill")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Color(red: 1, green: 0.76, blue: 0.2))
                .frame(width: 48, height: 48)
                .background(Color.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 15))

            VStack(alignment: .leading, spacing: 4) {
                Text("SOLO RUMBLE")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                Text("Face the rival AI. Keep your ball in the ring.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.64))
            }

            Spacer(minLength: 0)

            Text("LIVE")
                .font(.system(size: 9, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 0.34, green: 1, blue: 0.68))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.green.opacity(0.14), in: Capsule())
        }
        .padding(16)
        .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.white.opacity(0.13), lineWidth: 1))
    }
}

private struct HomeActions: View {
    let onPlay: () -> Void
    @Binding var showingHowToPlay: Bool

    var body: some View {
        VStack(spacing: 12) {
            Button(action: onPlay) {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                    Text("START RUMBLE")
                    Spacer()
                    Text("1v1")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(.black.opacity(0.16), in: Capsule())
                }
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 0.08, green: 0.04, blue: 0.16))
                .padding(.horizontal, 21)
                .frame(maxWidth: .infinity)
                .frame(height: 62)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.42, green: 0.9, blue: 1), Color(red: 0.66, green: 0.47, blue: 1)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: RoundedRectangle(cornerRadius: 21, style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("startRumbleButton")
            .accessibilityHint("Starts a match against the rival")

            Button {
                showingHowToPlay = true
            } label: {
                Label("HOW TO PLAY", systemImage: "questionmark.circle")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.72))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("howToPlayButton")
        }
    }
}

private struct HowToPlayView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("HOW TO RUMBLE")
                .font(.system(size: 25, weight: .black, design: .rounded))

            RuleRow(number: "1", title: "Roll", detail: "Drag the joystick to roll your hamster ball around the arena.", icon: "circle.lefthalf.filled")
            RuleRow(number: "2", title: "Nudge", detail: "Use tilt assist for small corrections while you steer.", icon: "gyroscope")
            RuleRow(number: "3", title: "Boost", detail: "Charge up, then boost at the right moment to send the rival out.", icon: "bolt.fill")

            Text("Stay inside the glowing ring. The last ball in wins.")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .accessibilityElement(children: .contain)
    }
}

private struct RuleRow: View {
    let number: String
    let title: String
    let detail: String
    let icon: String

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Text(number)
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Color.purple, in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Label(title, systemImage: icon)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text(detail)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    HomeView(selectedBuild: .constant(.wreckingRam), onPlay: {})
        .preferredColorScheme(.dark)
}
