import SwiftUI

struct ReceiptDetailView: View {
    @ObservedObject var viewModel: ReceiptViewModel
    let receipt: Receipt
    @Environment(\.dismiss) var dismiss
    
    @State private var editedTitle: String
    @State private var editedAmount: String
    @State private var editedCurrencyCode: String
    @State private var editedDate: Date
    @State private var editedMerchant: String
    @State private var editedAddress: String
    @State private var editedPhoneNumber: String
    @State private var editedCategory: Receipt.Category
    @State private var editedCategoryOptionID: String
    @State private var editedCustomCategory: String
    @State private var editedLineItemsText: String
    @State private var editedOCRText: String
    @State private var editedNotes: String
    @State private var showingDeleteAlert = false
    @State private var isEditing = false
    @State private var validationMessage: String?
    @State private var pendingReceiptToSave: Receipt?
    @State private var duplicateMessage = ""
    @State private var showingDuplicateAlert = false
    @State private var dismissAfterSaving = false
    
    init(viewModel: ReceiptViewModel, receipt: Receipt) {
        self.viewModel = viewModel
        self.receipt = receipt
        
        _editedTitle = State(initialValue: receipt.title)
        _editedAmount = State(initialValue: receipt.editableAmountText)
        _editedCurrencyCode = State(initialValue: receipt.normalizedCurrencyCode)
        _editedDate = State(initialValue: receipt.date)
        _editedMerchant = State(initialValue: receipt.merchant)
        _editedAddress = State(initialValue: receipt.address)
        _editedPhoneNumber = State(initialValue: receipt.phoneNumber)
        _editedCategory = State(initialValue: receipt.category)
        _editedCategoryOptionID = State(initialValue: receipt.categoryOption.id)
        _editedCustomCategory = State(initialValue: receipt.customCategoryName ?? "")
        _editedLineItemsText = State(initialValue: receipt.lineItemsText)
        _editedOCRText = State(initialValue: receipt.ocrText)
        _editedNotes = State(initialValue: receipt.notes)
    }
    
    var body: some View {
        Form {
            if !isEditing {
                Section {
                    ReceiptSummaryPanel(
                        title: receipt.title,
                        merchant: receipt.merchant,
                        formattedAmount: receipt.formattedAmount,
                        date: receipt.date,
                        address: receipt.address,
                        phoneNumber: receipt.phoneNumber,
                        categoryTitle: receipt.categoryDisplayName,
                        categoryIcon: receipt.categoryIcon
                    )
                }
            }

            Section(L10n.basicInfo) {
                TextField(L10n.title, text: $editedTitle)
                    .disabled(!isEditing)
                
                if isEditing {
                    HStack {
                        Text(L10n.amount)
                        Spacer()
                        TextField(L10n.amount, text: $editedAmount)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }

                    TextField(L10n.currency, text: $editedCurrencyCode)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled(true)
                } else {
                    HStack {
                        Text(L10n.amount)
                        Spacer()
                        Text(receipt.formattedAmount)
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Text(L10n.currency)
                        Spacer()
                        Text(receipt.normalizedCurrencyCode)
                            .foregroundColor(.secondary)
                    }
                }
                
                DatePicker(L10n.date, selection: $editedDate, displayedComponents: [.date, .hourAndMinute])
                    .disabled(!isEditing)
                
                TextField(L10n.merchant, text: $editedMerchant)
                    .disabled(!isEditing)

                TextField(L10n.address, text: $editedAddress)
                    .disabled(!isEditing)

                TextField(L10n.phoneNumber, text: $editedPhoneNumber)
                    .keyboardType(.phonePad)
                    .disabled(!isEditing)
            }
            
            Section(L10n.category) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 12) {
                    ForEach(viewModel.categoryOptions) { category in
                        CategoryButton(
                            category: category,
                            isSelected: editedCategoryOptionID == category.id,
                            isEnabled: isEditing
                        ) {
                            selectCategory(category)
                        }
                    }
                }
                .padding(.vertical, 8)

                if isEditing || !editedCustomCategory.isEmpty {
                    TextField(L10n.customCategory, text: $editedCustomCategory)
                        .disabled(!isEditing)
                        .textInputAutocapitalization(.words)
                }
            }
            
            Section(L10n.notes) {
                TextEditor(text: $editedNotes)
                    .frame(minHeight: 100)
                    .disabled(!isEditing)
            }

            Section(L10n.lineItems) {
                if isEditing {
                    TextEditor(text: $editedLineItemsText)
                        .frame(minHeight: 100)
                } else {
                    ReceiptLineItemsList(
                        items: Receipt.cleanedLineItems(receipt.lineItems),
                        currencyCode: receipt.normalizedCurrencyCode
                    )
                }
            }

            if isEditing || !editedOCRText.isEmpty {
                Section {
                    if isEditing {
                        TextEditor(text: $editedOCRText)
                            .frame(minHeight: 120)
                    } else {
                        DisclosureGroup(L10n.ocrText) {
                            Text(editedOCRText)
                                .font(.footnote)
                                .foregroundColor(.secondary)
                                .textSelection(.enabled)
                                .padding(.vertical, 6)
                        }
                    }
                }
            }

            if let validationMessage {
                Section {
                    Text(validationMessage)
                        .foregroundColor(.red)
                }
            }
            
            Section {
                Text("ID: \(receipt.id.uuidString.prefix(8))...")
                    .font(.caption)
                    .foregroundColor(.secondary)
                HStack {
                    Text(L10n.created + ":")
                    Text(receipt.createdAt, style: .date)
                }
                .font(.caption)
                .foregroundColor(.secondary)
                HStack {
                    Text(L10n.updated + ":")
                    Text(receipt.updatedAt, style: .date)
                }
                .font(.caption)
                .foregroundColor(.secondary)
            } header: {
                Text(L10n.metadata)
            }
            
            if !isEditing {
                Section {
                    Button(L10n.edit, role: .none) {
                        isEditing = true
                    }
                    .foregroundColor(.blue)
                }
            } else {
                Section {
                    Button(L10n.save) {
                        dismissAfterSaving = false
                        _ = saveChanges()
                    }
                    .foregroundColor(.green)
                    
                    Button(L10n.cancel) {
                        resetChanges()
                        isEditing = false
                    }
                    .foregroundColor(.orange)
                }
            }
            
            Section {
                Button(L10n.delete, role: .destructive) {
                    showingDeleteAlert = true
                }
            }
        }
        .navigationTitle(receipt.merchant.isEmpty ? L10n.receiptDetails : receipt.merchant)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if isEditing {
                    Button(L10n.done) {
                        dismissAfterSaving = true
                        if saveChanges() {
                            dismiss()
                        }
                    }
                    .foregroundColor(.green)
                }
            }
        }
        .alert(L10n.confirmDeleteTitle, isPresented: $showingDeleteAlert) {
            Button(L10n.cancel, role: .cancel) {}
            Button(L10n.delete, role: .destructive) {
                viewModel.deleteReceipt(receipt)
                dismiss()
            }
        } message: {
            Text(L10n.confirmDeleteMessage)
        }
        .alert(L10n.possibleDuplicateTitle, isPresented: $showingDuplicateAlert) {
            Button(L10n.cancel, role: .cancel) {
                pendingReceiptToSave = nil
                dismissAfterSaving = false
            }
            Button(L10n.saveAnyway) {
                if let pendingReceiptToSave {
                    commitReceipt(pendingReceiptToSave)
                    if dismissAfterSaving {
                        dismiss()
                    }
                }
                dismissAfterSaving = false
            }
        } message: {
            Text(duplicateMessage)
        }
    }
    
    @discardableResult
    private func saveChanges() -> Bool {
        guard let amount = L10n.parseAmount(editedAmount), amount >= 0 else {
            validationMessage = L10n.invalidAmount
            return false
        }

        var updated = receipt
        updated.title = editedTitle
        updated.amount = amount
        updated.currencyCode = L10n.normalizedCurrencyCode(editedCurrencyCode)
        updated.date = editedDate
        updated.merchant = editedMerchant
        updated.address = editedAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.phoneNumber = editedPhoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        applyEditedCategory(to: &updated)
        updated.lineItems = Receipt.lineItems(from: editedLineItemsText)
        updated.ocrText = editedOCRText.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.notes = editedNotes

        if let duplicate = viewModel.potentialDuplicate(for: updated) {
            pendingReceiptToSave = updated
            duplicateMessage = L10n.possibleDuplicateMessage(
                merchant: duplicate.merchant.isEmpty ? duplicate.title : duplicate.merchant,
                date: duplicate.formattedDate,
                amount: duplicate.formattedAmount
            )
            showingDuplicateAlert = true
            return false
        }

        commitReceipt(updated)
        return true
    }

    private func commitReceipt(_ receipt: Receipt) {
        viewModel.saveReceipt(receipt)
        isEditing = false
        validationMessage = nil
        pendingReceiptToSave = nil
    }
    
    private func resetChanges() {
        editedTitle = receipt.title
        editedAmount = receipt.editableAmountText
        editedCurrencyCode = receipt.normalizedCurrencyCode
        editedDate = receipt.date
        editedMerchant = receipt.merchant
        editedAddress = receipt.address
        editedPhoneNumber = receipt.phoneNumber
        editedCategory = receipt.category
        editedCategoryOptionID = receipt.categoryOption.id
        editedCustomCategory = receipt.customCategoryName ?? ""
        editedLineItemsText = receipt.lineItemsText
        editedOCRText = receipt.ocrText
        editedNotes = receipt.notes
        validationMessage = nil
    }

    private func selectCategory(_ category: ReceiptCategoryOption) {
        editedCategoryOptionID = category.id
        if let builtInCategory = category.builtInCategory {
            editedCategory = builtInCategory
            editedCustomCategory = ""
        } else if let customName = category.customName {
            editedCategory = .other
            editedCustomCategory = customName
        }
    }

    private func applyEditedCategory(to receipt: inout Receipt) {
        if let customCategory = Receipt.normalizedCustomCategory(editedCustomCategory) {
            receipt.category = .other
            receipt.customCategory = customCategory
            return
        }

        if let selectedCategory = viewModel.categoryOption(id: editedCategoryOptionID)?.builtInCategory {
            receipt.category = selectedCategory
            receipt.customCategory = nil
        } else {
            receipt.category = editedCategory
            receipt.customCategory = nil
        }
    }
}

// MARK: - Category Button

struct CategoryButton: View {
    let category: ReceiptCategoryOption
    let isSelected: Bool
    let isEnabled: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(category.icon)
                    .font(.system(size: 24))
                Text(category.title)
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

// MARK: - Receipt Summary Components

struct ReceiptSummaryPanel: View {
    let title: String
    let merchant: String
    let formattedAmount: String
    let date: Date
    let address: String
    let phoneNumber: String
    let categoryTitle: String
    let categoryIcon: String

    private var displayMerchant: String {
        let merchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        if !merchant.isEmpty {
            return merchant
        }

        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? L10n.untitledReceipt : title
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(displayMerchant)
                        .font(.headline)
                        .lineLimit(2)
                    Text(date, style: .date)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Text(formattedAmount)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.trailing)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }

            ReceiptSummaryRow(systemImage: "clock", title: L10n.date, value: L10n.formatDateTime(date))

            if !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ReceiptSummaryRow(systemImage: "mappin.and.ellipse", title: L10n.address, value: address)
            }

            if !phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ReceiptSummaryRow(systemImage: "phone", title: L10n.phoneNumber, value: phoneNumber)
            }

            ReceiptSummaryRow(systemImage: "tag", title: L10n.category, value: "\(categoryIcon) \(categoryTitle)")
        }
        .padding(.vertical, 4)
    }
}

struct ReceiptSummaryRow: View {
    let systemImage: String
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .foregroundColor(.secondary)
                .frame(width: 18)
            Text(title)
                .foregroundColor(.secondary)
                .frame(width: 82, alignment: .leading)
            Text(value)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .font(.subheadline)
    }
}

struct ReceiptLineItemsList: View {
    let items: [ReceiptLineItem]
    let currencyCode: String

    var body: some View {
        if items.isEmpty {
            Text(L10n.noLineItems)
                .font(.subheadline)
                .foregroundColor(.secondary)
        } else {
            VStack(spacing: 0) {
                ForEach(items) { item in
                    HStack(alignment: .firstTextBaseline) {
                        Text(item.name)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if let amount = item.amount {
                            Text(L10n.formatCurrency(amount, code: currencyCode))
                                .foregroundColor(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .font(.subheadline)
                    .padding(.vertical, 6)
                }
            }
        }
    }
}

#if DEBUG
struct ReceiptDetailView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            ReceiptDetailView(viewModel: ReceiptViewModel(), receipt: Receipt(
                title: "Test Receipt",
                amount: 1500,
                date: Date(),
                merchant: "Test Store",
                category: .dining
            ))
        }
    }
}
#endif
