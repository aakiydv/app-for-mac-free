import SwiftUI
import Observation

@Observable
final class Store {
    var data: AppData

    private static var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("sales.json")
    }

    init() {
        if let raw = try? Data(contentsOf: Store.fileURL),
           let decoded = try? Store.decoder.decode(AppData.self, from: raw) {
            data = decoded
        } else {
            data = AppData()
        }
    }

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()
    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    func save() {
        if let raw = try? Store.encoder.encode(data) {
            try? raw.write(to: Store.fileURL, options: .atomic)
        }
    }

    // MARK: Orders

    func newOrder() -> Order {
        Order(number: data.seq + 1, channel: data.settings.channels.first ?? "Shop")
    }

    func upsert(_ order: Order) {
        var o = order
        o.items = o.items.filter { !$0.product.trimmingCharacters(in: .whitespaces).isEmpty || $0.price > 0 }
        if let i = data.orders.firstIndex(where: { $0.id == o.id }) {
            data.orders[i] = o
        } else {
            data.seq = max(data.seq + 1, o.number)
            data.orders.append(o)
        }
        for item in o.items where !item.product.isEmpty {
            if !data.products.contains(where: { $0.name.caseInsensitiveCompare(item.product) == .orderedSame }) {
                data.products.append(Product(name: item.product, price: item.price))
            }
        }
        save()
    }

    func delete(_ order: Order) {
        data.orders.removeAll { $0.id == order.id }
        save()
    }

    func advance(_ order: Order) {
        guard let i = data.orders.firstIndex(where: { $0.id == order.id }),
              let next = data.orders[i].status.next else { return }
        data.orders[i].status = next
        save()
    }

    func togglePaid(_ order: Order) {
        guard let i = data.orders.firstIndex(where: { $0.id == order.id }) else { return }
        data.orders[i].paid.toggle()
        save()
    }

    // MARK: Products

    func upsert(_ product: Product) {
        if let i = data.products.firstIndex(where: { $0.id == product.id }) {
            data.products[i] = product
        } else {
            data.products.append(product)
        }
        save()
    }

    func delete(_ product: Product) {
        data.products.removeAll { $0.id == product.id }
        save()
    }

    func price(for name: String) -> Double? {
        data.products.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.price
    }

    // MARK: Numbers

    /// Rupees use Indian digit grouping (1,00,000); other currencies follow the phone's region.
    private var numberLocale: Locale {
        data.settings.currencyCode == "INR" ? Locale(identifier: "en_IN") : .current
    }

    func money(_ v: Double, decimals: Int? = nil) -> String {
        let d = decimals ?? (abs(v) >= 1000 ? 0 : 2)
        return v.formatted(.currency(code: data.settings.currencyCode).precision(.fractionLength(d)).locale(numberLocale))
    }

    func short(_ v: Double) -> String {
        let style = FloatingPointFormatStyle<Double>.Currency(code: data.settings.currencyCode).locale(numberLocale)
        if data.settings.currencyCode == "INR" {
            if v >= 10_000_000 { return (v / 10_000_000).formatted(style.precision(.fractionLength(0...1))) + "Cr" }
            if v >= 100_000 { return (v / 100_000).formatted(style.precision(.fractionLength(0...1))) + "L" }
        }
        if v >= 1000 {
            return (v / 1000).formatted(style.precision(.fractionLength(v >= 10000 ? 0 : 1))) + "k"
        }
        return money(v, decimals: 0)
    }

    func sum(from: Date, to: Date, where filter: (Order) -> Bool = { _ in true }) -> Double {
        data.orders.filter { $0.counted && $0.date >= from && $0.date < to && filter($0) }.reduce(0) { $0 + $1.total }
    }

    func orders(from: Date, to: Date) -> [Order] {
        data.orders.filter { $0.date >= from && $0.date < to }
    }

    struct DayValue: Identifiable {
        let date: Date
        let value: Double
        var id: Date { date }
    }

    func daily(_ days: Int, where filter: (Order) -> Bool = { _ in true }) -> [DayValue] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        return (0..<days).reversed().map { back in
            let a = cal.date(byAdding: .day, value: -back, to: today)!
            let b = cal.date(byAdding: .day, value: 1, to: a)!
            return DayValue(date: a, value: sum(from: a, to: b, where: filter))
        }
    }

    // MARK: Data management

    func csv() -> String {
        var rows = [["Order", "Date", "Customer", "Channel", "Status", "Paid", "Refunded", "Items", "Discount", "Total", "Note"]]
        let f = ISO8601DateFormatter()
        for o in data.orders.sorted(by: { $0.date < $1.date }) {
            rows.append([o.displayNumber, f.string(from: o.date), o.customer, o.channel, o.status.label,
                         o.paid ? "yes" : "no", o.refunded ? "yes" : "no",
                         o.items.map { "\($0.qty) x \($0.product) @ \($0.price)" }.joined(separator: "; "),
                         String(o.discount), String(format: "%.2f", o.total), o.note])
        }
        return rows.map { $0.map { "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }.joined(separator: ",") }.joined(separator: "\n")
    }

    func backupJSON() -> Data { (try? Store.encoder.encode(data)) ?? Data() }

    func restore(from raw: Data) -> Bool {
        // Accepts this app's backups and backups made by the web app.
        if let d = try? Store.decoder.decode(AppData.self, from: raw) {
            data = d; save(); return true
        }
        if let d = WebBackup.convert(raw) {
            data = d; save(); return true
        }
        return false
    }

    func eraseAll() {
        data = AppData()
        save()
    }

    func loadSampleData() {
        let prods: [(String, Double)] = [("Hand-poured candle", 599), ("Linen tea towel", 399), ("Stoneware mug", 649), ("Beeswax wraps (3)", 349),
                                          ("Gift box", 1499), ("Ceramic vase", 1199), ("Wool throw", 2499), ("Notebook set", 449)]
        data.products = prods.map { Product(name: $0.0, price: $0.1) }
        let names = ["Amara Okafor", "Ben Hartley", "Chloe Dunn", "Dev Patel", "Ella Moss", "Finn Carter", "Grace Lin", "Harry Webb",
                     "Isla Grant", "Jack Rowe", "Kira Shah", "Leo Bryant", "Maya Ross", "Noah Price", "Olivia Hale", "Priya Nair"]
        let cal = Calendar.current
        let now = Date.now
        let chans = data.settings.channels
        var seq = 1000
        var out: [Order] = []
        for back in stride(from: 59, through: 0, by: -1) {
            let day = cal.date(byAdding: .day, value: -back, to: cal.startOfDay(for: now))!
            let weekend = cal.isDateInWeekend(day)
            let n = 7 + Int.random(in: 0..<7) + (weekend ? 3 : 0)
            for _ in 0..<n {
                var date = cal.date(bySettingHour: Int.random(in: 8..<20), minute: Int.random(in: 0..<60), second: 0, of: day)!
                if date > now { date = now.addingTimeInterval(-Double.random(in: 60...3600)) }
                if date < day { continue }
                var items: [LineItem] = []
                for _ in 0..<Int.random(in: 1...3) {
                    let p = data.products.randomElement()!
                    if items.contains(where: { $0.product == p.name }) { continue }
                    items.append(LineItem(product: p.name, qty: Int.random(in: 1...3), price: p.price))
                }
                let r = Double.random(in: 0..<1)
                let ch = chans.isEmpty ? "Shop" : chans[min(chans.count - 1, r < 0.45 ? 0 : r < 0.7 ? 1 : r < 0.88 ? 2 : 3)]
                let status: OrderStatus
                switch back {
                case 7...: status = .delivered
                case 4...6: status = Bool.random() ? .delivered : .shipped
                case 2...3: status = Bool.random() ? .shipped : .packing
                default: status = Double.random(in: 0..<1) < 0.6 ? .new : .packing
                }
                seq += 1
                out.append(Order(number: seq, customer: names.randomElement()!, channel: ch, items: items, status: status,
                                 paid: status != .new || Bool.random(), refunded: Double.random(in: 0..<1) < 0.03, date: date))
            }
        }
        data.orders = out
        data.seq = seq
        data.demo = true
        save()
    }
}

/// Reads a backup file exported from the web version of the app.
enum WebBackup {
    private struct WItem: Decodable { var product: String?; var qty: Double?; var price: Double? }
    private struct WOrder: Decodable {
        var number: String?; var customer: String?; var channel: String?; var items: [WItem]?
        var discount: Double?; var status: String?; var paid: Bool?; var refunded: Bool?; var date: String?; var note: String?
    }
    private struct WProduct: Decodable { var name: String; var price: Double? }
    private struct WSettings: Decodable { var business: String?; var currency: String?; var monthlyTarget: Double?; var channels: [String]? }
    private struct WData: Decodable { var settings: WSettings?; var products: [WProduct]?; var orders: [WOrder]; var seq: Int? }

    static func convert(_ raw: Data) -> AppData? {
        guard let w = try? JSONDecoder().decode(WData.self, from: raw) else { return nil }
        var d = AppData()
        if let s = w.settings {
            d.settings.business = s.business ?? d.settings.business
            d.settings.monthlyTarget = s.monthlyTarget ?? d.settings.monthlyTarget
            let codes = ["₹": "INR", "£": "GBP", "$": "USD", "€": "EUR"]
            if let sym = s.currency, let code = codes[sym] { d.settings.currencyCode = code }
            if let c = s.channels, !c.isEmpty { d.settings.channels = c }
        }
        d.products = (w.products ?? []).map { Product(name: $0.name, price: $0.price ?? 0) }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        d.orders = w.orders.enumerated().map { i, o in
            Order(number: Int((o.number ?? "").filter(\.isNumber)) ?? 1000 + i,
                  customer: o.customer ?? "", channel: o.channel ?? d.settings.channels.first ?? "Shop",
                  items: (o.items ?? []).map { LineItem(product: $0.product ?? "", qty: Int($0.qty ?? 1), price: $0.price ?? 0) },
                  discount: o.discount ?? 0, status: OrderStatus(rawValue: o.status ?? "") ?? .new,
                  paid: o.paid ?? false, refunded: o.refunded ?? false,
                  date: o.date.flatMap { iso.date(from: $0) } ?? .now, note: o.note ?? "")
        }
        d.seq = w.seq ?? (d.orders.map(\.number).max() ?? 1000)
        return d
    }
}
