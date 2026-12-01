import Combine
import Foundation

@MainActor
final class CustomerServiceConfigStore: ObservableObject {
    @Published private(set) var serviceURL: URL?
    @Published private(set) var isLoading = false

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let config = try await CustomerServiceConfigAPI.fetch()
            guard !Task.isCancelled else { return }
            serviceURL = config.serviceURL
        } catch is CancellationError {
            return
        } catch {
            serviceURL = nil
        }
    }
}
