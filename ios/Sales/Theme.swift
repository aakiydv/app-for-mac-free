import SwiftUI
import Charts

enum Theme {
    static let bg = Color(hex: 0x121214)
    static let panel = Color(hex: 0x1B1B1F)
    static let panel2 = Color(hex: 0x232328)
    static let line = Color(hex: 0x2D2D33)
    static let muted = Color(hex: 0x8D8C93)
    static let dim = Color(hex: 0x5D5C63)
    static let orange = Color(hex: 0xFF5A1F)
    static let orange2 = Color(hex: 0xFF8A4C)
    static let green = Color(hex: 0x3ECF8E)
    static let red = Color(hex: 0xFF4D5E)
    static let amber = Color(hex: 0xF5B83D)
    static let blue = Color(hex: 0x6EA8FF)
    static let channelColors: [Color] = [orange, amber, Color(hex: 0x9B8CFF), blue, green, Color(hex: 0xFF7AA8)]
    static func channelColor(_ i: Int) -> Color { channelColors[((i % channelColors.count) + channelColors.count) % channelColors.count] }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}

struct CardHeader: View {
    let title: String
    var hint: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 15, weight: .semibold))
            if let hint { Text(hint).font(.footnote).foregroundStyle(Theme.muted) }
        }
    }
}

struct DeltaChip: View {
    let current: Double
    let previous: Double
    var onHero = false
    var body: some View {
        let text: String
        let up: Bool
        if previous == 0 {
            text = current == 0 ? "0%" : "new"
            up = true
        } else {
            let p = Int(((current - previous) / previous * 100).rounded())
            text = (p >= 0 ? "+" : "") + "\(p)%"
            up = p >= 0
        }
        let fg: Color = onHero ? .white : (up ? Theme.green : Theme.red)
        let bg: Color = onHero ? .black.opacity(0.18) : fg.opacity(0.12)
        return Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .foregroundStyle(fg)
            .background(bg, in: RoundedRectangle(cornerRadius: 6))
    }
}

struct Chip: View {
    let text: String
    var color: Color = Theme.orange2
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .foregroundStyle(color)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
    }
}

struct MiniStat: View {
    let label: String
    let value: String
    var color: Color = .primary
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(.system(size: 16, weight: .semibold)).monospacedDigit().foregroundStyle(color)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct Sparkline: View {
    let values: [Double]
    var color: Color = Theme.orange2
    var body: some View {
        Chart(Array(values.enumerated()), id: \.offset) { i, v in
            LineMark(x: .value("i", i), y: .value("v", v))
                .interpolationMethod(.linear)
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: 1.6))
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(width: 70, height: 26)
    }
}

struct TargetRing: View {
    let fraction: Double
    var size: CGFloat = 110
    var body: some View {
        ZStack {
            Circle().stroke(Theme.line, lineWidth: 10)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(Theme.orange, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int((fraction * 100).rounded()))%")
                .font(.system(size: 22, weight: .bold)).monospacedDigit()
        }
        .frame(width: size, height: size)
        .accessibilityLabel("\(Int((fraction * 100).rounded())) percent of target")
    }
}

/// Lollipop chart of daily takings against a daily target, as in the reference dashboard.
struct LollipopChart: View {
    let points: [Store.DayValue]
    let target: Double
    var highlight: Date? = nil
    var labelEvery: Int = 5
    let short: (Double) -> String

    var body: some View {
        Chart {
            ForEach(points) { p in
                let hit = target > 0 && p.value >= target
                let isHL = highlight.map { Calendar.current.isDate($0, inSameDayAs: p.date) } ?? false
                let color: Color = isHL ? .white : (hit ? Theme.orange : (p.value > 0 ? Theme.orange2.opacity(0.6) : Theme.line))
                RuleMark(x: .value("Day", p.date, unit: .day), yStart: .value("Zero", 0), yEnd: .value("Takings", p.value))
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: points.count > 20 ? 2 : 3, lineCap: .round))
                if p.value > 0 {
                    PointMark(x: .value("Day", p.date, unit: .day), y: .value("Takings", p.value))
                        .foregroundStyle(color)
                        .symbolSize(points.count > 20 ? 30 : 50)
                }
            }
            if target > 0 {
                RuleMark(y: .value("Target", target))
                    .foregroundStyle(Theme.orange2.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .annotation(position: .top, alignment: .leading) {
                        Text("Target " + short(target))
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(Theme.orange, in: RoundedRectangle(cornerRadius: 4))
                            .foregroundStyle(.white)
                    }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: labelEvery)) { _ in
                AxisValueLabel(format: .dateTime.day(), centered: true).foregroundStyle(Theme.dim)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { v in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4])).foregroundStyle(Theme.line)
                AxisValueLabel {
                    if let d = v.as(Double.self) { Text(short(d)).foregroundStyle(Theme.dim) }
                }
            }
        }
        .frame(height: 190)
    }
}
