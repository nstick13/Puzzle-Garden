import SwiftUI

// MARK: - The garden: one paper hill, seen from the front (V3.md)
//
// A single fixed scene. Four landscapes are stacked in one canvas; zooming moves you closer
// to the same picture and never rearranges it. Places you haven't reached are the same art as
// bare paper, and colour spreads across them when you arrive.

struct HillsideView: View {
    let playerData: PlayerData
    @State private var garden: HillGarden
    @State private var camera = HillCamera()
    /// The flower whose card is open.
    @State private var chosen: HillSpecies?
    @State private var greeted = false
    @State private var showWhosWho = false
    /// Debug: showing something other than the saved garden.
    @State private var pretending = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var navigation: AppNavigation { .shared }
    private var launcher: GameLauncher { .shared }

    init(playerData: PlayerData) {
        self.playerData = playerData
        _garden = State(initialValue: HillGarden(playerData.hill))
    }

    /// True whenever the player can actually see the garden.
    private var isWatching: Bool { navigation.selectedTab == AppNavigation.Tab.garden.rawValue && launcher.current == nil }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                HillWall(garden: garden)
                HillScroll(camera: camera, topInset: proxy.safeAreaInsets.top + 66,
                           bottomInset: proxy.safeAreaInsets.bottom + 68,
                           content: HillScene(garden: garden, camera: camera, reduceMotion: reduceMotion) { choose($0) })
                HillLight(garden: garden, reduceMotion: reduceMotion)
                    .allowsHitTesting(false)
            }
            .ignoresSafeArea()
            .overlay(alignment: .bottom) {
                Group {
                    if let chosen { card(chosen) } else { controls }
                }
                .padding(.bottom, 12)
            }
            #if DEBUG
            // Out of the way of the real buttons, and hidden for App Store screenshots.
            .overlay(alignment: .topTrailing) {
                if !UserDefaults.standard.bool(forKey: "hideTestMenu"), chosen == nil { testMenu.padding(.trailing, 12) }
            }
            #endif
        }
        .task(id: isWatching) { if isWatching { await arrive() } }
        .sensoryFeedback(.selection, trigger: chosen)
        .sheet(isPresented: $showWhosWho) { HerbariumView(playerData: playerData) }
    }

    // MARK: Arriving

    /// Moves in on whatever changed since last time and plays it.
    private func arrive() async {
        let focus = navigation.consumeGardenFocus()
        let new = playerData.hill, old = garden.shown
        if !greeted {
            greeted = true
            if playerData.daysSinceTended >= 3, focus == nil {
                garden.setAway(true)
                let stayed = await pause(1.6)
                garden.setAway(false)
                guard stayed else { return }
            }
        }
        guard !pretending, new != old || focus != nil else { return }
        chosen = nil
        let grew = focus ?? HillSpecies.allCases.first { new.patch($0) != old.patch($0) }
        // Let the scroll view lay out (first visit) before moving in.
        // Leaving part way through is fine: nothing has been shown yet, so it plays next time.
        guard await pause(0.45) else { return }
        if let grew { camera.visit(grew.eyeLine) }
        guard await pause(0.9) else { return }

        // The patch first; anywhere newly opened waits until we step back to look.
        if let grew {
            let wasDaily = playerData.lastOutcome?.species == grew && GameSession.shared.isDaily
            if wasDaily { garden.waterEveryone() }
            garden.celebrate(grew)
            SoundManager.shared.playFlowerPlaced()
            HapticsManager.shared.hapticSolve()
        }
        if new.areasOpen == old.areasOpen {
            withAnimation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.5).delay(1.0)) { garden.show(new) }
            return
        }
        withAnimation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.5).delay(1.0)) {
            garden.show(new.with(areasOpen: old.areasOpen))
        }
        // Gone before the new place opened: have it open already when they're back.
        guard await pause(3.4) else { garden.show(new); return }
        camera.showAll()
        HapticsManager.shared.hapticSolve()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 2.2).delay(0.6)) { garden.show(new) }
    }

    /// False if the player left the garden while waiting.
    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }

    private func choose(_ s: HillSpecies) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { chosen = s }
        look(at: s, over: 260)
    }

    /// Brings a flower's face into view above its card. Large text makes a taller card.
    private func look(at s: HillSpecies, over card: CGFloat) {
        camera.visit(s.eyeLine, above: card)
    }

    private func closeCard() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { chosen = nil }
        camera.giveBackRoom()
    }

    private func card(_ s: HillSpecies) -> some View {
        HillCard(species: s, hill: garden.shown, dailySolved: playerData.isDailySolved(), close: closeCard)
            .id(s)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { if abs($0 - 260) > 20 { look(at: s, over: $0) } }
            .padding(.horizontal, 16)
            .frame(maxWidth: 480)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: Controls

    /// These float over the garden, so they stay on one line for as long as they can: first the icon
    /// goes, then the letters stop growing. Touch and hold shows them larger, as on the tab bar.
    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { controlButtons(icon: true) }
            HStack(spacing: 10) { controlButtons(icon: false) }
            HStack(spacing: 10) { controlButtons(icon: false) }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
            VStack(spacing: 8) { controlButtons(icon: false) }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 12)
    }

    @ViewBuilder private func controlButtons(icon: Bool) -> some View {
        Button {
            HapticsManager.shared.hapticDigMark()
            if camera.isFar { camera.visit(playerData.hill.dailySpecies.eyeLine) } else { camera.showAll() }
        } label: {
            // Both names take up room, so the row never shifts when they swap.
            ZStack {
                zoomLabel("Come closer", "plus.magnifyingglass", icon: icon).opacity(camera.isFar ? 1 : 0).accessibilityHidden(!camera.isFar)
                zoomLabel("Whole hill", "mountain.2.fill", icon: icon).opacity(camera.isFar ? 0 : 1).accessibilityHidden(camera.isFar)
            }
        }
        .buttonStyle(.paper(.secondary, wide: false, tight: !icon))
        .accessibilityShowsLargeContentViewer { Label(camera.isFar ? "Come closer" : "Whole hill", systemImage: camera.isFar ? "plus.magnifyingglass" : "mountain.2.fill") }
        Button { showWhosWho = true } label: { Text("Who's who").fixedSize() }
            .buttonStyle(.paper(.secondary, wide: false, tight: !icon, seed: 14))
            .accessibilityShowsLargeContentViewer { Label("Who's who", systemImage: "face.smiling") }
    }

    @ViewBuilder private func zoomLabel(_ text: String, _ symbol: String, icon: Bool) -> some View {
        if icon { Label(text, systemImage: symbol).fixedSize() } else { Text(text).fixedSize() }
    }

    #if DEBUG
    /// Shows states that would take weeks to reach. Never changes the saved garden.
    private var testMenu: some View {
        Menu {
            Button("Everyone in full bloom") { pretend(.finished) }
            Button("A brand new hill") { pretend(HillProgress()) }
            Button("My real garden") { pretending = false; garden.show(playerData.hill) }
            Button(garden.away ? "Come back" : "Been away a week") { garden.setAway(!garden.away) }
            Button("Every hidden visitor") { garden.showsEveryVisitor.toggle() }
            Button("Daily: water everyone") { garden.waterEveryone() }
            Picker("Time of day", selection: $garden.clock) {
                ForEach(HillGarden.Clock.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
        } label: {
            PaperIcon(systemName: "hammer.fill")
        }
        .accessibilityLabel("Test")
    }

    private func pretend(_ h: HillProgress) {
        pretending = true
        withAnimation(.easeInOut(duration: 1.6)) { garden.show(h) }
    }
    #endif
}

private extension HillSpecies {
    /// Where the camera looks to see this flower's face.
    var eyeLine: CGPoint { CGPoint(x: spot.x, y: spot.y - 190 * scale) }
}

// MARK: - The map

/// Where everything sits, in canvas units. Land positions come from tools/build_hill_scene.py.
enum HillMap {
    static let size = CGSize(width: 1536, height: 2540)

    /// Top and height of each exported landscape image.
    static func land(_ a: HillArea) -> (top: CGFloat, height: CGFloat) {
        switch a {
        case .meadow:     return (0, 669)
        case .pond:       return (278, 927)
        case .orchard:    return (949, 1007)
        case .flowerbeds: return (1616, 912)
        }
    }

    /// Where the path enters each area, which is where its colour spreads from.
    static func entrance(_ a: HillArea) -> CGPoint {
        switch a {
        case .flowerbeds: return CGPoint(x: 770, y: 2500)
        case .orchard:    return CGPoint(x: 600, y: 1740)
        case .pond:       return CGPoint(x: 330, y: 1130)
        case .meadow:     return CGPoint(x: 880, y: 470)
        }
    }

    static let catWalk: ClosedRange<CGFloat> = 180...1330
    static let catY: CGFloat = 2462
    /// The rowing boat painted into the pond, which the cat's own boat covers.
    static let boat = CGPoint(x: 1310, y: 868)

    struct Stone: Identifiable { let id: Int; let at: CGPoint; let width: CGFloat; let area: HillArea }

    /// Stepping stones at even strides along the path, smaller towards the top.
    static let stones: [Stone] = {
        let lower: [CGPoint] = [.init(x: 700, y: 2478), .init(x: 790, y: 2300), .init(x: 760, y: 2120), .init(x: 620, y: 1960),
                                .init(x: 560, y: 1800), .init(x: 600, y: 1640), .init(x: 520, y: 1480), .init(x: 480, y: 1320),
                                .init(x: 455, y: 1170), .init(x: 340, y: 1010), .init(x: 200, y: 860), .init(x: 190, y: 700), .init(x: 285, y: 560)]
        let upper: [CGPoint] = [.init(x: 850, y: 372), .init(x: 800, y: 290), .init(x: 755, y: 200)]
        var out: [Stone] = []
        for route in [lower, upper] {
            var due: CGFloat = 0
            for i in 0..<(route.count - 1) {
                let p0 = route[max(i - 1, 0)], p1 = route[i], p2 = route[i + 1], p3 = route[min(i + 2, route.count - 1)]
                var last = p1
                for k in 1...40 {
                    let u = CGFloat(k) / 40
                    func c(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
                        0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u * u * u)
                    }
                    let p = CGPoint(x: c(p0.x, p1.x, p2.x, p3.x), y: c(p0.y, p1.y, p2.y, p3.y))
                    due -= hypot(p.x - last.x, p.y - last.y)
                    last = p
                    if due <= 0 {
                        let w = 62 + 66 * p.y / size.height
                        let area: HillArea = p.y > 1745 ? .flowerbeds : p.y > 1130 ? .orchard : p.y > 420 ? .pond : .meadow
                        out.append(Stone(id: out.count, at: p, width: w, area: area))
                        due = w * 0.74
                    }
                }
            }
        }
        return out
    }()
}

// MARK: - The scene

private struct HillScene: View {
    let garden: HillGarden
    let camera: HillCamera
    let reduceMotion: Bool
    let onChoose: (HillSpecies) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(HillArea.allCases.reversed(), id: \.self) { land($0) }
            ForEach(HillMap.stones) { stone($0) }
            snail
            ForEach(HillSpecies.allCases.sorted { $0.spot.y < $1.spot.y }) { s in
                if garden.shown.isHere(s) { patch(s) } else if garden.shown.newcomer == s { sprout(s) }
            }
            HillVisitorView(garden: garden, reduceMotion: reduceMotion, everyone: garden.showsEveryVisitor)
            HillCatView(garden: garden, reduceMotion: reduceMotion)
        }
        .frame(width: HillMap.size.width, height: HillMap.size.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { p in if camera.isFar { camera.visit(p) } }
    }

    private func land(_ a: HillArea) -> some View {
        let l = HillMap.land(a)
        let from = HillMap.entrance(a)
        let image = Image("hill_land_\(a)").resizable().frame(width: HillMap.size.width, height: l.height)
        return ZStack {
            image.modifier(BarePaper())
            image.mask {
                Circle()
                    .fill(RadialGradient(colors: [.black, .black, .clear], center: .center, startRadius: 0, endRadius: 1750))
                    .frame(width: 3500, height: 3500)
                    .scaleEffect(garden.shown.isOpen(a) ? 1 : 0.0001)
                    .position(x: from.x, y: from.y - l.top)
            }
        }
        .frame(width: HillMap.size.width, height: l.height)
        .offset(y: l.top)
        .accessibilityElement()
        .accessibilityLabel(garden.shown.isOpen(a) ? a.name : "\(a.name), not reached yet")
    }

    private func stone(_ s: HillMap.Stone) -> some View {
        Image("hill_stone").resizable().scaledToFit()
            .frame(width: s.width)
            .scaleEffect(x: s.id.isMultiple(of: 2) ? 1 : -1)
            .rotationEffect(.degrees(Double((s.id * 7) % 9) - 4))
            .shadow(color: .black.opacity(0.28), radius: 3, x: 3, y: 3)
            .opacity(garden.shown.isOpen(s.area) ? 1 : 0.45)
            .position(s.at)
            .accessibilityHidden(true)
    }

    private func patch(_ s: HillSpecies) -> some View {
        HillPatchView(garden: garden, species: s, reduceMotion: reduceMotion)
            .contentShape(Rectangle().inset(by: 60))
            .onTapGesture {
                HapticsManager.shared.hapticDigMark()
                garden.greet(s)
                onChoose(s)
            }
            .accessibilityAddTraits(.isButton)
            .scaleEffect(s.scale, anchor: .bottom)
            .position(x: s.spot.x, y: s.spot.y - HillPatchView.size.height / 2)
            .transition(.scale(scale: 0.01, anchor: UnitPoint(x: s.spot.x / HillMap.size.width, y: s.spot.y / HillMap.size.height)))
    }

    /// Whoever is coming next, still only a sprout.
    private func sprout(_ s: HillSpecies) -> some View {
        Image("hill_sprout").resizable().scaledToFit()
            .frame(width: 96 * s.scale)
            .shadow(color: .black.opacity(0.28), radius: 4, x: 6, y: 4)
            .padding(40)
            .contentShape(Rectangle())
            .onTapGesture { HapticsManager.shared.hapticDigMark(); onChoose(s) }
            .accessibilityElement()
            .accessibilityLabel("A sprout. Someone new is on their way.")
            .accessibilityAddTraits(.isButton)
            .position(x: s.spot.x, y: s.spot.y - 34 * s.scale)
    }

    /// A small secret: a snail climbing the path, one stepping stone a day.
    @ViewBuilder
    private var snail: some View {
        let open = HillMap.stones.filter { garden.shown.isOpen($0.area) }
        let day = Int(Date.now.timeIntervalSinceReferenceDate / 86_400)
        if !open.isEmpty {
            let stone = open[day % open.count]
            Image("hill_snail").resizable().scaledToFit()
                .frame(width: stone.width * 0.62)
                .shadow(color: .black.opacity(0.3), radius: 2, x: 3, y: 2)
                .position(x: stone.at.x, y: stone.at.y - stone.width * 0.22)
                .accessibilityHidden(true)
        }
    }
}

/// The same landscape before any colour has reached it: pale cut card, shadows intact.
private struct BarePaper: ViewModifier {
    func body(content: Content) -> some View {
        content
            .saturation(0.06)
            .contrast(0.66)
            .brightness(0.38)
            .colorMultiply(Color(red: 1.0, green: 0.93, blue: 0.82))
    }
}

// MARK: - Camera

/// Zooming and panning use a real scroll view, so pinch, momentum and edges feel native.
@Observable
final class HillCamera {
    fileprivate(set) var isFar = true
    @ObservationIgnored fileprivate weak var scroll: HillScrollView?

    func showAll() { scroll?.cardRoom = 0; scroll?.setZoomScale(scroll?.minimumZoomScale ?? 1, animated: !UIAccessibility.isReduceMotionEnabled) }

    /// Move in on a point of the hill, in canvas units.
    /// `room` keeps that much of the bottom clear, for a card.
    func visit(_ p: CGPoint, room: CGFloat = 0) { scroll?.cardRoom = room; scroll?.visit(p) }

    /// Puts a face just above a card of this height, leaving sight of the patch around it.
    func visit(_ face: CGPoint, above card: CGFloat) {
        guard let scroll else { return }
        let eye = max(scroll.margins.top + 40, scroll.bounds.height - card - 95 - 155)
        visit(CGPoint(x: face.x, y: face.y + (scroll.bounds.height / 2 - eye) / scroll.closeUp), room: card)
    }

    func giveBackRoom() {
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.3) { self.scroll?.cardRoom = 0 }
    }
}

/// The scene is laid out at its closest zoom and only ever scaled down, which keeps it sharp.
final class HillScrollView: UIScrollView {
    var margins = UIEdgeInsets.zero { didSet { if margins != oldValue { fitted = .zero; setNeedsLayout() } } }
    var cardRoom: CGFloat = 0 { didSet { if cardRoom != oldValue { centre() } } }
    private var fitted = CGSize.zero
    /// Points per canvas unit when up close.
    fileprivate var closeUp: CGFloat { min(bounds.width / 402, 1.8) * 0.56 }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0 else { return }
        if bounds.size != fitted {
            fitted = bounds.size
            let room = CGSize(width: bounds.width - 24, height: bounds.height - margins.top - margins.bottom)
            minimumZoomScale = min(room.width / HillMap.size.width, room.height / HillMap.size.height)
            maximumZoomScale = 1
            zoomScale = minimumZoomScale
        }
        centre()
    }

    /// Centres the hill when it is smaller than the screen; otherwise leaves room for sky and buttons.
    func centre() {
        let side = max((bounds.width - contentSize.width) / 2, 0)
        let spare = max(bounds.height - margins.top - margins.bottom - contentSize.height, 0)
        let inset = UIEdgeInsets(top: margins.top + spare / 2, left: side, bottom: margins.bottom + max(spare / 2, cardRoom), right: side)
        if contentInset != inset { contentInset = inset }
    }

    func visit(_ p: CGPoint) {
        let s = closeUp
        let size = CGSize(width: bounds.width / s, height: bounds.height / s)
        zoom(to: CGRect(x: p.x - size.width / 2, y: p.y - size.height / 2, width: size.width, height: size.height),
             animated: !UIAccessibility.isReduceMotionEnabled)
    }
}

/// Deliberately not generic: a generic coordinator crashes the Swift optimiser in Release builds.
private struct HillScroll: UIViewRepresentable {
    let camera: HillCamera
    let topInset: CGFloat, bottomInset: CGFloat
    let content: HillScene

    final class Coordinator: NSObject, UIScrollViewDelegate {
        let camera: HillCamera
        let host: UIHostingController<HillScene>
        init(camera: HillCamera, content: HillScene) {
            self.camera = camera
            host = UIHostingController(rootView: content)
        }
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { host.view }
        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            (scrollView as? HillScrollView)?.centre()
            let far = scrollView.zoomScale < scrollView.minimumZoomScale * 1.35
            if far != camera.isFar { DispatchQueue.main.async { self.camera.isFar = far } }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(camera: camera, content: content) }

    func makeUIView(context: Context) -> HillScrollView {
        let v = HillScrollView()
        let hosted = context.coordinator.host.view!
        context.coordinator.host.safeAreaRegions = []
        hosted.backgroundColor = .clear
        hosted.frame = CGRect(origin: .zero, size: HillMap.size)
        v.addSubview(hosted)
        v.contentSize = HillMap.size
        v.contentInsetAdjustmentBehavior = .never
        v.showsVerticalScrollIndicator = false
        v.showsHorizontalScrollIndicator = false
        v.backgroundColor = .clear
        v.decelerationRate = .normal
        v.delegate = context.coordinator
        camera.scroll = v
        return v
    }

    func updateUIView(_ v: HillScrollView, context: Context) {
        context.coordinator.host.rootView = content
        v.margins = UIEdgeInsets(top: topInset, left: 0, bottom: bottomInset, right: 0)
    }
}

// MARK: - Wall and light

/// The ad's sunlit wall, with a paper sun or moon and clouds hung on threads.
private struct HillWall: View {
    let garden: HillGarden

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { ctx in
            let night = garden.isNight(at: ctx.date)
            GeometryReader { g in
                ZStack {
                    PaperWall(leafShadow: false)
                    Group {
                        if night {
                            Image(systemName: "moon.fill").font(.system(size: 46)).foregroundStyle(Color(red: 0.98, green: 0.95, blue: 0.84))
                        } else {
                            Image("hill_sun").resizable().scaledToFit().frame(width: 74)
                        }
                    }
                    .modifier(Hung(x: g.size.width * 0.17, y: 112))
                    Image("hill_cloud").resizable().scaledToFit().frame(width: 58).modifier(Hung(x: g.size.width * 0.70, y: 84))
                    Image("hill_cloud").resizable().scaledToFit().frame(width: 72).modifier(Hung(x: g.size.width * 0.88, y: 128))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private struct Hung: ViewModifier {
        let x: CGFloat, y: CGFloat
        func body(content: Content) -> some View {
            ZStack {
                Rectangle().fill(Color.white.opacity(0.75)).frame(width: 1, height: y).position(x: x, y: y / 2)
                content.shadow(color: .black.opacity(0.22), radius: 5, x: 8, y: 7).position(x: x, y: y)
            }
        }
    }
}

/// One light over everything: drifting leaf shadows by day, a blue wash by night.
private struct HillLight: View {
    let garden: HillGarden
    let reduceMotion: Bool

    var body: some View {
        TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let night = garden.isNight(at: ctx.date)
            let sky = SkyModel(date: ctx.date)
            GeometryReader { g in
                ZStack(alignment: .topLeading) {
                    Image("hill_leaf_shadow")
                        .resizable().scaledToFill()
                        .frame(width: g.size.width * 1.1, height: g.size.height * 0.95, alignment: .topLeading)
                        .rotationEffect(.degrees(reduceMotion ? 0 : sin(t * 0.5) * 1.1), anchor: .topLeading)
                        .offset(x: -20, y: -20)
                        .blendMode(.multiply)
                        .opacity(night ? 0 : 0.30)
                    if night {
                        Color(red: 0.46, green: 0.52, blue: 0.86).blendMode(.multiply).opacity(0.62)
                    } else if garden.clock == .auto {
                        sky.gradeColor.blendMode(.multiply).opacity(sky.gradeOpacity)
                    }
                }
                .animation(.easeInOut(duration: 0.8), value: night)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    HillsideView(playerData: .shared)
}
