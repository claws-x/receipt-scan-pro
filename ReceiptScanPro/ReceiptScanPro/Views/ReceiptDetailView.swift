import SwiftUI

struct ReceiptDetailView: View {
    @ObservedObject var viewModel: ReceiptViewModel
    let receipt: Receipt
    @Environment(\.dismiss) var dismiss
    
    @State private var editedTitle: String
    @State private var editedAmount: String
    @State private var editedDate: Date
    @State private var editedMerchant: String
    @State private var editedCategory: Receipt.Category
    @State private var editedNotes: String
    @State private var showingDeleteAlert = false
    @State private var isEditing = false
    
    init(viewModel: ReceiptViewModel, receipt: Receipt) {
        self.viewModel = viewModel
        self.receipt = receipt
        
        _editedTitle = State(initialValue: receipt.title)
        _editedAmount = State(initialValue: String(format: "%.0f", receipt.amount))
        _editedDate = State(initialValue: receipt.date)
        _editedMerchant = State(initialValue: receipt.merchant)
        _editedCategory = State(initialValue: receipt.category)
        _editedNotes = State(initialValue: receipt.notes)
    }
    
    var body: some View {
        Form {
            Section("基本信息") {
                TextField("标题", text: $editedTitle)
                    .disabled(!isEditing)
                
                HStack {
                    Text("金额")
                    Spacer()
                    TextField("金额", text: $editedAmount)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .disabled(!isEditing)
                }
                
                DatePicker("日期", selection: $editedDate, displayedComponents: .date)
                    .disabled(!isEditing)
                
                TextField("商家", text: $editedMerchant)
                    .disabled(!isEditing)
            }
            
            Section("分类") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 12) {
                    ForEach(Receipt.Category.allCases, id: \.self) { category in
                        CategoryButton(
                            category: category,
                            isSelected: editedCategory == category,
                            isEnabled: isEditing
                        ) {
                            editedCategory = category
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            
            Section("备注") {
                TextEditor(text: $editedNotes)
                    .frame(minHeight: 100)
                    .disabled(!isEditing)
            }
            
            Section {
                Text("ID: \(receipt.id.uuidString.prefix(8))...")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("创建：\(receipt.createdAt, style: .date)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("更新：\(receipt.updatedAt, style: .date)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } header: {
                Text("元数据")
            }
            
            if !isEditing {
                Section {
                    Button("编辑", role: .none) {
                        isEditing = true
                    }
                    .foregroundColor(.blue)
                }
            } else {
                Section {
                    Button("保存") {
                        saveChanges()
                    }
                    .foregroundColor(.green)
                    
                    Button("取消") {
                        resetChanges()
                        isEditing = false
                    }
                    .foregroundColor(.orange)
                }
            }
            
            Section {
                Button("删除", role: .destructive) {
                    showingDeleteAlert = true
                }
            }
        }
        .navigationTitle(receipt.merchant.isEmpty ? "收据详情" : receipt.merchant)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if isEditing {
                    Button("完成") {
                        saveChanges()
                        dismiss()
                    }
                    .foregroundColor(.green)
                }
            }
        }
        .alert("确认删除", isPresented: $showingDeleteAlert) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                viewModel.deleteReceipt(receipt)
                dismiss()
            }
        } message: {
            Text("确定要删除这张收据吗？此操作无法撤销。")
        }
    }
    
    private func saveChanges() {
        var updated = receipt
        updated.title = editedTitle
        updated.amount = Double(editedAmount) ?? 0
        updated.date = editedDate
        updated.merchant = editedMerchant
        updated.category = editedCategory
        updated.notes = editedNotes
        
        viewModel.saveReceipt(updated)
        isEditing = false
    }
    
    private func resetChanges() {
        editedTitle = receipt.title
        editedAmount = String(format: "%.0f", receipt.amount)
        editedDate = receipt.date
        editedMerchant = receipt.merchant
        editedCategory = receipt.category
        editedNotes = receipt.notes
    }
}

// MARK: - Category Button

struct CategoryButton: View {
    let category: Receipt.Category
    let isSelected: Bool
    let isEnabled: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(category.icon)
                    .font(.system(size: 24))
                Text(category.rawValue)
                    .font(.caption)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected ? Color(hex: category.color) : Color.gray.opacity(0.1))
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(8)
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1.0 : 0.5)
    }
}

#Preview {
    NavigationView {
        ReceiptDetailView(viewModel: ReceiptViewModel(), receipt: Receipt(
            title: "测试收据",
            amount: 1500,
            date: Date(),
            merchant: "测试商店",
            category: .dining
        ))
    }
}
