import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = ReceiptViewModel()
    @State private var showingScanner = false
    @State private var showingExportOptions = false
    
    var body: some View {
        NavigationView {
            ReceiptListView(viewModel: viewModel)
                .navigationTitle(L10n.appTitle)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        NavigationLink(destination: StatisticsView(viewModel: viewModel)) {
                            Image(systemName: "chart.bar.xaxis")
                                .font(.title2)
                        }
                        .disabled(!viewModel.hasStoredReceipts)
                    }

                    ToolbarItem(placement: .primaryAction) {
                        Button(action: { showingScanner = true }) {
                            Image(systemName: "camera.viewfinder")
                                .font(.title2)
                        }
                    }
                    
                    ToolbarItem(placement: .secondaryAction) {
                        Button(action: { showingExportOptions = true }) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.title2)
                        }
                        .disabled(!viewModel.hasStoredReceipts)
                    }
                }
                .alert(L10n.operationFailed, isPresented: Binding(
                    get: { viewModel.error != nil },
                    set: { if !$0 { viewModel.error = nil } }
                )) {
                    Button(L10n.ok, role: .cancel) {}
                } message: {
                    Text(viewModel.error ?? L10n.genericRetry)
                }
                .sheet(isPresented: $showingScanner) {
                    ScanView(viewModel: viewModel)
                }
                .sheet(isPresented: $showingExportOptions) {
                    ExportOptionsView(viewModel: viewModel)
                }
        }
    }
}

// MARK: - Share Button

struct ShareButton: View {
    let csvURL: URL?
    
    var body: some View {
        if let url = csvURL {
            ShareLink(item: url) {
                Image(systemName: "square.and.arrow.up")
                    .font(.title2)
            }
        } else {
            Image(systemName: "square.and.arrow.up")
                .font(.title2)
                .opacity(0.3)
        }
    }
}

// MARK: - Export Options

struct ExportOptionsView: View {
    @ObservedObject var viewModel: ReceiptViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var selectedCategoryID: String = ""
    @State private var exportURL: URL?

    init(viewModel: ReceiptViewModel) {
        self.viewModel = viewModel
        let range = viewModel.defaultExportDateRange
        _startDate = State(initialValue: range.start)
        _endDate = State(initialValue: range.end)
        _selectedCategoryID = State(initialValue: viewModel.selectedCategoryID ?? "")
    }

    var body: some View {
        NavigationView {
            Form {
                Section(L10n.string("export.dateRange")) {
                    DatePicker(L10n.string("export.startDate"), selection: $startDate, displayedComponents: .date)
                    DatePicker(L10n.string("export.endDate"), selection: $endDate, displayedComponents: .date)
                }

                Section(L10n.categoryFilter) {
                    Picker(L10n.category, selection: $selectedCategoryID) {
                        Text(L10n.all).tag("")
                        ForEach(viewModel.categoryOptions) { category in
                            Text("\(category.icon) \(category.title)").tag(category.id)
                        }
                    }
                }

                Section {
                    HStack {
                        Label(L10n.string("export.matchingReceipts"), systemImage: "doc.text.magnifyingglass")
                        Spacer()
                        Text("\(matchingReceiptCount)")
                            .fontWeight(.semibold)
                    }

                    Button {
                        exportURL = viewModel.exportToCSV(
                            startDate: startDate,
                            endDate: endDate,
                            categoryID: selectedCategoryID.isEmpty ? nil : selectedCategoryID
                        )
                    } label: {
                        Label(L10n.string("export.generateCSV"), systemImage: "tablecells")
                    }
                    .disabled(matchingReceiptCount == 0)
                }

                if let exportURL {
                    Section {
                        ShareLink(item: exportURL) {
                            Label(L10n.string("export.shareCSV"), systemImage: "square.and.arrow.up")
                        }
                    } footer: {
                        Text(L10n.string("export.ready"))
                    }
                }
            }
            .navigationTitle(L10n.string("export.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.done) {
                        dismiss()
                    }
                }
            }
            .onChange(of: startDate) { _, _ in exportURL = nil }
            .onChange(of: endDate) { _, _ in exportURL = nil }
            .onChange(of: selectedCategoryID) { _, _ in exportURL = nil }
        }
    }

    private var matchingReceiptCount: Int {
        viewModel.exportReceiptCount(
            startDate: startDate,
            endDate: endDate,
            categoryID: selectedCategoryID.isEmpty ? nil : selectedCategoryID
        )
    }
}

// MARK: - Statistics

struct StatisticsView: View {
    @ObservedObject var viewModel: ReceiptViewModel

    var body: some View {
        List {
            Section {
                Picker(L10n.string("filter.period"), selection: $viewModel.selectedTimeScope) {
                    ForEach(ReceiptTimeScope.allCases) { scope in
                        Text(scope.title).tag(scope)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: viewModel.selectedTimeScope) { _, _ in
                    viewModel.applyFilters()
                }
            }

            if viewModel.receipts.isEmpty {
                Section {
                    EmptyFilteredStateView()
                        .frame(maxWidth: .infinity)
                }
            } else {
                Section(L10n.string("stats.byCurrency")) {
                    CurrencyTotalsStack(totals: viewModel.totalAmountsByCurrency, amountFont: .title3)
                }

                Section(L10n.string("stats.byCategory")) {
                    ForEach(viewModel.categorySpendSummaries) { summary in
                        SpendSummaryRow(
                            icon: summary.category.icon,
                            title: summary.category.title,
                            color: Color(hex: summary.category.color) ?? .gray,
                            receiptCount: summary.receiptCount,
                            totals: summary.totals
                        )
                    }
                }

                Section(L10n.string("stats.topMerchants")) {
                    ForEach(viewModel.merchantSpendSummaries) { summary in
                        SpendSummaryRow(
                            icon: "storefront",
                            title: summary.merchant,
                            color: .blue,
                            receiptCount: summary.receiptCount,
                            totals: summary.totals,
                            usesSystemIcon: true
                        )
                    }
                }
            }
        }
        .navigationTitle(L10n.string("stats.title"))
    }
}

struct SpendSummaryRow: View {
    let icon: String
    let title: String
    let color: Color
    let receiptCount: Int
    let totals: [CurrencyTotal]
    var usesSystemIcon = false

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if usesSystemIcon {
                    Image(systemName: icon)
                        .font(.title3)
                } else {
                    Text(icon)
                        .font(.title3)
                }
            }
            .frame(width: 38, height: 38)
            .background(color.opacity(0.18))
            .foregroundColor(color)
            .cornerRadius(8)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(L10n.receiptCount(receiptCount))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            CurrencyTotalsStack(totals: totals, alignment: .trailing, amountFont: .subheadline, amountWeight: .semibold)
        }
        .padding(.vertical, 4)
    }
}

#if DEBUG
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
#endif
