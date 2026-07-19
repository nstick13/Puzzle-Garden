import SwiftUI

// MARK: - Seed offer (the post-win "choose what grows" moment)
//
// Three species from the bed being filled; occasionally one is golden. Direct
// choice, no currency — see GARDEN_V2.md §"Next up" #3/#5.

struct SeedOfferView: View {
    let offer: SeedOffer
    var onChoose: (SeedOption) -> Void

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 2) {
                Text("Choose a seed to plant")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Color(red: 0.20, green: 0.38, blue: 0.22))
                Text("for \(offer.bedDisplayName)")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
            }

            HStack(spacing: 10) {
                ForEach(offer.options) { option in
                    SeedOptionCard(option: option) { onChoose(option) }
                }
            }
        }
        .padding(.horizontal, 8)
    }
}

private struct SeedOptionCard: View {
    let option: SeedOption
    var onTap: () -> Void

    @State private var glow = false

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                SeedArtView(assetBase: option.assetBase, emoji: option.emoji, sideLength: 56)
                    .shadow(color: option.isRare ? Garden.gold.opacity(glow ? 0.9 : 0.4) : .clear,
                            radius: glow ? 10 : 5)

                Text(SpeciesName.displayName(for: option.assetBase))
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(Garden.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.center)

                if option.isRare {
                    HStack(spacing: 3) {
                        Image(systemName: "sparkles")
                        Text("Golden")
                    }
                    .font(.system(.caption2, design: .rounded).weight(.bold))
                    .foregroundStyle(Color(red: 0.55, green: 0.40, blue: 0.10))
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(option.isRare ? Garden.gold.opacity(0.16) : Garden.creamWarm)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(option.isRare ? Garden.gold.opacity(glow ? 1 : 0.55) : Garden.soilRim.opacity(0.35),
                            lineWidth: option.isRare ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .onAppear {
            guard option.isRare else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                glow = true
            }
        }
    }
}

// MARK: - Seed art (painted complete-state image, emoji fallback)

struct SeedArtView: View {
    let assetBase: String
    let emoji: String
    let sideLength: CGFloat

    var body: some View {
        Group {
            if assetBase.contains("_plant_") {
                Image("\(assetBase)_complete")
                    .resizable()
                    .scaledToFit()
            } else if !assetBase.isEmpty {
                Image(assetBase)
                    .resizable()
                    .scaledToFit()
            } else {
                Text(emoji).font(.system(size: sideLength * 0.7))
            }
        }
        .frame(width: sideLength, height: sideLength)
    }
}

// MARK: - Watering-can meter (reward pacing, never an energy bar)
//
// Play is unlimited — this only paces the seed-choice cadence for intense
// sessions. Copy stays warm and garden-flavored, never "out of energy".

struct WateringCanMeter: View {
    let fill: Int
    let goal: Int
    let winsLeft: Int

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "drop.fill")
                    .foregroundStyle(Color(red: 0.45, green: 0.65, blue: 0.85))
                Text("Your garden is well watered 🌿")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(Color(red: 0.30, green: 0.22, blue: 0.14))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }

            HStack(spacing: 6) {
                ForEach(0..<goal, id: \.self) { i in
                    Circle()
                        .fill(i < fill ? Color(red: 0.45, green: 0.65, blue: 0.85)
                                       : Garden.soilRim.opacity(0.25))
                        .frame(width: 9, height: 9)
                }
            }

            Text(winsLeft == 1 ? "Next seed choice: 1 more win"
                               : "Next seed choice: \(winsLeft) more wins")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(red: 0.45, green: 0.65, blue: 0.85).opacity(0.10))
        )
    }
}
