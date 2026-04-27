import Foundation
import UIKit

/// CSV 导出服务
class CSVExporter {
    static let shared = CSVExporter()
    
    private init() {}

    static func localizedHeaderRow() -> String {
        [
            L10n.string("csv.id"),
            L10n.title,
            L10n.amount,
            L10n.string("csv.currency"),
            L10n.date,
            L10n.string("csv.time"),
            L10n.merchant,
            L10n.address,
            L10n.phoneNumber,
            L10n.category,
            L10n.lineItems,
            L10n.notes
        ].joined(separator: ",") + "\n"
    }
    
    /// 导出收据列表为 CSV 文件
    /// - Parameters:
    ///   - receipts: 收据列表
    ///   - fileName: 文件名 (不含扩展名)
    /// - Returns: CSV 文件 URL
    func export(receipts: [Receipt], fileName: String = "receipts_export") -> URL? {
        var csv = "\u{FEFF}" + Self.localizedHeaderRow()
        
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
        
        // 保存到临时目录
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("\(fileName).csv")
        
        do {
            try csv.write(to: fileURL, atomically: true, encoding: .utf8)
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

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}
