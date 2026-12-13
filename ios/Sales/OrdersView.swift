import SwiftUI

struct OrdersView: View {
    @Environment(Store.self) private var store
    @Binding var editing: EditTarget?
    @State private var query = ""
    @State private var showBoard = true
    @State private var unpaidOnly = false

    private var filtered: [Order] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return store.data.orders
            .filter { !unpaidOnly || (!$0.paid && $0.counted) }
            .filter { o in
                q.isEmpty || ([o.customer, o.displayNumber, o.channel, o.note] + o.items.map(\.product))
                    .joined(separator: " ").lowercased().contains(q)
            }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.data.orders.isEmpty {
                    ScrollView { EmptyStateCard(editing: $editing).padding(16) }
                } else if showBoard {
                    board
                } else {
                    list
                }
            }
            .background(Theme.bg)
            .navigationTitle("Orders")
            .searchable(text: $query, prompt: "Customer, product or order number")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("View", selection: $showBoard) {
                            Label("Board", systemImage: "rectangle.split.3x1").tag(true)
                            Label("List", systemImage: "list.bullet").tag(false)
                        }
                        Toggle("Unpaid only", isOn: $unpaidOnly)
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }
                    .accessibilityLabel("View options")
                }
                ToolbarItem(placement: .topBarTrailing) { NewOrderButton(editing: $editing) }
            }
        }
    }

    private var summary: some View {
        let open = store.data.orders.filter { $0.status != .delivered }.count
        return Text("\(open) to dispatch · \(store.data.orders.count) in total")
            .font(.subheadline).foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
    }

    private var board: some View {
        let list = filtered
        return VStack(spacing: 8) {
            summary
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(OrderStatus.allCases) { status in
                        BoardColumn(status: status, orders: list.filter { $0.status == status }, editing: $editing)
                            .containerRelativeFrame(.horizontal) { w, _ in w * 0.86 }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 16)
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
        }
    }

    private var list: some View {
        List {
            Section { summary.listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
            ForEach(filtered) { o in
                Button { editing = .order(o) } label: { OrderRow(order: o) }
                    .buttonStyle(.plain)
                    .listRowBackground(Theme.panel)
                    .swipeActions(edge: .leading) {
                        if let next = o.status.next {
                            Button("Move to \(next.label)") { store.advance(o) }.tint(next.color)
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button(o.paid ? "Mark unpaid" : "Mark paid") { store.togglePaid(o) }.tint(Theme.amber)
                    }
            }
            if filtered.isEmpty {
                Text("No orders match that search.").foregroundStyle(Theme.dim).listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
    }
}

private struct BoardColumn: View {
    @Environment(Store.self) private var store
    let status: OrderStatus
    let orders: [Order]
    @Binding var editing: EditTarget?

    var body: some View {
        let shown = status == .delivered ? Array(orders.prefix(30)) : orders
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle().fill(status.color).frame(width: 8, height: 8)
                    Text(status.label).fontWeight(.semibold)
                    Text("\(orders.count)").font(.caption).foregroundStyle(Theme.muted)
                        .padding(.horizontal, 7).padding(.vertical, 1)
                        .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 7))
                    Spacer()
                    Text(store.money(orders.filter(\.counted).reduce(0) { $0 + $1.total }, decimals: 0))
                        .font(.subheadline).foregroundStyle(Theme.muted).monospacedDigit()
                }
                .padding(.bottom, 4)
                if shown.isEmpty {
                    Text("Nothing \(status.label.lowercased()) right now")
                        .font(.footnote).foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity).padding(.vertical, 24)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                }
                ForEach(shown) { o in OrderCard(order: o, editing: $editing) }
                if orders.count > shown.count {
                    Text("Showing the latest 30. Switch to list view for all.")
                        .font(.caption).foregroundStyle(Theme.muted).frame(maxWidth: .infinity)
                }
            }
            .padding(12)
        }
        .scrollIndicators(.hidden)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.line))
    }
}

private struct OrderCard: View {
    @Environment(Store.self) private var store
    let order: Order
    @Binding var editing: EditTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(order.displayNumber)
                Spacer()
                Text(order.date.formatted(.dateTime.day().month()))
            }
            .font(.caption).foregroundStyle(Theme.muted)
            Text(order.displayCustomer).fontWeight(.semibold).lineLimit(1)
            Text(order.items.map(\.product).joined(separator: ", "))
                .font(.footnote).foregroundStyle(Theme.muted).lineLimit(1)
            HStack {
                Text(store.money(order.total)).fontWeight(.bold).monospacedDigit()
                Text("· \(order.itemCount) item\(order.itemCount == 1 ? "" : "s")").font(.caption).foregroundStyle(Theme.muted)
                Spacer()
                if !order.paid { Chip(text: "Unpaid", color: Theme.amber) }
                if order.refunded { Chip(text: "Refunded", color: Theme.red) } else { Chip(text: order.channel) }
            }
            .padding(.top, 4)
            if let next = order.status.next {
                HStack {
                    Spacer()
                    Button("Move to \(next.label)") {
                        withAnimation(.snappy) { store.advance(order) }
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered).tint(.secondary)
                }
                .padding(.top, 4)
            }
        }
        .padding(11)
        .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { editing = .order(order) }
        .contextMenu {
            ForEach(OrderStatus.allCases) { s in
                Button("Move to \(s.label)") { var o = order; o.status = s; store.upsert(o) }
            }
            Button(order.paid ? "Mark unpaid" : "Mark paid") { store.togglePaid(order) }
        }
    }
}
