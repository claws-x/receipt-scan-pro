import Foundation

/// 收据/发票数据模型
struct Receipt: Identifiable, Codable {
    let id: UUID
    var title: String           // 标题 (自动生成或手动输入)
    var amount: Double          // 金额
    var date: Date              // 日期
    var merchant: String        // 商家名称
    var category: Category      // 分类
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
    }
    
    init(id: UUID = UUID(), title: String, amount: Double, date: Date, merchant: String, category: Category = .other, notes: String = "", imagePath: String? = nil) {
        self.id = id
        self.title = title
        self.amount = amount
        self.date = date
        self.merchant = merchant
        self.category = category
        self.notes = notes
        self.imagePath = imagePath
        self.createdAt = Date()
        self.updatedAt = Date()
    }
    
    /// 格式化的金额显示
    var formattedAmount: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "ja_JP")
        return formatter.string(from: NSNumber(value: amount)) ?? "¥\(amount)"
    }
    
    /// 格式化的日期显示
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = Locale(identifier: "ja_JP")
        return formatter.string(from: date)
    }
}
