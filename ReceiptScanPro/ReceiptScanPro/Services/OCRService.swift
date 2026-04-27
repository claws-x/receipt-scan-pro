import Foundation
import Vision
import UIKit
import ImageIO

/// OCR 识别结果
struct OCRResult {
    var fullText: String
    var amount: Double?
    var currencyCode: String?
    var date: Date?
    var merchant: String?
    var address: String?
    var phoneNumber: String?
    var lineItems: [ReceiptLineItem]
    
    init(
        fullText: String = "",
        amount: Double? = nil,
        currencyCode: String? = nil,
        date: Date? = nil,
        merchant: String? = nil,
        address: String? = nil,
        phoneNumber: String? = nil,
        lineItems: [ReceiptLineItem] = []
    ) {
        self.fullText = fullText
        self.amount = amount
        self.currencyCode = currencyCode
        self.date = date
        self.merchant = merchant
        self.address = address
        self.phoneNumber = phoneNumber
        self.lineItems = lineItems
    }
}

/// OCR 服务 - 使用 Vision Framework 进行本地文字识别
class OCRService {
    static let shared = OCRService()
    
    private init() {}
    
    /// 从图片识别文字并提取关键信息
    func recognizeText(from image: UIImage, completion: @escaping (Result<OCRResult, Error>) -> Void) {
        recognizeReceipts(from: image) { result in
            switch result {
            case .success(let receipts):
                if let firstReceipt = receipts.first {
                    completion(.success(firstReceipt))
                } else {
                    completion(.failure(OCRError.noTextFound))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    /// 从图片识别一个或多个收据。单张照片包含多张收据时，会按门店电话和日期切成多条结果。
    func recognizeReceipts(from image: UIImage, completion: @escaping (Result<[OCRResult], Error>) -> Void) {
        guard let cgImage = preparedCGImage(from: image) else {
            completion(.failure(OCRError.invalidImage))
            return
        }

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let results = try self.recognizeReceipts(from: cgImage)
                completion(.success(results))
            } catch {
                completion(.failure(error))
            }
        }
    }

    private func recognizeReceipts(from cgImage: CGImage) throws -> [OCRResult] {
        let languageAttempts: [[String]?] = [
            ["ja-JP", "en-US", "zh-Hans", "zh-Hant"],
            nil,
            ["en-US"]
        ]
        var lastError: Error?

        for languages in languageAttempts {
            do {
                let fullText = try recognizedText(from: cgImage, languages: languages)
                if !fullText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return makeResults(fullText: fullText)
                }
            } catch {
                lastError = error
            }
        }

        if let lastError {
            throw lastError
        }
        throw OCRError.noTextFound
    }

    private func recognizedText(from cgImage: CGImage, languages: [String]?) throws -> String {
        var recognizedObservations: [VNRecognizedTextObservation] = []
        var requestError: Error?

        let request = VNRecognizeTextRequest { request, error in
            if let error {
                requestError = error
                return
            }
            recognizedObservations = request.results as? [VNRecognizedTextObservation] ?? []
        }

        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.minimumTextHeight = 0.006
        if let languages {
            request.recognitionLanguages = languages
        }
        if #available(iOS 16.0, *) {
            request.automaticallyDetectsLanguage = true
        }

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        try handler.perform([request])

        if let requestError {
            throw requestError
        }

        return recognizedObservations
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
    }

    private func makeResult(fullText: String) -> OCRResult {
        OCRResult(
            fullText: fullText,
            amount: extractAmount(from: fullText),
            currencyCode: extractCurrencyCode(from: fullText),
            date: extractDate(from: fullText),
            merchant: extractMerchant(from: fullText),
            address: extractAddress(from: fullText),
            phoneNumber: extractPhoneNumber(from: fullText),
            lineItems: extractLineItems(from: fullText)
        )
    }

    private func makeResults(fullText: String) -> [OCRResult] {
        let sections = receiptSections(from: fullText)
        return sections.map(makeResult(fullText:))
    }

    private func preparedCGImage(from image: UIImage) -> CGImage? {
        let maxDimension: CGFloat = 2600
        let sourceSize = image.size
        guard sourceSize.width > 0, sourceSize.height > 0 else {
            return image.cgImage
        }

        let largestSide = max(sourceSize.width, sourceSize.height)
        let ratio = min(1, maxDimension / largestSide)
        let targetSize = CGSize(width: sourceSize.width * ratio, height: sourceSize.height * ratio)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true

        let normalized = UIGraphicsImageRenderer(size: targetSize, format: format).image { context in
            context.cgContext.setFillColor(UIColor.white.cgColor)
            context.cgContext.fill(CGRect(origin: .zero, size: targetSize))
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return normalized.cgImage ?? image.cgImage
    }
    
    // MARK: - 信息提取
    
    /// 从文本中提取金额
    private func extractAmount(from text: String) -> Double? {
        let lines = normalizedLines(from: text)
        if let amount = amountNearPrimaryTotal(in: lines) {
            return amount
        }

        for line in lines where !isExcludedAmountContext(line) {
            if let amount = amountCandidates(in: line).last?.value {
                return amount
            }
        }

        return nil
    }

    /// 从文本中推断货币代码
    private func extractCurrencyCode(from text: String) -> String? {
        let uppercasedText = text.uppercased()
        let containsJapaneseKana = text.range(of: "[\\u{3040}-\\u{30FF}]", options: .regularExpression) != nil

        if uppercasedText.contains("USD") {
            return "USD"
        }
        if uppercasedText.contains("JPY") {
            return "JPY"
        }
        if uppercasedText.contains("EUR") || text.contains("€") {
            return "EUR"
        }
        if uppercasedText.contains("GBP") || text.contains("£") {
            return "GBP"
        }
        if uppercasedText.contains("CNY") || uppercasedText.contains("RMB") || text.contains("人民币") {
            return "CNY"
        }
        if uppercasedText.contains("HK$") || uppercasedText.contains("HKD") {
            return "HKD"
        }
        if uppercasedText.contains("S$") || uppercasedText.contains("SGD") {
            return "SGD"
        }
        if uppercasedText.contains("NT$") || uppercasedText.contains("TWD") {
            return "TWD"
        }
        if uppercasedText.contains("CAD") || uppercasedText.contains("CA$") || uppercasedText.contains("C$") {
            return "CAD"
        }
        if uppercasedText.contains("AUD") || uppercasedText.contains("A$") {
            return "AUD"
        }
        if uppercasedText.contains("KRW") || text.contains("₩") {
            return "KRW"
        }

        let containsYenSymbol = text.contains("¥") || text.contains("￥")
        if text.contains("円") || (containsYenSymbol && containsJapaneseKana) {
            return "JPY"
        }

        if text.contains("元") || containsYenSymbol {
            return "CNY"
        }

        if uppercasedText.contains("$") {
            return "USD"
        }

        return nil
    }
    
    /// 从文本中提取日期
    private func extractDate(from text: String) -> Date? {
        for line in normalizedLines(from: text) {
            if let date = dateCandidate(in: line) {
                return date
            }
        }

        return nil
    }

    /// 从文本中提取店铺地址
    private func extractAddress(from text: String) -> String? {
        let lines = normalizedLines(from: text)

        for (index, line) in lines.enumerated() {
            if let location = storeLocationNearPhone(in: lines, index: index) {
                return location
            }

            guard !looksLikeIdentifierLine(line) else {
                continue
            }

            if let labeledAddress = labeledValue(
                in: line,
                labels: ["Address", "Addr", "Store Address", "住所", "所在地", "地址", "店铺地址", "門市地址"]
            ) {
                return labeledAddress
            }

            guard !looksLikeDate(line),
                  !looksLikePhone(line),
                  !looksLikeTotalLine(line),
                  !looksLikeLineItem(line) else {
                continue
            }

            if looksLikeAddress(line) {
                return line
            }
        }

        return nil
    }

    /// 从文本中提取电话
    private func extractPhoneNumber(from text: String) -> String? {
        for line in normalizedLines(from: text) where !looksLikeDate(line) && !looksLikeIdentifierLine(line) {
            if let value = phoneCandidate(in: line) {
                return normalizedPhoneNumber(value)
            }
        }

        return nil
    }

    /// 从文本中提取商品明细。仅提取看起来像“商品名 + 金额”的行，跳过总计、税额、地址和电话。
    private func extractLineItems(from text: String) -> [ReceiptLineItem] {
        let lines = normalizedLines(from: text)
        let itemLines = likelyItemLines(from: lines)
        var items: [ReceiptLineItem] = []
        var pendingName: String?

        for line in itemLines {
            if shouldSkipLineItemLine(line) {
                continue
            }

            if let item = itemFromSingleLine(line) {
                items.append(item)
                pendingName = nil
                continue
            }

            if let amount = itemAmountOnly(from: line), let name = pendingName {
                items.append(ReceiptLineItem(name: name, amount: amount))
                pendingName = nil
                continue
            }

            if let name = cleanItemName(line), isProductName(name) {
                pendingName = name
            }
        }

        return deduplicatedItems(items)
    }
    
    /// 从文本中提取商家名称
    private func extractMerchant(from text: String) -> String? {
        let lines = normalizedLines(from: text)
        var candidates: [String] = []

        for line in lines {
            if looksLikeDate(line) {
                break
            }

            if let phone = phoneCandidate(in: line), let range = line.range(of: phone) {
                let beforePhone = String(line[..<range.lowerBound])
                return merchantName(from: candidates, phonePrefix: beforePhone)
            }

            guard isMerchantCandidate(line) else {
                continue
            }

            candidates.append(cleanMerchantLine(line))
        }

        return merchantName(from: candidates, phonePrefix: nil)
    }

    private func normalizedLines(from text: String) -> [String] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func optionalInt(match: NSTextCheckingResult, group: Int, in text: String) -> Int? {
        guard match.numberOfRanges > group,
              match.range(at: group).location != NSNotFound,
              let range = Range(match.range(at: group), in: text) else {
            return nil
        }
        return normalizedInt(String(text[range]))
    }

    private func firstCapture(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[valueRange]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func labeledValue(in line: String, labels: [String]) -> String? {
        for label in labels {
            let pattern = "^(?:\(NSRegularExpression.escapedPattern(for: label)))\\s*[:：]\\s*(.+)$"
            if let value = firstCapture(in: line, pattern: pattern), !value.isEmpty {
                return value
            }
        }
        return nil
    }

    private func normalizedPhoneNumber(_ value: String) -> String {
        value
            .replacingOccurrences(of: "－", with: "-")
            .replacingOccurrences(of: "ー", with: "-")
            .trimmingCharacters(in: CharacterSet(charactersIn: " \t\n\r:："))
    }

    private func phoneDigitCount(_ value: String) -> Int {
        value.filter(\.isNumber).count
    }

    private func phoneCandidate(in line: String) -> String? {
        firstCapture(in: line, pattern: #"(?i)(?:TEL|PHONE|電話|电话|客服)?\s*[:：]?\s*(0[0-9]{1,4}[-－ー][0-9]{1,4}[-－ー][0-9]{3,4})"#)
    }

    private func looksLikeDate(_ line: String) -> Bool {
        dateCandidate(in: line) != nil
    }

    private func looksLikePhone(_ line: String) -> Bool {
        phoneCandidate(in: line) != nil
    }

    private func looksLikeAddress(_ line: String) -> Bool {
        guard !looksLikeIdentifierLine(line) else {
            return false
        }

        let englishStreet = line.range(
            of: #"(?i)\b(street|st\.|avenue|ave\.?|road|rd\.?|boulevard|blvd\.?|lane|ln\.?|drive|dr\.?|way|plaza)\b"#,
            options: .regularExpression
        ) != nil
        let cjkAdministrativeArea = line.range(of: #"[都道府県市区町村]"#, options: .regularExpression) != nil
        let cjkStreet = line.range(of: #"(丁目|番地|[0-9０-９]+[-－ー][0-9０-９]+|路|街)"#, options: .regularExpression) != nil
        let labeled = line.range(of: #"(?i)(address|addr|住所|所在地|地址)"#, options: .regularExpression) != nil
        return labeled || englishStreet || (cjkAdministrativeArea && cjkStreet) || line.contains("〒")
    }

    private func looksLikeLineItem(_ line: String) -> Bool {
        let pattern = #"^.{1,48}\s+(?:[¥￥$€£]|USD|CNY|RMB|JPY|GBP|EUR|[·•])?\s*[0-9０-９,，]+(?:[.．][0-9０-９]{1,2})?\s*(?:円|元|外|内)?$"#
        return line.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private func looksLikeTotalLine(_ line: String) -> Bool {
        isPrimaryTotalLine(line) || line.range(of: #"(?i)(SUBTOTAL|小計|BALANCE|税額|消費税|消费税)"#, options: .regularExpression) != nil
    }

    private func looksLikeNonProductLine(_ line: String) -> Bool {
        line.range(
            of: #"(?i)(tax|sales tax|vat|change|cash|card|paid|payment|thank|ありがとう|谢谢|謝謝|欢迎|歡迎|消費税|税|サービス|割引|discount|クレジット|お釣り|お預り|預り)"#,
            options: .regularExpression
        ) != nil
    }

    private func isProductCandidate(_ line: String, merchant: String?) -> Bool {
        guard !line.isEmpty,
              line != merchant,
              !looksLikeDate(line),
              !looksLikePhone(line),
              !looksLikeAddress(line),
              !looksLikeTotalLine(line),
              !looksLikeNonProductLine(line),
              standaloneAmount(from: line) == nil else {
            return false
        }

        let letterCount = line.filter { $0.isLetter }.count
        return letterCount >= 2 && line.count <= 48
    }

    private func standaloneAmount(from line: String) -> Double? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isExcludedAmountContext(trimmed) else {
            return nil
        }
        return amountCandidates(in: trimmed).last?.value
    }

    private func amountNearPrimaryTotal(in lines: [String]) -> Double? {
        if let amount = amountFromStackedTotalTable(in: lines) {
            return amount
        }

        let totalIndexes = lines.indices
            .compactMap { index -> (priority: Int, index: Int)? in
                guard let priority = primaryTotalPriority(lines[index]) else {
                    return nil
                }
                return (priority, index)
            }
            .sorted {
                if $0.priority == $1.priority {
                    return $0.index < $1.index
                }
                return $0.priority < $1.priority
            }

        for (_, index) in totalIndexes {
            let endIndex = min(lines.count, index + 5)
            for candidateIndex in index..<endIndex {
                let line = lines[candidateIndex]
                guard !isExcludedAmountContext(line) || candidateIndex == index else {
                    continue
                }
                guard !isDiscountAmountLine(line) else {
                    continue
                }

                if let amount = amountCandidates(in: line).last?.value {
                    return amount
                }

                if candidateIndex + 1 < lines.count,
                   let combined = combinedBrokenAmountLine(lines[candidateIndex], next: lines[candidateIndex + 1]),
                   let amount = amountCandidates(in: combined).last?.value {
                    return amount
                }
            }
        }
        return nil
    }

    private func amountFromStackedTotalTable(in lines: [String]) -> Double? {
        let totalIndexes = lines.indices
            .compactMap { index -> (priority: Int, index: Int)? in
                guard let priority = primaryTotalPriority(lines[index]),
                      amountCandidates(in: lines[index]).isEmpty else {
                    return nil
                }
                return (priority, index)
            }
            .sorted {
                if $0.priority == $1.priority {
                    return $0.index < $1.index
                }
                return $0.priority < $1.priority
            }

        for (_, startIndex) in totalIndexes {
            var labels: [(line: String, index: Int)] = []
            var cursor = startIndex

            while cursor < lines.count,
                  cursor < startIndex + 8,
                  stackedTotalLabelPriority(lines[cursor]) != nil {
                labels.append((lines[cursor], cursor))
                cursor += 1
            }

            guard !labels.isEmpty else {
                continue
            }

            var amounts: [StackedAmountCandidate] = []
            var amountCursor = cursor
            while amountCursor < lines.count,
                  amountCursor < cursor + 12,
                  let amount = amountOnlyCandidate(in: lines[amountCursor]) {
                amounts.append(amount)
                amountCursor += 1
            }

            guard !amounts.isEmpty else {
                continue
            }

            let offset = max(0, amounts.count - labels.count)
            for (labelOffset, label) in labels.enumerated() where primaryTotalPriority(label.line) == 0 {
                let amountIndex = min(amounts.count - 1, offset + labelOffset)
                let amount = amounts[amountIndex]
                if !amount.isDiscount, amount.value > 0 {
                    return amount.value
                }
            }
        }

        return nil
    }

    private func isPrimaryTotalLine(_ line: String) -> Bool {
        primaryTotalPriority(line) != nil
    }

    private func primaryTotalPriority(_ line: String) -> Int? {
        guard line.range(of: #"(?i)(小計|SUBTOTAL|税額|消費税|消费税|会員|登録|承認|伝票|カード)"#, options: .regularExpression) == nil else {
            return nil
        }

        if line.range(of: #"(?i)(税込金額合計)"#, options: .regularExpression) != nil {
            return 1
        }
        if line.range(of: #"(?i)(GRAND TOTAL|AMOUNT DUE|TOTAL|お買上+計|合計|総計|总计|合计|应付|實付|实付)"#, options: .regularExpression) != nil {
            return 0
        }
        return nil
    }

    private func stackedTotalLabelPriority(_ line: String) -> Int? {
        if let priority = primaryTotalPriority(line) {
            return priority
        }

        if line.range(
            of: #"(?i)(小計|SUBTOTAL|税込金額合計|税抜対象額|対象|税額|消費税|消费税|買物袋|割|値引|discount|クレジットカード|クレジット|現金|釣銭|釣り|お釣り|お預り|預り)"#,
            options: .regularExpression
        ) != nil {
            return 9
        }

        return nil
    }

    private func amountOnlyCandidate(in line: String) -> StackedAmountCandidate? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.range(
            of: #"^[-−ー]?\s*(?:[¥￥$€£·•]|USD|CNY|RMB|JPY|GBP|EUR)?\s*[0-9０-９,，]+(?:[.．][0-9０-９]{1,2})?\s*(?:円|元)?$"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil,
        let value = amountCandidates(in: trimmed).last?.value else {
            return nil
        }

        return StackedAmountCandidate(value: value, isDiscount: isDiscountAmountLine(trimmed))
    }

    private func amountCandidates(in line: String) -> [AmountCandidate] {
        let pattern = #"(?i)([¥￥$€£]|USD|CNY|RMB|JPY|GBP|EUR|[·•])?\s*([0-9０-９]{1,3}(?:[,，:：][0-9０-９]{3})+|[0-9０-９]+(?:[.．][0-9０-９]{1,2})?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return []
        }

        let range = NSRange(line.startIndex..., in: line)
        return regex.matches(in: line, options: [], range: range).compactMap { match in
            guard let amountRange = Range(match.range(at: 2), in: line),
                  let value = normalizedAmount(String(line[amountRange])),
                  value >= 0,
                  value < 10_000_000 else {
                return nil
            }

            let marker: String?
            if match.range(at: 1).location != NSNotFound,
               let markerRange = Range(match.range(at: 1), in: line) {
                marker = String(line[markerRange])
            } else {
                marker = nil
            }

            return AmountCandidate(value: value, hasCurrencyMarker: marker?.isEmpty == false || line.contains("円") || line.contains("元"))
        }
    }

    private func combinedBrokenAmountLine(_ line: String, next: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.last == "," || trimmed.last == "，" else {
            return nil
        }
        return trimmed + next.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func isExcludedAmountContext(_ line: String) -> Bool {
        line.range(
            of: #"(?i)(会員|登録|承認|伝票|AID|カード|card|番号|No|レシートNo|端末|処理通番|点数|税額|税率|消費税|消费税|お釣り|釣り|お預り|預り|対象額|支払区分|有効期限)"#,
            options: .regularExpression
        ) != nil ||
        line.range(of: #"[0-9０-９]+\s*点"#, options: .regularExpression) != nil ||
        line.contains("%")
    }

    private func isDiscountAmountLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.hasPrefix("-") || trimmed.hasPrefix("−") || trimmed.hasPrefix("ー")
    }

    private func dateCandidate(in line: String) -> Date? {
        let patterns = [
            (pattern: #"([12][0-9０-９]{3,4})\s*年\s*([0-9０-９]{1,2})\s*月\s*([0-9０-９]{1,2})\s*日(?:[^0-9０-９]{0,12}([0-9０-９]{1,2})\s*(?:[:：時])\s*([0-9０-９]{2}))?"#, year: 1, month: 2, day: 3, hour: 4, minute: 5),
            (pattern: #"([12][0-9０-９]{3})[-/\.]([0-9０-９]{1,2})[-/\.]([0-9０-９]{1,2})\s*(?:([0-9０-９]{1,2})[:：]([0-9０-９]{2})(?:[:：][0-9０-９]{2})?)?"#, year: 1, month: 2, day: 3, hour: 4, minute: 5),
            (pattern: #"([0-9０-９]{1,2})[-/\.]([0-9０-９]{1,2})[-/\.]([12][0-9０-９]{3})\s*(?:([0-9０-９]{1,2})[:：]([0-9０-９]{2})(?:[:：][0-9０-９]{2})?)?"#, year: 3, month: 1, day: 2, hour: 4, minute: 5)
        ]

        for candidate in patterns {
            guard let regex = try? NSRegularExpression(pattern: candidate.pattern) else {
                continue
            }
            let range = NSRange(line.startIndex..., in: line)
            guard let match = regex.firstMatch(in: line, options: [], range: range),
                  let yearRange = Range(match.range(at: candidate.year), in: line),
                  let monthRange = Range(match.range(at: candidate.month), in: line),
                  let dayRange = Range(match.range(at: candidate.day), in: line),
                  let year = normalizedYear(String(line[yearRange])),
                  let month = normalizedInt(String(line[monthRange])),
                  let day = normalizedInt(String(line[dayRange])),
                  (1900...2100).contains(year),
                  (1...12).contains(month),
                  (1...31).contains(day) else {
                continue
            }

            let hour = optionalInt(match: match, group: candidate.hour, in: line) ?? 0
            let minute = optionalInt(match: match, group: candidate.minute, in: line) ?? 0
            guard (0...23).contains(hour), (0...59).contains(minute) else {
                continue
            }

            return Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
        }

        return nil
    }

    private func normalizedYear(_ value: String) -> Int? {
        let digits = normalizedDigits(value)
        if digits.count == 5, digits.hasPrefix("20") || digits.hasPrefix("19") {
            return Int(String(digits.prefix(2) + digits.suffix(2)))
        }
        return Int(digits)
    }

    private func normalizedInt(_ value: String) -> Int? {
        Int(normalizedDigits(value))
    }

    private func normalizedDigits(_ value: String) -> String {
        String(value.compactMap { character -> Character? in
            guard let scalar = character.unicodeScalars.first else {
                return nil
            }
            if (48...57).contains(scalar.value) {
                return character
            }
            if (0xFF10...0xFF19).contains(scalar.value),
               let ascii = UnicodeScalar(scalar.value - 0xFF10 + 48) {
                return Character(ascii)
            }
            return nil
        })
    }

    private func normalizedAmount(_ value: String) -> Double? {
        let normalized = value.compactMap { character -> Character? in
            guard let scalar = character.unicodeScalars.first else {
                return nil
            }
            if (48...57).contains(scalar.value) || character == "." {
                return character
            }
            if (0xFF10...0xFF19).contains(scalar.value),
               let ascii = UnicodeScalar(scalar.value - 0xFF10 + 48) {
                return Character(ascii)
            }
            if character == "．" {
                return "."
            }
            return nil
        }

        return Double(String(normalized))
    }

    private func looksLikeIdentifierLine(_ line: String) -> Bool {
        line.range(
            of: #"(?i)(登録番号|会員番号|承認番号|伝票番号|カード番号|レシートNo|AID|端末番号|処理通番|支払区分|有効期限|T[0-9]{8,})"#,
            options: .regularExpression
        ) != nil
    }

    private func isMerchantCandidate(_ line: String) -> Bool {
        let cleaned = cleanMerchantLine(line)
        guard cleaned.count > 2,
              cleaned.count < 50,
              !cleaned.allSatisfy({ $0.isNumber || $0 == "," || $0 == "." || $0 == "p" || $0 == "P" }),
              standaloneAmount(from: cleaned) == nil,
              !looksLikeDate(cleaned),
              !looksLikeAddress(cleaned),
              !looksLikeIdentifierLine(cleaned),
              !looksLikeTotalLine(cleaned),
              !looksLikeNonProductLine(cleaned) else {
            return false
        }

        return cleaned.range(
            of: #"(?i)(営業時間|お安く|アプリ|ポイント|便利|スタッフ|こちら|お得|公式|キャラクター|曜日|朝市|価格表示|返金|保証|領収|取証|レシート|AMEX|CARD|会員|member|お客様)"#,
            options: .regularExpression
        ) == nil
    }

    private func cleanMerchantLine(_ line: String) -> String {
        line.replacingOccurrences(of: #"^[*・\s]+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s*お客様\s*$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func merchantName(from candidates: [String], phonePrefix: String?) -> String? {
        let cleanedCandidates = candidates.map(cleanMerchantLine).filter { !$0.isEmpty }
        let location = cleanStoreLocation(phonePrefix)

        if let location,
           let last = cleanedCandidates.last,
           isUppercaseMerchantFragment(last) {
            return "\(last) \(location)"
        }

        if let first = cleanedCandidates.first,
           let location,
           first.caseInsensitiveCompare(location) != .orderedSame {
            return "\(first) \(location)"
        }

        if cleanedCandidates.count >= 2,
           let first = cleanedCandidates.first,
           let last = cleanedCandidates.last,
           last.contains("店"),
           first.caseInsensitiveCompare(last) != .orderedSame {
            return "\(first) \(last)"
        }

        guard let first = cleanedCandidates.first else {
            return location
        }

        if isUppercaseMerchantFragment(first), cleanedCandidates.count > 1 {
            let combined = cleanedCandidates.prefix(3)
                .filter { isUppercaseMerchantFragment($0) }
                .joined(separator: " ")
            if !combined.isEmpty {
                return combined
            }
        }

        return first
    }

    private func storeLocationNearPhone(in lines: [String], index: Int) -> String? {
        let line = lines[index]
        guard let phone = phoneCandidate(in: line), let range = line.range(of: phone) else {
            return nil
        }

        let beforePhone = String(line[..<range.lowerBound])
        if let location = cleanStoreLocation(beforePhone) {
            return location
        }

        guard index > 0 else {
            return nil
        }

        return cleanStoreLocation(lines[index - 1])
    }

    private func cleanStoreLocation(_ value: String?) -> String? {
        guard let value else {
            return nil
        }

        var cleaned = value
            .replacingOccurrences(of: #"(?i)(TEL|PHONE|電話|电话|客服|店[:：]|住所[:：]|所在地[:：])"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"[^\p{L}\p{N}\s\-－ー丁目番地号店区市町村都道府県]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if cleaned.range(of: #"[一-龯ぁ-ゟ゠-ヿ]"#, options: .regularExpression) != nil {
            cleaned = cleaned.replacingOccurrences(of: #"[A-Za-z]{1,4}$"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard cleaned.count >= 2,
              cleaned.count <= 60,
              !looksLikeIdentifierLine(cleaned),
              !looksLikeDate(cleaned),
              !looksLikeTotalLine(cleaned),
              !looksLikeNonProductLine(cleaned),
              phoneCandidate(in: cleaned) == nil else {
            return nil
        }

        let isStoreLike = cleaned.contains("店") ||
        cleaned.range(of: #"[都道府県市区町村丁目番地号]"#, options: .regularExpression) != nil ||
        cleaned.range(of: #"(?i)\b(street|st\.|avenue|ave\.?|road|rd\.?|boulevard|blvd\.?|lane|ln\.?|drive|dr\.?|way|plaza)\b"#, options: .regularExpression) != nil

        return isStoreLike ? cleaned : nil
    }

    private func isUppercaseMerchantFragment(_ value: String) -> Bool {
        let letters = value.filter(\.isLetter)
        guard !letters.isEmpty else {
            return false
        }
        return String(letters).uppercased() == String(letters)
    }

    private func likelyItemLines(from lines: [String]) -> [String] {
        let startIndex = lines.firstIndex(where: looksLikeDate).map { lines.index(after: $0) } ?? lines.startIndex
        let remaining = lines[startIndex...]
        let endIndex = remaining.firstIndex { line in
            line.range(of: #"(?i)(小計|SUBTOTAL|合計|TOTAL|お買上計|税込金額合計)"#, options: .regularExpression) != nil
        } ?? lines.endIndex
        return Array(lines[startIndex..<endIndex])
    }

    private func shouldSkipLineItemLine(_ line: String) -> Bool {
        line.isEmpty ||
        looksLikeDate(line) ||
        looksLikePhone(line) ||
        looksLikeIdentifierLine(line) ||
        looksLikeAddress(line) ||
        looksLikeTotalLine(line) ||
        looksLikeNonProductLine(line) ||
        line.range(of: #"(?i)[0-9０-９]+\s*(個|点|x|×|@|＠)"#, options: .regularExpression) != nil ||
        line.range(of: #"(?i)(店[:：]|レジ|No[:：]|売上|取引|ご利用日|電話番号|購入倉庫店|事前スキャン|品目開始|品目終了|合計数|営業時間|お安く|アプリ|ポイント|便利|スタッフ|こちら|お得|公式|キャラクター|曜日|朝市|価格表示|返金|保証|領収|取証|レシート|AMEX|CARD)"#, options: .regularExpression) != nil
    }

    private func itemFromSingleLine(_ line: String) -> ReceiptLineItem? {
        guard !line.contains("-"),
              let amount = amountCandidates(in: line).last,
              amount.hasCurrencyMarker,
              let name = cleanItemName(removingAmountFrom: line),
              isProductName(name) else {
            return nil
        }

        return ReceiptLineItem(name: name, amount: amount.value)
    }

    private func itemAmountOnly(from line: String) -> Double? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains("-"),
              !trimmed.contains("@"),
              let amount = amountCandidates(in: trimmed).last,
              amount.hasCurrencyMarker,
              trimmed.range(of: #"^[¥￥$€£·•]\s*[0-9０-９,，]+(?:[.．][0-9０-９]{1,2})?\s*(?:円|元|外|内)?$"#, options: .regularExpression) != nil else {
            return nil
        }
        return amount.value
    }

    private func cleanItemName(removingAmountFrom line: String) -> String? {
        let withoutAmount = line.replacingOccurrences(
            of: #"\s*(?:[¥￥$€£]|USD|CNY|RMB|JPY|GBP|EUR|[·•])\s*[0-9０-９,，]+(?:[.．][0-9０-９]{1,2})?\s*(?:円|元|外|内)?\s*$"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        return cleanItemName(withoutAmount)
    }

    private func cleanItemName(_ line: String) -> String? {
        let cleaned = line
            .replacingOccurrences(of: #"^[*.・\s]*[0-9０-９]{3,5}\s*"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^[外内][0-9０-９]\s*"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^[（(]\s*$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " \t\n\r*・."))

        return cleaned.isEmpty ? nil : cleaned
    }

    private func isProductName(_ name: String) -> Bool {
        guard name.count >= 2,
              name.count <= 60,
              name.filter(\.isLetter).count >= 2,
              name.range(of: #"^[0-9０-９]{5,}"#, options: .regularExpression) == nil,
              standaloneAmount(from: name) == nil else {
            return false
        }

        return name.range(
            of: #"(?i)(店[:：]|レジ|No[:：]|サービス|割引|discount|小計|合計|税|お釣り|お預り|預り|会員|登録|承認|伝票|AID|AMEX|CARD|番号|レシート|営業時間|スタッフ|アプリ|ポイント|事前スキャン|品目開始|品目終了|合計数)"#,
            options: .regularExpression
        ) == nil
    }

    private func deduplicatedItems(_ items: [ReceiptLineItem]) -> [ReceiptLineItem] {
        var seen = Set<String>()
        var result: [ReceiptLineItem] = []

        for item in items {
            let key = "\(item.name)|\(item.amount ?? -1)"
            guard !seen.contains(key) else {
                continue
            }
            seen.insert(key)
            result.append(item)
            if result.count >= 30 {
                break
            }
        }

        return result
    }

    private func receiptSections(from text: String) -> [String] {
        let lines = normalizedLines(from: text)
        guard lines.count > 1 else {
            return [text]
        }

        let dateIndexes = lines.indices.filter { isLikelyReceiptDateLine(at: $0, in: lines) }
        guard dateIndexes.count > 1 else {
            return [text]
        }

        var starts: [Int] = []
        for dateIndex in dateIndexes {
            let start = sectionStart(forDateAt: dateIndex, in: lines)
            if starts.last != start {
                starts.append(start)
            }
        }

        let sections = starts.enumerated().compactMap { offset, start -> String? in
            let end = offset + 1 < starts.count ? starts[offset + 1] : lines.endIndex
            guard start < end else {
                return nil
            }
            let sectionLines = Array(lines[start..<end])
            guard sectionLines.contains(where: looksLikeDate),
                  sectionLines.contains(where: { phoneCandidate(in: $0) != nil }),
                  sectionLines.contains(where: { primaryTotalPriority($0) != nil }) else {
                return nil
            }
            return sectionLines.joined(separator: "\n")
        }

        return sections.count > 1 ? sections : [text]
    }

    private func isLikelyReceiptDateLine(at index: Int, in lines: [String]) -> Bool {
        guard dateCandidate(in: lines[index]) != nil else {
            return false
        }

        let lookbackStart = max(lines.startIndex, index - 10)
        let previousLines = lines[lookbackStart..<index]
        guard previousLines.contains(where: { phoneCandidate(in: $0) != nil }) else {
            return false
        }

        let contextStart = max(lines.startIndex, index - 4)
        let contextEnd = min(lines.endIndex, index + 6)
        let nearbyText = lines[contextStart..<contextEnd].joined(separator: "\n")
        if nearbyText.range(of: #"(?i)(売上伝票|AMEX CARD|カード番号|有効期限|支払区分)"#, options: .regularExpression) != nil {
            return false
        }

        let lookaheadEnd = min(lines.endIndex, index + 70)
        return lines[index..<lookaheadEnd].contains { primaryTotalPriority($0) != nil }
    }

    private func sectionStart(forDateAt dateIndex: Int, in lines: [String]) -> Int {
        let lookbackStart = max(lines.startIndex, dateIndex - 10)
        let phoneIndex = lines[lookbackStart..<dateIndex].lastIndex { phoneCandidate(in: $0) != nil }
        var start = max(lines.startIndex, (phoneIndex ?? dateIndex) - 4)

        while start < dateIndex, shouldDropSectionLeadingNoise(lines[start]) {
            start += 1
        }

        return start
    }

    private func shouldDropSectionLeadingNoise(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return true
        }

        if trimmed.range(of: #"^[0-9０-９A-Za-z▶>）)ＢB\s]{1,4}$"#, options: .regularExpression) != nil {
            return true
        }

        return trimmed.range(
            of: #"(?i)(お安く|営業時間|曜日|朝市|価格表示|返金|保証|ポイント|レシート提示|スタッフ|募集)"#,
            options: .regularExpression
        ) != nil
    }
}

private struct AmountCandidate {
    let value: Double
    let hasCurrencyMarker: Bool
}

private struct StackedAmountCandidate {
    let value: Double
    let isDiscount: Bool
}

// MARK: - OCR 错误

enum OCRError: LocalizedError {
    case invalidImage
    case noTextFound
    case recognitionFailed
    
    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return L10n.string("ocr.invalidImage")
        case .noTextFound:
            return L10n.string("ocr.noTextFound")
        case .recognitionFailed:
            return L10n.string("ocr.recognitionFailed")
        }
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up:
            self = .up
        case .upMirrored:
            self = .upMirrored
        case .down:
            self = .down
        case .downMirrored:
            self = .downMirrored
        case .left:
            self = .left
        case .leftMirrored:
            self = .leftMirrored
        case .right:
            self = .right
        case .rightMirrored:
            self = .rightMirrored
        @unknown default:
            self = .up
        }
    }
}
