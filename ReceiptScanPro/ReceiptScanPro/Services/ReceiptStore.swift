import Foundation

/// 本地存储错误
enum StoreError: LocalizedError {
    case saveFailed
    case loadFailed
    case deleteFailed
    case notFound
    
    var errorDescription: String? {
        switch self {
        case .saveFailed: return "保存失败"
        case .loadFailed: return "加载失败"
        case .deleteFailed: return "删除失败"
        case .notFound: return "未找到记录"
        }
    }
}

/// 收据本地存储服务
class ReceiptStore {
    static let shared = ReceiptStore()
    
    private let saveKey = "receipts"
    private var receipts: [Receipt] = []
    
    private init() {
        load()
    }
    
    // MARK: - CRUD
    
    /// 保存新收据
    func save(_ receipt: Receipt) throws {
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
    }
    
    /// 获取所有收据
    funcfetchAll() -> [Receipt] {
        return receipts.sorted { $0.date > $1.date } // 按日期倒序
    }
    
    /// 根据 ID 获取收据
    func fetch(id: UUID) -> Receipt? {
        return receipts.first { $0.id == id }
    }
    
    /// 根据分类获取收据
    func fetch(category: Receipt.Category) -> [Receipt] {
        return receipts.filter { $0.category == category }
            .sorted { $0.date > $1.date }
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
        var csv = "ID，标题，金额，日期，商家，分类，备注\n"
        
        for receipt in receipts.sorted(by: { $0.date < $1.date }) {
            let line = [
                receipt.id.uuidString,
                escapeCSV(receipt.title),
                String(receipt.amount),
                formatDate(receipt.date),
                escapeCSV(receipt.merchant),
                receipt.category.rawValue,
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
}
