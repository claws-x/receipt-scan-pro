import Foundation
import UIKit
import SwiftUI

/// 主 ViewModel - 管理收据列表和状态
@MainActor
class ReceiptViewModel: ObservableObject {
    @Published var receipts: [Receipt] = []
    @Published var isLoading: Bool = false
    @Published var error: String?
    @Published var searchText: String = ""
    @Published var selectedCategoryID: String?
    @Published var selectedTimeScope: ReceiptTimeScope = .all
    @Published var selectedSortMode: ReceiptSortMode = .added
    
    private let store = ReceiptStore.shared
    private let ocrService = OCRService.shared
    
    init() {
        loadReceipts()
    }
    
    // MARK: - 数据加载
    
    func loadReceipts() {
        receipts = store.fetchAll()
        applyFilters()
    }
    
    func applyFilters() {
        var filtered = store.fetchAll()
        
        // 搜索过滤
        if !searchText.isEmpty {
            filtered = store.search(query: searchText)
        }
        
        // 分类过滤
        if let selectedCategoryID {
            filtered = filtered.filter { $0.categoryOption.id == selectedCategoryID }
        }

        // 时间范围过滤
        filtered = filtered.filter {
            selectedTimeScope.includes($0.date, referenceDate: Date(), calendar: .current)
        }

        // 排序。默认按添加时间，避免刚扫入的历史收据被旧日期压到下面。
        filtered = selectedSortMode.sorted(filtered)
        
        receipts = filtered
    }
    
    // MARK: - OCR 扫描
    
    func processImage(_ image: UIImage, completion: @escaping ([Receipt]) -> Void) {
        isLoading = true
        error = nil
        
        ocrService.recognizeReceipts(from: image) { [weak self] result in
            Task { @MainActor in
                self?.isLoading = false
                
                switch result {
                case .success(let ocrResults):
                    let receipts = ocrResults.map(Self.receipt(from:))
                    completion(receipts)
                    
                case .failure(let error):
                    self?.error = error.localizedDescription
                    completion([])
                }
            }
        }
    }

    private static func receipt(from ocrResult: OCRResult) -> Receipt {
        Receipt(
            title: ocrResult.merchant ?? L10n.untitledReceipt,
            amount: ocrResult.amount ?? 0,
            currencyCode: ocrResult.currencyCode ?? L10n.currentCurrencyCode,
            date: ocrResult.date ?? Date(),
            merchant: ocrResult.merchant ?? "",
            address: ocrResult.address ?? "",
            phoneNumber: ocrResult.phoneNumber ?? "",
            category: .other,
            lineItems: ocrResult.lineItems,
            ocrText: ocrResult.fullText
        )
    }
    
    // MARK: - CRUD
    
    func saveReceipt(_ receipt: Receipt) {
        do {
            try store.save(receipt)
            loadReceipts()
            error = nil
        } catch {
            self.error = String(format: L10n.saveFailedFormat, error.localizedDescription)
        }
    }
    
    func deleteReceipt(_ receipt: Receipt) {
        do {
            try store.delete(id: receipt.id)
            loadReceipts()
            error = nil
        } catch {
            self.error = String(format: L10n.deleteFailedFormat, error.localizedDescription)
        }
    }

    func potentialDuplicate(for receipt: Receipt) -> Receipt? {
        store.potentialDuplicate(for: receipt)
    }

    func saveCustomCategory(_ name: String) {
        store.saveCustomCategory(name)
        objectWillChange.send()
    }

    func categoryOption(id: String?) -> ReceiptCategoryOption? {
        guard let id else {
            return nil
        }
        return categoryOptions.first { $0.id == id }
    }
    
    // MARK: - 导出
    
    func exportToCSV() -> URL? {
        return CSVExporter.shared.export(receipts: receipts, fileName: exportFileName())
    }

    func exportToCSV(startDate: Date, endDate: Date, categoryID: String?) -> URL? {
        let receipts = receiptsForExport(startDate: startDate, endDate: endDate, categoryID: categoryID)
        return CSVExporter.shared.export(receipts: receipts, fileName: exportFileName())
    }

    func exportReceiptCount(startDate: Date, endDate: Date, categoryID: String?) -> Int {
        receiptsForExport(startDate: startDate, endDate: endDate, categoryID: categoryID).count
    }
    
    // MARK: - 统计
    
    var totalAmountsByCurrency: [CurrencyTotal] {
        currencyTotals(for: receipts)
    }

    var categoryOptions: [ReceiptCategoryOption] {
        Receipt.Category.allCases.map(ReceiptCategoryOption.builtIn)
            + store.fetchCustomCategories().map(ReceiptCategoryOption.custom)
    }

    var hasStoredReceipts: Bool {
        !store.fetchAll().isEmpty
    }

    var receiptSections: [ReceiptPeriodSection] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: receipts) { receipt -> Date in
            let date = selectedSortMode.sectionDate(for: receipt)
            let components = calendar.dateComponents([.year, .month], from: date)
            return calendar.date(from: components) ?? date
        }

        return grouped.map { monthStart, receipts in
            ReceiptPeriodSection(
                id: "\(selectedSortMode.rawValue)-\(monthID(for: monthStart))",
                title: monthTitle(for: monthStart),
                startDate: monthStart,
                receipts: selectedSortMode.sorted(receipts),
                totals: currencyTotals(for: receipts)
            )
        }
        .sorted { $0.startDate > $1.startDate }
    }

    var categorySpendSummaries: [CategorySpendSummary] {
        Dictionary(grouping: receipts, by: \.categoryOption)
            .map { category, receipts in
                CategorySpendSummary(
                    category: category,
                    receiptCount: receipts.count,
                    totals: currencyTotals(for: receipts)
                )
            }
            .sorted { lhs, rhs in
                lhs.primarySortAmount > rhs.primarySortAmount
            }
    }

    var merchantSpendSummaries: [MerchantSpendSummary] {
        let grouped = Dictionary(grouping: receipts) { receipt in
            merchantIdentity(for: receipt)
        }

        return grouped.values
            .map { receipts in
                let displayName = merchantDisplayName(for: receipts.first)
                return MerchantSpendSummary(
                    merchant: displayName,
                    receiptCount: receipts.count,
                    totals: currencyTotals(for: receipts)
                )
            }
            .sorted { lhs, rhs in
                lhs.primarySortAmount > rhs.primarySortAmount
            }
            .prefix(5)
            .map { $0 }
    }

    var defaultExportDateRange: (start: Date, end: Date) {
        if let scopedRange = selectedTimeScope.dateRange(referenceDate: Date(), calendar: .current) {
            return (scopedRange.start, scopedRange.end)
        }

        let allReceipts = store.fetchAll()
        let dates = allReceipts.map(\.date)
        return (dates.min() ?? Date(), dates.max() ?? Date())
    }
    
    var amountByCategory: [Receipt.Category: Double] {
        return store.amountByCategory()
    }

    private func receiptsForExport(startDate: Date, endDate: Date, categoryID: String?) -> [Receipt] {
        let calendar = Calendar.current
        let lowerBound = calendar.startOfDay(for: min(startDate, endDate))
        let upperStart = calendar.startOfDay(for: max(startDate, endDate))
        let upperBound = calendar.date(byAdding: .day, value: 1, to: upperStart) ?? upperStart

        var filtered = store.fetchAll().filter { receipt in
            receipt.date >= lowerBound && receipt.date < upperBound
        }

        if let categoryID, !categoryID.isEmpty {
            filtered = filtered.filter { $0.categoryOption.id == categoryID }
        }

        return filtered
    }

    private func exportFileName() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        return "receipts_export_\(formatter.string(from: Date()))"
    }

    private func currencyTotals(for receipts: [Receipt]) -> [CurrencyTotal] {
        let grouped = Dictionary(grouping: receipts, by: \.normalizedCurrencyCode)
        return grouped
            .map { currencyCode, receipts in
                CurrencyTotal(
                    currencyCode: currencyCode,
                    amount: receipts.reduce(0) { $0 + $1.amount }
                )
            }
            .sorted { lhs, rhs in
                if lhs.currencyCode == L10n.currentCurrencyCode {
                    return true
                }
                if rhs.currencyCode == L10n.currentCurrencyCode {
                    return false
                }
                return lhs.currencyCode < rhs.currencyCode
            }
    }

    private func monthID(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", components.year ?? 0, components.month ?? 0)
    }

    private func monthTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.setLocalizedDateFormatFromTemplate("yMMMM")
        return formatter.string(from: date)
    }

    private func merchantIdentity(for receipt: Receipt) -> String {
        merchantDisplayName(for: receipt)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    private func merchantDisplayName(for receipt: Receipt?) -> String {
        let name = receipt?.merchant.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !name.isEmpty {
            return name
        }

        let title = receipt?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return title.isEmpty ? L10n.untitledReceipt : title
    }
}

struct CurrencyTotal: Identifiable {
    let currencyCode: String
    let amount: Double

    var id: String {
        currencyCode
    }

    var formattedAmount: String {
        L10n.formatCurrency(amount, code: currencyCode)
    }
}

enum ReceiptTimeScope: String, CaseIterable, Identifiable {
    case month
    case year
    case all

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .month: return L10n.string("filter.thisMonth")
        case .year: return L10n.string("filter.thisYear")
        case .all: return L10n.string("filter.allTime")
        }
    }

    func includes(_ date: Date, referenceDate: Date, calendar: Calendar) -> Bool {
        switch self {
        case .month:
            return calendar.isDate(date, equalTo: referenceDate, toGranularity: .month)
        case .year:
            return calendar.isDate(date, equalTo: referenceDate, toGranularity: .year)
        case .all:
            return true
        }
    }

    func dateRange(referenceDate: Date, calendar: Calendar) -> (start: Date, end: Date)? {
        switch self {
        case .month:
            guard let interval = calendar.dateInterval(of: .month, for: referenceDate) else {
                return nil
            }
            let end = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
            return (interval.start, end)
        case .year:
            guard let interval = calendar.dateInterval(of: .year, for: referenceDate) else {
                return nil
            }
            let end = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
            return (interval.start, end)
        case .all:
            return nil
        }
    }
}

enum ReceiptSortMode: String, CaseIterable, Identifiable {
    case added
    case receiptDate

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .added: return L10n.string("sort.added")
        case .receiptDate: return L10n.string("sort.receiptDate")
        }
    }

    func sectionDate(for receipt: Receipt) -> Date {
        switch self {
        case .added: return receipt.createdAt
        case .receiptDate: return receipt.date
        }
    }

    func sorted(_ receipts: [Receipt]) -> [Receipt] {
        switch self {
        case .added:
            return receipts.sorted {
                if $0.createdAt == $1.createdAt {
                    return $0.date > $1.date
                }
                return $0.createdAt > $1.createdAt
            }
        case .receiptDate:
            return receipts.sorted {
                if $0.date == $1.date {
                    return $0.createdAt > $1.createdAt
                }
                return $0.date > $1.date
            }
        }
    }
}

struct ReceiptPeriodSection: Identifiable {
    let id: String
    let title: String
    let startDate: Date
    let receipts: [Receipt]
    let totals: [CurrencyTotal]
}

struct CategorySpendSummary: Identifiable {
    let category: ReceiptCategoryOption
    let receiptCount: Int
    let totals: [CurrencyTotal]

    var id: String {
        category.id
    }

    var primarySortAmount: Double {
        totals.first?.amount ?? 0
    }
}

struct MerchantSpendSummary: Identifiable {
    let merchant: String
    let receiptCount: Int
    let totals: [CurrencyTotal]

    var id: String {
        merchant
    }

    var primarySortAmount: Double {
        totals.first?.amount ?? 0
    }
}
