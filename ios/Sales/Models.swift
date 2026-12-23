import SwiftUI

enum OrderStatus: String, Codable, CaseIterable, Identifiable {
    case new, packing, shipped, delivered
    var id: String { rawValue }

    var label: String {
        switch self {
        case .new: return "New"
        case .packing: return "Packing"
        case .shipped: return "On the way"
        case .delivered: return "Delivered"
        }
    }

    var color: Color {
        switch self {
        case .new: return Theme.blue
        case .packing: return Theme.amber
        case .shipped: return Theme.orange2
        case .delivered: return Theme.green
        }
    }

    var next: OrderStatus? {
        switch self {
        case .new: return .packing
        case .packing: return .shipped
        case .shipped: return .delivered
        case .delivered: return nil
        }
    }
}

struct LineItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var product: String = ""
    var qty: Int = 1
    var price: Double = 0
    var subtotal: Double { Double(qty) * price }
}

struct Order: Codable, Identifiable, Hashable {
    var id = UUID()
    var number: Int
    var customer: String = ""
    var channel: String
    var items: [LineItem] = [LineItem()]
    var discount: Double = 0
    var status: OrderStatus = .new
    var paid: Bool = false
    var refunded: Bool = false
    var date: Date = .now
    var note: String = ""

    var total: Double { items.reduce(0) { $0 + $1.subtotal } - discount }
    var counted: Bool { !refunded }
    var itemCount: Int { items.reduce(0) { $0 + $1.qty } }
    var displayNumber: String { "#\(number)" }
    var displayCustomer: String { customer.isEmpty ? "Walk-in" : customer }
}

struct Product: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var price: Double
}

struct ShopSettings: Codable, Equatable {
    var business: String = "My shop"
    var currencyCode: String = "INR"
    var monthlyTarget: Double = 1_200_000
    var channels: [String] = ["Web shop", "Stockists", "Markets", "Marketplace"]
}

struct AppData: Codable {
    var settings = ShopSettings()
    var products: [Product] = []
    var orders: [Order] = []
    var seq: Int = 1000
    var demo: Bool = false
}
