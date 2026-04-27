import Foundation

/// 本地存储错误
enum StoreError: LocalizedError {
    case saveFailed
    case loadFailed
    case deleteFailed
    case notFound
    
    var errorDescription: String? {
        switch self {
        case .saveFailed: return L10n.string("store.saveFailed")
        case .loadFailed: return L10n.string("store.loadFailed")
        case .deleteFailed: return L10n.string("store.deleteFailed")
        case .notFound: return L10n.string("store.notFound")
        }
    }
}

/// 收据本地存储服务
class ReceiptStore {
    static let shared = ReceiptStore()
    
    private let saveKey = "receipts"
    private let customCategoriesKey = "customCategories"
    private var receipts: [Receipt] = []
    private var customCategories: [String] = []
    
    private init() {
        load()
        loadCustomCategories()
    }
    
    // MARK: - CRUD
    
    /// 保存新收据
    func save(_ receipt: Receipt) throws {
        rememberCustomCategory(receipt.customCategoryName)

        // 检查是否已存在
        if let index = receipts.firstIndex(where: { $0.id == receipt.id }) {
            // 更新现有记录
            var updated = receipt
            updated.updatedAt = Date()
            receipts[index] = updated
        } else {
            // 新增记录
            receipts.append(receipt)
        }
        
        try persist()
        persistCustomCategories()
    }
    
    /// 获取所有收据
    func fetchAll() -> [Receipt] {
        return receipts.sorted { $0.date > $1.date } // 按日期倒序
    }
    
    /// 根据 ID 获取收据
    func fetch(id: UUID) -> Receipt? {
        return receipts.first { $0.id == id }
    }

    /// 查找可能重复的收据。用于保存前提醒，不自动阻止用户保存。
    func potentialDuplicate(for receipt: Receipt) -> Receipt? {
        receipts.first { candidate in
            candidate.id != receipt.id && isPotentialDuplicate(candidate, receipt)
        }
    }
    
    /// 根据分类获取收据
    func fetch(category: Receipt.Category) -> [Receipt] {
        return receipts.filter { $0.customCategoryName == nil && $0.category == category }
            .sorted { $0.date > $1.date }
    }

    func fetchCustomCategories() -> [String] {
        normalizedCustomCategories(customCategories + receipts.compactMap(\.customCategoryName))
    }

    func saveCustomCategory(_ name: String) {
        rememberCustomCategory(Receipt.normalizedCustomCategory(name))
        persistCustomCategories()
    }
    
    /// 删除收据
    func delete(id: UUID) throws {
        guard let index = receipts.firstIndex(where: { $0.id == id }) else {
            throw StoreError.notFound
        }
        
        receipts.remove(at: index)
        try persist()
    }
    
    /// 搜索收据
    func search(query: String) -> [Receipt] {
        let lowercasedQuery = query.lowercased()
        return receipts.filter { receipt in
            receipt.merchant.lowercased().contains(lowercasedQuery) ||
            receipt.title.lowercased().contains(lowercasedQuery) ||
            receipt.address.lowercased().contains(lowercasedQuery) ||
            receipt.phoneNumber.lowercased().contains(lowercasedQuery) ||
            receipt.categoryDisplayName.lowercased().contains(lowercasedQuery) ||
            receipt.csvLineItems.lowercased().contains(lowercasedQuery) ||
            receipt.ocrText.lowercased().contains(lowercasedQuery) ||
            receipt.notes.lowercased().contains(lowercasedQuery)
        }
        .sorted { $0.date > $1.date }
    }
    
    // MARK: - 统计
    
    /// 获取指定月份的总支出
    func totalAmount(for month: Date) -> Double {
        let calendar = Calendar.current
        return receipts
            .filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
    }
    
    /// 获取按分类统计的金额
    func amountByCategory() -> [Receipt.Category: Double] {
        var result: [Receipt.Category: Double] = [:]
        for category in Receipt.Category.allCases {
            result[category] = receipts
                .filter { $0.category == category }
                .reduce(0) { $0 + $1.amount }
        }
        return result
    }
    
    // MARK: - 持久化
    
    private func persist() throws {
        do {
            let data = try JSONEncoder().encode(receipts)
            UserDefaults.standard.set(data, forKey: saveKey)
        } catch {
            throw StoreError.saveFailed
        }
    }
    
    private func load() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            return
        }
        
        do {
            receipts = try JSONDecoder().decode([Receipt].self, from: data)
        } catch {
            print("Failed to load receipts: \(error)")
            receipts = []
        }
    }
    
    // MARK: - CSV 导出
    
    /// 导出所有收据为 CSV 格式
    func exportToCSV() -> String {
        var csv = CSVExporter.localizedHeaderRow()
        
        for receipt in receipts.sorted(by: { $0.date < $1.date }) {
            let line = [
                receipt.id.uuidString,
                escapeCSV(receipt.title),
                receipt.csvAmount,
                receipt.normalizedCurrencyCode,
                formatDate(receipt.date),
                formatTime(receipt.date),
                escapeCSV(receipt.merchant),
                escapeCSV(receipt.address),
                escapeCSV(receipt.phoneNumber),
                receipt.categoryDisplayName,
                escapeCSV(receipt.csvLineItems),
                escapeCSV(receipt.notes)
            ].joined(separator: ",")
            csv.append(line + "\n")
        }
        
        return csv
    }
    
    private func escapeCSV(_ string: String) -> String {
        if string.contains(",") || string.contains("\"") || string.contains("\n") {
            return "\"" + string.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return string
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func loadCustomCategories() {
        customCategories = normalizedCustomCategories(UserDefaults.standard.stringArray(forKey: customCategoriesKey) ?? [])
    }

    private func persistCustomCategories() {
        UserDefaults.standard.set(customCategories, forKey: customCategoriesKey)
    }

    private func rememberCustomCategory(_ name: String?) {
        guard let name else {
            return
        }
        let existingKeys = Set(customCategories.map(customCategoryIdentity))
        guard !existingKeys.contains(customCategoryIdentity(name)) else {
            return
        }
        customCategories.append(name)
        customCategories = normalizedCustomCategories(customCategories)
    }

    private func normalizedCustomCategories(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []

        for value in values {
            guard let normalized = Receipt.normalizedCustomCategory(value) else {
                continue
            }
            let key = customCategoryIdentity(normalized)
            guard !seen.contains(key) else {
                continue
            }
            seen.insert(key)
            result.append(normalized)
        }

        return result.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private func customCategoryIdentity(_ name: String) -> String {
        name
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    private func isPotentialDuplicate(_ lhs: Receipt, _ rhs: Receipt) -> Bool {
        let sameDay = Calendar.current.isDate(lhs.date, inSameDayAs: rhs.date)
        let sameCurrency = lhs.normalizedCurrencyCode == rhs.normalizedCurrencyCode
        let sameAmount = abs(lhs.amount - rhs.amount) < 0.01

        guard sameDay, sameCurrency, sameAmount else {
            return false
        }

        let lhsKey = duplicateMerchantKey(lhs)
        let rhsKey = duplicateMerchantKey(rhs)

        if lhsKey.isEmpty || rhsKey.isEmpty {
            return true
        }

        return lhsKey == rhsKey || lhsKey.contains(rhsKey) || rhsKey.contains(lhsKey)
    }

    private func duplicateMerchantKey(_ receipt: Receipt) -> String {
        let source = receipt.merchant.isEmpty ? receipt.title : receipt.merchant
        return source
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map(String.init)
            .joined()
            .lowercased()
    }
}
