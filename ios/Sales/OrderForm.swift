import SwiftUI

struct OrderForm: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var order: Order
    let isNew: Bool
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Customer name", text: $order.customer)
                        .textContentType(.name)
                    Picker("Channel", selection: $order.channel) {
                        ForEach(channelOptions, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section("Items") {
                    ForEach($order.items) { $item in
                        ItemEditor(item: $item, products: store.data.products, money: { store.money($0, decimals: 2) })
                    }
                    .onDelete { order.items.remove(atOffsets: $0) }
                    Menu {
                        ForEach(store.data.products) { p in
                            Button("\(p.name) · \(store.money(p.price, decimals: 2))") { addItem(p.name, p.price) }
                        }
                        Button("Something else") { addItem("", 0) }
                    } label: {
                        Label("Add item", systemImage: "plus.circle.fill")
                    }
                }

                Section {
                    HStack {
                        Text("Discount")
                        Spacer()
                        TextField("0.00", value: $order.discount, format: .number.precision(.fractionLength(2)))
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 120)
                    }
                    HStack {
                        Text("Total").fontWeight(.semibold)
                        Spacer()
                        Text(store.money(order.total, decimals: 2)).font(.title3.bold()).monospacedDigit()
                    }
                }

                Section("Status") {
                    Picker("Status", selection: $order.status) {
                        ForEach(OrderStatus.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Paid", isOn: $order.paid).tint(Theme.green)
                    Toggle(isOn: $order.refunded) {
                        VStack(alignment: .leading) {
                            Text("Refunded")
                            Text("Left out of takings").font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                    .tint(Theme.red)
                }

                Section {
                    DatePicker("Date and time", selection: $order.date)
                    TextField("Note: delivery address, gift message…", text: $order.note, axis: .vertical)
                        .lineLimit(2...5)
                }

                if !isNew {
                    Section {
                        Button("Delete order", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(isNew ? "New order" : "Order \(order.displayNumber)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Save") { store.upsert(order); dismiss() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .confirmationDialog("Delete this order?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete order", role: .destructive) { store.delete(order); dismiss() }
            }
        }
    }

    private var channelOptions: [String] {
        var c = store.data.settings.channels
        if !c.contains(order.channel) { c.append(order.channel) }
        return c
    }

    private var canSave: Bool {
        order.items.contains { !$0.product.trimmingCharacters(in: .whitespaces).isEmpty || $0.price > 0 }
    }

    private func addItem(_ name: String, _ price: Double) {
        if let i = order.items.firstIndex(where: { $0.product.isEmpty && $0.price == 0 }) {
            order.items[i] = LineItem(product: name, qty: 1, price: price)
        } else {
            order.items.append(LineItem(product: name, qty: 1, price: price))
        }
    }
}

private struct ItemEditor: View {
    @Binding var item: LineItem
    let products: [Product]
    let money: (Double) -> String

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Product", text: $item.product)
                    .onSubmit(fillPrice)
                    .onChange(of: item.product) { fillPrice() }
                if !products.isEmpty {
                    Menu {
                        ForEach(products) { p in
                            Button(p.name) { item.product = p.name; item.price = p.price }
                        }
                    } label: {
                        Image(systemName: "chevron.up.chevron.down").font(.footnote)
                    }
                    .accessibilityLabel("Choose a product")
                }
            }
            HStack {
                Stepper("Qty \(item.qty)", value: $item.qty, in: 1...999)
                    .fixedSize()
                Spacer()
                TextField("Price", value: $item.price, format: .number.precision(.fractionLength(2)))
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 90)
            }
            .font(.subheadline)
        }
        .padding(.vertical, 2)
    }

    private func fillPrice() {
        guard item.price == 0,
              let p = products.first(where: { $0.name.caseInsensitiveCompare(item.product) == .orderedSame }) else { return }
        item.price = p.price
    }
}
