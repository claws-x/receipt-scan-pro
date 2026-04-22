import Foundation
import Vision
import UIKit

/// OCR 识别结果
struct OCRResult {
    var fullText: String
    var amount: Double?
    var date: Date?
    var merchant: String?
    
    init(fullText: String = "", amount: Double? = nil, date: Date? = nil, merchant: String? = nil) {
        self.fullText = fullText
        self.amount = amount
        self.date = date
        self.merchant = merchant
    }
}

/// OCR 服务 - 使用 Vision Framework 进行本地文字识别
class OCRService {
    static let shared = OCRService()
    
    private init() {}
    
    /// 从图片识别文字并提取关键信息
    func recognizeText(from image: UIImage, completion: @escaping (Result<OCRResult, Error>) -> Void) {
        guard let cgImage = image.cgImage else {
            completion(.failure(OCRError.invalidImage))
            return
        }
        
        let request = VNRecognizeTextRequest { [weak self] request, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let observations = request.results as? [VNRecognizedTextObservation] else {
                completion(.failure(OCRError.noTextFound))
                return
            }
            
            let fullText = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
            
            // 提取关键信息
            let amount = self?.extractAmount(from: fullText)
            let date = self?.extractDate(from: fullText)
            let merchant = self?.extractMerchant(from: fullText)
            
            let result = OCRResult(fullText: fullText, amount: amount, date: date, merchant: merchant)
            completion(.success(result))
        }
        
        // 配置识别选项
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["ja-JP", "en-US"] // 支持日文和英文
        
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try handler.perform([request])
            } catch {
                completion(.failure(error))
            }
        }
    }
    
    // MARK: - 信息提取
    
    /// 从文本中提取金额
    private func extractAmount(from text: String) -> Double? {
        // 匹配日元金额模式：¥1,234 或 1,234 円 或 1234
        let patterns = [
            "¥\\s*([0-9,]+)",           // ¥1,234
            "([0-9,]+)\\s*円",          // 1,234 円
            "合計 [:：]\\s*¥?\\s*([0-9,]+)", // 合計：¥1,234
            "計 [:：]\\s*¥?\\s*([0-9,]+)",   // 計：¥1,234
        ]
        
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(text.startIndex..., in: text)
                if let match = regex.firstMatch(in: text, options: [], range: range) {
                    if let amountRange = Range(match.range(at: 1), in: text) {
                        let amountString = String(text[amountRange]).replacingOccurrences(of: ",", with: "")
                        if let amount = Double(amountString) {
                            return amount
                        }
                    }
                }
            }
        }
        
        return nil
    }
    
    /// 从文本中提取日期
    private func extractDate(from text: String) -> Date? {
        // 匹配日期模式
        let patterns = [
            "([0-9]{4}) 年 ([0-9]{1,2}) 月 ([0-9]{1,2}) 日",  // 2024 年 1 月 1 日
            "([0-9]{4})-([0-9]{1,2})-([0-9]{1,2})",          // 2024-01-01
            "([0-9]{4})/([0-9]{1,2})/([0-9]{1,2})",          // 2024/01/01
        ]
        
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(text.startIndex..., in: text)
                if let match = regex.firstMatch(in: text, options: [], range: range) {
                    if let yearRange = Range(match.range(at: 1), in: text),
                       let monthRange = Range(match.range(at: 2), in: text),
                       let dayRange = Range(match.range(at: 3), in: text) {
                        let year = Int(String(text[yearRange]))
                        let month = Int(String(text[monthRange]))
                        let day = Int(String(text[dayRange]))
                        
                        if let year = year, let month = month, let day = day {
                            var components = DateComponents()
                            components.year = year
                            components.month = month
                            components.day = day
                            
                            let calendar = Calendar.current
                            return calendar.date(from: components)
                        }
                    }
                }
            }
        }
        
        return nil
    }
    
    /// 从文本中提取商家名称 (简化版：取第一行非空文本)
    private func extractMerchant(from text: String) -> String? {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        
        // 跳过太短的行 (可能是金额或日期)
        for line in lines {
            if line.count > 2 && line.count < 50 {
                // 检查是否不是纯数字
                if !line.allSatisfy { $0.isNumber || $0 == "," || $0 == "." } {
                    return line
                }
            }
        }
        
        return nil
    }
}

// MARK: - OCR 错误

enum OCRRError: LocalizedError {
    case invalidImage
    case noTextFound
    case recognitionFailed
    
    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "无效的图片"
        case .noTextFound:
            return "未识别到文字"
        case .recognitionFailed:
            return "识别失败"
        }
    }
}
