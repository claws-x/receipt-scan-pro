#!/bin/bash

# ReceiptScanPro 构建验证脚本

set -e
set -o pipefail

PROJECT_DIR="/Users/aiagent_master/.openclaw/workspace-sub/receipt-scan-pro/ReceiptScanPro"
PROJECT_FILE="$PROJECT_DIR/ReceiptScanPro.xcodeproj"
SCHEME="ReceiptScanPro"
DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
XCODEBUILD="$DEVELOPER_DIR/usr/bin/xcodebuild"

echo "=== ReceiptScanPro 构建验证 ==="
echo ""

# 检查项目文件是否存在
if [ ! -d "$PROJECT_FILE" ]; then
    echo "❌ 错误：项目文件不存在"
    echo "路径：$PROJECT_FILE"
    exit 1
fi

echo "✅ 项目文件存在"

# 检查必要源文件
REQUIRED_FILES=(
    "ReceiptScanPro/ReceiptScanProApp.swift"
    "ReceiptScanPro/Localization.swift"
    "ReceiptScanPro/Views/ContentView.swift"
    "ReceiptScanPro/Models/Receipt.swift"
    "ReceiptScanPro/Services/OCRService.swift"
    "ReceiptScanPro/Services/ReceiptStore.swift"
    "ReceiptScanPro/Services/CSVExporter.swift"
    "ReceiptScanPro/ViewModels/ReceiptViewModel.swift"
    "ReceiptScanPro/Views/ScanView.swift"
    "ReceiptScanPro/Views/ReceiptListView.swift"
    "ReceiptScanPro/Views/ReceiptDetailView.swift"
)

echo ""
echo "检查源文件..."
for file in "${REQUIRED_FILES[@]}"; do
    if [ -f "$PROJECT_DIR/$file" ]; then
        echo "  ✅ $file"
    else
        echo "  ❌ $file (缺失)"
        exit 1
    fi
done

echo ""
echo "✅ 所有必要源文件存在"

# 尝试编译 (如果有 Xcode)
if [ -x "$XCODEBUILD" ]; then
    echo ""
    echo "开始编译 (Release / generic iOS, no signing)..."
    echo ""
    
    cd "$PROJECT_DIR"
    
    if DEVELOPER_DIR="$DEVELOPER_DIR" "$XCODEBUILD" -project ReceiptScanPro.xcodeproj \
        -scheme ReceiptScanPro \
        -configuration Release \
        -destination 'generic/platform=iOS' \
        CODE_SIGNING_ALLOWED=NO \
        build 2>&1 | tee /tmp/receipt_scan_build.log; then
        echo ""
        echo "✅ 编译成功"
    else
        echo ""
        echo "⚠️ 编译失败"
        echo "请检查:"
        echo "1. Xcode 是否已安装"
        echo "2. 是否可用当前 iOS SDK"
        echo "3. 代码或资源是否有新增错误"
        echo ""
        echo "详细日志：/tmp/receipt_scan_build.log"
        exit 1
    fi
else
    echo ""
    echo "⚠️ 未找到完整 Xcode，跳过编译验证"
    echo "期望路径：$XCODEBUILD"
fi

echo ""
echo "=== 验证完成 ==="
