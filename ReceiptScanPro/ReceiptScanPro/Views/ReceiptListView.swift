import SwiftUI

struct ReceiptListView: View {
    @ObservedObject var viewModel: ReceiptViewModel
    @State private var showingExportOptions = false
    
    var body: some View {
        Group {
            if viewModel.receipts.isEmpty {
                EmptyStateView()
            } else {
                receiptList
            }
        }
        .searchable(text: $viewModel.searchText, prompt: "搜索商家或备注")
        .onChange(of: viewModel.searchText) { _, _ in
            viewModel.applyFilters()
        }
    }
    
    private var receiptList: some View {
        List {
            // 统计卡片
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("总支出")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(viewModel.totalAmount, format: .currency(code: "JPY"))
                        .font(.title2)
                        .fontWeight(.bold)
                }
                .padding(.vertical, 8)
            }
            
            // 分类筛选
            Section("分类筛选") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        FilterChip(
                            title: "全部",
                            isSelected: viewModel.selectedCategory == nil,
                            color: viewModel.selectedCategory == nil ? .blue : .gray
                        ) {
                            viewModel.selectedCategory = nil
                            viewModel.applyFilters()
                        }
                        
                        ForEach(Receipt.Category.allCases, id: \.self) { category in
                            FilterChip(
                                title: category.rawValue,
                                icon: category.icon,
                                isSelected: viewModel.selectedCategory == category,
                                color: Color(hex: category.color) ?? .gray
                            ) {
                                viewModel.selectedCategory = category
                                viewModel.applyFilters()
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            
            // 收据列表
            Section("收据 (\(viewModel.receipts.count))") {
                ForEach(viewModel.receipts) { receipt in
                    NavigationLink(destination: ReceiptDetailView(viewModel: viewModel, receipt: receipt)) {
                        ReceiptRowView(receipt: receipt)
                    }
                }
                .onDelete(perform: deleteReceipts)
            }
        }
        .listStyle(.insetGrouped)
    }
    
    private func deleteReceipts(at offsets: IndexSet) {
        for index in offsets {
            viewModel.deleteReceipt(viewModel.receipts[index])
        }
    }
}

// MARK: - Receipt Row

struct ReceiptRowView: View {
    let receipt: Receipt
    
    var body: some View {
        HStack(spacing: 12) {
            // 分类图标
            Text(receipt.category.icon)
                .font(.system(size: 30))
                .frame(width: 50, height: 50)
                .background(Color(hex: receipt.category.color)?.opacity(0.2))
                .cornerRadius(10)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(receipt.merchant)
                    .font(.headline)
                Text(receipt.formattedDate)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text(receipt.formattedAmount)
                    .font(.headline)
                Text(receipt.category.rawValue)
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
            
            Text("还没有收据")
                .font(.title2)
                .fontWeight(.medium)
            
            Text("点击右上角相机按钮\n扫描您的第一张收据")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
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

#Preview {
    ReceiptListView(viewModel: ReceiptViewModel())
}
