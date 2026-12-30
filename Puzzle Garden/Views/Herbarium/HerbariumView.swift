import SwiftUI

/// The cast list: who lives on the hill, place by place. Anyone you haven't met is a blank
/// paper shape, and never named, so the daily can still surprise you.
struct HerbariumView: View {
    var playerData: PlayerData

    @State private var chosen: HillSpecies?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var widthClass

    private var hill: HillProgress { playerData.hill }
    private var golden: Int { hill.residents.reduce(0) { $0 + hill.patch($1).golden } }
    private var columns: Int { typeSize.isAccessibilitySize ? 1 : widthClass == .regular ? 3 : 2 }

    var body: some View {
        ZStack {
            PaperWall()
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    header
                    ForEach(HillArea.allCases, id: \.self) { area in
                        if hill.isOpen(area) { openArea(area) } else { closedArea(area) }
                    }
                }
                .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 36)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button("Done") { dismiss() }
                .buttonStyle(.paper(.secondary, wide: false, seed: 14))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .padding(16)
        }
        .sheet(item: $chosen) { HerbariumPortrait(species: $0, hill: hill) }
        .sensoryFeedback(.selection, trigger: chosen)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Clear of the Done button, which stays put while this scrolls.
            PaperTitle("Who lives here", alignment: .leading)
                .padding(.top, typeSize.isAccessibilitySize ? 60 : 0)
                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 92)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { tallies }
                VStack(alignment: .leading, spacing: 8) { tallies }
            }
        }
    }

    @ViewBuilder
    private var tallies: some View {
        PaperTag(text: "\(hill.residents.count) of \(HillSpecies.allCases.count) met", systemImage: "face.smiling")
        PaperTag(text: golden == 1 ? "1 golden bloom" : "\(golden) golden blooms", systemImage: "sparkles",
                 color: golden > 0 ? Paper.gold : Paper.creamDeep)
    }

    // MARK: Places

    private func openArea(_ area: HillArea) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            areaTitle(area, note: "\(area.residents.filter(hill.isHere).count) of \(area.residents.count)")
            ForEach(rows(area.residents), id: \.first) { row in
                HStack(spacing: 14) {
                    ForEach(row) { s in
                        // Someone alone on their row gets the width of it.
                        card(s, wide: row.count == 1 && columns > 1)
                    }
                }
                // Neighbours are cut to the same height.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func rows(_ all: [HillSpecies]) -> [[HillSpecies]] {
        stride(from: 0, to: all.count, by: columns).map { Array(all[$0..<min($0 + columns, all.count)]) }
    }

    private func areaTitle(_ area: HillArea, note: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(area.name).font(Paper.title(.title2)).foregroundStyle(Paper.ink)
            Spacer(minLength: 12)
            if let note { Text(note).font(Paper.label(.subheadline)).foregroundStyle(Paper.ink) }
        }
        .dynamicTypeSize(...Paper.largestLettering)
        .padding(.horizontal, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(note.map { "\(area.name), \($0) met" } ?? area.name)
        .accessibilityAddTraits(.isHeader)
    }

    private func closedArea(_ area: HillArea) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            areaTitle(area, note: nil)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ForEach(area.residents) { PaperSilhouette(species: $0).frame(maxWidth: 64) }
                }
                .frame(maxWidth: .infinity)
                Text(closedNote(area))
                    .font(Paper.text(.subheadline)).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .paperCard(seed: 40 + area.rawValue, lift: 0.5)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(closedNote(area))
        }
    }

    private func closedNote(_ area: HillArea) -> String {
        guard area.rawValue == hill.areasOpen, let below = HillArea(rawValue: area.rawValue - 1) else {
            return "Further up the hill. No rush."
        }
        if let wins = hill.winsToOpenNext?.wins {
            return wins == 1 ? "One more win in the \(below.name) and the path gets here." : "About \(wins) more wins in the \(below.name) and the path gets here."
        }
        return "The path gets here once all five have moved into the \(below.name) and settled in."
    }

    // MARK: Cards

    @ViewBuilder
    private func card(_ s: HillSpecies, wide: Bool) -> some View {
        if hill.isHere(s) {
            Button { chosen = s } label: { ResidentCard(species: s, patch: hill.patch(s), wide: wide) }
                .buttonStyle(CardPress())
                .accessibilityHint("Opens their portrait")
        } else {
            StrangerCard(species: s, note: strangerNote(s), wide: wide)
        }
    }

    private func strangerNote(_ s: HillSpecies) -> String {
        guard hill.newcomer == s else { return "Not met yet" }
        return playerData.isDailySolved() ? "Due with tomorrow's puzzle" : "Due with today's puzzle"
    }
}

/// Someone who lives here.
private struct ResidentCard: View {
    let species: HillSpecies
    let patch: HillProgress.Patch
    let wide: Bool

    var body: some View {
        CastLayout(wide: wide) {
            PaperFace(species, species.portraitMood)
                .padding(10)
                .frame(maxWidth: .infinity)
                .frame(height: 112)
                .background(PaperSheet(color: species.area.mat, corner: 12, seed: species.number + 60, lift: 0))
        } words: {
            VStack(alignment: .leading, spacing: 4) {
                Text(species.name).font(Paper.title(.headline)).foregroundStyle(Paper.ink)
                Text(species.line).font(Paper.text(.footnote)).foregroundStyle(Paper.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            // Lines these up along a row of cards.
            if !wide { Spacer(minLength: 0) }
            PatchStatus(patch: patch, style: .caption)
        }
        .paperCard(seed: species.number + 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(species.name). \(species.line) \(patch.spoken)")
    }
}

/// Someone who doesn't, yet. Says nothing about who.
private struct StrangerCard: View {
    let species: HillSpecies
    let note: String
    let wide: Bool

    var body: some View {
        CastLayout(wide: wide) {
            PaperSilhouette(species: species)
                .padding(12)
                .frame(maxWidth: .infinity)
                .frame(height: 112)
        } words: {
            Text(note).font(Paper.label(.footnote)).foregroundStyle(Paper.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .paperCard(seed: species.number + 20, lift: 0.4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Someone new. \(note)")
    }
}

/// Picture above the words, or beside them on a wide card.
private struct CastLayout<Picture: View, Words: View>: View {
    let wide: Bool
    @ViewBuilder let picture: Picture
    @ViewBuilder let words: Words

    var body: some View {
        let layout = wide ? AnyLayout(HStackLayout(alignment: .center, spacing: 16)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
        layout {
            picture
            VStack(alignment: .leading, spacing: 10) { words }
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// A face cut from plain pale paper.
private struct PaperSilhouette: View {
    let species: HillSpecies
    var body: some View {
        Image(species.face(.content)).renderingMode(.template).resizable().scaledToFit()
            .foregroundStyle(Paper.creamDeep)
            .shadow(color: Paper.shade.opacity(0.30), radius: 1, x: 1, y: 1.5)
            .accessibilityHidden(true)
    }
}

private struct CardPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .offset(x: configuration.isPressed ? 1.5 : 0, y: configuration.isPressed ? 2.5 : 0)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

private extension HillArea {
    /// The card each place's portraits are mounted on.
    var mat: Color {
        switch self {
        case .flowerbeds: return Color(red: 0.976, green: 0.851, blue: 0.745)
        case .orchard:    return Color(red: 0.843, green: 0.875, blue: 0.710)
        case .pond:       return Color(red: 0.773, green: 0.863, blue: 0.878)
        case .meadow:     return Color(red: 0.984, green: 0.890, blue: 0.659)
        }
    }
}

private extension HillSpecies {
    /// How they chose to be photographed.
    var portraitMood: HillMood {
        switch self {
        case .poppy: return .asleep
        case .daisy, .buttercup, .apple: return .delighted
        case .hydrangea, .cherry: return .lookLeft
        case .foxglove, .forgetmenot: return .lookRight
        default: return .content
        }
    }
}

#Preview {
    HerbariumView(playerData: PlayerData.shared)
}
