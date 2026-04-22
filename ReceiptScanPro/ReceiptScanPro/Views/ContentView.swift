import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = ReceiptViewModel()
    @State private var showingScanner = false
    
    var body: some View {
        NavigationView {
            ReceiptListView(viewModel: viewModel)
                .navigationTitle("ReceiptScan Pro")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button(action: { showingScanner = true }) {
                            Image(systemName: "camera.viewfinder")
                                .font(.title2)
                        }
                    }
                    
                    ToolbarItem(placement: .secondaryAction) {
                        ShareButton(csvURL: viewModel.exportToCSV())
                    }
                }
                .sheet(isPresented: $showingScanner) {
                    ScanView(viewModel: viewModel)
                }
        }
    }
}

// MARK: - Share Button

struct ShareButton: View {
    let csvURL: URL?
    
    var body: some View {
        if let url = csvURL {
            ShareLink(item: url) {
                Image(systemName: "square.and.arrow.up")
                    .font(.title2)
            }
        } else {
            Image(systemName: "square.and.arrow.up")
                .font(.title2)
                .opacity(0.3)
        }
    }
}

#Preview {
    ContentView()
}
