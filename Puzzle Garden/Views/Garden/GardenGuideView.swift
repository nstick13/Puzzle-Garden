import SwiftUI

// MARK: - Garden guide (first-open walkthrough + persistent "?" help)
//
// Lives *over the live garden*, distinct from the app onboarding pages. Fires
// once on first garden visit, then stays reachable from the "?" HUD button.
// Wilting copy stays warm — the garden perks up, it never scolds.

struct GardenGuideView: View {
    var onDone: () -> Void

    @State private var page = 0

    private struct Beat {
        let emoji: String
        let title: String
        let text: String
    }

    private let beats: [Beat] = [
        Beat(emoji: "🌱",
             title: "Every solve plants a seed",
             text: "Win a puzzle and choose a seed — it's planted right here, in the next open bed."),
        Beat(emoji: "☀️",
             title: "Come back to watch it grow",
             text: "Seeds grow one step each day you return. Full beds bloom, and blooming beds open new corners of the garden."),
        Beat(emoji: "✨",
             title: "You choose what grows",
             text: "Each win offers three seeds — beat your best time and a golden one appears. Extra wins fill your watering can: once a day, pour it on a plant you choose to grow it a step."),
        Beat(emoji: "📖",
             title: "Make it yours",
             text: "Tap a plant to move it, place the décor you earn, and browse your Herbarium — any discovered plant can become the one you plant on the puzzle board. And if the garden ever droops, it perks right up the moment you're back."),
    ]

    var body: some View {
        VStack {
            Spacer()

            guideCard

            // Second spacer centers the card over the live garden — bottom-anchoring
            // put it behind the tab bar (GardenView is full-bleed, so safe areas
            // don't push it up).
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            // A gentle vignette so the card reads without hiding the live garden.
            Color.black.opacity(0.16).ignoresSafeArea()
                .onTapGesture { /* absorb taps behind the card */ }
        )
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private var guideCard: some View {
            VStack(spacing: 14) {
                Text(beats[page].emoji)
                    .font(.system(size: 44))

                Text(beats[page].title)
                    .font(.system(.title3, design: .rounded).bold())
                    .foregroundStyle(Garden.green)
                    .multilineTextAlignment(.center)

                Text(beats[page].text)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(Garden.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    ForEach(beats.indices, id: \.self) { i in
                        Circle()
                            .fill(i == page ? Garden.green : Garden.soilRim.opacity(0.3))
                            .frame(width: 7, height: 7)
                    }
                }
                .padding(.top, 2)

                Button {
                    if page < beats.count - 1 {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            page += 1
                        }
                    } else {
                        onDone()
                    }
                } label: {
                    Text(page < beats.count - 1 ? "Next" : "Start growing")
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color(red: 0.25, green: 0.50, blue: 0.28))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Garden.cream.opacity(0.98))
                    .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
            )
            .overlay(alignment: .topTrailing) {
                Button(action: onDone) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Garden.inkSoft)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Garden.creamWarm))
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityLabel("Close guide")
            }
            .padding(.horizontal, 24)
    }
}

#Preview {
    ZStack {
        Garden.grassTop.ignoresSafeArea()
        GardenGuideView {}
    }
}
