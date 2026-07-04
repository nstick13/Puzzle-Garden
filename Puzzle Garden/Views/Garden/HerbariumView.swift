import SwiftUI

// MARK: - Herbarium (collection journal + winning-plant picker)
//
// Earned species render painted; unearned ones as sketch silhouettes — the
// collection-hunting verb of the desire loop (GARDEN_V2.md §"Next up" #3).
// Tapping a discovered plant makes it your "winning plant": the marker you
// place on puzzle cells (stored in @AppStorage("winningMarker")).

struct HerbariumView: View {
    var playerData: PlayerData

    @AppStorage("winningMarker") private var winningMarker = PuzzleMarker.defaultRaw
    @Environment(\.dismiss) private var dismiss

    private var areas: [GardenArea] { playerData.gardenAreas }
    private var discovered: Set<String> { playerData.discoveredSpecies }
    private var golden: Set<String> { playerData.discoveredGoldenSpecies }

    private var totalSpecies: Int { areas.reduce(0) { $0 + $1.allSpecies.count } }
    private var discoveredCount: Int {
        areas.reduce(0) { sum, area in
            sum + area.allSpecies.filter { discovered.contains($0) }.count
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Garden.cream.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        markerSection
                        ForEach(areas) { area in
                            areaSection(area)
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Herbarium")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("\(discoveredCount) of \(totalSpecies) found")
                        .font(.system(.caption, design: .rounded).bold())
                        .foregroundStyle(Garden.inkSoft)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(.body, design: .rounded).bold())
                        .tint(Garden.green)
                }
            }
        }
    }

    // MARK: Winning plant

    private var markerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your winning plant")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Garden.ink)
            Text("This is what you plant on the puzzle board. Tap any discovered plant below to grow it there instead.")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(Garden.inkSoft)

            HStack(spacing: 10) {
                ForEach(["🌿", "🌸", "🌻"], id: \.self) { e in
                    emojiMarkerChip(e)
                }
                Spacer()
                currentMarkerPreview
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Garden.creamWarm)
        )
    }

    private func emojiMarkerChip(_ emoji: String) -> some View {
        let raw = PuzzleMarker.emoji(emoji).rawValue
        return Button {
            winningMarker = raw
            HapticsManager.shared.hapticDigMark()
        } label: {
            Text(emoji)
                .font(.system(size: 26))
                .frame(width: 46, height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Garden.cream)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(winningMarker == raw ? Garden.green : Garden.soilRim.opacity(0.3),
                                lineWidth: winningMarker == raw ? 2 : 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var currentMarkerPreview: some View {
        VStack(spacing: 4) {
            Group {
                switch PuzzleMarker.parse(winningMarker) {
                case .emoji(let e): Text(e).font(.system(size: 26))
                case .art(let base):
                    Image("\(base)_complete").resizable().scaledToFit()
                }
            }
            .frame(width: 34, height: 34)
            Text("current")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(Garden.inkSoft)
        }
    }

    // MARK: Area sections

    private func areaSection(_ area: GardenArea) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: area.systemIcon)
                    .foregroundStyle(Garden.leaf)
                Text(area.displayName)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Garden.ink)
                Spacer()
                let found = area.allSpecies.filter { discovered.contains($0) }.count
                Text("\(found)/\(area.allSpecies.count)")
                    .font(.system(.caption, design: .rounded).bold())
                    .foregroundStyle(Garden.inkSoft)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                ForEach(area.allSpecies, id: \.self) { species in
                    speciesCard(species)
                }
            }

            if !area.decor.isEmpty {
                decorRow(area)
            }
        }
    }

    private func speciesCard(_ species: String) -> some View {
        let isFound = discovered.contains(species)
        let isGolden = golden.contains(species)
        let markerRaw = PuzzleMarker.art(species).rawValue
        let isMarker = winningMarker == markerRaw

        return Button {
            guard isFound else { return }
            winningMarker = markerRaw
            HapticsManager.shared.hapticFlowerPlaced()
        } label: {
            VStack(spacing: 6) {
                Image("\(species)_complete")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 56)
                    .saturation(isFound ? 1 : 0)
                    .opacity(isFound ? 1 : 0.22)
                    .shadow(color: isGolden ? Garden.gold.opacity(0.7) : .clear, radius: 6)

                Text(isFound ? SpeciesName.displayName(for: species) : "???")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(isFound ? Garden.ink : Garden.inkSoft.opacity(0.6))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isFound ? Garden.creamWarm : Garden.cream)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isMarker ? Garden.green : Garden.soilRim.opacity(0.25),
                            lineWidth: isMarker ? 2 : 1)
            )
            .overlay(alignment: .topTrailing) {
                if isGolden {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11))
                        .foregroundStyle(Garden.gold)
                        .padding(5)
                } else if isMarker {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Garden.green)
                        .padding(5)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isFound
            ? "\(SpeciesName.displayName(for: species))\(isMarker ? ", your winning plant" : "")"
            : "Undiscovered plant")
    }

    private func decorRow(_ area: GardenArea) -> some View {
        HStack(spacing: 10) {
            ForEach(area.decor, id: \.self) { decor in
                let earned = playerData.decorItems.contains { $0.assetName == decor }
                VStack(spacing: 4) {
                    Image(decor)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 34)
                        .saturation(earned ? 1 : 0)
                        .opacity(earned ? 1 : 0.22)
                    Text(earned ? SpeciesName.displayName(for: decor) : "???")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundStyle(earned ? Garden.inkSoft : Garden.inkSoft.opacity(0.5))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Garden.cream.opacity(0.7))
        )
    }
}

#Preview {
    HerbariumView(playerData: PlayerData.shared)
}
