import SwiftUI

struct RemoteImage: View {
    let path: String?
    var contentMode: ContentMode = .fill
    var onFailure: (() -> Void)? = nil

    @State private var reportedFailure = false

    var body: some View {
        Group {
            if let url = APIConfig.imageURL(path) {
                AsyncImage(url: url, transaction: .init(animation: .easeOut(duration: 0.2))) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: contentMode)
                    case .failure:
                        failurePlaceholder
                    case .empty:
                        placeholder(systemName: "photo")
                            .overlay(ProgressView().controlSize(.small))
                    @unknown default:
                        failurePlaceholder
                    }
                }
            } else {
                failurePlaceholder
            }
        }
        .background(Color(white: 0.96))
    }

    private var failurePlaceholder: some View {
        placeholder(systemName: "photo")
            .onAppear {
                guard !reportedFailure else { return }
                reportedFailure = true
                if APIConfig.hidesProductsWhenImagesFail {
                    onFailure?()
                }
            }
    }

    private func placeholder(systemName: String) -> some View {
        ZStack {
            Color(white: 0.96)
            Image(systemName: systemName)
                .font(.system(size: 22))
                .foregroundStyle(Theme.ink3)
        }
    }
}
