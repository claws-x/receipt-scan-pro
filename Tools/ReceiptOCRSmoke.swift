import AppKit
import Foundation
import Vision

struct ReceiptSample {
    let name: String
    let lines: [String]
    let expectedAmount: Double
    let expectedMerchantPrefix: String
    let expectedYear: Int
    let expectedHour: Int?
    let expectedAddressToken: String?
    let expectedPhoneDigits: String?
    let expectedItemTokens: [String]
}

struct OCRSmokeResult {
    let recognizedText: String
    let amount: Double?
    let date: Date?
    let merchant: String?
    let address: String?
    let phoneNumber: String?
    let lineItems: [SmokeLineItem]
}

struct SmokeLineItem {
    let name: String
    let amount: Double?
}

let samples = [
    ReceiptSample(
        name: "japanese-konbini",
        lines: [
            "LAWSON",
            "東京都渋谷区道玄坂1-1-1",
            "TEL: 03-5555-0101",
            "2026年4月25日 09:18",
            "おにぎり        ¥168",
            "コーヒー        ¥220",
            "合計: ¥1,248",
            "ありがとうございました"
        ],
        expectedAmount: 1_248,
        expectedMerchantPrefix: "LAWSON",
        expectedYear: 2026,
        expectedHour: 9,
        expectedAddressToken: "渋谷",
        expectedPhoneDigits: "0355550101",
        expectedItemTokens: ["おにぎり", "コーヒー"]
    ),
    ReceiptSample(
        name: "english-market",
        lines: [
            "STAR MARKET",
            "100 Main Street",
            "Phone: (415) 555-0134",
            "2026-04-20 16:42",
            "Office Paper      $12.40",
            "Pens              $11.05",
            "TOTAL $23.45",
            "Thank you"
        ],
        expectedAmount: 23.45,
        expectedMerchantPrefix: "STAR",
        expectedYear: 2026,
        expectedHour: 16,
        expectedAddressToken: "Main",
        expectedPhoneDigits: "4155550134",
        expectedItemTokens: ["Office", "Pens"]
    ),
    ReceiptSample(
        name: "us-cafe-usd",
        lines: [
            "BLUE BIRD CAFE",
            "425 Market Street, San Francisco, CA",
            "TEL: 415-555-0199",
            "2026-04-24 08:35",
            "Latte             $5.75",
            "Bagel             $4.25",
            "Sales Tax         $0.85",
            "TOTAL USD $18.85",
            "Paid by card"
        ],
        expectedAmount: 18.85,
        expectedMerchantPrefix: "BLUE",
        expectedYear: 2026,
        expectedHour: 8,
        expectedAddressToken: "Market",
        expectedPhoneDigits: "4155550199",
        expectedItemTokens: ["Latte", "Bagel"]
    ),
    ReceiptSample(
        name: "us-office-supplies-usd",
        lines: [
            "OFFICE DEPOT",
            "1800 Biscayne Blvd, Miami, FL",
            "Phone: 305-555-0188",
            "2026-04-22 13:07",
            "Printer Paper     $32.99",
            "Binder Clips      $8.49",
            "Ink Cartridge     $19.90",
            "Amount Due USD 61.38",
            "Thank you"
        ],
        expectedAmount: 61.38,
        expectedMerchantPrefix: "OFFICE",
        expectedYear: 2026,
        expectedHour: 13,
        expectedAddressToken: "Biscayne",
        expectedPhoneDigits: "3055550188",
        expectedItemTokens: ["Printer", "Binder", "Ink"]
    ),
    ReceiptSample(
        name: "chinese-office",
        lines: [
            "SHANGHAI OFFICE MART",
            "上海市黄浦区示例路88号",
            "电话: 021-5555-1200",
            "2026/04/18 18:05",
            "打印纸          680 円",
            "文件夹          320 円",
            "合計：¥1,000"
        ],
        expectedAmount: 1_000,
        expectedMerchantPrefix: "SHANGHAI",
        expectedYear: 2026,
        expectedHour: 18,
        expectedAddressToken: "上海",
        expectedPhoneDigits: "02155551200",
        expectedItemTokens: ["打印", "文件"]
    ),
    ReceiptSample(
        name: "china-supermarket-cny",
        lines: [
            "HEMA FRESH",
            "上海市浦东新区世纪大道100号",
            "电话: 021-5555-0099",
            "2026/04/24 19:26",
            "牛奶             ￥18.90",
            "鸡蛋             ￥16.80",
            "蔬菜             ￥25.60",
            "TOTAL CNY 61.30",
            "欢迎再次光临"
        ],
        expectedAmount: 61.30,
        expectedMerchantPrefix: "HEMA",
        expectedYear: 2026,
        expectedHour: 19,
        expectedAddressToken: "上海",
        expectedPhoneDigits: "02155550099",
        expectedItemTokens: ["牛奶", "蛋", "蔬"]
    ),
    ReceiptSample(
        name: "china-restaurant-cny",
        lines: [
            "BEIJING NOODLE HOUSE",
            "北京市朝阳区建国路88号",
            "电话: 010-5555-7788",
            "2026年4月23日 12:12",
            "牛肉面           ￥38.00",
            "小菜             ￥12.00",
            "茶水             ￥6.00",
            "应付 RMB 56.00",
            "谢谢惠顾"
        ],
        expectedAmount: 56.00,
        expectedMerchantPrefix: "BEIJING",
        expectedYear: 2026,
        expectedHour: 12,
        expectedAddressToken: "北京",
        expectedPhoneDigits: "01055557788",
        expectedItemTokens: ["牛肉", "小菜", "茶水"]
    ),
    ReceiptSample(
        name: "tokyo-drugstore-2024-jpy",
        lines: [
            "Sakura Drugstore",
            "東京都新宿区西新宿2-8-1",
            "TEL: 03-5555-2048",
            "2024年12月31日 21:14",
            "Shampoo          ¥680",
            "Vitamins         ¥1,280",
            "Hand Soap        ¥360",
            "合計: ¥2,320"
        ],
        expectedAmount: 2_320,
        expectedMerchantPrefix: "Sakura",
        expectedYear: 2024,
        expectedHour: 21,
        expectedAddressToken: "新宿",
        expectedPhoneDigits: "0355552048",
        expectedItemTokens: ["Shampoo", "Vitamins", "Hand"]
    ),
    ReceiptSample(
        name: "ny-electronics-2025-usd",
        lines: [
            "Hudson Electronics",
            "55 West 14th Street, New York, NY",
            "Phone: 212-555-0144",
            "2025-07-04 15:44",
            "USB Cable        $9.99",
            "Travel Adapter   $18.50",
            "Screen Cloth     $4.25",
            "TOTAL USD $32.74"
        ],
        expectedAmount: 32.74,
        expectedMerchantPrefix: "Hudson",
        expectedYear: 2025,
        expectedHour: 15,
        expectedAddressToken: "14th",
        expectedPhoneDigits: "2125550144",
        expectedItemTokens: ["USB", "Travel", "Screen"]
    ),
    ReceiptSample(
        name: "shenzhen-bookstore-2023-cny",
        lines: [
            "SHENZHEN BOOK CITY",
            "深圳市南山区科技园科苑路15号",
            "电话: 0755-5555-2023",
            "2023/03/15 10:08",
            "Notebook         ￥22.00",
            "Gel Pen          ￥8.00",
            "Bookmark         ￥5.50",
            "应付 RMB 35.50"
        ],
        expectedAmount: 35.50,
        expectedMerchantPrefix: "SHENZHEN",
        expectedYear: 2023,
        expectedHour: 10,
        expectedAddressToken: "深圳",
        expectedPhoneDigits: "075555552023",
        expectedItemTokens: ["Notebook", "Gel", "Bookmark"]
    )
]

let outputDirectory: URL
if let outputIndex = CommandLine.arguments.firstIndex(of: "--output"),
   CommandLine.arguments.indices.contains(outputIndex + 1) {
    outputDirectory = URL(fileURLWithPath: CommandLine.arguments[outputIndex + 1], isDirectory: true)
} else {
    outputDirectory = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("receipt-scan-pro-ocr", isDirectory: true)
}
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

var failures = 0

for sample in samples {
    let imageURL = outputDirectory.appendingPathComponent("\(sample.name).png")
    try renderReceipt(sample, to: imageURL)
    let result = try recognize(imageURL: imageURL)
    let amountMatches = result.amount.map { abs($0 - sample.expectedAmount) < 0.01 } ?? false
    let merchantMatches = result.merchant?.hasPrefix(sample.expectedMerchantPrefix) == true
    let yearMatches = result.date.map { Calendar.current.component(.year, from: $0) == sample.expectedYear } ?? false
    let hourMatches = sample.expectedHour.map { expected in
        result.date.map { Calendar.current.component(.hour, from: $0) == expected } ?? false
    } ?? true
    let addressMatches = sample.expectedAddressToken.map { token in
        result.address?.localizedCaseInsensitiveContains(token) == true
    } ?? true
    let phoneMatches = sample.expectedPhoneDigits.map { digits in
        normalizedDigits(result.phoneNumber ?? "") == digits
    } ?? true
    let itemMatches = sample.expectedItemTokens.allSatisfy { token in
        result.lineItems.contains { $0.name.localizedCaseInsensitiveContains(token) }
    }
    let amountText = result.amount.map { String($0) } ?? "nil"
    let dateText = result.date.map(formatDate) ?? "nil"
    let itemText = result.lineItems.map { $0.name }.joined(separator: ", ")
    
    print("=== \(sample.name) ===")
    print("image: \(imageURL.path)")
    print("merchant: \(result.merchant ?? "nil") \(merchantMatches ? "OK" : "FAIL")")
    print("amount: \(amountText) \(amountMatches ? "OK" : "FAIL")")
    print("date: \(dateText) \(yearMatches && hourMatches ? "OK" : "FAIL")")
    print("address: \(result.address ?? "nil") \(addressMatches ? "OK" : "FAIL")")
    print("phone: \(result.phoneNumber ?? "nil") \(phoneMatches ? "OK" : "FAIL")")
    print("items: \(itemText.isEmpty ? "nil" : itemText) \(itemMatches ? "OK" : "FAIL")")
    print("recognized:")
    print(result.recognizedText)
    print("")
    
    if !amountMatches || !merchantMatches || !yearMatches || !hourMatches || !addressMatches || !phoneMatches || !itemMatches {
        failures += 1
    }
}

if failures > 0 {
    print("OCR smoke test failed: \(failures) sample(s)")
    exit(1)
}

print("OCR smoke test passed. Images are in \(outputDirectory.path)")

func renderReceipt(_ sample: ReceiptSample, to url: URL) throws {
    let size = NSSize(width: 900, height: 1280)
    let image = NSImage(size: size)
    
    image.lockFocus()
    NSColor.white.setFill()
    NSRect(origin: .zero, size: size).fill()
    
    let titleAttributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.boldSystemFont(ofSize: 54),
        .foregroundColor: NSColor.black
    ]
    let bodyAttributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: 42, weight: .regular),
        .foregroundColor: NSColor.black
    ]
    
    var y = size.height - 120
    for (index, line) in sample.lines.enumerated() {
        let attributes = index == 0 ? titleAttributes : bodyAttributes
        line.draw(at: NSPoint(x: 92, y: y), withAttributes: attributes)
        y -= index == 0 ? 92 : 72
    }
    
    NSColor.black.setStroke()
    let border = NSBezierPath(roundedRect: NSRect(x: 48, y: 48, width: size.width - 96, height: size.height - 96), xRadius: 18, yRadius: 18)
    border.lineWidth = 4
    border.stroke()
    
    image.unlockFocus()
    
    guard let tiffData = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiffData),
          let pngData = bitmap.representation(using: .png, properties: [:]) else {
        throw SmokeError.renderFailed
    }
    
    try pngData.write(to: url, options: .atomic)
}

func recognize(imageURL: URL) throws -> OCRSmokeResult {
    guard let image = NSImage(contentsOf: imageURL),
          let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        throw SmokeError.invalidImage
    }
    
    var recognizedText = ""
    var requestError: Error?
    
    let request = VNRecognizeTextRequest { request, error in
        if let error {
            requestError = error
            return
        }
        
        let observations = request.results as? [VNRecognizedTextObservation] ?? []
        recognizedText = observations
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
    }
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.recognitionLanguages = ["ja-JP", "en-US", "zh-Hans"]
    
    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
    try handler.perform([request])
    
    if let requestError {
        throw requestError
    }
    
    return OCRSmokeResult(
        recognizedText: recognizedText,
        amount: extractAmount(from: recognizedText),
        date: extractDate(from: recognizedText),
        merchant: extractMerchant(from: recognizedText),
        address: extractAddress(from: recognizedText),
        phoneNumber: extractPhoneNumber(from: recognizedText),
        lineItems: extractLineItems(from: recognizedText)
    )
}

func extractAmount(from text: String) -> Double? {
    let patterns = [
        "(?:合计|总计|应付|实付|付款|金额|付|合計|総計|計|TOTAL|Total|total|Grand Total|Amount Due)\\s*[:：]?\\s*(?:人民币|RMB|CNY|USD|JPY)?\\s*[¥￥$€£]?\\s*([0-9,]+(?:\\.[0-9]{1,2})?)",
        "(?:合计|总计|应付|实付|付款|金额|付|合計|総計|計|TOTAL|Total|total)\\s*[:：]?\\s*([0-9,]+(?:\\.[0-9]{1,2})?)\\s*(?:元|円|RMB|CNY|USD|JPY)",
        "(?:合計|総計|計|TOTAL|Total|total)\\s*[:：]?\\s*([0-9,]+(?:\\.[0-9]{1,2})?)\\s*円",
        "([0-9,]+(?:\\.[0-9]{1,2})?)\\s*(?:円|元)",
        "[¥￥$€£]\\s*([0-9,]+(?:\\.[0-9]{1,2})?)",
        "\\$\\s*([0-9,]+(?:\\.[0-9]{1,2})?)"
    ]
    
    for pattern in patterns {
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(text.startIndex..., in: text)
            if let match = regex.firstMatch(in: text, options: [], range: range),
               let amountRange = Range(match.range(at: 1), in: text) {
                let amountString = String(text[amountRange]).replacingOccurrences(of: ",", with: "")
                if let amount = Double(amountString) {
                    return amount
                }
            }
        }
    }
    
    return nil
}

func extractDate(from text: String) -> Date? {
    let patterns = [
        "([0-9]{4})\\s*年\\s*([0-9]{1,2})\\s*月\\s*([0-9]{1,2})\\s*日\\s*(?:\\(?\\s*([0-9]{1,2})[:：]([0-9]{2})(?:[:：][0-9]{2})?\\s*\\)?)?",
        "([0-9]{4})-([0-9]{1,2})-([0-9]{1,2})\\s*(?:T?\\s*([0-9]{1,2})[:：]([0-9]{2})(?:[:：][0-9]{2})?)?",
        "([0-9]{4})/([0-9]{1,2})/([0-9]{1,2})\\s*(?:([0-9]{1,2})[:：]([0-9]{2})(?:[:：][0-9]{2})?)?"
    ]
    
    for pattern in patterns {
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(text.startIndex..., in: text)
            if let match = regex.firstMatch(in: text, options: [], range: range),
               let yearRange = Range(match.range(at: 1), in: text),
               let monthRange = Range(match.range(at: 2), in: text),
               let dayRange = Range(match.range(at: 3), in: text),
               let year = Int(String(text[yearRange])),
               let month = Int(String(text[monthRange])),
               let day = Int(String(text[dayRange])) {
                let hour = optionalInt(match: match, group: 4, in: text) ?? 0
                let minute = optionalInt(match: match, group: 5, in: text) ?? 0
                return Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
            }
        }
    }
    
    return nil
}

func extractMerchant(from text: String) -> String? {
    let lines = normalizedLines(from: text)
    
    for line in lines {
        if line.count > 2 && line.count < 50 {
            if !line.allSatisfy({ $0.isNumber || $0 == "," || $0 == "." }) {
                return line
            }
        }
    }
    
    return nil
}

func extractAddress(from text: String) -> String? {
    for line in normalizedLines(from: text) {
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

func extractPhoneNumber(from text: String) -> String? {
    let labeledPattern = #"(?i)(?:TEL|PHONE|電話|电话|客服)\s*[:：]?\s*([+]?[0-9][0-9 \t().（）-]{6,}[0-9])"#
    if let value = firstCapture(in: text, pattern: labeledPattern) {
        return value.trimmingCharacters(in: CharacterSet(charactersIn: " \t\n\r:："))
    }

    for line in normalizedLines(from: text) where !looksLikeDate(line) && looksLikePhone(line) && normalizedDigits(line).count >= 9 {
        if let value = firstCapture(in: line, pattern: #"([+]?[0-9][0-9 \t().（）-]{6,}[0-9])"#) {
            return value.trimmingCharacters(in: CharacterSet(charactersIn: " \t\n\r:："))
        }
        return line.trimmingCharacters(in: CharacterSet(charactersIn: " \t\n\r:："))
    }

    return nil
}

func extractLineItems(from text: String) -> [SmokeLineItem] {
    let merchant = extractMerchant(from: text)
    let lines = normalizedLines(from: text)
    var directItems: [SmokeLineItem] = []
    var names: [String] = []
    var amounts: [Double] = []

    for line in lines {
        if let amount = standaloneAmount(from: line) {
            amounts.append(amount)
            continue
        }

        guard isProductCandidate(line, merchant: merchant) else {
            continue
        }

        if looksLikeLineItem(line), let item = SmokeLineItem(textLine: line) {
            directItems.append(item)
        } else {
            names.append(line)
        }
    }

    let pairedItems = zip(names, amounts).map { name, amount in
        SmokeLineItem(name: name, amount: amount)
    }

    return directItems + pairedItems
}

extension SmokeLineItem {
    init?(textLine: String) {
        let trimmed = textLine.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(.+?)\s+(?:[¥￥$€£]|USD|CNY|RMB|JPY|GBP|EUR)?\s*([0-9,]+(?:\.[0-9]{1,2})?)\s*(?:円|元)?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        guard let match = regex.firstMatch(in: trimmed, options: [], range: range),
              let nameRange = Range(match.range(at: 1), in: trimmed),
              let amountRange = Range(match.range(at: 2), in: trimmed) else {
            return nil
        }

        let name = String(trimmed[nameRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return nil
        }

        self.name = name
        self.amount = Double(String(trimmed[amountRange]).replacingOccurrences(of: ",", with: ""))
    }
}

func normalizedLines(from text: String) -> [String] {
    text.components(separatedBy: .newlines)
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
}

func optionalInt(match: NSTextCheckingResult, group: Int, in text: String) -> Int? {
    guard match.numberOfRanges > group,
          match.range(at: group).location != NSNotFound,
          let range = Range(match.range(at: group), in: text) else {
        return nil
    }
    return Int(String(text[range]))
}

func firstCapture(in text: String, pattern: String) -> String? {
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

func labeledValue(in line: String, labels: [String]) -> String? {
    for label in labels {
        let pattern = "^(?:\(NSRegularExpression.escapedPattern(for: label)))\\s*[:：]\\s*(.+)$"
        if let value = firstCapture(in: line, pattern: pattern), !value.isEmpty {
            return value
        }
    }
    return nil
}

func looksLikeDate(_ line: String) -> Bool {
    line.range(of: #"[0-9]{4}\s*(?:年|-|/)\s*[0-9]{1,2}\s*(?:月|-|/)\s*[0-9]{1,2}"#, options: .regularExpression) != nil
}

func looksLikePhone(_ line: String) -> Bool {
    line.range(of: #"(?i)(?:TEL|PHONE|電話|电话|客服)"#, options: .regularExpression) != nil ||
    line.range(of: #"[+]?[0-9][0-9 \t().（）-]{6,}[0-9]"#, options: .regularExpression) != nil
}

func looksLikeAddress(_ line: String) -> Bool {
    let englishStreet = line.range(
        of: #"(?i)\b(street|st\.|avenue|ave\.?|road|rd\.?|boulevard|blvd\.?|lane|ln\.?|drive|dr\.?|way|plaza)\b"#,
        options: .regularExpression
    ) != nil
    let cjkAddress = line.range(of: #"[都道府県市区町村路街号丁目]"#, options: .regularExpression) != nil
    let labeled = line.range(of: #"(?i)(address|addr|住所|所在地|地址)"#, options: .regularExpression) != nil
    return labeled || englishStreet || cjkAddress || line.contains("〒")
}

func looksLikeLineItem(_ line: String) -> Bool {
    let pattern = #"^.{1,48}\s+(?:[¥￥$€£]|USD|CNY|RMB|JPY|GBP|EUR)?\s*[0-9,]+(?:\.[0-9]{1,2})?\s*(?:円|元)?$"#
    return line.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
}

func looksLikeTotalLine(_ line: String) -> Bool {
    line.range(
        of: #"(?i)(TOTAL|GRAND TOTAL|AMOUNT DUE|SUBTOTAL|BALANCE|合计|总计|应付|实付|付款|^付\s*(?:RMB|CNY|USD|JPY)?|金額|金额|合計|総計|計)"#,
        options: .regularExpression
    ) != nil
}

func looksLikeNonProductLine(_ line: String) -> Bool {
    line.range(of: #"(?i)(tax|sales tax|vat|change|cash|card|paid|payment|thank|ありがとう|谢谢|謝謝|欢迎|歡迎|消費税|税)"#, options: .regularExpression) != nil
}

func isProductCandidate(_ line: String, merchant: String?) -> Bool {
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

func standaloneAmount(from line: String) -> Double? {
    let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
    let pattern = #"^(?:[¥￥$€£]|USD|CNY|RMB|JPY|GBP|EUR)?\s*([0-9,]+(?:\.[0-9]{1,2})?)\s*(?:円|元)?$"#
    guard let amountString = firstCapture(in: trimmed, pattern: pattern) else {
        return nil
    }
    return Double(amountString.replacingOccurrences(of: ",", with: ""))
}

func normalizedDigits(_ value: String) -> String {
    value.filter(\.isNumber)
}

func formatDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter.string(from: date)
}

enum SmokeError: Error {
    case invalidImage
    case renderFailed
}
