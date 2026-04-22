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
    @Published var selectedCategory: Receipt.Category?
    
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
        if let category = selectedCategory {
            filtered = filtered.filter { $0.category == category }
        }
        
        receipts = filtered
    }
    
    // MARK: - OCR 扫描
    
    func processImage(_ image: UIImage, completion: @escaping (Receipt?) -> Void) {
        isLoading = true
        error = nil
        
        ocrService.recognizeText(from: image) { [weak self] result in
            Task { @MainActor in
                self?.isLoading = false
                
                switch result {
                case .success(let ocrResult):
                    // 创建收据草稿
                    let receipt = Receipt(
                        title: ocrResult.merchant ?? "未命名收据",
                        amount: ocrResult.amount ?? 0,
                        date: ocrResult.date ?? Date(),
                        merchant: ocrResult.merchant ?? "",
                        category: .other
                    )
                    completion(receipt)
                    
                case .failure(let error):
                    self?.error = error.localizedDescription
                    completion(nil)
                }
            }
        }
    }
    
    // MARK: - CRUD
    
    func saveReceipt(_ receipt: Receipt) {
        do {
            try store.save(receipt)
            loadReceipts()
            error = nil
        } catch {
            self.error = "保存失败：\(error.localizedDescription)"
        }
    }
    
    func deleteReceipt(_ receipt: Receipt) {
        do {
            try store.delete(id: receipt.id)
            loadReceipts()
            error = nil
        } catch {
            self.error = "删除失败：\(error.localizedDescription)"
        }
    }
    
    // MARK: - 导出
    
    func exportToCSV() -> URL? {
        return CSVExporter.shared.export(receipts: receipts)
    }
    
    // MARK: - 统计
    
    var totalAmount: Double {
        return receipts.reduce(0) { $0 + $1.amount }
    }
    
    var amountByCategory: [Receipt.Category: Double] {
        return store.amountByCategory()
    }
}
