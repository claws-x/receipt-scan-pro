import SwiftUI
import UIKit

struct ScanView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: ReceiptViewModel
    @State private var showingImagePicker = false
    @State private var inputImage: UIImage?
    @State private var isProcessing = false
    @State private var showingEditSheet = false
    @State private var draftReceipt: Receipt?
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // 相机预览占位
                CameraPreviewView(image: $inputImage)
                    .frame(height: 300)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                    )
                
                Text("将发票/收据放入框内")
                    .foregroundColor(.secondary)
                
                // 操作按钮
                HStack(spacing: 30) {
                    Button(action: { showingImagePicker = true }) {
                        VStack {
                            Image(systemName: "photo.on.rectangle")
                                .font(.system(size: 30))
                            Text("从相册选择")
                                .font(.caption)
                        }
                        .foregroundColor(.white)
                        .frame(width: 120, height: 80)
                        .background(Color.blue)
                        .cornerRadius(12)
                    }
                    
                    Button(action: takePhoto) {
                        VStack {
                            Image(systemName: "camera")
                                .font(.system(size: 30))
                            Text("拍照")
                                .font(.caption)
                        }
                        .foregroundColor(.white)
                        .frame(width: 120, height: 80)
                        .background(Color.green)
                        .cornerRadius(12)
                    }
                }
                
                if isProcessing {
                    ProgressView("正在识别...")
                        .padding()
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("扫描收据")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .sheet(isPresented: $showingImagePicker) {
                ImagePicker(image: $inputImage)
            }
            .sheet(item: $draftReceipt) { receipt in
                EditReceiptView(viewModel: viewModel, receipt: receipt, onSaved: {
                    showingEditSheet = false
                    dismiss()
                })
            }
            .onChange(of: inputImage) { _, newValue in
                if let image = newValue {
                    processImage(image)
                }
            }
        }
    }
    
    private func takePhoto() {
        // 简化版：实际应使用 UIImagePickerController 或 PhotosUI
        showingImagePicker = true
    }
    
    private func processImage(_ image: UIImage) {
        isProcessing = true
        
        viewModel.processImage(image) { receipt in
            isProcessing = false
            
            if let receipt = receipt {
                draftReceipt = receipt
            }
        }
    }
}

// MARK: - Camera Preview

struct CameraPreviewView: View {
    @Binding var image: UIImage?
    
    var body: some View {
        ZStack {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.1))
                Image(systemName: "camera.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.gray.opacity(0.5))
            }
        }
    }
}

// MARK: - Image Picker

struct ImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) var dismiss
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        
        init(_ parent: ImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.image = image
            }
            parent.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

#Preview {
    ScanView(viewModel: ReceiptViewModel())
}
