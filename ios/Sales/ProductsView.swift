import SwiftUI

struct ProductsView: View {
    @Environment(Store.self) private var store
    @State private var editing: Product?
    @State private var adding = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Your price list, used to fill in orders quickly")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                        .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
                if store.data.products.isEmpty {
                    Text("Add the things you sell, with their price, and they appear as quick choices when you add an order.")
                        .foregroundStyle(Theme.dim).listRowBackground(Theme.panel)
                }
                ForEach(store.data.products) { p in
                    Button { editing = p } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.name).fontWeight(.semibold)
                                Text("\(soldThisMonth[p.name, default: 0]) sold this month").font(.footnote).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            Text(store.money(p.price, decimals: 2)).fontWeight(.semibold).monospacedDigit()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Theme.panel)
                }
                .onDelete { idx in for p in idx.map({ store.data.products[$0] }) { store.delete(p) } }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Products")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Label("Add product", systemImage: "plus") }
                }
            }
            .sheet(item: $editing) { ProductForm(product: $0, isNew: false) }
            .sheet(isPresented: $adding) { ProductForm(product: Product(name: "", price: 0), isNew: true) }
        }
    }

    private var soldThisMonth: [String: Int] {
        let cal = Calendar.current
        let start = cal.date(from: cal.dateComponents([.year, .month], from: .now))!
        var out: [String: Int] = [:]
        for o in store.data.orders where o.counted && o.date >= start {
            for i in o.items { out[i.product, default: 0] += i.qty }
        }
        return out
    }
}

struct ProductForm: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var product: Product
    let isNew: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name, e.g. Stoneware mug", text: $product.name)
                TextField("Price", value: $product.price, format: .number.precision(.fractionLength(2)))
                    .keyboardType(.decimalPad)
                if !isNew {
                    Button("Delete product", role: .destructive) { store.delete(product); dismiss() }
                }
            }
            .navigationTitle(isNew ? "New product" : "Edit product")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Save") { store.upsert(product); dismiss() }
                        .disabled(product.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
