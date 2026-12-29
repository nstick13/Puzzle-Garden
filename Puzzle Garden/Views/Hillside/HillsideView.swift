import SwiftUI

// MARK: - v3 garden: one paper hill, seen from the front (V3.md)
//
// A single fixed scene. Four landscapes are stacked in one canvas; zooming moves you closer
// to the same picture and never rearranges it. Places you haven't reached are the same art as
// bare paper, and colour spreads across them when you arrive.

struct HillsideView: View {
    @State private var garden = HillGarden()
    @State private var camera = HillCamera()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                PaperWall(garden: garden)
                HillScroll(camera: camera, topInset: proxy.safeAreaInsets.top + 66,
                           bottomInset: proxy.safeAreaInsets.bottom + 68,
                           content: HillScene(garden: garden, camera: camera, reduceMotion: reduceMotion))
                HillLight(garden: garden, reduceMotion: reduceMotion)
                    .allowsHitTesting(false)
            }
            .ignoresSafeArea()
            .overlay(alignment: .bottom) { controls.padding(.bottom, 12) }
        }
    }

    // MARK: Controls

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                HapticsManager.shared.hapticDigMark()
                if camera.isFar { camera.visit(CGPoint(x: HillMap.spot(.marigold).x, y: HillMap.spot(.marigold).y - 160)) }
                else { camera.showAll() }
            } label: {
                pill(Label(camera.isFar ? "Come closer" : "Whole hill",
                           systemImage: camera.isFar ? "plus.magnifyingglass" : "mountain.2.fill"))
            }
            .buttonStyle(.plain)
            testMenu
        }
    }

    private func pill(_ label: some View) -> some View {
        label
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .foregroundStyle(Garden.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Capsule().fill(Garden.cream).shadow(color: .black.opacity(0.22), radius: 4, x: 2, y: 3))
    }

    /// Prototype-only stand-ins for things the game will do by itself.
    private var testMenu: some View {
        Menu {
            Section("Win a puzzle for") {
                ForEach(HillSpecies.allCases) { s in
                    Button(s.name) { win(for: s) }.disabled(garden.patch(s).blooms >= HillPatch.fullSize)
                }
            }
            Button("Reach the next area") { reachNext() }.disabled(garden.areasReached == HillArea.allCases.count)
            Button(garden.away ? "Come back" : "Been away a week") { garden.setAway(!garden.away) }
            Picker("Time of day", selection: $garden.clock) {
                ForEach(HillGarden.Clock.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            Button("Start over", role: .destructive) { garden.startOver() }
        } label: {
            pill(Text("Test"))
        }
    }

    private func win(for s: HillSpecies) {
        garden.win(for: s)
        SoundManager.shared.playFlowerPlaced()
        HapticsManager.shared.hapticSolve()
    }

    private func reachNext() {
        camera.showAll()
        HapticsManager.shared.hapticSolve()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 2.2).delay(0.5)) { garden.reachNextArea() }
    }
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

    static func spot(_ s: HillSpecies) -> CGPoint {
        switch s {
        case .marigold: return CGPoint(x: 365, y: 2425)
        case .tulip:    return CGPoint(x: 1170, y: 2440)
        case .daisy:    return CGPoint(x: 1150, y: 2110)
        }
    }

    static let catWalk: ClosedRange<CGFloat> = 180...1330
    static let catY: CGFloat = 2462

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

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(HillArea.allCases.reversed(), id: \.self) { land($0) }
            ForEach(HillMap.stones) { stone($0) }
            ForEach(HillSpecies.allCases.sorted { HillMap.spot($0).y < HillMap.spot($1).y }) { patch($0) }
            HillCatView(garden: garden, walk: HillMap.catWalk, y: HillMap.catY, reduceMotion: reduceMotion)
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
                    .scaleEffect(garden.isReached(a) ? 1 : 0.0001)
                    .position(x: from.x, y: from.y - l.top)
            }
        }
        .frame(width: HillMap.size.width, height: l.height)
        .offset(y: l.top)
        .accessibilityElement()
        .accessibilityLabel(garden.isReached(a) ? a.name : "\(a.name), not reached yet")
    }

    private func stone(_ s: HillMap.Stone) -> some View {
        Image("hill_stone").resizable().scaledToFit()
            .frame(width: s.width)
            .scaleEffect(x: s.id.isMultiple(of: 2) ? 1 : -1)
            .rotationEffect(.degrees(Double((s.id * 7) % 9) - 4))
            .shadow(color: .black.opacity(0.28), radius: 3, x: 3, y: 3)
            .opacity(garden.isReached(s.area) ? 1 : 0.45)
            .position(s.at)
            .accessibilityHidden(true)
    }

    private func patch(_ s: HillSpecies) -> some View {
        let at = HillMap.spot(s)
        return HillPatchView(garden: garden, species: s, x: at.x, catWalk: HillMap.catWalk, reduceMotion: reduceMotion)
            .contentShape(Rectangle().inset(by: 60))
            .onTapGesture {
                HapticsManager.shared.hapticDigMark()
                if camera.isFar { camera.visit(CGPoint(x: at.x, y: at.y - 160)) }
                garden.greet(s)
            }
            .accessibilityAddTraits(.isButton)
            .position(x: at.x, y: at.y - HillPatchView.size.height / 2)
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

    func showAll() { scroll?.setZoomScale(scroll?.minimumZoomScale ?? 1, animated: !UIAccessibility.isReduceMotionEnabled) }

    /// Move in on a point of the hill, in canvas units.
    func visit(_ p: CGPoint) { scroll?.visit(p) }
}

/// The scene is laid out at its closest zoom and only ever scaled down, which keeps it sharp.
final class HillScrollView: UIScrollView {
    var margins = UIEdgeInsets.zero { didSet { if margins != oldValue { fitted = .zero; setNeedsLayout() } } }
    private var fitted = CGSize.zero
    /// Points per canvas unit when up close.
    private var closeUp: CGFloat { min(bounds.width / 402, 1.8) * 0.56 }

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
        let inset = UIEdgeInsets(top: margins.top + spare / 2, left: side, bottom: margins.bottom + spare / 2, right: side)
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
private struct PaperWall: View {
    let garden: HillGarden

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { ctx in
            let night = garden.isNight(at: ctx.date)
            GeometryReader { g in
                ZStack {
                    LinearGradient(colors: [Color(red: 0.98, green: 0.83, blue: 0.70), Color(red: 0.95, green: 0.75, blue: 0.61)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Rectangle().fill(ImagePaint(image: Image("hill_paper"), scale: 0.5)).blendMode(.softLight)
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
    HillsideView()
}
