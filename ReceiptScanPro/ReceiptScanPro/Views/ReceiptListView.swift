import SwiftUI

struct ReceiptListView: View {
    @ObservedObject var viewModel: ReceiptViewModel
    
    var body: some View {
        Group {
            if !viewModel.hasStoredReceipts {
                EmptyStateView()
            } else {
                receiptList
            }
        }
        .searchable(text: $viewModel.searchText, prompt: Text(L10n.searchPrompt))
        .onChange(of: viewModel.searchText) { _, _ in
            viewModel.applyFilters()
        }
        .onChange(of: viewModel.selectedTimeScope) { _, _ in
            viewModel.applyFilters()
        }
        .onChange(of: viewModel.selectedSortMode) { _, _ in
            viewModel.applyFilters()
        }
    }
    
    private var receiptList: some View {
        List {
            // 统计卡片
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Picker(L10n.string("filter.period"), selection: $viewModel.selectedTimeScope) {
                        ForEach(ReceiptTimeScope.allCases) { scope in
                            Text(scope.title).tag(scope)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker(L10n.string("sort.title"), selection: $viewModel.selectedSortMode) {
                        ForEach(ReceiptSortMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.totalSpending)
                            .font(.caption)
                            .foregroundColor(.secondary)

                        if viewModel.totalAmountsByCurrency.isEmpty {
                            Text(L10n.string("list.noMatchingReceipts"))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        } else {
                            CurrencyTotalsStack(totals: viewModel.totalAmountsByCurrency)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            
            // 分类筛选
            Section(L10n.categoryFilter) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        FilterChip(
                            title: L10n.all,
                            isSelected: viewModel.selectedCategoryID == nil,
                            color: viewModel.selectedCategoryID == nil ? .blue : .gray
                        ) {
                            viewModel.selectedCategoryID = nil
                            viewModel.applyFilters()
                        }
                        
                        ForEach(viewModel.categoryOptions) { category in
                            FilterChip(
                                title: category.title,
                                icon: category.icon,
                                isSelected: viewModel.selectedCategoryID == category.id,
                                color: Color(hex: category.color) ?? .gray
                            ) {
                                viewModel.selectedCategoryID = category.id
                                viewModel.applyFilters()
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            
            // 收据列表
            if viewModel.receipts.isEmpty {
                Section {
                    EmptyFilteredStateView()
                        .frame(maxWidth: .infinity)
                }
            } else {
                ForEach(viewModel.receiptSections) { section in
                    Section {
                        ForEach(section.receipts) { receipt in
                            NavigationLink(destination: ReceiptDetailView(viewModel: viewModel, receipt: receipt)) {
                                ReceiptRowView(receipt: receipt)
                            }
                        }
                        .onDelete { offsets in
                            deleteReceipts(at: offsets, in: section)
                        }
                    } header: {
                        PeriodSectionHeader(section: section)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }
    
    private func deleteReceipts(at offsets: IndexSet, in section: ReceiptPeriodSection) {
        for index in offsets {
            viewModel.deleteReceipt(section.receipts[index])
        }
    }
}

// MARK: - Period Header

struct PeriodSectionHeader: View {
    let section: ReceiptPeriodSection

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(section.title)
                    .font(.headline)
                Spacer()
                Text(L10n.receiptCount(section.receipts.count))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            CurrencyTotalsStack(totals: section.totals, alignment: .leading, amountFont: .caption, amountWeight: .semibold)
                .foregroundColor(.secondary)
        }
        .textCase(nil)
        .padding(.vertical, 4)
    }
}

// MARK: - Currency Totals

struct CurrencyTotalsStack: View {
    let totals: [CurrencyTotal]
    var alignment: HorizontalAlignment = .leading
    var amountFont: Font = .title2
    var amountWeight: Font.Weight = .bold

    var body: some View {
        VStack(alignment: alignment, spacing: 3) {
            ForEach(totals) { total in
                Text(total.formattedAmount)
                    .font(amountFont)
                    .fontWeight(amountWeight)
            }
        }
    }
}

// MARK: - Receipt Row

struct ReceiptRowView: View {
    let receipt: Receipt
    
    var body: some View {
        HStack(spacing: 12) {
            // 分类图标
            Text(receipt.categoryIcon)
                .font(.system(size: 30))
                .frame(width: 50, height: 50)
                .background(Color(hex: receipt.categoryColor)?.opacity(0.2))
                .cornerRadius(10)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(receipt.merchant)
                    .font(.headline)
                Text(receipt.formattedDateTime)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text(receipt.formattedAmount)
                    .font(.headline)
                Text(receipt.categoryDisplayName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Filter Chip

struct FilterChip: View {
    let title: String
    var icon: String = ""
    let isSelected: Bool
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if !icon.isEmpty {
                    Text(icon)
                }
                Text(title)
            }
            .font(.caption)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? color : color.opacity(0.2))
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(20)
        }
    }
}

// MARK: - Empty State

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "receipt")
                .font(.system(size: 60))
                .foregroundColor(.gray.opacity(0.5))
            
            Text(L10n.noReceiptsTitle)
                .font(.title2)
                .fontWeight(.medium)
            
            Text(L10n.noReceiptsMessage)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}

struct EmptyFilteredStateView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 42))
                .foregroundColor(.gray.opacity(0.55))

            Text(L10n.string("list.noMatchingReceipts"))
                .font(.headline)

            Text(L10n.string("list.adjustFilters"))
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 24)
    }
}

// MARK: - Color Extension

extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")
        
        var rgb: UInt64 = 0
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else {
            return nil
        }
        
        let r = Double((rgb & 0xFF0000) >> 16) / 255.0
        let g = Double((rgb & 0x00FF00) >> 8) / 255.0
        let b = Double(rgb & 0x0000FF) / 255.0
        
        self.init(red: r, green: g, blue: b)
    }
}

#if DEBUG
struct ReceiptListView_Previews: PreviewProvider {
    static var previews: some View {
        ReceiptListView(viewModel: ReceiptViewModel())
    }
}
#endif
