# ReceiptScan Pro

小企业主/自由职业者的发票扫描归档工具

## 产品定位

完全离线的 iOS 收据/发票 OCR 扫描工具，帮助自由职业者和小企业主快速归档发票，一键导出 CSV 用于报税。

## 核心优势

- **完全离线**: 使用 Apple Vision Framework 进行本地 OCR，数据不离开设备
- **一次性付费**: $30 买断，无订阅费用
- **隐私优先**: 财务数据不上传云端
- **专注报税**: 只做扫描 + 提取 + 导出，不做多余功能

## 文档索引

### 人类可读
- [产品介绍](PRODUCT_DESCRIPTION_HUMAN.md) - 给用户/老板看的详细说明
- [上架检查清单](SUBMISSION_CHECKLIST.md) - App Store 提交准备

### AI 可读
- [技术规格](TECHNICAL_SPEC_AI.md) - 给 Codex/Qwen 等后续迭代的完整技术文档
- [MVP 定义](MVP_DEFINITION.md) - 产品边界和功能范围
- [当前任务](CURRENT_TASK.md) - 实时状态和下一步动作

### 工具
- [构建验证](build_verify.sh) - 一键检查工程完整性

---

## 核心功能

- [x] 摄像头扫描发票/收据
- [x] Vision OCR 本地文字识别
- [x] 自动提取金额/日期/商家
- [x] 自动提取店铺地址、电话、付款时间和商品明细
- [x] 金额币种保存、显示和 CSV 导出
- [x] 多币种总支出按币种分组
- [x] 自定义分类
- [x] 本月/本年/全部时间范围汇总
- [x] 按月份分组，并显示每月多币种小计
- [x] 统计页：按货币、分类、商家排行
- [x] 重复收据保存前提醒
- [x] 手动修正识别结果
- [x] 分类标签 (餐饮/交通/办公/娱乐/水电/其他)
- [x] 本地存储 (UserDefaults)
- [x] 搜索和筛选
- [x] CSV 导出 (可按日期范围和分类导出，包含地址/电话/时间/商品明细)

## 技术栈

- SwiftUI
- Vision Framework (OCR)
- UIKit (UIImagePickerController)
- UserDefaults (本地存储)

## 开发状态

**当前状态**: App Store technical blockers cleared

- ✅ MVP 定义完成
- ✅ 项目骨架创建
- ✅ 核心代码实现
- ✅ Release / generic iOS 编译验证通过
- ✅ App Icon 与隐私清单已补齐
- ✅ 英文、简体中文、日文本地化已接入
- ✅ 金额币种字段已接入
- ✅ 重复收据提醒与删除能力已接入
- ✅ 多币种总额和自定义分类已接入
- ✅ 月/年/全部汇总、统计页、条件导出已接入
- ✅ 地址、电话、付款时间和商品明细 OCR 抽取已接入
- ✅ OCR 样本已扩展到 2023/2024/2025/2026 多年份收据
- ⏳ 真机测试

## 下一步

1. 配置 Apple Developer Team 并 Archive
2. 真机测试 (相机权限、照片权限、OCR 准确率验证)
3. 准备 App Store 截图
4. 填写 App Store Connect 上架资料

## 文件结构

```
ReceiptScanPro/
├── ReceiptScanPro.xcodeproj
└── ReceiptScanPro/
    ├── ReceiptScanProApp.swift      # App 入口
    ├── ContentView.swift             # 主视图
    ├── Models/
    │   └── Receipt.swift             # 数据模型
    ├── Views/
    │   ├── ScanView.swift            # 扫描视图
    │   ├── ReceiptListView.swift     # 列表视图
    │   └── ReceiptDetailView.swift   # 详情/编辑视图
    ├── ViewModels/
    │   └── ReceiptViewModel.swift    # 状态管理
    └── Services/
        ├── OCRService.swift          # OCR 识别服务
        ├── ReceiptStore.swift        # 本地存储服务
        └── CSVExporter.swift         # CSV 导出服务
```

## 构建验证

```bash
./build_verify.sh
```

## OCR 样张验证

```bash
env DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift Tools/ReceiptOCRSmoke.swift
```

## 审核风险检查

- ✅ 工具类 App，风险低
- ✅ 功能完整，不是空壳
- ✅ 离线运行，隐私友好
- ✅ 无账号系统，无订阅
- ⚠️ 需确保 OCR 识别有基本准确率

## 竞品对比

| 特性 | ReceiptScan Pro | Adobe Scan | CamScanner |
|------|-----------------|------------|------------|
| 价格 | $30 一次性 | $15/月订阅 | $10/月订阅 |
| 离线 OCR | ✅ 是 | ❌ 云端 | ❌ 云端 |
| 隐私保护 | ✅ 本地存储 | ❌ 上传云端 | ❌ 上传云端 |
| 专注报税 | ✅ 是 | ❌ 通用扫描 | ❌ 通用扫描 |
| CSV 导出 | ✅ 是 | ✅ 是 | ⚠️ 付费功能 |

## 目标用户

- 自由职业者
- 小企业主
- 个体经营者
- 需要报税归档的人群

## 定价策略

- **价格**: $29.99 (一次性买断)
- **理由**: 比订阅制省钱 (2 个月即回本)
- **定位**: 低价工具，走量

## 上架计划

1. 真机测试验证 (1-2 天)
2. 修复 blocker (1-2 天)
3. 准备素材 (1 天)
4. 提交审核 (3-5 天)

---

**版本**: 1.0.0  
**最后更新**: 2026-04-25
