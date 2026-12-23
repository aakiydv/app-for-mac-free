import SwiftUI
import Charts

struct SalesView: View {
    @Environment(Store.self) private var store
    @Binding var editing: EditTarget?
    @State private var section = SalesSection.takings
    @State private var range = 14
    @State private var channelIndex = 0
    @State private var csvURL: URL?

    enum SalesSection: String, CaseIterable, Identifiable {
        case takings = "Takings", channels = "Channels", best = "Best sellers"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Text("What came in, where from, and what sold")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Picker("Section", selection: $section) {
                        ForEach(SalesSection.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if store.data.orders.isEmpty {
                        EmptyStateCard(editing: $editing)
                    } else {
                        Picker("Range", selection: $range) {
                            Text("7 days").tag(7); Text("14 days").tag(14); Text("30 days").tag(30); Text("90 days").tag(90)
                        }
                        .pickerStyle(.segmented)
                        switch section {
                        case .takings: takings
                        case .channels: channels
                        case .best: bestSellers
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Theme.bg)
            .navigationTitle("Sales")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if let csvURL {
                        ShareLink(item: csvURL) { Image(systemName: "square.and.arrow.up") }
                            .accessibilityLabel("Export orders as CSV")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) { NewOrderButton(editing: $editing) }
            }
            .onAppear { csvURL = writeCSV() }
            .onChange(of: store.data.orders.count) { csvURL = writeCSV() }
        }
    }

    private func writeCSV() -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("orders.csv")
        do { try store.csv().write(to: url, atomically: true, encoding: .utf8); return url } catch { return nil }
    }

    private var bounds: (from: Date, to: Date, prevFrom: Date) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let from = cal.date(byAdding: .day, value: -range + 1, to: today)!
        return (from, cal.date(byAdding: .day, value: 1, to: today)!, cal.date(byAdding: .day, value: -range, to: from)!)
    }

    // MARK: Takings

    private static func peaks(_ orders: [Order]) -> (hour: Int, weekday: Int) {
        let cal = Calendar.current
        var byHour = [Double](repeating: 0, count: 24)
        var byDay = [Double](repeating: 0, count: 7)
        for o in orders {
            byHour[cal.component(.hour, from: o.date)] += o.total
            byDay[cal.component(.weekday, from: o.date) - 1] += o.total
        }
        return (byHour.firstIndex(of: byHour.max() ?? 0) ?? 0, byDay.firstIndex(of: byDay.max() ?? 0) ?? 0)
    }

    @ViewBuilder private var takings: some View {
        let b = bounds
        let series = store.daily(range)
        let total = series.reduce(0) { $0 + $1.value }
        let prev = store.sum(from: b.prevFrom, to: b.from)
        let orders = store.orders(from: b.from, to: b.to).filter(\.counted)
        let best = series.map(\.value).max() ?? 0
        let dailyTarget = store.data.settings.monthlyTarget / 30
        let cal = Calendar.current
        let peaks = Self.peaks(orders)
        let peakHour = peaks.hour
        let peakDay = peaks.weekday

        Card {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Takings, last \(range) days").font(.footnote).foregroundStyle(Theme.muted)
                    Text(store.money(total, decimals: 0)).font(.system(size: 28, weight: .bold)).monospacedDigit()
                }
                Spacer()
                DeltaChip(current: total, previous: prev)
            }
            HStack(spacing: 8) {
                MiniStat(label: "Orders", value: "\(orders.count)")
                MiniStat(label: "Best day", value: store.money(best, decimals: 0))
                MiniStat(label: "Per day", value: store.money(total / Double(range), decimals: 0))
            }
            .padding(.vertical, 12)
            LollipopChart(points: series, target: dailyTarget, labelEvery: range <= 7 ? 1 : range <= 14 ? 2 : range <= 30 ? 5 : 15, short: store.short)
            HStack(spacing: 14) {
                Label { Text("Hit daily target") } icon: { Circle().fill(Theme.orange).frame(width: 8, height: 8) }
                Label { Text("Below target") } icon: { Circle().fill(Theme.orange2.opacity(0.6)).frame(width: 8, height: 8) }
            }
            .font(.caption).foregroundStyle(Theme.muted).padding(.top, 10)
        }
        HStack(spacing: 10) {
            Card {
                Text("When people buy").font(.footnote).foregroundStyle(Theme.muted)
                Text(orders.isEmpty ? "–" : String(format: "%02d:00", peakHour)).font(.title2.bold()).padding(.top, 4)
                Text("Busiest hour").font(.footnote).foregroundStyle(Theme.muted)
            }
            Card {
                Text("Day by day").font(.footnote).foregroundStyle(Theme.muted)
                Text(orders.isEmpty ? "–" : cal.shortWeekdaySymbols[peakDay]).font(.title2.bold()).padding(.top, 4)
                Text("Strongest weekday").font(.footnote).foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Channels

    @ViewBuilder private var channels: some View {
        let b = bounds
        let chans = store.data.settings.channels
        let values = chans.map { c in store.sum(from: b.from, to: b.to) { $0.channel == c } }
        let prevValues = chans.map { c in store.sum(from: b.prevFrom, to: b.from) { $0.channel == c } }
        let total = values.reduce(0, +)
        let safeTotal = max(total, 1)
        let sel = min(channelIndex, max(chans.count - 1, 0))
        let selName = chans.isEmpty ? "" : chans[sel]
        let line = store.daily(30) { $0.channel == selName }
        let all = store.daily(30)

        Card {
            CardHeader(title: "Where your sales came from", hint: "\(store.money(total, decimals: 0)) across \(chans.count) channels")
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                        if v > 0 {
                            Theme.channelColor(i).frame(width: max(0, (geo.size.width - 2 * CGFloat(values.count - 1)) * v / safeTotal))
                        }
                    }
                }
                .clipShape(Capsule())
            }
            .frame(height: 12)
            .padding(.vertical, 14)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(Array(chans.enumerated()), id: \.offset) { i, c in
                    Button { channelIndex = i } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                Circle().fill(Theme.channelColor(i)).frame(width: 8, height: 8)
                                Text(c).lineLimit(1)
                            }
                            .font(.caption).foregroundStyle(Theme.muted)
                            Text(store.money(values[i], decimals: 0)).font(.system(size: 16, weight: .semibold)).monospacedDigit()
                            HStack {
                                Text("\(Int((values[i] / safeTotal * 100).rounded()))%").font(.caption).foregroundStyle(Theme.muted)
                                Spacer()
                                DeltaChip(current: values[i], previous: prevValues[i])
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(sel == i ? Theme.channelColor(i) : .clear, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        Card {
            CardHeader(title: "\(selName), 30 days", hint: "Solid line is this channel, dashed is all sales")
            Chart {
                ForEach(all) { p in
                    LineMark(x: .value("Day", p.date, unit: .day), y: .value("All", p.value), series: .value("Series", "All"))
                        .foregroundStyle(Theme.dim)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                }
                ForEach(line) { p in
                    AreaMark(x: .value("Day", p.date, unit: .day), y: .value("Channel", p.value))
                        .foregroundStyle(LinearGradient(colors: [Theme.channelColor(sel).opacity(0.3), .clear], startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Day", p.date, unit: .day), y: .value("Channel", p.value), series: .value("Series", "Channel"))
                        .foregroundStyle(Theme.channelColor(sel))
                        .lineStyle(StrokeStyle(lineWidth: 2))
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                    AxisValueLabel(format: .dateTime.day().month()).foregroundStyle(Theme.dim)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { v in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4])).foregroundStyle(Theme.line)
                    AxisValueLabel { if let d = v.as(Double.self) { Text(store.short(d)).foregroundStyle(Theme.dim) } }
                }
            }
            .frame(height: 170)
            .padding(.top, 12)
        }
    }

    // MARK: Best sellers

    private struct ProductTotal: Identifiable {
        let name: String
        var qty: Int
        var revenue: Double
        var id: String { name }
    }

    private static func productTotals(_ orders: [Order]) -> [ProductTotal] {
        var map: [String: ProductTotal] = [:]
        for o in orders {
            for i in o.items {
                let k = i.product.isEmpty ? "Unnamed" : i.product
                map[k, default: ProductTotal(name: k, qty: 0, revenue: 0)].qty += i.qty
                map[k, default: ProductTotal(name: k, qty: 0, revenue: 0)].revenue += i.subtotal
            }
        }
        return map.values.sorted { $0.revenue > $1.revenue }
    }

    @ViewBuilder private var bestSellers: some View {
        let b = bounds
        let orders = store.orders(from: b.from, to: b.to).filter(\.counted)
        let totals = Self.productTotals(orders)
        let takings = max(orders.reduce(0) { $0 + $1.total }, 1)
        let top = max(totals.first?.revenue ?? 1, 1)

        Card {
            CardHeader(title: "Best sellers", hint: "By money taken, last \(range) days")
            if totals.isEmpty {
                Text("No sales in this period.").font(.footnote).foregroundStyle(Theme.dim).padding(.vertical, 20)
            }
            ForEach(Array(totals.prefix(12).enumerated()), id: \.element.id) { i, p in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(i + 1)").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                        .frame(width: 26, height: 26)
                        .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 8))
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(p.name).fontWeight(.semibold).lineLimit(1)
                            Spacer()
                            Text(store.money(p.revenue, decimals: 0)).fontWeight(.semibold).monospacedDigit()
                        }
                        HStack {
                            Text("\(p.qty) sold")
                            Spacer()
                            Text("\(Int((p.revenue / takings * 100).rounded()))% of takings")
                        }
                        .font(.caption).foregroundStyle(Theme.muted)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.panel2)
                                Capsule().fill(i == 0 ? Theme.orange : Theme.orange2.opacity(0.7))
                                    .frame(width: geo.size.width * p.revenue / top)
                            }
                        }
                        .frame(height: 5)
                    }
                }
                .padding(.vertical, 10)
            }
        }
    }
}
