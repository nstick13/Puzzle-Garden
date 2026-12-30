import SwiftUI

/// What you get when you tap a flower: who they are, how they're growing, and a puzzle for them.
struct HillCard: View {
    let species: HillSpecies
    let hill: HillProgress
    let dailySolved: Bool
    let close: () -> Void

    @AppStorage("freePlaySize") private var size: GridSize = .five
    private var launcher: GameLauncher { .shared }
    private var store: StoreManager { .shared }

    var body: some View {
        // Scrolls only when the largest text makes it taller than the screen.
        ViewThatFits(in: .vertical) {
            words
            ScrollView { words }
        }
            // It floats over the garden, and the flower should still be in sight.
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            .paperCard(lift: 1.6)
            .overlay(alignment: .topTrailing) {
                Button(action: close) {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(Paper.inkSoft)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Close")
            }
    }

    private var words: some View {
        Group { if hill.isHere(species) { resident } else { sprout } }
            .fixedSize(horizontal: false, vertical: true)
            .padding(18)
    }

    private var resident: some View {
        let next = hill.next(for: species)
        // A full patch has nothing to gain, so offer whoever has.
        var suggested = species
        if case .help(let other) = next { suggested = other }
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text(species.name).font(Paper.title(.title2)).foregroundStyle(Paper.ink).accessibilityAddTraits(.isHeader)
                Text(species.line).font(Paper.text(.body)).foregroundStyle(Paper.inkSoft)
            }
            .padding(.trailing, 36)
            HillNextLine(next: next)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { play(for: suggested); sizeMenu }
                VStack(spacing: 10) { play(for: suggested); sizeMenu }
            }
            if suggested != species, store.canStartFreePlay {
                Button("Play for \(species.name) anyway") { launcher.play(for: species, size: size) }
                    .buttonStyle(.paper(.quiet, seed: 12))
                    .disabled(launcher.isGenerating)
            }
            if !store.hasFullAccess, store.canStartFreePlay {
                Text("\(store.freePlaysRemaining) free \(store.freePlaysRemaining == 1 ? "puzzle" : "puzzles") left")
                    .font(Paper.text(.footnote)).foregroundStyle(Paper.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func play(for s: HillSpecies) -> some View {
        Button { launcher.play(for: s, size: size) } label: {
            if launcher.isGenerating { ProgressView().tint(Paper.cream) }
            else if store.canStartFreePlay { Text("Play for \(s.name)") }
            else { Label("Unlock Free Play", systemImage: "lock.open.fill") }
        }
        .buttonStyle(.paper())
        .disabled(launcher.isGenerating)
    }

    private var sizeMenu: some View { PaperSizeMenu(size: $size) }

    private var sprout: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Someone new").font(Paper.title(.title2)).foregroundStyle(Paper.ink).accessibilityAddTraits(.isHeader)
                Text(dailySolved ? "They'll be ready to meet you with tomorrow's puzzle." : "Solve today's puzzle to find out who.")
                    .font(Paper.text(.body)).foregroundStyle(Paper.inkSoft)
            }
            .padding(.trailing, 36)
            if !dailySolved {
                Button { launcher.playDaily() } label: {
                    if launcher.isGenerating { ProgressView().tint(Paper.cream) } else { Text("Play today's puzzle") }
                }
                .buttonStyle(.paper())
                .disabled(launcher.isGenerating)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What this flower is working towards, in a few words.
struct HillNextLine: View {
    let next: HillNext
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: next.symbol).foregroundStyle(Paper.leafDeep).accessibilityHidden(true)
            Text(next.line).foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
        }
        .font(Paper.label(.subheadline))
        .accessibilityElement(children: .combine)
    }
}

/// Grid-size picker on a scrap of card.
struct PaperSizeMenu: View {
    @Binding var size: GridSize
    var body: some View {
        Menu {
            Picker("Grid size", selection: $size) {
                ForEach(GridSize.allCases, id: \.self) { Text($0.label).tag($0) }
            }
        } label: {
            HStack(spacing: 5) {
                Text(size.label)
                Image(systemName: "chevron.up.chevron.down").font(.system(.caption2).weight(.heavy))
            }
            .font(Paper.label())
            .foregroundStyle(Paper.ink)
            .fixedSize()
            .dynamicTypeSize(...Paper.largestLettering)
            .padding(.horizontal, 14).padding(.vertical, 15)
            .paperCard(Paper.creamDeep, corner: 16, seed: 9, lift: 0.4)
        }
        .accessibilityLabel("Puzzle size, \(size.label)")
    }
}
