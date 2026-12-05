import SwiftUI

struct BodyView: View {
    private enum Source { case dexa, scale }

    private let body_ = SampleData.body
    /// Which reading leads on the scales: the quarterly DEXA scan or the latest weigh-in.
    @State private var reading = Source.dexa

    var body: some View {
        ReportScreen {
            ScreenHeader(title: "Body", subtitle: SampleData.scaleDateLabel)
        } content: {
            source
            weight
            scales
            ReportSection {
                StatRow(stats: SampleData.bodyStats.map {
                    Stat(value: $0.value, label: $0.label, valueFont: .stat15, labelFont: .caption11)
                })
            }
            segments
        }
    }

    private var source: some View {
        HStack {
            SegmentedToggle(options: [(Source.dexa, "DEXA"), (Source.scale, "Scale")], selection: $reading,
                            segmentWidth: 81, boldSelection: true)
                .accessibilityLabel("Source")
            Spacer()
            Text(reading == .dexa ? "BodySpec · Nov · every 3 mo" : "latest weigh-in · \(SampleData.scaleDateLabel)")
                .foregroundStyle(Theme.secondary)
        }
        .padding(.horizontal, 16)
    }

    private var weight: some View {
        ReportSection(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(Format.one(body_.weight)).font(.hero34)
                Text(" kg").font(.system(size: 15))
            }
            .frame(height: 40)
            CompositionBar(body_, start: SampleData.startWeight, goal: SampleData.goalWeight)
        }
    }

    // MARK: Scales

    private var scales: some View {
        ReportSection(spacing: 16) {
            scale(title: "Body fat", detail: nil, dexa: true, reading: "scale \(Format.one(body_.bodyFatPercent)) %") {
                ScaleBar(
                    domain: 5.5...35.5, thresholds: [14, 18, 25],
                    colors: [Theme.bandGood, Theme.bandGood, Theme.bandNeutral, Theme.bandWarn],
                    names: ["athlete", "fit", "average", "high"],
                    markers: [.init(kind: .goal, value: SampleData.goalBodyFat),
                              .init(kind: .secondary, value: body_.bodyFatPercent)]
                )
            }
            scale(title: "BMI", detail: nil, dexa: false, reading: Format.one(body_.bmi)) {
                ScaleBar(
                    domain: 15...35, thresholds: [18.5, 25, 30],
                    colors: [Theme.bandWarn, Theme.bandGood, Theme.bandWarn, Theme.bandBad],
                    names: ["under", "healthy", "over", "30+"],
                    markers: [.init(kind: .goal, value: SampleData.goalBMI),
                              .init(kind: .secondary, value: body_.bmi)]
                )
            }
            scale(title: "Muscle · FFMI", detail: "\(Format.one(body_.muscle)) kg", dexa: true,
                  reading: "scale \(Format.one(body_.ffmi))") {
                ScaleBar(
                    domain: 16...26, thresholds: [18, 20, 22],
                    colors: [Theme.bandWarn, Theme.bandNeutral, Theme.bandGood, Theme.bandGood],
                    names: ["below avg", "average", "above avg", "high"],
                    markers: [.init(kind: .secondary, value: body_.ffmi)]
                )
            }
            HStack(spacing: 14) {
                LegendItem(swatch: .triangle, text: "DEXA · Nov")
                LegendItem(swatch: .ring, text: "scale · \(SampleData.scaleDateLabel)")
                LegendItem(swatch: .tick, text: "goal")
            }
            .font(.caption11)
            .foregroundStyle(Theme.secondary)
            .frame(height: 16)
        }
    }

    /// `dexa` rows show both sources; the one picked in the switch leads and the other is a footnote.
    private func scale(title: String, detail: String?, dexa: Bool, reading: String,
                       @ViewBuilder bar: () -> some View) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                Text(title)
                if let detail { Text(" \(detail)").foregroundStyle(Theme.secondary) }
                Spacer()
                if dexa, self.reading == .scale {
                    Text(reading.replacingOccurrences(of: "scale ", with: "")).fontWeight(.semibold)
                    Text(" · DEXA —").foregroundStyle(Theme.secondary)
                } else if dexa {
                    Text("DEXA —").fontWeight(.semibold)
                    Text(" · \(reading)").foregroundStyle(Theme.secondary)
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
            SectionTitle("By segment", trailing: SampleData.segmentsDateLabel)
            HStack(spacing: 0) {
                BodyFigure(segments: SampleData.segments, measure: .fat).frame(maxWidth: .infinity)
                BodyFigure(segments: SampleData.segments, measure: .muscle).frame(maxWidth: .infinity)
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
                ForEach(SampleData.segments) { segment in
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
    BodyView()
}
