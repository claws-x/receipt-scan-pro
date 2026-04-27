import Foundation

enum L10n {
    static func string(_ key: String) -> String {
        NSLocalizedString(key, comment: "")
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), locale: Locale.current, arguments: arguments)
    }

    static var currentCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    static func normalizedCurrencyCode(_ code: String?) -> String {
        let candidate = (code ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard candidate.count == 3, candidate.allSatisfy({ $0.isLetter }) else {
            return currentCurrencyCode
        }
        return candidate
    }

    static func formatCurrency(_ amount: Double, code: String) -> String {
        let normalizedCode = normalizedCurrencyCode(code)
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        formatter.currencyCode = normalizedCode
        return formatter.string(from: NSNumber(value: amount)) ?? "\(normalizedCode) \(amount)"
    }

    static func formatAmountForEditing(_ amount: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale.current
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: amount)) ?? String(amount)
    }

    static func parseAmount(_ text: String) -> Double? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .unicodeScalars
            .filter { CharacterSet(charactersIn: "0123456789.,").contains($0) }
            .map(String.init)
            .joined()

        guard !cleaned.isEmpty else {
            return nil
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale.current
        if let amount = formatter.number(from: cleaned)?.doubleValue {
            return amount
        }

        var normalized = cleaned
        if let groupingSeparator = Locale.current.groupingSeparator {
            normalized = normalized.replacingOccurrences(of: groupingSeparator, with: "")
        }
        if let decimalSeparator = Locale.current.decimalSeparator, decimalSeparator != "." {
            normalized = normalized.replacingOccurrences(of: decimalSeparator, with: ".")
        }
        normalized = normalized.replacingOccurrences(of: ",", with: "")
        return Double(normalized)
    }

    static func formatDateTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = Locale.current
        return formatter.string(from: date)
    }

    static let appTitle = string("app.title")
    static let ok = string("common.ok")
    static let cancel = string("common.cancel")
    static let save = string("common.save")
    static let edit = string("common.edit")
    static let delete = string("common.delete")
    static let done = string("common.done")
    static let saveAnyway = string("common.saveAnyway")

    static let operationFailed = string("error.operationFailed")
    static let genericRetry = string("error.genericRetry")
    static let saveFailedFormat = string("error.saveFailedFormat")
    static let deleteFailedFormat = string("error.deleteFailedFormat")

    static let scanInstruction = string("scan.instruction")
    static let selectFromPhotos = string("scan.selectFromPhotos")
    static let takePhoto = string("scan.takePhoto")
    static let processing = string("scan.processing")
    static let scanReceipt = string("scan.scanReceipt")
    static let unableToScan = string("scan.unableToScan")
    static let photoLibraryUnavailable = string("scan.photoLibraryUnavailable")
    static let cameraUnavailable = string("scan.cameraUnavailable")
    static let recognitionResult = string("scan.recognitionResult")
    static let confirmReceipt = string("scan.confirmReceipt")
    static let invalidAmount = string("scan.invalidAmount")
    static let untitledReceipt = string("receipt.untitled")

    static let title = string("field.title")
    static let merchant = string("field.merchant")
    static let amount = string("field.amount")
    static let currency = string("field.currency")
    static let date = string("field.date")
    static let address = string("field.address")
    static let phoneNumber = string("field.phoneNumber")
    static let category = string("field.category")
    static let customCategory = string("field.customCategory")
    static let lineItems = string("field.lineItems")
    static let ocrText = string("field.ocrText")
    static let notes = string("field.notes")

    static let searchPrompt = string("list.searchPrompt")
    static let totalSpending = string("list.totalSpending")
    static let categoryFilter = string("list.categoryFilter")
    static let all = string("list.all")
    static let noReceiptsTitle = string("list.noReceiptsTitle")
    static let noReceiptsMessage = string("list.noReceiptsMessage")

    static let basicInfo = string("detail.basicInfo")
    static let metadata = string("detail.metadata")
    static let created = string("detail.created")
    static let updated = string("detail.updated")
    static let receiptDetails = string("detail.receiptDetails")
    static let confirmDeleteTitle = string("detail.confirmDeleteTitle")
    static let confirmDeleteMessage = string("detail.confirmDeleteMessage")
    static let noLineItems = string("detail.noLineItems")

    static let possibleDuplicateTitle = string("duplicate.possibleTitle")

    static func possibleDuplicateMessage(merchant: String, date: String, amount: String) -> String {
        format("duplicate.possibleMessage", merchant, date, amount)
    }

    static func receiptsCount(_ count: Int) -> String {
        format("list.receiptsCount", count)
    }

    static func receiptCount(_ count: Int) -> String {
        format("summary.receiptCount", count)
    }
}
