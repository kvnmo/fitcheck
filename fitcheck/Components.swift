import SwiftUI

// MARK: - Screen scaffold

/// Scrolling cards on the grouped ground, under the system's glass bars.
struct ReportScreen<Header: View, Content: View>: View {
    /// Gap between the blocks in `content`.
    var spacing: CGFloat = 12
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                VStack(spacing: spacing) { content }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
            }
        }
        .background(Theme.ground)
        .reportStyle()
    }
}

/// Puts a screen's title and controls in the navigation bar, where the system
/// gives them Liquid Glass. Takes no space of its own.
struct ScreenHeader<Accessory: View, Trailing: View>: View {
    let title: String
    /// Plain text beside the title, such as the date.
    var subtitle: String?
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var trailing: Trailing

    var body: some View {
        Color.clear
            .frame(height: 0)
            .navigationTitle(title)
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar {
                if let subtitle {
                    ToolbarItem(placement: .primaryAction) {
                        Text(subtitle)
                            .font(.body13)
                            .monospacedDigit()
                            .foregroundStyle(Theme.secondary)
                            .fixedSize()
                    }
                    #if !os(visionOS)
                    .sharedBackgroundVisibility(.hidden)
                    #endif
                    #if !os(visionOS)
                    ToolbarSpacer(.fixed, placement: .primaryAction)
                    #endif
                }
                if Accessory.self != EmptyView.self {
                    ToolbarItem(placement: .primaryAction) { accessory }
                }
                #if !os(visionOS)
                if Accessory.self != EmptyView.self && Trailing.self != EmptyView.self {
                    ToolbarSpacer(.fixed, placement: .primaryAction)
                }
                #endif
                if Trailing.self != EmptyView.self {
                    ToolbarItem(placement: .primaryAction) { trailing }
                }
            }
    }
}

extension ScreenHeader where Accessory == EmptyView {
    init(title: String, subtitle: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.init(title: title, subtitle: subtitle, accessory: { EmptyView() }, trailing: trailing)
    }
}

extension ScreenHeader where Accessory == EmptyView, Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle, accessory: { EmptyView() }, trailing: { EmptyView() })
    }
}

/// A card of related content.
struct ReportSection<Content: View>: View {
    var spacing: CGFloat = 8
    /// Distance from the screen edge to the content.
    var horizontalPadding: CGFloat = Theme.gutter
    var topPadding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) { content }
            .card(horizontal: horizontalPadding, top: topPadding)
    }
}

/// Grey 13 pt section name.
struct SectionTitle: View {
    let text: String
    var trailing: String?

    init(_ text: String, trailing: String? = nil) {
        self.text = text
        self.trailing = trailing
    }

    var body: some View {
        HStack {
            Text(text)
            Spacer()
            if let trailing { Text(trailing) }
        }
        .foregroundStyle(Theme.secondary)
        .frame(height: 16)
    }
}

/// 44 pt section name that jumps to the tab holding the detail.
struct SectionLink: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                Chevron()
            }
            .foregroundStyle(Theme.secondary)
            .frame(height: Theme.tapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 10, weight: .medium))
            .accessibilityHidden(true)
    }
}

// MARK: - Stats

struct Stat: View {
    let value: String
    let label: String
    var valueFont: Font = .stat20
    var valueColor: Color = Theme.ink
    var labelFont: Font = .body13

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(valueFont).foregroundStyle(valueColor)
            Text(label).font(labelFont).foregroundStyle(Theme.secondary)
        }
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Equal-width columns of stats.
struct StatRow: View {
    let stats: [Stat]
    var columns = 3

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 8, verticalSpacing: 12) {
            ForEach(Array(stride(from: 0, to: stats.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(0..<columns, id: \.self) { offset in
                        if start + offset < stats.count {
                            stats[start + offset]
                        } else {
                            Color.clear.frame(height: 0)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Weighted row layout

/// Lays children out in a row, sharing the width by `.flex(_:)` weight.
nonisolated struct WeightedHStack: Layout {
    var spacing: CGFloat = 2

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = widths(in: proposal.width ?? 0, subviews: subviews)
        let height = zip(subviews, widths)
            .map { $0.sizeThatFits(ProposedViewSize(width: $1, height: proposal.height)).height }
            .max() ?? 0
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(in: bounds.width, subviews: subviews)) {
            subview.place(at: CGPoint(x: x, y: bounds.minY),
                          proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }

    private func widths(in total: CGFloat, subviews: Subviews) -> [CGFloat] {
        let weights = subviews.map { max(0, $0[FlexWeight.self]) }
        let sum = weights.reduce(0, +)
        let available = max(0, total - spacing * CGFloat(max(0, subviews.count - 1)))
        return weights.map { sum > 0 ? available * $0 / sum : 0 }
    }
}

nonisolated struct FlexWeight: LayoutValueKey {
    static let defaultValue: CGFloat = 1
}

extension View {
    func flex(_ weight: CGFloat) -> some View {
        layoutValue(key: FlexWeight.self, value: weight)
    }
}

// MARK: - Fills and swatches

/// 45° ink hatching over the mid grey, for the part still to lose.
struct HatchFill: View {
    var spacing: CGFloat = 4

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.fillMid))
            var lines = Path()
            let step = spacing * 2.0.squareRoot()
            var x = -size.height
            while x < size.width {
                lines.move(to: CGPoint(x: x, y: size.height))
                lines.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += step
            }
            context.stroke(lines, with: .color(Theme.ink), lineWidth: 1)
        }
    }
}

struct DottedOutline: View {
    var top = true
    var bottom = true

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5)
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            if top { path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)) } else { path.move(to: CGPoint(x: rect.maxX, y: rect.minY)) }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            if bottom { path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY)) }
            context.stroke(path, with: .color(Theme.muted), style: StrokeStyle(lineWidth: 1, dash: [1, 2]))
        }
    }
}

struct LegendItem: View {
    enum Swatch {
        case fill(Color)
        case outlinedFill(Color)
        case hatch
        case dotted
        case line(CGFloat, Color)
        case dottedLine
        case triangle
        case ring
        case tick
    }

    let swatch: Swatch
    let text: String
    var gap: CGFloat = 5

    var body: some View {
        HStack(spacing: gap) {
            swatchView.accessibilityHidden(true)
            Text(text)
        }
    }

    @ViewBuilder private var swatchView: some View {
        switch swatch {
        case .fill(let color):
            color.frame(width: 8, height: 8)
        case .outlinedFill(let color):
            color.frame(width: 8, height: 8).outlined()
        case .hatch:
            HatchFill(spacing: 3).frame(width: 8, height: 8)
        case .dotted:
            DottedOutline().frame(width: 8, height: 8)
        case .line(let width, let color):
            color.frame(width: 14, height: width)
        case .dottedLine:
            Line().stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.5, dash: [1.5, 2])).frame(width: 14, height: 1.5)
        case .triangle:
            MarkerTriangle().fill(Theme.ink).frame(width: 8, height: 7)
        case .ring:
            Circle().strokeBorder(Theme.ink, lineWidth: 1.5).frame(width: 8, height: 8)
        case .tick:
            Theme.ink.frame(width: 1, height: 12)
        }
    }
}

nonisolated struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

nonisolated struct MarkerTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Weight composition

/// Start → goal bar split into bone, muscle, fat (with the part to lose hatched) and weight already lost.
struct CompositionBar: View {
    let body_: BodyComposition
    let start: Double
    let goal: Double

    init(_ body: BodyComposition, start: Double, goal: Double) {
        self.body_ = body
        self.start = start
        self.goal = goal
    }

    private var full: Double { max(start, body_.weight, goal) }
    /// The goal is above where the user began, so the bar counts up instead of down.
    private var gaining: Bool { goal > start }
    private var toGain: Double { max(0, goal - body_.weight) }
    private var gained: Double { max(0, body_.weight - start) }
    private var lost: Double { max(0, start - body_.weight) }
    private var toLose: Double { max(0, body_.weight - goal) }
    private var goalFraction: Double { goal / full }
    /// The part of the bar the hatching is drawn over: fat when it is known, else the whole weight.
    private var hatchBase: Double { body_.fat ?? body_.weight }
    private var leanName: String { body_.bone == nil ? "lean" : "muscle" }

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                Text("start \(Format.one(start))")
                    .fixedSize()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("goal \(Format.one(goal))")
                    .fixedSize()
                    .position(x: min(max(geo.size.width * goalFraction, 80), geo.size.width - 24), y: 7)
            }
            .font(.caption11)
            .foregroundStyle(Theme.secondary)
            .frame(height: 14)

            WeightedHStack(spacing: 2) {
                if let bone = body_.bone { Theme.secondary.flex(bone) }
                if let muscle = body_.muscle { Theme.ink.flex(muscle) }
                GeometryReader { geo in
                    Theme.fillMid
                    HatchFill()
                        .frame(width: geo.size.width * min(1, toLose / max(hatchBase, 0.001)))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .flex(hatchBase)
                if gaining {
                    if toGain > 0 { DottedOutline().flex(toGain) }
                } else if lost > 0 {
                    DottedOutline().flex(lost)
                }
            }
            .frame(height: 14)
            .overlay {
                GeometryReader { geo in
                    Theme.ink
                        .frame(width: 2, height: 20)
                        .position(x: geo.size.width * goalFraction - 1, y: 7)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Weight \(Format.one(body_.weight)) kilograms, from \(Format.one(start)) toward \(Format.one(goal))")

            HStack(spacing: 0) {
                if let bone = body_.bone {
                    LegendItem(swatch: .fill(Theme.secondary), text: "bone \(Format.one(bone))", gap: 4)
                    Spacer(minLength: 2)
                }
                if let muscle = body_.muscle, let fat = body_.fat {
                    LegendItem(swatch: .fill(Theme.ink), text: "\(leanName) \(Format.one(muscle))", gap: 4)
                    Spacer(minLength: 2)
                    LegendItem(swatch: .fill(Theme.fillMid), text: "fat \(Format.one(fat))", gap: 4)
                    Spacer(minLength: 2)
                }
                if gaining {
                    LegendItem(swatch: .dotted, text: "to gain \(Format.one(toGain))", gap: 4)
                    Spacer(minLength: 2)
                    Text("gained \(Format.one(gained))")
                } else {
                    LegendItem(swatch: .hatch, text: "to lose \(Format.one(toLose))", gap: 4)
                    Spacer(minLength: 2)
                    LegendItem(swatch: .dotted, text: "lost \(Format.one(lost))", gap: 4)
                }
                if body_.lean == nil { Spacer() }
            }
            .font(.caption11)
            .minimumScaleFactor(0.85)
            .frame(height: 16)
        }
    }
}

// MARK: - Banded scale

/// A banded scale with tick values at the band edges, band names below and value markers above.
struct ScaleBar: View {
    struct Marker {
        enum Kind { case goal, primary, secondary }
        let kind: Kind
        let value: Double
    }

    let domain: ClosedRange<Double>
    /// Interior band edges, ascending.
    let thresholds: [Double]
    let colors: [Color]
    let names: [String]
    var markers: [Marker] = []

    private var edges: [Double] { [domain.lowerBound] + thresholds + [domain.upperBound] }

    private func fraction(_ value: Double) -> CGFloat {
        let clamped = min(max(value, domain.lowerBound), domain.upperBound)
        return (clamped - domain.lowerBound) / (domain.upperBound - domain.lowerBound)
    }

    private func tickText(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : Format.one(value)
    }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 12)
            WeightedHStack(spacing: 2) {
                ForEach(colors.indices, id: \.self) { index in
                    colors[index].flex(edges[index + 1] - edges[index])
                }
            }
            .frame(height: 8)
            GeometryReader { geo in
                ForEach(thresholds, id: \.self) { value in
                    Text(tickText(value))
                        .fixedSize()
                        .position(x: geo.size.width * fraction(value), y: 7)
                }
            }
            .foregroundStyle(Theme.secondary)
            .frame(height: 14)
            .padding(.top, 2)
            WeightedHStack(spacing: 2) {
                ForEach(names.indices, id: \.self) { index in
                    Text(names[index])
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                        .flex(edges[index + 1] - edges[index])
                }
            }
            .frame(height: 14)
        }
        .font(.caption11)
        .overlay(alignment: .top) {
            GeometryReader { geo in
                ForEach(markers.indices, id: \.self) { index in
                    let marker = markers[index]
                    let x = geo.size.width * fraction(marker.value)
                    switch marker.kind {
                    case .goal:
                        Theme.ink.frame(width: 1, height: 22).position(x: x, y: 11)
                    case .primary:
                        MarkerTriangle().fill(Theme.ink).frame(width: 10, height: 8).position(x: x, y: 6)
                    case .secondary:
                        Circle().strokeBorder(Theme.ink, lineWidth: 1.5).frame(width: 8, height: 8).position(x: x, y: 6)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Macros

struct MacroBreakdown: View {
    let macros: [Macro]

    private var totalKcal: Int { max(1, macros.map(\.kcal).reduce(0, +)) }

    private func swatch(_ index: Int) -> LegendItem.Swatch {
        switch index {
        case 0: .fill(Theme.ink)
        case 1: .fill(Theme.muted)
        default: .outlinedFill(Theme.fillLight)
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            WeightedHStack(spacing: 2) {
                ForEach(Array(macros.enumerated()), id: \.element.id) { index, macro in
                    Group {
                        switch index {
                        case 0: Theme.ink
                        case 1: Theme.muted
                        default: Theme.fillLight.outlined()
                        }
                    }
                    .flex(CGFloat(macro.kcal))
                }
            }
            .frame(height: 12)
            .accessibilityHidden(true)

            VStack(spacing: 0) {
                ForEach(Array(macros.enumerated()), id: \.element.id) { index, macro in
                    HStack(spacing: 0) {
                        LegendItem(swatch: swatch(index), text: macro.id, gap: 8)
                        Spacer(minLength: 0)
                        Text("\(macro.grams) g")
                            .fontWeight(.semibold)
                            .frame(width: 60, alignment: .trailing)
                        Text("\(Int((Double(macro.kcal) / Double(totalKcal) * 100).rounded())) %")
                            .foregroundStyle(Theme.secondary)
                            .frame(width: 48, alignment: .trailing)
                        Text(macro.targetGrams.map { "of \($0) g" } ?? "")
                            .foregroundStyle(Theme.secondary)
                            .frame(width: 70, alignment: .trailing)
                    }
                    .frame(height: 24)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: - Empty states

/// One quiet line where a section has nothing to show yet.
struct EmptyNote: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .foregroundStyle(Theme.secondary)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
    }
}

/// Shown at the top of Today while Apple Health is not supplying anything.
struct HealthNotice: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.healthState {
        case .unavailable:
            notice("Apple Health is not available on this device", "FitCheck Today reads everything it shows from Apple Health.")
        case .notAsked:
            notice("Connect Apple Health", "Weight, food, steps and workouts are read from Apple Health. Nothing is written to it.") {
                Button("Allow access") { Task { await model.connectHealth() } }
                    .buttonStyle(FilledButtonStyle())
            }
        case .ready where model.data.isEmpty:
            notice("Nothing from Apple Health yet",
                   "If you turned access off, switch it on in the Health app under Sharing › Apps › Fitcheck. Otherwise this fills in as you log.")
        case .loading, .ready:
            EmptyView()
        }
    }

    private func notice(_ title: String, _ detail: String) -> some View {
        notice(title, detail) { EmptyView() }
    }

    private func notice(_ title: String, _ detail: String, @ViewBuilder action: () -> some View) -> some View {
        ReportSection(spacing: 6) {
            Text(title).fontWeight(.semibold)
            Text(detail)
                .foregroundStyle(Theme.secondary)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
            action().padding(.top, 6)
        }
    }
}

// MARK: - Prediction card

struct PredictionCard: View {
    let from: Double
    let to: Double
    /// This week's weigh-ins, one slot per day; nil where there was none.
    var weighIns: [Double?] = []

    private var change: Double { to - from }

    /// Last week's average, each weigh-in so far, then a dashed run to the prediction.
    private func draw(_ context: GraphicsContext, _ size: CGSize) {
        let days = max(weighIns.count, 1)
        let step = (size.width - 12) / CGFloat(days)
        let logged = weighIns.enumerated().compactMap { index, value in value.map { (index, $0) } }
        let values = [from, to] + logged.map(\.1)
        let low = values.min() ?? to, high = values.max() ?? from
        func point(_ slot: Int, _ value: Double) -> CGPoint {
            let t = high > low ? (high - value) / (high - low) : 0.5
            return CGPoint(x: 6 + step * CGFloat(slot), y: 6 + (size.height - 12) * t)
        }
        func dot(_ center: CGPoint, _ radius: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }
        let start = point(0, from), end = point(days, to)
        let actual = [start] + logged.map { point($0.0 + 1, $0.1) }
        var solid = Path()
        solid.addLines(actual)
        context.stroke(solid, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        var dashed = Path()
        dashed.move(to: actual.last ?? start)
        dashed.addLine(to: end)
        context.stroke(dashed, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
        context.fill(dot(start, 3), with: .color(Theme.ink))
        for center in actual.dropFirst() { context.fill(dot(center, 2), with: .color(Theme.ink)) }
        context.fill(dot(end, 3), with: .color(Theme.ground))
        context.stroke(dot(end, 3), with: .color(Theme.ink), lineWidth: 1.5)
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                Text("last week → predicted Sat").font(.caption11).foregroundStyle(Theme.secondary)
                Text("\(Format.one(from)) → \(Format.one(to)) kg").font(.stat15)
            }
            Spacer(minLength: 4)
            Canvas { context, size in draw(context, size) }
                .frame(width: 96, height: 32)
            .accessibilityHidden(true)
            Spacer(minLength: 4)
            Text("\(change > 0 ? "▲" : "▼") \(Format.one(abs(change))) kg")
                .fontWeight(.semibold)
                .foregroundStyle(change > 0 ? Theme.bad : Theme.good)
        }
        .padding(.horizontal, 12)
        .frame(height: 52)
        .background(Theme.ground, in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Data table

struct TableCell {
    var text: String
    var color: Color = Theme.ink
    var bold = false

    static let empty = TableCell(text: "—", color: Theme.secondary)

    static func value(_ text: String?, bold: Bool = false) -> TableCell {
        text.map { TableCell(text: $0, bold: bold) } ?? .empty
    }

    static func delta(_ value: Int?) -> TableCell {
        value.map { TableCell(text: Format.delta($0), color: Format.deltaColor($0), bold: true) } ?? .empty
    }
}

struct TableRow: Identifiable {
    let id: String
    var labelColor: Color = Theme.secondary
    var cells: [TableCell]
    /// Ink rule above instead of the light one: starts a new group.
    var startsGroup = false
    var bold = false
}

/// Dense numeric grid: a label column, equal value columns and an optional fixed summary column.
struct DataTable: View {
    let header: [String]
    var headerHeight: CGFloat = 28
    let rows: [TableRow]
    var labelWidth: CGFloat = 52
    /// Width of the last column when it is a summary set apart by a rule.
    var summaryWidth: CGFloat?
    /// Column filled as "now".
    var highlightedColumn: Int?

    private func row(_ cells: [TableCell], label: String, labelColor: Color) -> some View {
        HStack(spacing: 0) {
            Text(label)
                .foregroundStyle(labelColor)
                .frame(width: labelWidth, alignment: .leading)
            ForEach(cells.indices, id: \.self) { index in
                let cell = cells[index]
                let isSummary = summaryWidth != nil && index == cells.count - 1
                Text(cell.text)
                    .foregroundStyle(cell.color)
                    .fontWeight(cell.bold ? .semibold : .regular)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: isSummary ? nil : .infinity)
                    .frame(width: isSummary ? summaryWidth : nil)
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            row(header.enumerated().map { index, text in
                let strong = index == highlightedColumn || (summaryWidth != nil && index == header.count - 1)
                return TableCell(text: text, color: strong ? Theme.ink : Theme.secondary, bold: strong)
            }, label: "", labelColor: Theme.secondary)
                .frame(height: headerHeight)
            ForEach(rows) { item in
                row(item.cells.map { cell in
                    var cell = cell
                    cell.bold = cell.bold || (item.bold && cell.text != TableCell.empty.text)
                    return cell
                }, label: item.id, labelColor: item.labelColor)
                    .frame(height: 26)
                    .rule(.top, color: item.startsGroup ? Theme.fillLight : .clear)
                    .accessibilityElement(children: .combine)
            }
        }
        .font(.caption11)
        .background {
            GeometryReader { geo in
                let summary = summaryWidth ?? 0
                let valueColumns = header.count - (summaryWidth == nil ? 0 : 1)
                let columnWidth = (geo.size.width - labelWidth - summary) / CGFloat(max(1, valueColumns))
                if let highlightedColumn {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.ground)
                        .frame(width: columnWidth, height: geo.size.height)
                        .offset(x: labelWidth + columnWidth * CGFloat(highlightedColumn))
                }
                if summaryWidth != nil {
                    Theme.rule
                        .frame(width: 1, height: max(0, geo.size.height - 12))
                        .offset(x: geo.size.width - summary, y: 6)
                }
            }
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Outlined groups and rows

/// Grouped card of rows with light rules between them.
struct OutlinedGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { subviews in
                ForEach(Array(subviews.enumerated()), id: \.element.id) { index, subview in
                    if index > 0 { Theme.rule.frame(height: Theme.hairline).padding(.leading, 12) }
                    subview
                }
            }
        }
        .background(Theme.paper)
        .clipShape(RoundedRectangle(cornerRadius: Theme.groupRadius, style: .continuous))
    }
}

/// 11 pt grey label above a grouped card, plus the standard block padding.
struct FormBlock<Content: View>: View {
    var label: String?
    var topPadding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let label {
                Text(label)
                    .font(.caption11)
                    .foregroundStyle(Theme.secondary)
                    .frame(height: 24, alignment: .top)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.gutter)
        .padding(.top, topPadding)
    }
}

struct DetailRow: View {
    let title: String
    var subtitle: String?
    var value: String?
    var showsChevron = false
    var bold = false
    var height: CGFloat = 44

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).fontWeight(bold ? .semibold : .regular)
                if let subtitle {
                    Text(subtitle).font(.caption11).foregroundStyle(Theme.secondary)
                }
            }
            Spacer(minLength: 8)
            if let value { Text(value).foregroundStyle(Theme.secondary) }
            if showsChevron { Chevron().foregroundStyle(Theme.secondary) }
        }
        .padding(.horizontal, 12)
        .frame(height: height)
        .contentShape(Rectangle())
    }
}

// MARK: - Buttons

/// Prominent glass capsule for the main action on a screen.
struct FilledButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(Theme.paper)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .contentShape(Capsule())
            .glassCapsule(tint: Theme.ink)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Capsule for secondary actions: glass over the ground, a quiet fill inside a card.
struct OutlineButtonStyle: ButtonStyle {
    /// Stretch to the container, or hug the label with this horizontal padding.
    var horizontalPadding: CGFloat?
    /// Inside an opaque card, where glass has nothing to refract.
    var onCard = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? Theme.ink : Theme.muted)
            .padding(.horizontal, horizontalPadding ?? 0)
            .frame(maxWidth: horizontalPadding == nil ? .infinity : nil)
            .frame(height: Theme.tapTarget)
            .contentShape(Capsule())
            .modifier(ControlSurface(onCard: onCard, pressed: configuration.isPressed))
    }
}

private struct ControlSurface: ViewModifier {
    let onCard: Bool
    var pressed = false
    var interactive = true

    func body(content: Content) -> some View {
        if onCard {
            content.background(pressed ? Theme.fillLight : Theme.ground, in: Capsule())
        } else {
            content.glassCapsule(interactive: interactive)
        }
    }
}

/// Glass capsule holding two or more choices, the selected one filled.
struct SegmentedToggle<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    /// Fixed segment width; nil shares the container equally.
    var segmentWidth: CGFloat?
    var boldSelection = false
    /// Inside an opaque card, where glass has nothing to refract.
    var onCard = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let selected = option.value == selection
                Button {
                    withAnimation(.snappy(duration: 0.2)) { selection = option.value }
                } label: {
                    Text(option.label)
                        .fontWeight(selected && boldSelection ? .semibold : .regular)
                        .foregroundStyle(selected ? Theme.paper : Theme.ink)
                        .frame(maxWidth: segmentWidth == nil ? .infinity : nil)
                        .frame(width: segmentWidth, height: Theme.tapTarget - 6)
                        .background(selected ? Theme.ink : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .modifier(ControlSurface(onCard: onCard, interactive: false))
    }
}

// MARK: - Tabs

enum AppTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case trends = "Trends"
    case workout = "Workout"
    case body = "Body"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .trends: "chart.line.uptrend.xyaxis"
        case .workout: "dumbbell"
        case .body: "figure"
        }
    }
}
