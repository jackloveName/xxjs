import SwiftUI

struct AccountCancellationView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss

    @State private var isSubmitting = false
    @State private var showsConfirmation = false
    @State private var forcePromptMessage: String?
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("注销须确认")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Theme.ink)

                    Text("注销后，当前账号将退出登录并停止使用。请确认账号下没有待处理订单、售后或需要保留的账号资料。")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Theme.ink2)
                        .lineSpacing(5)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                if let errorText {
                    Text(errorText)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.red.opacity(0.82))
                        .padding(.horizontal, 4)
                }

                Button {
                    showsConfirmation = true
                } label: {
                    HStack(spacing: 8) {
                        if isSubmitting {
                            ProgressView()
                                .tint(.white)
                        }
                        Text("注销账号")
                            .font(.system(size: 15.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color(red: 0.78, green: 0.17, blue: 0.12))
                    .clipShape(Capsule())
                }
                .buttonStyle(AppPressableButtonStyle())
                .disabled(isSubmitting)
            }
            .padding(16)
        }
        .background(Theme.canvas)
        .navigationTitle("注销账号")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .alert("确认注销账号？", isPresented: $showsConfirmation) {
            Button("取消", role: .cancel) {}
            Button("确认注销", role: .destructive) {
                Task { await destroyAccount(force: false) }
            }
        } message: {
            Text("注销后账号将无法继续使用，此操作不可撤销。")
        }
        .alert("账号暂时无法注销", isPresented: forcePromptBinding) {
            Button("取消", role: .cancel) {
                forcePromptMessage = nil
            }
            Button("强制注销", role: .destructive) {
                forcePromptMessage = nil
                Task { await destroyAccount(force: true) }
            }
        } message: {
            Text(forcePromptMessage ?? "请确认是否继续注销。")
        }
    }

    private var forcePromptBinding: Binding<Bool> {
        Binding(
            get: { forcePromptMessage != nil },
            set: { isPresented in
                if !isPresented {
                    forcePromptMessage = nil
                }
            }
        )
    }

    private func destroyAccount(force: Bool) async {
        guard !isSubmitting else { return }
        isSubmitting = true
        errorText = nil
        do {
            try await MallAPI.destroyUser(forceDestroy: force)
            isSubmitting = false
            session.signOut()
            router.returnHome(resetNavigation: true)
            dismiss()
        } catch {
            isSubmitting = false
            if let requestError = error as? APIRequestError,
               requestError.info.businessCode == "A00001" {
                forcePromptMessage = requestError.displayMessage
            } else {
                errorText = (error as? LocalizedError)?.errorDescription
                    ?? error.localizedDescription
            }
        }
    }
}
