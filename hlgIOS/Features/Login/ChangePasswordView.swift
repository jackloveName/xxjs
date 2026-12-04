import SwiftUI

struct ChangePasswordView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var code = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var countdown = 0
    @State private var countdownTask: Task<Void, Never>?
    @State private var isLoading = false
    @State private var isSending = false
    @State private var errorText: String?
    @State private var hintText: String?

    private var mobile: String {
        ResetMobile.masked(session.profile?.mobile ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("通过手机号验证后设置新密码，修改成功需要重新登录。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.ink2)
                    .padding(.horizontal, 4)

                VStack(spacing: 0) {
                    row("手机号") {
                        Text(mobile.isEmpty ? "未绑定手机号" : mobile)
                            .font(.system(size: 14.5))
                            .foregroundStyle(mobile.isEmpty ? Theme.ink3 : Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityLabel("手机号 \(mobile.isEmpty ? "未绑定" : mobile)")
                    }
                    divider
                    row("验证码") {
                        TextField("6 位验证码", text: $code)
                            .font(.system(size: 14.5))
                            .keyboardType(.numberPad)
                        Button(countdown > 0 ? "\(countdown)s" : "获取验证码") {
                            Task { await sendCode() }
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(countdown > 0 ? Theme.ink3 : Theme.accent)
                        .disabled(countdown > 0 || isSending)
                    }
                    divider
                    row("新密码") {
                        SecureField("8–20 位，含字母、数字和符号", text: $newPassword)
                            .font(.system(size: 14.5))
                    }
                    divider
                    row("确认密码") {
                        SecureField("再次输入新密码", text: $confirmPassword)
                            .font(.system(size: 14.5))
                    }
                }
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Text(PasswordPolicy.ruleDescription)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.ink3)
                    .padding(.horizontal, 4)

                if let errorText {
                    Text(errorText)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.accent)
                }
                if let hintText {
                    Text(hintText)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.ink2)
                }

                Button {
                    Task { await submit() }
                } label: {
                    HStack(spacing: 8) {
                        if isLoading { ProgressView().tint(.white) }
                        Text("确认修改")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Theme.accent)
                    .clipShape(Capsule())
                }
                .buttonStyle(AppPressableButtonStyle())
                .disabled(isLoading)
                .padding(.top, 6)
            }
            .padding(16)
        }
        .background(Theme.canvas)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("修改密码")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onChange(of: newPassword) { _, value in
            let cleaned = String(
                PasswordPolicy.removingWhitespace(from: value).prefix(20)
            )
            if cleaned != value {
                newPassword = cleaned
            }
        }
        .onChange(of: confirmPassword) { _, value in
            let cleaned = String(
                PasswordPolicy.removingWhitespace(from: value).prefix(20)
            )
            if cleaned != value {
                confirmPassword = cleaned
            }
        }
        .onDisappear { countdownTask?.cancel() }
    }

    private var divider: some View {
        Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 14)
    }

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink2)
                .frame(width: 66, alignment: .leading)
            content()
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
    }

    private func sendCode() async {
        guard ResetMobile.isValid(mobile) else {
            errorText = "未绑定有效手机号"
            return
        }
        isSending = true
        errorText = nil
        hintText = nil
        do {
            try await MallAPI.sendLoginCode(mobile: mobile)
            hintText = "验证码已发送"
            startCountdown()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isSending = false
    }

    private func startCountdown() {
        countdown = 60
        countdownTask?.cancel()
        countdownTask = Task { @MainActor in
            while countdown > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                countdown -= 1
            }
        }
    }

    private func submit() async {
        guard ResetMobile.isValid(mobile) else {
            errorText = "未绑定有效手机号"
            return
        }
        guard code.count == 6 else {
            errorText = "请输入 6 位验证码"
            return
        }
        guard !newPassword.isEmpty else {
            errorText = "请输入新密码"
            return
        }
        guard PasswordPolicy.isValid(newPassword) else {
            errorText = PasswordPolicy.ruleDescription
            return
        }
        guard !confirmPassword.isEmpty else {
            errorText = "请再次输入新密码"
            return
        }
        guard newPassword == confirmPassword else {
            errorText = "两次输入的密码不一致"
            return
        }

        isLoading = true
        errorText = nil
        do {
            let flag = try await MallAPI.checkUpdatePasswordCode(mobile: mobile, code: code)
            try await MallAPI.resetPassword(
                mobile: mobile,
                newPassword: newPassword,
                smsFlag: flag
            )
            isLoading = false
            session.signOut()
            dismiss()
        } catch {
            isLoading = false
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}

private enum ResetMobile {
    static func masked(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("*"), trimmed.count == 11 else {
            return trimmed
        }
        return trimmed.prefix(3) + "****" + trimmed.suffix(4)
    }

    static func isValid(_ value: String) -> Bool {
        value.range(of: "^1\\d{10}$", options: .regularExpression) != nil
            || value.range(of: "^1\\d{2}\\*{4}\\d{4}$", options: .regularExpression) != nil
    }
}
