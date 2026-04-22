import Foundation
import UIKit

/// CSV 导出服务
class CSVExporter {
    static let shared = CSVExporter()
    
    private init() {}
    
    /// 导出收据列表为 CSV 文件
    /// - Parameters:
    ///   - receipts: 收据列表
    ///   - fileName: 文件名 (不含扩展名)
    /// - Returns: CSV 文件 URL
    func export(receipts: [Receipt], fileName: String = "receipts_export") -> URL? {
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
        
        // 保存到临时目录
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("\(fileName).csv")
        
        do {
            try csv.write(to: fileURL, encoding: .utf8)
            return fileURL
        } catch {
            print("Failed to export CSV: \(error)")
            return nil
        }
    }
    
    /// 分享 CSV 文件
    func shareCSV(fileURL: URL, completion: @escaping (Bool) -> Void) {
        // 这里只是生成文件 URL，实际分享由 UI 层处理
        completion(true)
    }
    
    // MARK: - Helper
    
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
