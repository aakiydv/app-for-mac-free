import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var settings = ShopSettings()
    @State private var channelsText = ""
    @State private var importing = false
    @State private var confirmErase = false
    @State private var message: String?

    private let currencies = ["INR", "GBP", "USD", "EUR", "AUD", "CAD", "NZD", "AED", "SGD", "JPY", "ZAR"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Shop") {
                    TextField("Business name", text: $settings.business)
                    Picker("Currency", selection: $settings.currencyCode) {
                        ForEach(currencyOptions, id: \.self) { Text($0).tag($0) }
                    }
                    HStack {
                        Text("Monthly target")
                        Spacer()
                        TextField("0", value: $settings.monthlyTarget, format: .number.precision(.fractionLength(0)))
                            .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(maxWidth: 140)
                    }
                }
                Section {
                    TextField("One per line", text: $channelsText, axis: .vertical).lineLimit(3...8)
                } header: {
                    Text("Sales channels")
                } footer: {
                    Text("One per line, for example Web shop, Markets, Instagram.")
                }

                Section {
                    ShareLink(item: BackupFile(data: store.backupJSON()), preview: SharePreview("Sales backup")) {
                        Label("Back up to a file", systemImage: "externaldrive")
                    }
                    Button { importing = true } label: { Label("Restore from a backup", systemImage: "arrow.down.doc") }
                    ShareLink(item: store.csv(), preview: SharePreview("Orders CSV")) {
                        Label("Export orders as CSV", systemImage: "tablecells")
                    }
                } header: {
                    Text("Your data")
                } footer: {
                    Text("Everything is stored on this iPhone only. Back it up now and then. Backups from the web version of the app can be restored here too.")
                }

                Section {
                    if store.data.demo {
                        Button("Remove sample data", role: .destructive) { store.eraseAll(); message = "Sample data removed" }
                    } else if store.data.orders.isEmpty {
                        Button("Load sample data") { store.loadSampleData(); dismiss() }
                    }
                    Button("Erase all data", role: .destructive) { confirmErase = true }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let ch = channelsText.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        if !ch.isEmpty { settings.channels = ch }
                        if settings.business.trimmingCharacters(in: .whitespaces).isEmpty { settings.business = "My shop" }
                        store.data.settings = settings
                        store.save()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                settings = store.data.settings
                channelsText = settings.channels.joined(separator: "\n")
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let raw = try? Data(contentsOf: url), store.restore(from: raw) {
                    settings = store.data.settings
                    channelsText = settings.channels.joined(separator: "\n")
                    message = "Backup restored"
                } else {
                    message = "That file isn't a sales backup"
                }
            }
            .confirmationDialog("Erase every order and product on this iPhone?", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Erase all data", role: .destructive) { store.eraseAll(); message = "All data erased" }
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private var currencyOptions: [String] {
        currencies.contains(settings.currencyCode) ? currencies : currencies + [settings.currencyCode]
    }
}

struct BackupFile: Transferable {
    let data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { $0.data }
            .suggestedFileName("sales-backup.json")
    }
}
