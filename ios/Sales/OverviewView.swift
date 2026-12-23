import SwiftUI

struct OverviewView: View {
    @Environment(Store.self) private var store
    @Binding var editing: EditTarget?
    @Binding var tab: Int
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if store.data.orders.isEmpty {
                        EmptyStateCard(editing: $editing)
                    } else {
                        content
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .navigationTitle("\(store.data.settings.business) today")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
                ToolbarItem(placement: .topBarTrailing) { NewOrderButton(editing: $editing) }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }

    @ViewBuilder private var content: some View {
        let cal = Calendar.current
        let now = Date.now
        let today = cal.startOfDay(for: now)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: now))!
        let nextMonth = cal.date(byAdding: .month, value: 1, to: monthStart)!
        let prevMonth = cal.date(byAdding: .month, value: -1, to: monthStart)!
        let dayOfMonth = cal.component(.day, from: now)
        let prevSameEnd = cal.date(byAdding: .day, value: dayOfMonth, to: prevMonth)!
        let daysInMonth = cal.range(of: .day, in: .month, for: now)!.count

        let takeToday = store.sum(from: today, to: tomorrow)
        let takeYesterday = store.sum(from: yesterday, to: today)
        let monthOrders = store.orders(from: monthStart, to: nextMonth)
        let monthCounted = monthOrders.filter(\.counted)
        let monthTotal = monthCounted.reduce(0) { $0 + $1.total }
        let prevOrders = store.orders(from: prevMonth, to: prevSameEnd).filter(\.counted)
        let prevTotal = prevOrders.reduce(0) { $0 + $1.total }
        let aov = monthCounted.isEmpty ? 0 : monthTotal / Double(monthCounted.count)
        let prevAov = prevOrders.isEmpty ? 0 : prevTotal / Double(prevOrders.count)
        let refunds = monthOrders.filter(\.refunded).count
        let refundRate = monthOrders.isEmpty ? 0 : Double(refunds) / Double(monthOrders.count)
        let last14 = store.daily(14)
        let counts14: [Double] = (0..<14).reversed().map { back in
            let a = cal.date(byAdding: .day, value: -back, to: today)!
            let b = cal.date(byAdding: .day, value: 1, to: a)!
            return Double(store.orders(from: a, to: b).count)
        }
        let paid = monthCounted.filter(\.paid).reduce(0) { $0 + $1.total }
        let owed = store.data.orders.filter { $0.counted && !$0.paid }.reduce(0) { $0 + $1.total }
        let openCount = store.data.orders.filter { $0.counted && $0.status != .delivered }.count
        let target = store.data.settings.monthlyTarget
        let dailyTarget = target / Double(daysInMonth)
        let fraction = target > 0 ? monthTotal / target : 0
        let monthDays: [Store.DayValue] = (1...daysInMonth).map { d in
            let a = cal.date(byAdding: .day, value: d - 1, to: monthStart)!
            let b = cal.date(byAdding: .day, value: 1, to: a)!
            return Store.DayValue(date: a, value: a > now ? 0 : store.sum(from: a, to: b))
        }
        let bestDay = monthDays.map(\.value).max() ?? 0
        let daysLeft = daysInMonth - dayOfMonth
        let need = (target > monthTotal && daysLeft > 0) ? (target - monthTotal) / Double(daysLeft) : 0

        Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
            .font(.subheadline).foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)

        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            KPI(label: "Takings today", value: store.money(takeToday), hero: true) {
                Text("vs yesterday").font(.caption).foregroundStyle(.white.opacity(0.85))
                Spacer()
                DeltaChip(current: takeToday, previous: takeYesterday, onHero: true)
            }
            KPI(label: "Orders this month", value: "\(monthCounted.count)") {
                DeltaChip(current: Double(monthCounted.count), previous: Double(prevOrders.count))
                Spacer()
                Sparkline(values: counts14)
            }
            KPI(label: "Average order", value: store.money(aov, decimals: 2)) {
                DeltaChip(current: aov, previous: prevAov)
                Spacer()
                Sparkline(values: last14.map(\.value))
            }
            KPI(label: "Refunds", value: refundRate.formatted(.percent.precision(.fractionLength(1)))) {
                Text("\(refunds) this month").font(.caption).foregroundStyle(Theme.muted)
            }
        }

        Card {
            HStack(alignment: .top) {
                CardHeader(title: "Money in", hint: "Paid this month")
                Spacer()
                Button("\(openCount) open orders") { tab = 1 }
                    .font(.caption.weight(.semibold)).buttonStyle(.bordered).tint(.secondary)
            }
            Text(store.money(paid, decimals: 2))
                .font(.system(size: 32, weight: .bold)).monospacedDigit().padding(.top, 8)
            HStack(spacing: 8) {
                MiniStat(label: "Awaiting payment", value: store.money(owed), color: Theme.amber)
                MiniStat(label: "Month so far", value: store.money(monthTotal))
            }
            .padding(.top, 12)
        }

        Card {
            CardHeader(title: "Takings against target", hint: "Each day this month, against \(store.money(dailyTarget, decimals: 0)) a day")
            HStack(alignment: .lastTextBaseline) {
                Text(store.money(monthTotal, decimals: 0)).font(.system(size: 26, weight: .bold)).monospacedDigit()
                Spacer()
                Text("Best day ").font(.footnote).foregroundStyle(Theme.muted)
                + Text(store.money(bestDay, decimals: 0)).font(.footnote.bold())
            }
            .padding(.vertical, 10)
            LollipopChart(points: monthDays, target: dailyTarget, highlight: today, labelEvery: 5, short: store.short)
        }

        Card {
            HStack(spacing: 16) {
                TargetRing(fraction: fraction)
                VStack(alignment: .leading, spacing: 6) {
                    CardHeader(title: "\(now.formatted(.dateTime.month(.wide))) target",
                               hint: "\(store.money(monthTotal, decimals: 0)) of \(store.money(target, decimals: 0))")
                    Group {
                        if need > 0 {
                            Text("Needs \(store.money(need, decimals: 0)) a day for \(daysLeft) more days")
                        } else if fraction >= 1 {
                            Text("Target reached").foregroundStyle(Theme.green)
                        } else {
                            Text("Final day of the month")
                        }
                    }
                    .font(.footnote)
                    Button("Change target") { showSettings = true }
                        .font(.caption.weight(.semibold)).buttonStyle(.bordered).tint(.secondary)
                }
            }
        }

        Card {
            HStack {
                Text("Latest orders").font(.system(size: 15, weight: .semibold))
                Spacer()
                Button("See all") { tab = 1 }.font(.footnote)
            }
            ForEach(store.data.orders.sorted { $0.date > $1.date }.prefix(5)) { o in
                Button { editing = .order(o) } label: { OrderRow(order: o) }
                    .buttonStyle(.plain)
                    .padding(.vertical, 10)
                Divider().overlay(Theme.line)
            }
        }
    }
}

private struct KPI<Footer: View>: View {
    let label: String
    let value: String
    var hero = false
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.footnote).foregroundStyle(hero ? .white.opacity(0.85) : Theme.muted)
            Text(value).font(.system(size: 24, weight: .bold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            HStack(alignment: .bottom) { footer }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .background {
            if hero {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0xFF6A2B), Color(hex: 0xE8410F)], startPoint: .topLeading, endPoint: .bottomTrailing))
            } else {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.panel)
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line))
            }
        }
    }
}
