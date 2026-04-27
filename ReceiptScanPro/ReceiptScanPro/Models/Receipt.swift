import Foundation

/// 收据/发票数据模型
struct Receipt: Identifiable, Codable {
    let id: UUID
    var title: String           // 标题 (自动生成或手动输入)
    var amount: Double          // 金额
    var currencyCode: String    // 货币代码，例如 USD/JPY/CNY
    var date: Date              // 日期
    var merchant: String        // 商家名称
    var address: String         // 店铺地址
    var phoneNumber: String     // 店铺电话
    var category: Category      // 分类
    var customCategory: String? // 自定义分类名称
    var lineItems: [ReceiptLineItem] // 商品明细
    var ocrText: String         // OCR 识别原文
    var notes: String           // 备注
    var imagePath: String?      // 本地图片路径
    var createdAt: Date         // 创建时间
    var updatedAt: Date         // 更新时间
    
    enum Category: String, Codable, CaseIterable {
        case dining = "餐饮"
        case transport = "交通"
        case office = "办公"
        case entertainment = "娱乐"
        case utilities = "水电"
        case other = "其他"
        
        var icon: String {
            switch self {
            case .dining: return "🍽️"
            case .transport: return "🚗"
            case .office: return "💼"
            case .entertainment: return "🎬"
            case .utilities: return "💡"
            case .other: return "📦"
            }
        }
        
        var color: String {
            switch self {
            case .dining: return "FF6B6B"
            case .transport: return "4ECDC4"
            case .office: return "45B7D1"
            case .entertainment: return "96CEB4"
            case .utilities: return "FFEEAD"
            case .other: return "D4A5A5"
            }
        }

        var displayName: String {
            switch self {
            case .dining: return L10n.string("category.dining")
            case .transport: return L10n.string("category.transport")
            case .office: return L10n.string("category.office")
            case .entertainment: return L10n.string("category.entertainment")
            case .utilities: return L10n.string("category.utilities")
            case .other: return L10n.string("category.other")
            }
        }
    }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case amount
        case currencyCode
        case date
        case merchant
        case address
        case phoneNumber
        case category
        case customCategory
        case lineItems
        case ocrText
        case notes
        case imagePath
        case createdAt
        case updatedAt
    }

    init(
        id: UUID = UUID(),
        title: String,
        amount: Double,
        currencyCode: String = L10n.currentCurrencyCode,
        date: Date,
        merchant: String,
        address: String = "",
        phoneNumber: String = "",
        category: Category = .other,
        customCategory: String? = nil,
        lineItems: [ReceiptLineItem] = [],
        ocrText: String = "",
        notes: String = "",
        imagePath: String? = nil
    ) {
        self.id = id
        self.title = title
        self.amount = amount
        self.currencyCode = L10n.normalizedCurrencyCode(currencyCode)
        self.date = date
        self.merchant = merchant
        self.address = address
        self.phoneNumber = phoneNumber
        self.category = category
        self.customCategory = Receipt.normalizedCustomCategory(customCategory)
        self.lineItems = lineItems
        self.ocrText = ocrText
        self.notes = notes
        self.imagePath = imagePath
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        amount = try container.decode(Double.self, forKey: .amount)
        currencyCode = L10n.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        date = try container.decode(Date.self, forKey: .date)
        merchant = try container.decode(String.self, forKey: .merchant)
        address = try container.decodeIfPresent(String.self, forKey: .address) ?? ""
        phoneNumber = try container.decodeIfPresent(String.self, forKey: .phoneNumber) ?? ""
        category = try container.decodeIfPresent(Receipt.Category.self, forKey: .category) ?? .other
        customCategory = Receipt.normalizedCustomCategory(try container.decodeIfPresent(String.self, forKey: .customCategory))
        lineItems = try container.decodeIfPresent([ReceiptLineItem].self, forKey: .lineItems) ?? []
        ocrText = try container.decodeIfPresent(String.self, forKey: .ocrText) ?? ""
        notes = try container.decode(String.self, forKey: .notes)
        imagePath = try container.decodeIfPresent(String.self, forKey: .imagePath)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(amount, forKey: .amount)
        try container.encode(normalizedCurrencyCode, forKey: .currencyCode)
        try container.encode(date, forKey: .date)
        try container.encode(merchant, forKey: .merchant)
        try container.encode(address, forKey: .address)
        try container.encode(phoneNumber, forKey: .phoneNumber)
        try container.encode(category, forKey: .category)
        try container.encodeIfPresent(customCategoryName, forKey: .customCategory)
        try container.encode(lineItems, forKey: .lineItems)
        try container.encode(ocrText, forKey: .ocrText)
        try container.encode(notes, forKey: .notes)
        try container.encodeIfPresent(imagePath, forKey: .imagePath)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    var normalizedCurrencyCode: String {
        L10n.normalizedCurrencyCode(currencyCode)
    }

    var customCategoryName: String? {
        Receipt.normalizedCustomCategory(customCategory)
    }

    var categoryDisplayName: String {
        customCategoryName ?? category.displayName
    }

    var categoryIcon: String {
        customCategoryName == nil ? category.icon : "🏷️"
    }

    var categoryColor: String {
        customCategoryName == nil ? category.color : "8E8E93"
    }

    var categoryOption: ReceiptCategoryOption {
        if let customCategoryName {
            return .custom(customCategoryName)
        }
        return .builtIn(category)
    }

    static func normalizedCustomCategory(_ name: String?) -> String? {
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
    
    /// 格式化的金额显示
    var formattedAmount: String {
        L10n.formatCurrency(amount, code: currencyCode)
    }

    var editableAmountText: String {
        L10n.formatAmountForEditing(amount)
    }

    var csvAmount: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: amount)) ?? String(amount)
    }

    var lineItemsText: String {
        Receipt.cleanedLineItems(lineItems)
            .map { $0.displayText(currencyCode: normalizedCurrencyCode) }
            .joined(separator: "\n")
    }

    var csvLineItems: String {
        Receipt.cleanedLineItems(lineItems)
            .map { $0.displayText(currencyCode: normalizedCurrencyCode) }
            .joined(separator: "; ")
    }
    
    /// 格式化的日期显示
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = Locale.current
        return formatter.string(from: date)
    }

    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        formatter.locale = Locale.current
        return formatter.string(from: date)
    }

    var formattedDateTime: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = Locale.current
        return formatter.string(from: date)
    }

    static func lineItems(from text: String) -> [ReceiptLineItem] {
        cleanedLineItems(text.components(separatedBy: .newlines)
            .compactMap { ReceiptLineItem(textLine: $0) }
        )
    }

    static func cleanedLineItems(_ items: [ReceiptLineItem]) -> [ReceiptLineItem] {
        var seen = Set<String>()
        var cleanedItems: [ReceiptLineItem] = []

        for item in items {
            let reparsed = item.amount == nil ? ReceiptLineItem(textLine: item.name) ?? item : item
            let normalizedName = reparsed.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard ReceiptLineItem.isLikelyProductName(normalizedName) else {
                continue
            }

            let key = "\(normalizedName.lowercased())|\(reparsed.amount ?? -1)"
            guard !seen.contains(key) else {
                continue
            }

            seen.insert(key)
            cleanedItems.append(ReceiptLineItem(id: reparsed.id, name: normalizedName, amount: reparsed.amount))
        }

        return cleanedItems
    }
}

struct ReceiptLineItem: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var amount: Double?

    init(id: UUID = UUID(), name: String, amount: Double? = nil) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.amount = amount
    }

    init?(textLine: String) {
        let trimmed = textLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        let pattern = #"^(.+?)\s+(?:(?:[A-Z]{2,3}\$?|[A-Z]{2,3})?\s*[¥￥$€£]|USD|CNY|RMB|JPY|GBP|EUR)?\s*([0-9,]+(?:\.[0-9]{1,2})?)\s*(?:円|元)?$"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
            let range = NSRange(trimmed.startIndex..., in: trimmed)
            if let match = regex.firstMatch(in: trimmed, range: range),
               let nameRange = Range(match.range(at: 1), in: trimmed),
               let amountRange = Range(match.range(at: 2), in: trimmed) {
                let name = String(trimmed[nameRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                let amountString = String(trimmed[amountRange]).replacingOccurrences(of: ",", with: "")
                guard !name.isEmpty else {
                    return nil
                }
                self.init(name: name, amount: Double(amountString))
                return
            }
        }

        self.init(name: trimmed)
    }

    static func isLikelyProductName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2,
              trimmed.count <= 80,
              trimmed.filter(\.isLetter).count >= 2,
              trimmed.range(of: #"^[0-9０-９]{4,}$"#, options: .regularExpression) == nil else {
            return false
        }

        return trimmed.range(
            of: #"(?i)(店[:：]|レジ|レシートNo|No[:：]|領収|領|証|小計|合計|総計|税|税込|対象額|対象|お買上計|お預り|預り|お釣り|釣銭|クレジット|カード|会員|登録|承認|伝票|AID|端末|処理通番|ポイント|スタッフ|アプリ|お得|公式|キャラクター|保証|返金|電話番号|購入倉庫店|事前スキャン|品目開始|品目終了|合計数)"#,
            options: .regularExpression
        ) == nil
    }

    func displayText(currencyCode: String) -> String {
        guard let amount else {
            return name
        }
        return "\(name) \(L10n.formatCurrency(amount, code: currencyCode))"
    }
}

struct ReceiptCategoryOption: Identifiable, Hashable {
    let id: String
    let title: String
    let icon: String
    let color: String
    let builtInCategory: Receipt.Category?
    let customName: String?

    var isCustom: Bool {
        customName != nil
    }

    static func builtIn(_ category: Receipt.Category) -> ReceiptCategoryOption {
        ReceiptCategoryOption(
            id: "builtIn:\(category.rawValue)",
            title: category.displayName,
            icon: category.icon,
            color: category.color,
            builtInCategory: category,
            customName: nil
        )
    }

    static func custom(_ name: String) -> ReceiptCategoryOption {
        let normalized = Receipt.normalizedCustomCategory(name) ?? name
        return ReceiptCategoryOption(
            id: "custom:\(normalized.lowercased())",
            title: normalized,
            icon: "🏷️",
            color: "8E8E93",
            builtInCategory: nil,
            customName: normalized
        )
    }
}
