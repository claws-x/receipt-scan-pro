# ReceiptScan Pro - Technical Specification for AI Agents

## Document Purpose
This document is designed for AI coding assistants (Codex, Qwen, Cursor, etc.) to understand the project structure, make informed modifications, and continue development without human intervention.

**Last Updated**: 2026-04-22  
**Version**: 1.0.0  
**Status**: Implemented (pending verification)

---

## 1. Project Overview

### 1.1 Product Definition
ReceiptScan Pro is an offline-first iOS receipt scanning application that uses Apple's Vision Framework for on-device OCR. It targets freelancers and small business owners who need to organize receipts for tax purposes without subscribing to cloud-based services.

### 1.2 Key Constraints
- **Offline Only**: No network calls, no cloud sync, no external APIs
- **Privacy First**: All data stored locally using UserDefaults
- **One-Time Payment**: No subscription, no in-app purchases (v1.0)
- **Minimum iOS**: 17.0
- **Language**: Swift 5.0, SwiftUI

### 1.3 Core User Flow
```
Open App → Tap Camera → Capture Receipt → OCR Processing → 
Review/Extracted Data → Edit Fields → Select Category → Save → 
View in List → Export CSV (when needed)
```

---

## 2. Architecture

### 2.1 Project Structure
```
ReceiptScanPro/
├── ReceiptScanPro.xcodeproj          # Xcode project file
└── ReceiptScanPro/
    ├── ReceiptScanProApp.swift       # App entry point (@main)
    ├── ContentView.swift             # Root view with NavigationView
    ├── Models/
    │   └── Receipt.swift             # Data model (Identifiable, Codable)
    ├── Views/
    │   ├── ContentView.swift         # Main navigation container
    │   ├── ScanView.swift            # Camera/photo picker + OCR trigger
    │   ├── ReceiptListView.swift     # List with search/filter/stats
    │   └── ReceiptDetailView.swift   # Detail view with edit/delete
    ├── ViewModels/
    │   └── ReceiptViewModel.swift    # @MainActor state management
    ├── Services/
    │   ├── OCRService.swift          # Vision Framework wrapper
    │   ├── ReceiptStore.swift        # Local persistence (UserDefaults)
    │   └── CSVExporter.swift         # CSV file generation
    └── Assets.xcassets/              # App icons, colors
```

### 2.2 Design Pattern
- **MVVM**: Model-View-ViewModel separation
- **Single Source of Truth**: ReceiptStore is the authoritative data source
- **@MainActor**: All UI state managed on main actor
- **Value Types**: Receipt is a struct (value semantics)
- **Protocol-Oriented**: Services can be mocked for testing (future)

### 2.3 Data Flow
```
User Action → View → ViewModel → Service → Store → Persist
                ↑                              ↓
                └─────── State Update ←───────┘
```

---

## 3. Component Specifications

### 3.1 Receipt Model

**File**: `Models/Receipt.swift`

```swift
struct Receipt: Identifiable, Codable {
    let id: UUID
    var title: String
    var amount: Double
    var date: Date
    var merchant: String
    var category: Category  // Enum: dining, transport, office, entertainment, utilities, other
    var notes: String
    var imagePath: String?
    var createdAt: Date
    var updatedAt: Date
}
```

**Key Points**:
- `Identifiable`: Required for SwiftUI List
- `Codable`: Required for JSON encoding/decoding
- `Category` enum has raw values (Chinese), icon emoji, and color hex
- Computed properties: `formattedAmount`, `formattedDate`

**When Modifying**:
- Always update `updatedAt` when modifying existing receipt
- Maintain backward compatibility for `Codable` (use CodingKeys if renaming)

---

### 3.2 OCRService

**File**: `Services/OCRService.swift`

**Responsibility**: Wrap Vision Framework for text recognition and field extraction.

**Public API**:
```swift
class OCRService {
    static let shared: OCRService
    
    func recognizeText(from image: UIImage, 
                       completion: @escaping (Result<OCRResult, Error>) -> Void)
}

struct OCRResult {
    var fullText: String
    var amount: Double?
    var date: Date?
    var merchant: String?
}
```

**Implementation Details**:
- Uses `VNRecognizeTextRequest` with `.accurate` recognition level
- Recognition languages: `["ja-JP", "en-US"]` (extendable)
- Runs on background queue (`DispatchQueue.global(qos: .userInitiated)`)
- Completion handler called on main actor (via `Task { @MainActor }`)

**Field Extraction Logic**:
1. **Amount**: Regex patterns for `¥1,234`, `1,234 円`, `合計：¥1,234`
2. **Date**: Patterns for `2024 年 1 月 1 日`, `2024-01-01`, `2024/01/01`
3. **Merchant**: First non-empty line > 2 chars and < 50 chars, not pure numbers

**When Modifying**:
- Test regex patterns with real receipt samples
- Consider locale-specific formats (Japanese vs English receipts)
- Error handling: `OCRError.invalidImage`, `.noTextFound`, `.recognitionFailed`

**Known Limitations**:
- Merchant extraction is naive (takes first line)
- Date parsing doesn't handle relative dates ("today", "yesterday")
- No receipt type detection (restaurant vs convenience store)

---

### 3.3 ReceiptStore

**File**: `Services/ReceiptStore.swift`

**Responsibility**: Local persistence using UserDefaults.

**Public API**:
```swift
class ReceiptStore {
    static let shared: ReceiptStore
    
    func save(_ receipt: Receipt) throws
    func fetchAll() -> [Receipt]
    func fetch(id: UUID) -> Receipt?
    func fetch(category: Receipt.Category) -> [Receipt]
    func delete(id: UUID) throws
    func search(query: String) -> [Receipt]
    func totalAmount(for month: Date) -> Double
    func amountByCategory() -> [Receipt.Category: Double]
    func exportToCSV() -> String
}
```

**Implementation Details**:
- Storage: `UserDefaults` with key `"receipts"`
- Encoding: `JSONEncoder` / `JSONDecoder`
- Sorting: By date descending (newest first)
- Search: Case-insensitive substring match on merchant, title, notes

**When Modifying**:
- Always call `persist()` after mutations
- Handle encoding/decoding errors gracefully
- Consider migration strategy if model changes

**Future Considerations**:
- UserDefaults is simple but not scalable (>1000 receipts may be slow)
- Future versions might use Core Data or SwiftData
- For now, keep it simple (MVP constraint)

---

### 3.4 CSVExporter

**File**: `Services/CSVExporter.swift`

**Responsibility**: Generate CSV files for tax reporting.

**Public API**:
```swift
class CSVExporter {
    static let shared: CSVExporter
    
    func export(receipts: [Receipt], 
                fileName: String) -> URL?
}
```

**CSV Format**:
```csv
ID，标题，金额，日期，商家，分类，备注
uuid-1，标题 -1,1500,2024-01-15，商家 1，餐饮，备注 1
```

**Implementation Details**:
- UTF-8 encoding
- Escapes commas, quotes, newlines in field values
- Saves to `FileManager.default.temporaryDirectory`
- Returns file URL for sharing via `ShareLink`

**When Modifying**:
- Maintain column order for backward compatibility
- Document any format changes in changelog
- Consider Excel-compatible date formats

---

### 3.5 ReceiptViewModel

**File**: `ViewModels/ReceiptViewModel.swift`

**Responsibility**: Bridge between Views and Services, manage UI state.

**Public API**:
```swift
@MainActor
class ReceiptViewModel: ObservableObject {
    @Published var receipts: [Receipt]
    @Published var isLoading: Bool
    @Published var error: String?
    @Published var searchText: String
    @Published var selectedCategory: Receipt.Category?
    
    func loadReceipts()
    func applyFilters()
    func processImage(_ image: UIImage, completion: @escaping (Receipt?) -> Void)
    func saveReceipt(_ receipt: Receipt)
    func deleteReceipt(_ receipt: Receipt)
    func exportToCSV() -> URL?
}
```

**State Management**:
- All `@Published` properties trigger UI updates
- `@MainActor` ensures thread safety
- Error handling: Set `error` property, views display alerts

**When Modifying**:
- Always update state on main actor
- Use `Task { @MainActor }` for async callbacks
- Clear errors after display

---

### 3.6 Views

#### ContentView
**File**: `Views/ContentView.swift`
- Root navigation container
- Toolbar: Camera button (primary), Share button (secondary)
- Presents `ScanView` as sheet

#### ScanView
**File**: `Views/ScanView.swift`
- Camera preview placeholder
- Image picker (UIImagePickerController via UIViewRepresentable)
- OCR processing indicator
- Presents `EditReceiptView` for review after OCR

**Key Flow**:
1. User taps camera/photo
2. `ImagePicker` returns `UIImage`
3. `processImage()` calls `OCRService`
4. On success, presents edit sheet with draft receipt
5. User confirms → saved via ViewModel

#### ReceiptListView
**File**: `Views/ReceiptListView.swift`
- List of receipts with search bar
- Category filter chips (horizontal scroll)
- Stats section (total amount)
- Swipe-to-delete
- Navigation to detail view

#### ReceiptDetailView
**File**: `Views/ReceiptDetailView.swift`
- Form-based edit interface
- Category selection grid
- Metadata display (ID, timestamps)
- Delete confirmation alert
- Toggle between view/edit mode

---

## 4. Development Guidelines

### 4.1 Coding Standards
- **Swift Version**: 5.0+
- **UI Framework**: SwiftUI ( UIKit only for ImagePicker)
- **Concurrency**: async/await where appropriate, completion handlers for Vision
- **Error Handling**: `Result` type for async, `throws` for sync
- **Naming**: PascalCase for types, camelCase for variables/functions

### 4.2 State Management Rules
1. All UI state in ViewModel (`@Published`)
2. Views are dumb (no business logic)
3. Services are stateless (no stored properties except singletons)
4. Model is immutable struct (copy-on-modify)

### 4.3 Testing Strategy (Future)
```swift
// Not implemented in v1.0, but structure supports:
- Mock OCRService for unit tests
- Mock ReceiptStore for integration tests
- XCTest for ViewModel logic
- UI tests for main user flow
```

### 4.4 Performance Considerations
- OCR runs on background queue (doesn't block UI)
- UserDefaults is synchronous (acceptable for <1000 receipts)
- Image processing: No resizing in v1.0 (may add for large images)

---

## 5. Modification Playbook

### 5.1 Adding a New Field to Receipt
1. Add property to `Receipt` struct
2. Update initializer
3. If persisted, no migration needed (UserDefaults re-encodes)
4. Add UI in `ReceiptDetailView`
5. Update CSV export format (document in changelog)

### 5.2 Supporting New Language
1. Add recognition language to `OCRService.recognitionLanguages`
2. Add localization files (`.strings`)
3. Update App Store metadata

### 5.3 Changing Storage Backend
1. Create new Store protocol (e.g., `ReceiptStoreProtocol`)
2. Implement Core Data/SwiftData version
3. Inject via ViewModel initializer (dependency injection)
4. Migrate existing data from UserDefaults

### 5.4 Adding Cloud Sync (Future, breaks offline constraint)
1. **DO NOT** do this in v1.x (violates product positioning)
2. If required, create separate "Pro" version
3. Use CloudKit or custom backend
4. Handle conflicts, offline queues, encryption

---

## 6. Known Issues & Technical Debt

### 6.1 OCR Accuracy
- Merchant extraction is naive
- No receipt layout detection
- May fail on low-quality images

**Fix Priority**: Medium  
**Solution**: Train custom ML model or use heuristics based on receipt type

### 6.2 Storage Scalability
- UserDefaults not designed for large datasets
- May become slow with >1000 receipts

**Fix Priority**: Low (MVP constraint)  
**Solution**: Migrate to Core Data/SwiftData in v2.0

### 6.3 Image Management
- Images stored as file paths (not in UserDefaults)
- No image compression
- No cleanup on delete

**Fix Priority**: Medium  
**Solution**: Implement proper image storage and cleanup

### 6.4 No Undo/Delete Recovery
- Deleted receipts are gone forever

**Fix Priority**: Low  
**Solution**: Soft delete with "Recently Deleted" folder

---

## 7. Build & Deployment

### 7.1 Build Commands
```bash
# Verify source files
./build_verify.sh

# Xcode build (requires full Xcode)
xcodebuild -project ReceiptScanPro.xcodeproj \
  -scheme ReceiptScanPro \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 15' \
  build
```

### 7.2 Required Configuration
- **Bundle ID**: `com.receiptscan.pro`
- **Deployment Target**: iOS 17.0
- **Development Team**: Must be configured in Xcode
- **Capabilities**: None required (camera permission handled at runtime)

### 7.3 Info.plist Keys
```xml
<key>NSCameraUsageDescription</key>
<string>用于扫描发票和收据</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>用于从相册选择发票照片</string>
```

---

## 8. Iteration Roadmap

### 8.1 v1.1 (Bug Fixes)
- [ ] Fix OCR edge cases
- [ ] Improve error messages
- [ ] Add haptic feedback

### 8.2 v1.2 (Quality of Life)
- [ ] Receipt image thumbnail in list
- [ ] Duplicate detection
- [ ] Batch delete

### 8.3 v2.0 (Major Features - Requires Re-evaluation)
- [ ] Custom categories
- [ ] PDF export
- [ ] Data export/import (JSON backup)
- [ ] Widgets (monthly total)

### 8.4 Never (Violates Product Positioning)
- ❌ Cloud sync
- ❌ Subscription model
- ❌ Account system
- ❌ Ads
- ❌ Multi-platform (Android/Web)

---

## 9. Decision Log

### 2026-04-22: Initial Architecture
- **Decision**: Use UserDefaults instead of Core Data
- **Rationale**: Simpler, faster for MVP, acceptable for <1000 receipts
- **Trade-off**: Will need migration if scaling

### 2026-04-22: OCR Field Extraction
- **Decision**: Use regex patterns instead of ML
- **Rationale**: No external dependencies, works offline
- **Trade-off**: Less accurate on varied receipt formats

### 2026-04-22: Category System
- **Decision**: Fixed categories (enum) instead of custom
- **Rationale**: Simpler UI, easier to reason about
- **Trade-off**: Less flexible for users

### 2026-04-22: No Image Storage in v1.0
- **Decision**: Store only OCR text, not images
- **Rationale**: Reduces storage, simplifies backup
- **Trade-off**: Users can't re-scan original

---

## 10. AI Agent Instructions

### When Continuing Development

1. **Read This Document First**: Understand architecture and constraints
2. **Check CURRENT_TASK.md**: Know current priority and status
3. **Read MVP_DEFINITION.md**: Understand product boundaries
4. **Make Minimal Changes**: Don't refactor unless necessary
5. **Test Before Committing**: Run build_verify.sh
6. **Update This Document**: If you change architecture or add decisions

### When in Doubt

1. **Product Question**: Refer to `PRODUCT_DESCRIPTION_HUMAN.md`
2. **Scope Question**: Refer to `MVP_DEFINITION.md`
3. **Priority Question**: Refer to `CURRENT_TASK.md` and `EXECUTION_QUEUE.md`
4. **Architecture Question**: Refer to this document

### Never Do Without Human Approval

- Change pricing model
- Add cloud/sync features
- Add subscription/IAP
- Collect user data
- Change core value proposition

---

## 11. Contact & Handoff

**Human Owner**: Boss (iOS Micro App Operator)  
**AI Agent**: ios_microapp_operator  
**Repository**: `/Users/aiagent_master/.openclaw/workspace-sub/receipt-scan-pro/`  
**Next Milestone**: Verification (compilation + real device test)

**If Blocked**:
1. Check compilation errors
2. Read error logs
3. Search for similar issues in documentation
4. If still blocked, prepare clear error report for human

---

**Document Version**: 1.0  
**Maintained By**: AI Agent (auto-updated on significant changes)
