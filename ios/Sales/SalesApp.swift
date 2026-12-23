import SwiftUI

@main
struct SalesApp: App {
    @State private var store: Store = {
        let s = Store()
        // Used by the cloud build to take screenshots with sample data.
        if ProcessInfo.processInfo.arguments.contains("-sampleData") { s.loadSampleData() }
        return s
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(Theme.orange)
        }
    }
}

enum EditTarget: Identifiable {
    case newOrder
    case order(Order)
    var id: String {
        switch self {
        case .newOrder: return "new"
        case .order(let o): return o.id.uuidString
        }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @State private var tab: Int = {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-tab"), i + 1 < args.count, let t = Int(args[i + 1]) { return t }
        return 0
    }()
    @State private var editing: EditTarget?

    var body: some View {
        TabView(selection: $tab) {
            OverviewView(editing: $editing, tab: $tab)
                .tabItem { Label("Overview", systemImage: "house") }.tag(0)
                .toolbarBackground(.visible, for: .tabBar)
            OrdersView(editing: $editing)
                .tabItem { Label("Orders", systemImage: "rectangle.split.3x1") }.tag(1)
                .toolbarBackground(.visible, for: .tabBar)
            SalesView(editing: $editing)
                .tabItem { Label("Sales", systemImage: "chart.bar.xaxis") }.tag(2)
                .toolbarBackground(.visible, for: .tabBar)
            ProductsView()
                .tabItem { Label("Products", systemImage: "shippingbox") }.tag(3)
                .toolbarBackground(.visible, for: .tabBar)
        }
        .sheet(item: $editing) { target in
            switch target {
            case .newOrder: OrderForm(order: store.newOrder(), isNew: true)
            case .order(let o): OrderForm(order: o, isNew: false)
            }
        }
    }
}

/// Orange "+" button used in each screen's toolbar to add an order.
struct NewOrderButton: View {
    @Binding var editing: EditTarget?
    var body: some View {
        Button { editing = .newOrder } label: {
            Label("New order", systemImage: "plus")
                .labelStyle(.iconOnly)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Theme.orange, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}

struct EmptyStateCard: View {
    @Environment(Store.self) private var store
    @Binding var editing: EditTarget?
    var body: some View {
        Card(padding: 22) {
            VStack(spacing: 10) {
                Text("Record your first sale").font(.title3.bold())
                Text("Add an order and your takings, target progress and best sellers fill in here. Or load sample data to see how it all looks.")
                    .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                Button { editing = .newOrder } label: {
                    Text("Add an order").bold().frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).padding(.top, 6)
                Button { store.loadSampleData() } label: {
                    Text("Load sample data").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered).tint(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct OrderRow: View {
    @Environment(Store.self) private var store
    let order: Order
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(order.displayCustomer).fontWeight(.semibold).lineLimit(1)
                Text("\(order.displayNumber) · \(order.date.formatted(.dateTime.day().month())) · \(order.channel)")
                    .font(.footnote).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(store.money(order.total)).fontWeight(.semibold).monospacedDigit()
                    .strikethrough(order.refunded).foregroundStyle(order.refunded ? Theme.muted : .primary)
                Text(order.status.label).font(.footnote).foregroundStyle(order.status.color)
            }
        }
        .contentShape(Rectangle())
    }
}
