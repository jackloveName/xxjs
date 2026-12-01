import Combine
import Foundation

enum BorrowVerificationState: Equatable {
    case unavailable
    case loading
    case pending
    case verified
    case failed
}

@MainActor
final class BorrowStore: ObservableObject {
    static let verifiedQuota = 80_000

    @Published private(set) var state: BorrowVerificationState = .unavailable
    @Published private(set) var verificationSteps: [BorrowVerificationStep] = []
    @Published private(set) var hasVerifiedQuota = false
    @Published private(set) var moduleCopy: BorrowModuleCopy?

    var isLoading: Bool {
        state == .loading
    }

    var isVerified: Bool {
        hasVerifiedQuota
    }

    var quotaAmount: Int? {
        isVerified ? (moduleCopy?.verified.quotaAmount ?? Self.verifiedQuota) : nil
    }

    func refresh(profile: UserProfile?) async {
        guard profile?.borrowFlag == 1 else {
            reset()
            return
        }
        guard state != .loading else { return }

        state = .loading
        let copyTask = Task {
            try await BorrowAPI.moduleCopy(for: profile)
        }
        do {
            let steps = try await BorrowAPI.verificationSteps(for: profile)
            guard !Task.isCancelled else {
                state = .pending
                return
            }
            verificationSteps = steps
            hasVerifiedQuota = steps.allSatisfy(\.isVerified)
            state = hasVerifiedQuota ? .verified : .pending
        } catch is CancellationError {
            state = .pending
        } catch {
            verificationSteps = []
            state = .failed
        }
        if let loadedCopy = try? await copyTask.value {
            moduleCopy = loadedCopy
        }
    }

    func reset() {
        verificationSteps = []
        hasVerifiedQuota = false
        moduleCopy = nil
        state = .unavailable
    }
}
