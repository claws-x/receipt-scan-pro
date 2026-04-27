import SwiftUI
import UIKit

struct ScanView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: ReceiptViewModel
    @State private var activePicker: ImagePickerRoute?
    @State private var inputImage: UIImage?
    @State private var isProcessing = false
    @State private var draftReceipt: Receipt?
    @State private var pendingDraftReceipts: [Receipt] = []
    @State private var scanError: String?
    @State private var showingError = false

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // 相机预览占位
                CameraPreviewView(image: $inputImage)
                    .frame(height: 300)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                    )

                Text(L10n.scanInstruction)
                    .foregroundColor(.secondary)

                // 操作按钮
                HStack(spacing: 30) {
                    Button(action: selectPhoto) {
                        VStack {
                            Image(systemName: "photo.on.rectangle")
                                .font(.system(size: 30))
                            Text(L10n.selectFromPhotos)
                                .font(.caption)
                        }
                        .foregroundColor(.white)
                        .frame(width: 120, height: 80)
                        .background(Color.blue)
                        .cornerRadius(12)
                    }

                    Button(action: takePhoto) {
                        VStack {
                            Image(systemName: "camera")
                                .font(.system(size: 30))
                            Text(L10n.takePhoto)
                                .font(.caption)
                        }
                        .foregroundColor(.white)
                        .frame(width: 120, height: 80)
                        .background(Color.green)
                        .cornerRadius(12)
                    }
                }

                if isProcessing {
                    ProgressView(L10n.processing)
                        .padding()
                }

                Spacer()
            }
            .padding()
            .navigationTitle(L10n.scanReceipt)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.cancel) { dismiss() }
                }
            }
            .sheet(item: $activePicker) { route in
                ImagePicker(image: $inputImage, sourceType: route.sourceType)
            }
            .sheet(item: $draftReceipt) { receipt in
                EditReceiptView(viewModel: viewModel, receipt: receipt, onSaved: {
                    showNextDraftOrDismiss()
                })
            }
            .alert(L10n.unableToScan, isPresented: $showingError) {
                Button(L10n.ok, role: .cancel) {}
            } message: {
                Text(scanError ?? L10n.genericRetry)
            }
            .onChange(of: inputImage) { _, newValue in
                if let image = newValue {
                    processImage(image)
                }
            }
        }
    }

    private func selectPhoto() {
        guard UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else {
            showError(L10n.photoLibraryUnavailable)
            return
        }

        prepareForNewImage()
        activePicker = .photoLibrary
    }

    private func takePhoto() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            showError(L10n.cameraUnavailable)
            return
        }

        prepareForNewImage()
        activePicker = .camera
    }

    private func processImage(_ image: UIImage) {
        isProcessing = true

        viewModel.processImage(image) { receipts in
            isProcessing = false

            if let firstReceipt = receipts.first {
                pendingDraftReceipts = Array(receipts.dropFirst())
                draftReceipt = firstReceipt
            } else if let error = viewModel.error {
                showError(error)
            }
        }
    }

    private func showError(_ message: String) {
        scanError = message
        showingError = true
    }

    private func prepareForNewImage() {
        inputImage = nil
        draftReceipt = nil
        pendingDraftReceipts = []
        scanError = nil
        showingError = false
    }

    private func showNextDraftOrDismiss() {
        if pendingDraftReceipts.isEmpty {
            dismiss()
        } else {
            draftReceipt = pendingDraftReceipts.removeFirst()
        }
    }
}

private enum ImagePickerRoute: Identifiable {
    case photoLibrary
    case camera

    var id: String {
        switch self {
        case .photoLibrary: return "photoLibrary"
        case .camera: return "camera"
        }
    }

    var sourceType: UIImagePickerController.SourceType {
        switch self {
        case .photoLibrary: return .photoLibrary
        case .camera: return .camera
        }
    }
}

// MARK: - Camera Preview

struct CameraPreviewView: View {
    @Binding var image: UIImage?

    var body: some View {
        ZStack {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.1))
                Image(systemName: "camera.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.gray.opacity(0.5))
            }
        }
    }
}

// MARK: - Image Picker

struct ImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    let sourceType: UIImagePickerController.SourceType
    @Environment(\.dismiss) var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        picker.sourceType = sourceType
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {
        if uiViewController.sourceType != sourceType,
           UIImagePickerController.isSourceTypeAvailable(sourceType) {
            uiViewController.sourceType = sourceType
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker

        init(_ parent: ImagePicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.image = image
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - OCR Review

struct EditReceiptView: View {
    @ObservedObject var viewModel: ReceiptViewModel
    let receipt: Receipt
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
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
    @State private var validationMessage: String?
    @State private var pendingReceiptToSave: Receipt?
    @State private var duplicateMessage = ""
    @State private var showingDuplicateAlert = false

    init(viewModel: ReceiptViewModel, receipt: Receipt, onSaved: @escaping () -> Void) {
        self.viewModel = viewModel
        self.receipt = receipt
        self.onSaved = onSaved

        _editedTitle = State(initialValue: receipt.title)
        _editedAmount = State(initialValue: receipt.amount == 0 ? "" : receipt.editableAmountText)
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
        NavigationView {
            Form {
                Section(L10n.recognitionResult) {
                    ReceiptSummaryPanel(
                        title: editedTitle,
                        merchant: editedMerchant,
                        formattedAmount: L10n.formatCurrency(previewAmount, code: editedCurrencyCode),
                        date: editedDate,
                        address: editedAddress,
                        phoneNumber: editedPhoneNumber,
                        categoryTitle: previewCategoryTitle,
                        categoryIcon: previewCategoryIcon
                    )
                }

                Section(L10n.basicInfo) {
                    TextField(L10n.title, text: $editedTitle)
                    TextField(L10n.merchant, text: $editedMerchant)
                    TextField(L10n.amount, text: $editedAmount)
                        .keyboardType(.decimalPad)
                    TextField(L10n.currency, text: $editedCurrencyCode)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled(true)
                    DatePicker(L10n.date, selection: $editedDate, displayedComponents: [.date, .hourAndMinute])
                    TextField(L10n.address, text: $editedAddress)
                    TextField(L10n.phoneNumber, text: $editedPhoneNumber)
                        .keyboardType(.phonePad)
                }

                Section(L10n.category) {
                    Picker(L10n.category, selection: $editedCategoryOptionID) {
                        ForEach(viewModel.categoryOptions) { category in
                            Text("\(category.icon) \(category.title)").tag(category.id)
                        }
                    }
                    .onChange(of: editedCategoryOptionID) { _, newValue in
                        selectCategory(id: newValue)
                    }

                    TextField(L10n.customCategory, text: $editedCustomCategory)
                        .textInputAutocapitalization(.words)
                }

                Section(L10n.lineItems) {
                    ReceiptLineItemsList(items: cleanedEditedLineItems, currencyCode: editedCurrencyCode)

                    DisclosureGroup(L10n.edit) {
                        TextEditor(text: $editedLineItemsText)
                            .frame(minHeight: 90)
                    }
                }

                if !editedOCRText.isEmpty {
                    Section {
                        DisclosureGroup(L10n.ocrText) {
                            TextEditor(text: $editedOCRText)
                                .frame(minHeight: 120)
                        }
                    }
                }

                Section(L10n.notes) {
                    TextEditor(text: $editedNotes)
                        .frame(minHeight: 90)
                }

                if let validationMessage {
                    Section {
                        Text(validationMessage)
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle(L10n.confirmReceipt)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.cancel) { dismiss() }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.save) {
                        saveReceipt()
                    }
                }
            }
            .alert(L10n.possibleDuplicateTitle, isPresented: $showingDuplicateAlert) {
                Button(L10n.cancel, role: .cancel) {
                    pendingReceiptToSave = nil
                }
                Button(L10n.saveAnyway) {
                    if let pendingReceiptToSave {
                        persistReceipt(pendingReceiptToSave)
                    }
                }
            } message: {
                Text(duplicateMessage)
            }
        }
    }

    private var previewAmount: Double {
        L10n.parseAmount(editedAmount) ?? receipt.amount
    }

    private var previewCategory: ReceiptCategoryOption {
        viewModel.categoryOption(id: editedCategoryOptionID) ?? receipt.categoryOption
    }

    private var previewCategoryTitle: String {
        let customCategory = editedCustomCategory.trimmingCharacters(in: .whitespacesAndNewlines)
        return customCategory.isEmpty ? previewCategory.title : customCategory
    }

    private var previewCategoryIcon: String {
        editedCustomCategory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? previewCategory.icon : "🏷️"
    }

    private var cleanedEditedLineItems: [ReceiptLineItem] {
        Receipt.lineItems(from: editedLineItemsText)
    }

    private func saveReceipt() {
        guard let amount = L10n.parseAmount(editedAmount), amount >= 0 else {
            validationMessage = L10n.invalidAmount
            return
        }

        var updated = receipt
        updated.title = editedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.amount = amount
        updated.currencyCode = L10n.normalizedCurrencyCode(editedCurrencyCode)
        updated.date = editedDate
        updated.merchant = editedMerchant.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.address = editedAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.phoneNumber = editedPhoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        applyEditedCategory(to: &updated)
        updated.lineItems = Receipt.lineItems(from: editedLineItemsText)
        updated.ocrText = editedOCRText.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.notes = editedNotes.trimmingCharacters(in: .whitespacesAndNewlines)

        if updated.title.isEmpty {
            updated.title = updated.merchant.isEmpty ? L10n.untitledReceipt : updated.merchant
        }

        if let duplicate = viewModel.potentialDuplicate(for: updated) {
            pendingReceiptToSave = updated
            duplicateMessage = L10n.possibleDuplicateMessage(
                merchant: duplicate.merchant.isEmpty ? duplicate.title : duplicate.merchant,
                date: duplicate.formattedDate,
                amount: duplicate.formattedAmount
            )
            showingDuplicateAlert = true
            return
        }

        persistReceipt(updated)
    }

    private func persistReceipt(_ receipt: Receipt) {
        viewModel.saveReceipt(receipt)
        onSaved()
    }

    private func selectCategory(id: String) {
        guard let category = viewModel.categoryOption(id: id) else {
            return
        }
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

#if DEBUG
struct ScanView_Previews: PreviewProvider {
    static var previews: some View {
        ScanView(viewModel: ReceiptViewModel())
    }
}
#endif
