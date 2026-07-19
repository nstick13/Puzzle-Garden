import SwiftUI

// MARK: - World ground (the lush map everything sits on)
//
// The painted meadow turf (ART_PIPELINE.md kit), tiled to cover the world canvas.
// Alternate rows are mirrored so the tile seams read as natural variation.

struct WorldGround: View {
    /// meadow_layer_ground imageset aspect (1672×941).
    private static let groundAspect: CGFloat = 941.0 / 1672.0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let tileH = w * Self.groundAspect
            let count = Int(ceil(geo.size.height / tileH)) + 1
            VStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { i in
                    // Mirror vertically on alternate rows so adjoining edges are the
                    // same edge of the source image (seamless), and horizontally per
                    // pair so the repetition doesn't read as a pattern.
                    Image("meadow_layer_ground")
                        .resizable()
                        .frame(width: w, height: tileH)
                        .scaleEffect(x: (i / 2).isMultiple(of: 2) ? 1 : -1,
                                     y: i.isMultiple(of: 2) ? 1 : -1)
                }
            }
            .frame(width: w, height: geo.size.height, alignment: .top)
            .clipped()
            // A whisper of uniform green compresses tile-to-tile value differences
            // so the remaining seams read as meadow variation, not a grid.
            .overlay(Color(hexString: "#9DBE62").opacity(0.10))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Winding path linking the parcels you've reached

struct WorldPath: View {
    var reachable: [CGPoint]

    var body: some View {
        ZStack {
            // Soft, wide cream path with a dashed center line for that garden-trail look.
            line.stroke(Color(hexString: "#E7DEC4").opacity(0.85),
                        style: StrokeStyle(lineWidth: 34, lineCap: .round, lineJoin: .round))
            line.stroke(Color(hexString: "#CFC3A0").opacity(0.7),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [2, 22]))
        }
        .accessibilityHidden(true)
    }

    private var line: Path {
        Path { p in
            guard let first = reachable.first else { return }
            p.move(to: first)
            // Gentle curves between waypoints rather than straight segments.
            var prev = first
            for pt in reachable.dropFirst() {
                let mid = CGPoint(x: (prev.x + pt.x) / 2, y: (prev.y + pt.y) / 2)
                let ctrl = CGPoint(x: prev.x, y: mid.y)
                p.addQuadCurve(to: pt, control: ctrl)
                prev = pt
            }
        }
    }
}

// MARK: - Area parcel (level-of-detail: miniature map tile ⇄ real planter beds)

struct AreaPlot: View {
    var playerData: PlayerData
    let areaIndex: Int
    let detail: Double
    var dim: Double = 0
    var onFocus: () -> Void

    @State private var picked: PickedPlot?
    @State private var celebratingBedID: String?
    /// Morning watering ritual: armed by the can button; the next plant tap pours.
    @State private var watering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct PickedPlot: Equatable { let setID: String; let slot: Int }

    private var area: GardenArea { playerData.gardenAreas[areaIndex] }
    private var sets: [CollectibleSet] { playerData.setsForArea(areaIndex) }
    private var unlocked: Bool { playerData.isAreaUnlocked(areaIndex) }
    private var complete: Bool { playerData.isAreaComplete(areaIndex) }
    private var bloomed: Int { playerData.areaBloomedBeds(areaIndex) }

    var body: some View {
        ZStack {
            island

            if detail < 0.98 {
                farLayer
                    .opacity(min(1, (1 - detail) * 1.4))
                    .allowsHitTesting(false)
            }
            if detail > 0.05 {
                nearLayer
                    .opacity(detail)
                    .allowsHitTesting(detail > 0.5)

                // Décor sits on the parcel grass, above the beds so it stays
                // grabbable — free placement, no fail state.
                decorLayer
                    .opacity(detail)
                    .allowsHitTesting(detail > 0.5)
            }
        }
        // Contain everything within the plot so beds/decor never spill onto the map.
        .clipShape(RoundedRectangle(cornerRadius: 56, style: .continuous))
        .saturation(unlocked ? 1 : 0.4)
        .scaleEffect(1 - dim * 0.05)
        .opacity(1 - dim * 0.92)
        .overlay {
            // Tap-to-zoom is only live from the map; up close, taps tend the plants.
            if detail < 0.5 {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { if unlocked { onFocus() } }
            }
        }
    }

    // MARK: Island base — a contained "plot" of land that holds the beds

    private var island: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let shape = RoundedRectangle(cornerRadius: 52, style: .continuous)
            ZStack {
                // Cast shadow grounding the parcel on the map.
                shape
                    .fill(Color.black.opacity(0.10))
                    .frame(width: w * 0.94, height: h * 0.94)
                    .blur(radius: 12)
                    .offset(y: h * 0.03)

                // Soil base peeking under the grass.
                shape
                    .fill(LinearGradient(colors: [Garden.soilRim, Garden.soilBottom],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: w * 0.94, height: h * 0.94)
                    .offset(y: 6)

                // Grass surface: the area's own painted turf from its art kit.
                Image("\(area.id)_layer_ground")
                    .resizable()
                    .scaledToFill()
                    .frame(width: w * 0.94, height: h * 0.94)
                    .clipShape(shape)
            }
            .frame(width: w, height: h)
        }
    }

    // MARK: Far layer — a charming miniature you read at a glance

    private var farLayer: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                if unlocked {
                    themeDecor(width: w, height: h)
                } else {
                    Image(systemName: "lock.fill")
                        .font(.system(size: w * 0.13))
                        .foregroundStyle(Garden.inkSoft)
                        .position(x: w * 0.5, y: h * 0.5)
                }
                nameBanner.position(x: w * 0.5, y: h * 0.18)
            }
            .frame(width: w, height: h)
        }
    }

    private var nameBanner: some View {
        HStack(spacing: 7) {
            Image(systemName: complete ? "checkmark.seal.fill" : area.systemIcon)
                .font(.system(size: 15))
                .foregroundStyle(complete ? Garden.green : Garden.leaf)
            Text(area.displayName)
                .font(.system(.title3, design: .rounded).bold())
                .foregroundStyle(Garden.ink)
            if unlocked {
                Text(complete ? "in bloom" : "\(bloomed)/\(area.bedCount)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(complete ? Garden.green : Garden.inkSoft)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Garden.leaf.opacity(0.16)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            Capsule(style: .continuous)
                .fill(Garden.cream.opacity(0.94))
                .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
        )
    }

    @ViewBuilder
    private func themeDecor(width w: CGFloat, height h: CGFloat) -> some View {
        // Painted map vignette from the area's art kit (ART_PIPELINE.md).
        Image("\(area.id)_vignette_map")
            .resizable()
            .scaledToFit()
            .frame(width: w * 0.56)
            .position(x: w * 0.5, y: h * 0.56)
    }

    // MARK: Near layer — the real, tendable beds laid into the parcel

    private var nearLayer: some View {
        VStack(spacing: 16) {
            ForEach(Array(sets.enumerated()), id: \.element.id) { _, set in
                BedStageView(
                    set: set,
                    animated: true,
                    wilted: playerData.isWilted,
                    celebrating: celebratingBedID == set.id,
                    selectedSlot: picked?.setID == set.id ? picked?.slot : nil,
                    onTapPlot: { slot, has in handleTap(setID: set.id, slot: slot, hasPlant: has) }
                )
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 22)
        .onAppear { checkCelebrations() }
        .onChange(of: completedSignature) { checkCelebrations() }
    }

    // MARK: Décor layer (earned pieces, freely placeable on the grass)

    private var decorLayer: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                ForEach(playerData.placedDecor(inArea: area.id)) { item in
                    DecorPieceView(item: item, parcel: geo.size) { x, y in
                        playerData.moveDecor(id: item.id, x: x, y: y)
                    } onReturn: {
                        playerData.returnDecorToBasket(id: item.id)
                        HapticsManager.shared.hapticDigMark()
                    }
                }

                let basket = playerData.basketDecor(inArea: area.id)
                if !basket.isEmpty {
                    basketButton(count: basket.count)
                        .position(x: w * 0.11, y: h * 0.94)
                }

                // The morning watering ritual: one plant, one step, once a day.
                if playerData.canWaterToday && !sets.isEmpty {
                    wateringCanButton
                        .position(x: w * 0.89, y: h * 0.94)
                }
                if watering {
                    Text("Tap a plant to water it")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Garden.inkSoft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(Garden.cream.opacity(0.94))
                                .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                        )
                        .position(x: w * 0.5, y: h * 0.94)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        .allowsHitTesting(false)
                }
            }
            .frame(width: w, height: h)
        }
    }

    private var wateringCanButton: some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { watering.toggle() }
            HapticsManager.shared.hapticDigMark()
        } label: {
            Image(systemName: "drop.fill")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(watering ? Garden.cream : Color(red: 0.35, green: 0.58, blue: 0.78))
                .frame(width: 46, height: 46)
                .background(
                    Circle().fill(watering ? Color(red: 0.35, green: 0.58, blue: 0.78)
                                           : Garden.cream.opacity(0.94))
                        .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(watering ? "Stop watering" : "Water a plant")
    }

    private func basketButton(count: Int) -> some View {
        Button {
            playerData.placeNextDecor(inArea: area.id)
            HapticsManager.shared.hapticFlowerPlaced()
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "basket.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Garden.inkSoft)
                    .frame(width: 46, height: 46)
                    .background(
                        Circle().fill(Garden.cream.opacity(0.94))
                            .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
                    )
                Text("\(count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(Garden.leaf))
                    .offset(x: 4, y: -3)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Place décor, \(count) in basket")
    }

    // MARK: Bed interaction (lifted from the old AreaSceneView)

    private func handleTap(setID: String, slot: Int, hasPlant: Bool) {
        // Watering mode: the tap pours the can instead of picking the plant up.
        if watering {
            guard hasPlant else { return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) {
                if playerData.waterCollectible(setID: setID, slot: slot) {
                    watering = false
                    SoundManager.shared.playFlowerPlaced()
                    HapticsManager.shared.hapticFlowerPlaced()
                }
            }
            return
        }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.7)) {
            if let p = picked {
                if p.setID == setID, p.slot != slot {
                    playerData.moveCollectible(setID: setID, fromSlot: p.slot, toSlot: slot)
                }
                picked = nil
            } else if hasPlant {
                picked = PickedPlot(setID: setID, slot: slot)
            }
        }
    }

    private var completedSignature: String {
        sets.filter { $0.isComplete }.map { $0.id }.joined(separator: ",")
    }

    private func checkCelebrations() {
        guard celebratingBedID == nil else { return }
        guard let bed = sets.first(where: { $0.isComplete && !playerData.celebratedSetIDs.contains($0.id) })
        else { return }

        celebratingBedID = bed.id
        HapticsManager.shared.hapticSolve()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            playerData.markCelebrated(bed.id)
            celebratingBedID = nil
            checkCelebrations()
        }
    }
}

// MARK: - One draggable décor piece

private struct DecorPieceView: View {
    let item: DecorItem
    let parcel: CGSize
    var onMove: (Double, Double) -> Void
    var onReturn: () -> Void

    @State private var dragOffset: CGSize = .zero

    var body: some View {
        Image(item.assetName)
            .resizable()
            .scaledToFit()
            .frame(width: 76, height: 76)
            .shadow(color: .black.opacity(dragOffset == .zero ? 0.15 : 0.3),
                    radius: dragOffset == .zero ? 3 : 8,
                    y: dragOffset == .zero ? 3 : 8)
            .scaleEffect(dragOffset == .zero ? 1 : 1.1)
            .position(x: parcel.width * item.x + dragOffset.width,
                      y: parcel.height * item.y + dragOffset.height)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: dragOffset == .zero)
            // Drag to rearrange; double-tap tucks the piece back into the basket.
            .onTapGesture(count: 2) { onReturn() }
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { dragOffset = $0.translation }
                    .onEnded { v in
                        let nx = Double((parcel.width * item.x + v.translation.width) / parcel.width)
                        let ny = Double((parcel.height * item.y + v.translation.height) / parcel.height)
                        dragOffset = .zero
                        onMove(nx, ny)
                    }
            )
            .accessibilityLabel(SpeciesName.displayName(for: item.assetName))
    }
}

// MARK: - Storybook scenery sprites (shared by the map and parcels)

struct TreeSprite: View {
    var scale: CGFloat = 1
    var body: some View {
        ZStack(alignment: .bottom) {
            Capsule()
                .fill(Color(hexString: "#8A623C"))
                .frame(width: 7 * scale, height: 20 * scale)
            ZStack {
                Circle().fill(Color(hexString: "#5E9446")).frame(width: 34 * scale, height: 34 * scale)
                Circle().fill(Color(hexString: "#72A857")).frame(width: 22 * scale, height: 22 * scale)
                    .offset(x: -8 * scale, y: -6 * scale)
            }
            .offset(y: -16 * scale)
            .shadow(color: .black.opacity(0.12), radius: 3, y: 3)
        }
        .frame(width: 40 * scale, height: 48 * scale, alignment: .bottom)
    }
}

struct BushSprite: View {
    var body: some View {
        ZStack {
            Ellipse().fill(Color(hexString: "#5E9446")).frame(width: 40, height: 26)
            Ellipse().fill(Color(hexString: "#6FA855")).frame(width: 24, height: 18).offset(x: -8, y: -4)
            Ellipse().fill(Color(hexString: "#6FA855")).frame(width: 22, height: 16).offset(x: 9, y: -2)
        }
        .shadow(color: .black.opacity(0.1), radius: 2, y: 2)
    }
}

struct FlowerTuft: View {
    private let petals = ["#E98AA8", "#F2C14E", "#E07A5F", "#9D8DF1"]
    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                let dx = [CGFloat(-9), 9, 0][i]
                let dy = [CGFloat(2), 3, -6][i]
                Circle()
                    .fill(Color(hexString: petals[i % petals.count]))
                    .frame(width: 11, height: 11)
                    .overlay(Circle().fill(Color(hexString: "#FFF3C9")).frame(width: 4, height: 4))
                    .offset(x: dx, y: dy)
            }
        }
        .frame(width: 30, height: 22)
        .shadow(color: .black.opacity(0.08), radius: 1, y: 1)
    }
}
