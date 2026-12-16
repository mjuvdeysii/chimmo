import SwiftUI

enum FieldGuideTopic: String, CaseIterable, Identifiable {
    case meadow, atlas, rail, reef, house, lake, sound, score

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meadow: String(localized: "wind_title", defaultValue: "远汀")
        case .atlas: String(localized: "stage_atlas", defaultValue: "星轨")
        case .rail: String(localized: "stage_rail", defaultValue: "行旅")
        case .reef: String(localized: "stage_reef", defaultValue: "潮汐")
        case .house: String(localized: "suite_house", defaultValue: "和声花房")
        case .lake: String(localized: "suite_lake", defaultValue: "湖上合奏")
        case .sound: String(localized: "guide_sound", defaultValue: "自然声")
        case .score: String(localized: "guide_score", defaultValue: "编曲")
        }
    }

    var cue: String {
        switch self {
        case .meadow: String(localized: "guide_meadow_cue", defaultValue: "慢慢横划近岸水面，奏出几个音再松手")
        case .atlas: String(localized: "guide_atlas_cue", defaultValue: "点亮星换花音，连划几颗编成一串")
        case .rail: String(localized: "guide_rail_cue", defaultValue: "点车站换节拍，沿通车的轨道拨风铃")
        case .reef: String(localized: "guide_reef_cue", defaultValue: "把一只水母拖到另一只上，松手对唱")
        case .house: String(localized: "guide_house_cue", defaultValue: "上下拖动开合花瓣，点花换和弦")
        case .lake: String(localized: "guide_lake_cue", defaultValue: "上下推灯调音量，轻点静音或恢复")
        case .sound: String(localized: "guide_sound_cue", defaultValue: "拖动声纹改变方位，向上推远")
        case .score: String(localized: "guide_score_cue", defaultValue: "把「旋律」拖到「对唱」，听它接过乐句")
        }
    }

    fileprivate var firstSteps: String {
        switch self {
        case .meadow: String(localized: "guide_meadow_firststeps", defaultValue: "在小舟两侧慢慢向右划出几个音，松手听回应。靠近芦苇再划一遍，听低八度的旋律。轻点水面藏起控件，再点就回来。")
        case .atlas: String(localized: "guide_atlas_firststeps", defaultValue: "星图已经连好时，点亮星可以在原音、上行琶音和低声回响之间切换。合奏时划过一串星，每颗都换一次。")
        case .rail: String(localized: "guide_rail_firststeps", defaultValue: "路接通后，反复点车站之间的轨道，依次听高音、低音和三连音，再点还原。点车站换节拍。合奏时沿路划过几处，一起改写。")
        case .reef: String(localized: "guide_reef_firststeps", defaultValue: "在空处点出水母，最多八只。上下拖动调音高，左右拖动改变每轮的拍数。轻点已有的水母，让它晚四分之一拍入场。")
        case .house: String(localized: "guide_house_firststeps", defaultValue: "四朵花依次对应四个小节。点一朵换和弦，向上拖让花瓣舒展，向下拖让它合拢。播放时试试只改最后一朵。")
        case .lake: String(localized: "guide_lake_firststeps", defaultValue: "四盏灯分别控制旋律、节奏、对唱与和声。推高一盏灯，听它靠近。轻点让它静音，再点让它回来。")
        case .sound: String(localized: "guide_sound_firststeps", defaultValue: "点声音名称开启，再点关闭。长按可选「只听这一种」。点音量条左侧的名称，选好要调的声音，再拖动滑块。")
        case .score: String(localized: "guide_score_firststeps", defaultValue: "在远汀点顶部「合奏」，点下方声部切景。把「旋律」拖到「对唱」，听水母接过乐句。沿原方向再拖一次，回答的高低走势翻转，第三次解开。")
        }
    }

    fileprivate var further: String {
        switch self {
        case .meadow: String(localized: "guide_meadow_further", defaultValue: "出现「对岸」时，点一下接上回答，再点还原。也可在曲库截取乐句，把天空中的光迹拖向星轨、行旅或潮汐，听它变成合奏。")
        case .atlas: String(localized: "guide_atlas_further", defaultValue: "合奏时切到星轨，从菜单打开独奏手稿。从金环出发，沿银线点按或滑向下一颗星。星星可以重访，每条线只走一次。")
        case .rail: String(localized: "guide_rail_further", defaultValue: "合奏时切到行旅，从菜单打开独奏手稿。点浅色转盘顺时针转轨，让列车经过所有绿站，驶向钟楼。")
        case .reef: String(localized: "guide_reef_further", defaultValue: "把一只拖到另一只身上松手，它们会隔半拍对唱。沿原方向再拖一次，回答会反向走，第三次解开。")
        case .house: String(localized: "guide_house_further", defaultValue: "把一朵花拖到另一朵上，和弦与开合程度一起交换。点「轮转」，让第二朵领头，原来的第一朵移到结尾。")
        case .lake: String(localized: "guide_lake_further", defaultValue: "把一盏灯拖到另一盏上，让两个声部交替领奏。想自己写强弱，点「记起伏」，随乐声上下拖灯，再点「收笔」。")
        case .sound: String(localized: "guide_sound_further", defaultValue: "先把声纹向上推远。点「画路」，从声纹起笔，画线让它往返，画圈让它环行。点亮路上的珠子，声音经过时会回应。")
        case .score: String(localized: "guide_score_further", defaultValue: "每段四小节，连线各自保留。点「谱成一曲」展开五段。点谱线跳到另一段，用乐段菜单调整顺序或循环这一段。")
        }
    }

    fileprivate var recovery: String {
        switch self {
        case .meadow: String(localized: "guide_meadow_recovery", defaultValue: "点曲名进曲库，点心形收藏或取消。想回到刚才的演奏，到菜单里找「刚才的即兴」。")
        case .atlas: String(localized: "guide_atlas_recovery", defaultValue: "在合奏里点撤销，整次划过的星都会还原。独奏时走进死路，撤一步回到上颗星，试试另一条银线。")
        case .rail: String(localized: "guide_rail_recovery", defaultValue: "想知道哪里没接通，在独奏手稿里发车，看红灯停在哪里。点撤销，让刚转过的轨道回到原位。")
        case .reef: String(localized: "guide_reef_recovery", defaultValue: "把水母拖到左、右边缘，松手移除。松手前往里拖就能留住它。已经移除时，点撤销把它带回来。")
        case .house: String(localized: "guide_house_recovery", defaultValue: "交换前想改变主意，把手指拖回原来的花再松开。已经换好时，点撤销即可还原。")
        case .lake: String(localized: "guide_lake_recovery", defaultValue: "交接时拖回原灯再松手可取消。收笔后普通上下拖动会把这盏灯改回固定音量，点撤销可找回原来的起伏。")
        case .sound: String(localized: "guide_sound_recovery", defaultValue: "点撤销找回上一次移动前的位置。想让声音按时停下，点顶部「定时」，在「定时停止」下选时长。点「关闭定时」可取消。")
        case .score: String(localized: "guide_score_recovery", defaultValue: "点「留存」，再点「收进本机手记」。想续写，从菜单的「留影、足迹与偏好」中打开这张留影。改错时点撤销即可退回上一步。")
        }
    }

    fileprivate var exercise: String {
        switch self {
        case .meadow: String(localized: "guide_meadow_exercise", defaultValue: "从左向右划，看看音符如何升高")
        case .atlas: String(localized: "guide_atlas_exercise", defaultValue: "从金环出发，沿线逐颗点亮星星")
        case .rail: String(localized: "guide_rail_exercise", defaultValue: "点中间的转盘接通两段轨道")
        case .reef: String(localized: "guide_reef_exercise", defaultValue: "把左边的水母拖到右边那只上")
        case .house: String(localized: "guide_house_exercise", defaultValue: "把左边的花拖给右边，交换花色")
        case .lake: String(localized: "guide_lake_exercise", defaultValue: "把左边的灯拖到右边，交出领奏")
        case .sound: String(localized: "guide_sound_exercise", defaultValue: "左右拖动声纹，试试不同方位")
        case .score: String(localized: "guide_score_exercise", defaultValue: "把左边的声部拖到右边，连起应答")
        }
    }

    fileprivate var result: String {
        switch self {
        case .meadow: String(localized: "guide_meadow_result", defaultValue: "向左划回去，音符会跟着落下")
        case .atlas: String(localized: "guide_atlas_result", defaultValue: "星线已点亮，点金环再来一遍")
        case .rail: String(localized: "guide_rail_result", defaultValue: "路通了，继续点可以转回原位")
        case .reef: String(localized: "guide_reef_result", defaultValue: "隔半拍回应，再拖一次反唱")
        case .house: String(localized: "guide_house_result", defaultValue: "两朵花交换了和弦，再拖一次还原")
        case .lake: String(localized: "guide_lake_result", defaultValue: "两盏灯轮流领奏，再拖一次重练")
        case .sound: String(localized: "guide_sound_result", defaultValue: "声音跟着手指移动，试着换一边")
        case .score: String(localized: "guide_score_result", defaultValue: "已连起应答，再拖一次翻转旋律")
        }
    }
}

private enum GuideInk {
    static let page = Color(red: 0.032, green: 0.085, blue: 0.104)
    static let mint = Color(red: 0.63, green: 0.93, blue: 0.84)
    static let pearl = Color(red: 0.97, green: 0.96, blue: 0.90)
    static let gilt = Color(red: 1, green: 0.81, blue: 0.51)
}

/// A second, silent surface. Nothing on this page owns a performance,
/// a transport or a journal. It can be opened while a piece is playing.
struct FieldGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var topic: FieldGuideTopic

    init(topic: FieldGuideTopic) { _topic = State(initialValue: topic) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "book.pages")
                    .foregroundStyle(GuideInk.gilt).accessibilityHidden(true)
                Text(String(localized: "stage_info", defaultValue: "演奏指引"))
                    .font(.system(.headline, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if !type.isAccessibilitySize {
                    Text(topic.title)
                        .font(.system(.subheadline, design: .serif, weight: .medium))
                        .foregroundStyle(GuideInk.mint).accessibilityHidden(true)
                }
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(String(localized: "stage_close", defaultValue: "关闭"))
            }
            .padding(.leading, 22).padding(.trailing, 10).padding(.top, 8)
            topics
            Rectangle().fill(GuideInk.mint.opacity(0.15)).frame(height: 1)
            GeometryReader { geo in
                let wide = geo.size.width >= 640 && !type.isAccessibilitySize
                ScrollView {
                    if wide {
                        HStack(alignment: .top, spacing: 30) {
                            GuidePractice(topic: topic).frame(width: min(338, geo.size.width * 0.38))
                            instructions
                        }
                        .padding(.horizontal, 26)
                    } else {
                        VStack(alignment: .leading, spacing: 22) {
                            GuidePractice(topic: topic)
                            instructions
                        }
                        .frame(maxWidth: 490).padding(.horizontal, 22)
                        .frame(maxWidth: .infinity)
                    }
                }
                .contentMargins(.vertical, 18, for: .scrollContent)
                .id(topic)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(GuideInk.pearl)
        .background(GuideInk.page.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .accessibilityAction(.escape) { dismiss() }
    }

    private var topics: some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(FieldGuideTopic.allCases) { item in
                        let selected = item == topic
                        Button { topic = item } label: {
                            Text(item.title)
                                .font(.system(.subheadline, design: .serif, weight: selected ? .semibold : .regular))
                                .foregroundStyle(selected ? GuideInk.mint : GuideInk.pearl.opacity(0.8))
                                .padding(.horizontal, 3).padding(.vertical, 8)
                                .fixedSize().frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                                .overlay(alignment: .bottom) {
                                    if selected {
                                        Capsule().fill(GuideInk.mint).frame(height: 2)
                                    }
                                }
                        }
                        .id(item)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 18)
            }
            .defaultScrollAnchor((topic == .sound || topic == .score || topic == .lake) ? .trailing : .leading,
                                 for: .initialOffset)
            .onAppear { scroll.scrollTo(topic, anchor: .center) }
            .onChange(of: topic) { _, current in
                withAnimation(still ? nil : .easeOut(duration: 0.22)) {
                    scroll.scrollTo(current, anchor: .center)
                }
            }
        }
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 22) {
            if topic == .score { section(String(localized: "guide_phrases", defaultValue: "手绘与选段"), String(localized: "guide_editing", defaultValue: "从菜单进入「自由手绘」，画得越高，音越高。要选段，先回远汀，打开曲库点「截取乐句」。在音符上横划选段，点回转箭头恢复整句。")) }
            section(String(localized: "guide_start", defaultValue: "从这里开始"), topic.firstSteps)
            section(String(localized: "guide_further", defaultValue: "再试一步"), topic.further)
            section(String(localized: "guide_back", defaultValue: "调整与找回"), topic.recovery)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 20)
    }

    private func section(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(.subheadline, design: .serif, weight: .semibold))
                .foregroundStyle(GuideInk.mint).accessibilityAddTraits(.isHeader)
            Text(body).font(.body).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct GuidePractice: View {
    let topic: FieldGuideTopic
    @State private var step = 0
    @State private var position: CGFloat?
    @GestureState private var drag: CGFloat?
    @State private var star = 0

    private var prompt: String {
        if step == 2 { return String(localized: "guide_invert", defaultValue: "回答已反向，再拖一次解开") }
        return step == 0 ? topic.exercise : topic.result
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(String(localized: "guide_demo", defaultValue: "无声练习，不改动作品"))
                    .font(.footnote)
                    .foregroundStyle(GuideInk.pearl.opacity(0.77))
                Spacer(minLength: 4)
                Button {
                    step = 0
                    star = 0
                    position = nil
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(String(localized: "guide_reset", defaultValue: "重置练习"))
                .disabled(step == 0 && position == nil)
            }
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                Canvas { context, size in
                    let art = PracticePlate(topic: topic, step: step, position: drag ?? position, width: size.width)
                    art.draw(into: &context)
                }
                .background {
                    RadialGradient(colors: [GuideInk.mint.opacity(0.12), .clear],
                                   center: .center, startRadius: 1, endRadius: width * 0.52)
                        .mask(LinearGradient(colors: [.clear, .white, .white, .clear],
                                             startPoint: .top, endPoint: .bottom))
                }
                .contentShape(Rectangle())
                .simultaneousGesture(DragGesture(minimumDistance: 12)
                    .updating($drag) { value, state, _ in
                        if topic != .atlas && accepts(value, width: width) {
                            state = min(0.85, max(0.15, value.location.x / width))
                        }
                    }
                    .onChanged { value in
                        guard topic == .atlas, accepts(value, width: width) else { return }
                        trace(value.location, width: width)
                    }
                    .onEnded { value in
                        guard accepts(value, width: width),
                              (0...geo.size.height).contains(value.location.y) else { return }
                        let x = min(0.85, max(0.15, value.location.x / width))
                        switch topic {
                        case .sound, .meadow:
                            position = x
                            step = 1
                        case .atlas:
                            trace(value.location, width: width)
                        case .rail: break
                        default:
                            if near(value.location, x: width * 0.78) { advance() }
                        }
                    })
                .onTapGesture(coordinateSpace: .local) { point in
                    if topic == .rail && hypot(point.x - width / 2, point.y - 60) <= 40 { advance() }
                    if topic == .atlas { trace(point, width: width) }
                }
            }
            .frame(height: 122)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(topic.title)
            .accessibilityValue(prompt)
            .accessibilityHint(String(localized: "guide_practice", defaultValue: "试演下一步"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { advance() }
            Text(prompt)
                .font(.system(.callout, design: .serif, weight: .medium))
                .foregroundStyle(GuideInk.gilt).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6).accessibilityHidden(true)
        }
    }

    private func accepts(_ value: DragGesture.Value, width: CGFloat) -> Bool {
        guard topic != .rail else { return false }
        let dx = value.translation.width, dy = value.translation.height
        if topic == .atlas { return dx > abs(dy) * 0.65 }
        guard abs(dx) >= abs(dy) else { return false }
        if topic == .meadow || topic == .sound { return true }
        return dx > 0 && near(value.startLocation, x: width * 0.22)
    }

    private func near(_ point: CGPoint, x: CGFloat) -> Bool {
        abs(point.x - x) <= 42 && abs(point.y - 60) <= 46
    }

    private func trace(_ point: CGPoint, width: CGFloat) {
        let next = star == 4 ? 0 : star + 1
        let target = PracticePlate.starPoint(next, width: width)
        if hypot(target.x - point.x, target.y - point.y) <= 25 { advance() }
    }

    private func advance() {
        switch topic {
        case .meadow, .sound:
            position = (position ?? 0.2) < 0.5 ? 0.8 : 0.2
            step = 1
        case .atlas:
            star = (star + 1) % 5
            position = star == 0 ? nil : PracticePlate.starPoint(star, width: 1).x
            step = star == 4 ? 1 : 0
        case .reef, .score: step = (step + 1) % 3
        default: step = 1 - step
        }
    }
}

/// The diagrams use the same left-to-right order as the instruments.
/// Coordinates stay in points, so thin strokes survive every aspect ratio.
private struct PracticePlate {
    let topic: FieldGuideTopic
    let step: Int
    let position: CGFloat?
    let width: CGFloat
    private let green = GuideInk.mint
    private let gold = GuideInk.gilt
    private let white = GuideInk.pearl
    private let sky = Color(red: 0.54, green: 0.79, blue: 1)
    private let coral = Color(red: 1, green: 0.63, blue: 0.47)

    static func starPoint(_ index: Int, width: CGFloat) -> CGPoint {
        CGPoint(x: width * (0.15 + 0.175 * CGFloat(index)), y: CGFloat([66, 30, 76, 43, 57][index]))
    }

    func draw(into ink: inout GraphicsContext) {
        let middle = width / 2
        let left = width * 0.22
        let right = width - left
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                  _ color: Color, fill: Double = 0.14, stroke: CGFloat = 1) {
            let path = Path(ellipseIn: CGRect(x: x - w, y: y - h, width: w * 2, height: h * 2))
            ink.fill(path, with: .color(color.opacity(fill)))
            if stroke > 0 { ink.stroke(path, with: .color(color), lineWidth: stroke) }
        }
        func line(_ points: [CGPoint], _ color: Color, _ weight: CGFloat = 1) {
            guard let first = points.first else { return }
            var p = Path()
            p.move(to: first)
            for point in points.dropFirst() { p.addLine(to: point) }
            ink.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
        }
        func point(_ x: CGFloat, _ y: CGFloat, _ color: Color) {
            oval(x, y, 13, 13, color, fill: 0.08, stroke: 0)
            oval(x, y, 6, 6, color, fill: 0.22, stroke: 0)
            oval(x, y, 2.5, 2.5, color, fill: 1, stroke: 0)
        }
        func water(_ y: CGFloat) {
            for i in 0..<4 {
                let dy = y + CGFloat(i) * 5
                let edge = width * (0.06 + 0.026 * CGFloat(i))
                var p = Path()
                p.move(to: CGPoint(x: edge, y: dy))
                p.addCurve(to: CGPoint(x: width - edge, y: dy),
                           control1: CGPoint(x: width * 0.36, y: dy - 7),
                           control2: CGPoint(x: width * 0.64, y: dy + 7))
                ink.stroke(p, with: .color(green.opacity(0.32 - Double(i) * 0.064)), lineWidth: 0.75)
            }
        }
        func bloom(_ x: CGFloat, _ color: Color, _ count: Int) {
            var stem = Path()
            stem.move(to: CGPoint(x: x, y: 60))
            stem.addQuadCurve(to: CGPoint(x: x + 4, y: 109), control: CGPoint(x: x - 10, y: 97))
            ink.stroke(stem, with: .color(green.opacity(0.68)), lineWidth: 1.1)
            for i in 0..<count {
                let angle = .pi * 2 * CGFloat(i) / CGFloat(count)
                var brush = ink
                brush.translateBy(x: x, y: 59)
                brush.rotate(by: .radians(angle))
                let petal = Path(ellipseIn: CGRect(x: -8, y: -31, width: 16, height: 27))
                brush.fill(petal, with: .linearGradient(Gradient(colors: [color.opacity(0.22), color.opacity(0.65)]),
                                                       startPoint: CGPoint(x: 0, y: -30), endPoint: .zero))
                brush.stroke(petal, with: .color(color.opacity(0.86)), lineWidth: 0.9)
            }
            point(x, 59, gold)
            oval(x, 59, 7, 7, white)
        }
        func jelly(_ x: CGFloat, _ color: Color) {
            var hood = Path()
            hood.move(to: CGPoint(x: x - 24, y: 61))
            hood.addCurve(to: CGPoint(x: x + 24, y: 61),
                          control1: CGPoint(x: x - 23, y: 19),
                          control2: CGPoint(x: x + 23, y: 19))
            hood.addQuadCurve(to: CGPoint(x: x - 24, y: 61), control: CGPoint(x: x, y: 70))
            let gradient = Gradient(colors: [color.opacity(0.76), color.opacity(0.08)])
            ink.fill(hood, with: .linearGradient(gradient, startPoint: CGPoint(x: x, y: 26),
                                                endPoint: CGPoint(x: x, y: 64)))
            ink.stroke(hood, with: .color(color), lineWidth: 1.2)
            for i in -2...2 {
                let u = x + CGFloat(i) * 7
                let end = 104 - CGFloat(abs(i)) * 8
                var strand = Path()
                strand.move(to: CGPoint(x: u, y: 62))
                strand.addCurve(to: CGPoint(x: u - 4, y: end),
                                control1: CGPoint(x: u - 15, y: 68), control2: CGPoint(x: u + 12, y: end - 6))
                ink.stroke(strand, with: .color(color.opacity(0.6)), lineWidth: 0.9)
            }
            oval(x, 61, 23.5, 4.5, color)
            point(x, 49, white)
        }
        func lamp(_ x: CGFloat, _ y: CGFloat, _ color: Color) {
            line([CGPoint(x: x, y: 5), CGPoint(x: x, y: y - 23)], gold.opacity(0.55))
            line([CGPoint(x: x, y: y + 22), CGPoint(x: x, y: y + 33)], gold)
            oval(x, y, 19, 24, color, fill: 0.3, stroke: 1.25)
            oval(x, y, 9, 24, color.opacity(0.76))
            for v: CGFloat in [-22, 22] {
                line([CGPoint(x: x - 10, y: y + v), CGPoint(x: x + 10, y: y + v)], gold, 2.4)
            }
            point(x, y, white)
        }
        func bridge() {
            let contrary = step == 2
            let end = position.map { min(right, max(left, width * $0)) } ?? right
            let color = step == 0 && position == nil ? white.opacity(0.65) : gold
            let y: CGFloat = contrary ? 84 : 35
            let top: CGFloat = contrary ? 113 : 6
            let ax = left + 24, bx = max(ax, end - 24)
            let cx = (ax + bx) / 2
            let cy = (y + top) / 2
            var arc = Path()
            arc.move(to: CGPoint(x: ax, y: y))
            arc.addQuadCurve(to: CGPoint(x: bx, y: y), control: CGPoint(x: cx, y: top))
            let style = StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: step == 1 ? [] : [2.4, 4])
            ink.stroke(arc, with: .color(color), style: style)
            line([CGPoint(x: cx - 5, y: cy - 4), CGPoint(x: cx + 1, y: cy),
                  CGPoint(x: cx - 5, y: cy + 4)], color, 1.8)
            if position != nil { point(end, 58, gold) }
        }

        switch topic {
        case .meadow, .atlas:
            let count = topic == .atlas ? 5 : 8
            let t = position ?? (step == 1 ? 0.85 : 0.15)
            let last = Int(((t - 0.15) * CGFloat(count - 1) / 0.7).rounded())
            var prior: CGPoint?
            for i in 0..<count {
                let u = CGFloat(i) / CGFloat(count - 1)
                let here = topic == .atlas ? Self.starPoint(i, width: width)
                    : CGPoint(x: width * (0.15 + u * 0.70), y: 78 - 55 * u)
                let x = here.x, y = here.y
                let color = i <= last ? gold : green.opacity(0.64)
                if let prior { line([prior, here], color.opacity(0.72)) }
                prior = here
                if topic == .meadow { oval(x, 97, 8, 2, color.opacity(0.65)) }
                if i == 0 && topic == .atlas { oval(x, y, 14, 14, gold, fill: 0.08, stroke: 1.4) }
                if i <= last { point(x, y, color) }
                else { oval(x, y, 3.5, 3.5, color) }
            }
            if topic == .meadow { water(88) }
        case .rail:
            let connected = step == 1
            let color = connected ? gold : green
            for i in -1...1 where i != 0 {
                let side = CGFloat(i)
                let x = middle + side * 30
                let end = middle + side * width * 0.39
                for h: CGFloat in [55, 65] {
                    line([CGPoint(x: x, y: h), CGPoint(x: end, y: h)], color, 1.2)
                }
                for j in 0...5 {
                    let u = x + (end - x) * CGFloat(j) / 5
                    line([CGPoint(x: u, y: 52), CGPoint(x: u, y: 68)], color.opacity(0.4), 1.2)
                }
                point(end, 60, color)
            }
            oval(middle, 60, 34, 34, gold.opacity(0.42), fill: 0.06)
            oval(middle, 60, 28, 28, gold, fill: 0.12, stroke: 1.5)
            for v: CGFloat in [-5, 5] {
                let a = CGPoint(x: middle + (connected ? -27 : v), y: 60 + (connected ? v : -27))
                let b = CGPoint(x: middle + (connected ? 27 : v), y: 60 + (connected ? v : 27))
                line([a, b], gold, 2)
            }
            point(middle, 60, white)
        case .reef:
            jelly(left, sky)
            jelly(right, coral)
            bridge()
        case .house:
            bloom(left, step == 0 ? green : coral, step == 0 ? 6 : 9)
            bloom(right, step == 0 ? coral : green, step == 0 ? 9 : 6)
            bridge()
        case .lake:
            water(98)
            lamp(left, step == 0 ? 41 : 67, gold)
            lamp(right, step == 0 ? 67 : 41, green)
            bridge()
        case .sound:
            let x = width * (position ?? 0.5)
            for i in 0..<29 {
                let u = (CGFloat(i) + 2) * width / 32
                let gain = max(0, 1 - abs(u - x) / (width * 0.36))
                let h = 2 + gain * gain * (33 + 11 * sin(CGFloat(i) * 3.83))
                line([CGPoint(x: u, y: 60 - h), CGPoint(x: u, y: 60 + h)], green.opacity(0.25 + 0.57 * gain), 2)
            }
            point(x, 60, gold)
            oval(x, 60, 14, 14, gold)
        case .score:
            for i in 0...4 {
                let y = CGFloat(44 + i * 8)
                line([CGPoint(x: 8, y: y), CGPoint(x: width - 8, y: y)], green.opacity(0.26))
            }
            for i in -1...1 {
                let v = CGFloat(i) * 14
                point(left + v, 60 - v * 0.75, green)
                let echo = step == 0 ? sky.opacity(0.52) : gold
                point(right + v, 60 + v * (step == 2 ? 0.75 : -0.75), echo)
            }
            bridge()
        }
    }
}
