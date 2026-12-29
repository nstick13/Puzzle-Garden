import SwiftUI

/// One resident up close, standing in their own patch.
struct HerbariumPortrait: View {
    let species: HillSpecies
    let hill: HillProgress

    /// Only for how they feel; it borrows the garden's moods, in daylight.
    @State private var garden: HillGarden
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(species: HillSpecies, hill: HillProgress) {
        self.species = species
        self.hill = hill
        let garden = HillGarden(hill)
        garden.clock = .day
        _garden = State(initialValue: garden)
    }

    private var patch: HillProgress.Patch { hill.patch(species) }

    var body: some View {
        ZStack {
            PaperWall()
            ScrollView {
                VStack(spacing: 0) {
                    portrait
                    VStack(alignment: .leading, spacing: 18) {
                        about
                        blooms
                        if hill.isHere(species.rival) { rival }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .paperCard(seed: species.number + 20, lift: 1.5)
                }
                .padding(.horizontal, 22).padding(.top, 56).padding(.bottom, 32)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: { PaperIcon(systemName: "xmark") }
                .accessibilityLabel("Close")
                .padding(16)
        }
    }

    private var portrait: some View {
        HillPatchView(garden: garden, species: species, reduceMotion: reduceMotion)
            .scaleEffect(0.64, anchor: .bottom)
            // A full patch is wider than a phone; its edges run off the sides.
            .frame(width: 330, height: 290, alignment: .bottom)
            .contentShape(Rectangle())
            .onTapGesture {
                garden.greet(species)
                HapticsManager.shared.hapticDigMark()
            }
            .accessibilityHidden(true)
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(species.name).font(Paper.title(.title)).foregroundStyle(Paper.leafDeep).accessibilityAddTraits(.isHeader)
            Text(species.line).font(Paper.text(.title3)).foregroundStyle(Paper.inkSoft)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var blooms: some View {
        VStack(alignment: .leading, spacing: 8) {
            BloomRow(patch: patch, size: 16)
            BloomCount(patch: patch, style: .subheadline)
            if patch.golden == 0 {
                Text("Beat a best time while playing for \(species.name) and one bloom turns golden.")
                    .font(Paper.text(.footnote)).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var rival: some View {
        HStack(spacing: 14) {
            PaperFace(species.rival, .lookLeft).frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 2) {
                Text("Can't stand \(species.rival.name)").font(Paper.label()).foregroundStyle(Paper.ink)
                Text(species.rival.rival == species ? "It's mutual." : "\(species.rival.name) hasn't noticed.")
                    .font(Paper.text(.subheadline)).foregroundStyle(Paper.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .paperCard(Paper.creamDeep, corner: 14, seed: species.rival.number + 80, lift: 0.3)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Counting blooms

/// Thirteen places in a patch: golden, grown, and still to come.
struct BloomRow: View {
    let patch: HillProgress.Patch
    var size: CGFloat = 11

    var body: some View {
        HStack(spacing: size / 5) {
            ForEach(0..<HillProgress.fullPatch, id: \.self) { i in
                Circle()
                    .fill(i < patch.golden ? Paper.gold : i < patch.blooms ? Paper.leaf : Paper.creamDeep)
                    .overlay(Circle().stroke(Paper.shade.opacity(0.18), lineWidth: 1))
                    .frame(maxWidth: size)
            }
        }
        .frame(height: size)
        .accessibilityHidden(true)
    }
}

/// The same in words, so nothing depends on telling the dots apart.
struct BloomCount: View {
    let patch: HillProgress.Patch
    let style: Font.TextStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(patch.count)
            if patch.golden > 0 {
                HStack(spacing: 4) { Image(systemName: "sparkles").accessibilityHidden(true); Text("\(patch.golden) golden") }
            }
        }
        .font(Paper.label(style)).foregroundStyle(Paper.ink)
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension HillProgress.Patch {
    var count: String { blooms == 0 ? "Just moved in" : "\(blooms) of \(HillProgress.fullPatch) blooms" }
    var spoken: String { count + (golden > 0 ? ", \(golden) golden." : ".") }
}

#if DEBUG
#Preview { HerbariumPortrait(species: .tulip, hill: .finished) }
#endif
