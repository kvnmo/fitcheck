import SwiftUI

struct BodyView: View {
    private enum Source { case dexa, scale }

    @Environment(AppModel.self) private var model
    private var data: ReportData { model.data }

    /// Which reading leads on the scales: the quarterly DEXA scan or the latest weigh-in.
    @State private var reading = Source.dexa
    /// Without a scan there is only the weigh-in to show.
    private var leading: Source { data.dexa == nil ? .scale : reading }

    var body: some View {
        ReportScreen {
            ScreenHeader(title: "Body", subtitle: data.scaleDateLabel)
        } content: {
            if let body_ = data.body {
                if data.dexa != nil { source }
                weight(body_)
                scales(body_)
                if !data.bodyStats.isEmpty {
                    ReportSection {
                        StatRow(stats: data.bodyStats.map {
                            Stat(value: $0.value, label: $0.label, valueFont: .stat15, labelFont: .caption11)
                        })
                    }
                }
                if !data.segments.isEmpty { segments }
            } else {
                ReportSection {
                    EmptyNote("No weigh-ins in Apple Health yet. Body fat and muscle need a smart scale that writes to Health.")
                }
            }
        }
    }

    private var source: some View {
        HStack {
            SegmentedToggle(options: [(Source.dexa, "DEXA"), (Source.scale, "Scale")], selection: $reading,
                            segmentWidth: 81, boldSelection: true)
                .accessibilityLabel("Source")
            Spacer()
            Text(reading == .dexa ? (data.dexa?.label ?? "") : "latest weigh-in · \(data.scaleDateLabel ?? "")")
                .foregroundStyle(Theme.secondary)
        }
        .padding(.horizontal, 16)
    }

    private func weight(_ body_: BodyComposition) -> some View {
        ReportSection(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(Format.one(body_.weight)).font(.hero34)
                Text(" kg").font(.system(size: 15))
            }
            .frame(height: 40)
            if let goal = data.goalWeight {
                CompositionBar(body_, start: data.startWeight ?? body_.weight, goal: goal)
            }
        }
    }

    // MARK: Scales

    private func scales(_ body_: BodyComposition) -> some View {
        ReportSection(spacing: 16) {
            if let bodyFat = body_.bodyFatPercent {
                scale(title: "Body fat", detail: nil, dexa: data.dexa.map { $0.bodyFatPercent.map { "\(Format.one($0)) %" } },
                      reading: "\(Format.one(bodyFat)) %") {
                    ScaleBar(
                        domain: 5.5...35.5, thresholds: [14, 18, 25],
                        colors: [Theme.bandGood, Theme.bandGood, Theme.bandNeutral, Theme.bandWarn],
                        names: ["athlete", "fit", "average", "high"],
                        markers: (data.goalBodyFat.map { [.init(kind: .goal, value: $0)] } ?? [])
                            + (data.dexa?.bodyFatPercent.map { [.init(kind: .primary, value: $0)] } ?? [])
                            + [.init(kind: .secondary, value: bodyFat)]
                    )
                }
            }
            if let bmi = body_.bmi {
                scale(title: "BMI", detail: nil, dexa: nil, reading: Format.one(bmi)) {
                    ScaleBar(
                        domain: 15...35, thresholds: [18.5, 25, 30],
                        colors: [Theme.bandWarn, Theme.bandGood, Theme.bandWarn, Theme.bandBad],
                        names: ["under", "healthy", "over", "30+"],
                        markers: (data.goalBMI.map { [.init(kind: .goal, value: $0)] } ?? [])
                            + [.init(kind: .secondary, value: bmi)]
                    )
                }
            }
            if let ffmi = body_.ffmi, let muscle = body_.muscle {
                scale(title: body_.bone == nil ? "Lean mass · FFMI" : "Muscle · FFMI", detail: "\(Format.one(muscle)) kg",
                      dexa: data.dexa.map { $0.ffmi.map(Format.one) }, reading: Format.one(ffmi)) {
                    ScaleBar(
                        domain: 16...26, thresholds: [18, 20, 22],
                        colors: [Theme.bandWarn, Theme.bandNeutral, Theme.bandGood, Theme.bandGood],
                        names: ["below avg", "average", "above avg", "high"],
                        markers: (data.dexa?.ffmi.map { [.init(kind: .primary, value: $0)] } ?? [])
                            + [.init(kind: .secondary, value: ffmi)]
                    )
                }
            }
            if body_.bodyFatPercent == nil {
                EmptyNote(body_.bmi == nil
                          ? "Add your height in Settings to see BMI. Body fat and muscle need a smart scale that writes to Apple Health."
                          : "Body fat and muscle need a smart scale that writes to Apple Health.")
            }
            HStack(spacing: 14) {
                if let dexa = data.dexa { LegendItem(swatch: .triangle, text: dexa.legend) }
                LegendItem(swatch: .ring, text: "scale · \(data.scaleDateLabel ?? "")")
                if data.goalBodyFat != nil || data.goalBMI != nil { LegendItem(swatch: .tick, text: "goal") }
            }
            .font(.caption11)
            .foregroundStyle(Theme.secondary)
            .frame(height: 16)
        }
    }

    /// A row with a `dexa` value shows both sources: the one picked in the switch leads and the
    /// other is a footnote. `dexa` is nil for rows a scan does not measure, and holds nil when
    /// there is a scan whose value has not been entered.
    private func scale(title: String, detail: String?, dexa: String??, reading: String,
                       @ViewBuilder bar: () -> some View) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                Text(title)
                if let detail { Text(" \(detail)").foregroundStyle(Theme.secondary) }
                Spacer()
                if let dexa, leading == .scale {
                    Text(reading).fontWeight(.semibold)
                    Text(" · DEXA \(dexa ?? "—")").foregroundStyle(Theme.secondary)
                } else if let dexa {
                    Text("DEXA \(dexa ?? "—")").fontWeight(.semibold)
                    Text(" · scale \(reading)").foregroundStyle(Theme.secondary)
                } else {
                    Text(reading).fontWeight(.semibold)
                }
            }
            .frame(height: 16)
            .accessibilityElement(children: .combine)
            bar()
        }
    }

    // MARK: Segments

    private var segments: some View {
        ReportSection {
            SectionTitle("By segment", trailing: data.segmentsDateLabel)
            HStack(spacing: 0) {
                BodyFigure(segments: data.segments, measure: .fat).frame(maxWidth: .infinity)
                BodyFigure(segments: data.segments, measure: .muscle).frame(maxWidth: .infinity)
            }
            VStack(spacing: 0) {
                segmentRow(label: "") {
                    Text("fat").frame(maxWidth: .infinity, alignment: .leading)
                } fatValue: {
                    Text("kg")
                } muscle: {
                    Text("muscle").frame(maxWidth: .infinity, alignment: .leading)
                } muscleValue: {
                    Text("kg")
                }
                .frame(height: 16)
                segmentRow(label: "") { bandNames } fatValue: { Color.clear } muscle: { bandNames } muscleValue: { Color.clear }
                    .frame(height: 14)
            }
            .font(.caption11)
            .foregroundStyle(Theme.secondary)
            .padding(.bottom, -8)
            VStack(spacing: 0) {
                ForEach(data.segments) { segment in
                    segmentRow(label: segment.id) {
                        MiniScale(colors: [Theme.bandGood, Theme.bandNeutral, Theme.bandWarn], position: segment.fatPosition)
                    } fatValue: {
                        Text(trimmed(segment.fatKg))
                    } muscle: {
                        MiniScale(colors: [Theme.bandWarn, Theme.bandNeutral, Theme.bandGood], position: segment.musclePosition)
                    } muscleValue: {
                        Text(trimmed(segment.muscleKg))
                    }
                    .frame(height: 28)
                    .accessibilityElement()
                    .accessibilityLabel("\(segment.id): fat \(trimmed(segment.fatKg)) kilograms, muscle \(trimmed(segment.muscleKg)) kilograms")
                }
            }
        }
    }

    private var bandNames: some View {
        HStack(spacing: 2) {
            ForEach(["low", "std", "high"], id: \.self) { Text($0).frame(maxWidth: .infinity) }
        }
    }

    private func trimmed(_ kg: Double) -> String {
        var string = String(format: "%.2f", kg)
        if string.hasSuffix("0") { string.removeLast() }
        return string
    }

    private func segmentRow(label: String, @ViewBuilder fat: () -> some View, @ViewBuilder fatValue: () -> some View,
                            @ViewBuilder muscle: () -> some View, @ViewBuilder muscleValue: () -> some View) -> some View {
        HStack(spacing: 8) {
            Text(label).frame(width: 52, alignment: .leading)
            fat().frame(maxWidth: .infinity)
            fatValue().frame(width: 40, alignment: .trailing)
            muscle().frame(maxWidth: .infinity)
            muscleValue().frame(width: 40, alignment: .trailing)
        }
    }
}

/// Three equal bands with a marker at `position` (0...1).
private struct MiniScale: View {
    let colors: [Color]
    let position: Double

    var body: some View {
        HStack(spacing: 2) {
            ForEach(colors.indices, id: \.self) { colors[$0] }
        }
        .frame(height: 8)
        .overlay {
            GeometryReader { geo in
                Theme.ink.frame(width: 2, height: 14).position(x: geo.size.width * position + 1, y: 4)
            }
        }
    }
}

#Preview {
    BodyView().environment(AppModel.preview)
}
