import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss

    enum Mode {
        case code
        case password
    }

    private enum Field: Hashable {
        case mobile
        case code
        case password
    }

    @State private var mode: Mode = .code
    @State private var mobile = ""
    @State private var code = ""
    @State private var password = ""
    @State private var countdown = 0
    @State private var countdownTask: Task<Void, Never>?
    @State private var isLoading = false
    @State private var isSending = false
    @State private var errorText: String?
    @State private var hintText: String?
    @State private var hasAcceptedAgreements = false
    @State private var showsPassword = false
    @FocusState private var focusedField: Field?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                brandHeader

                introBlock
                    .padding(.top, 38)

                modeSwitch
                    .padding(.top, 28)
                    .padding(.bottom, 20)

                loginCard

                feedback

                agreementRow
                    .padding(.top, 18)

                loginButton
                    .padding(.top, 18)

                browseButton
                    .padding(.top, 8)

                Text("认真选择，安心生活")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.ink3)
                    .tracking(0.5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.canvas)
        .navigationTitle("登录")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .interactiveDismissDisabled()
        .background(NavigationPopGestureDisabler())
        .onChange(of: mobile) { _, value in
            let digits = String(
                value.filter { $0.isASCII && $0.isNumber }.prefix(11)
            )
            if digits != value {
                mobile = digits
            }
        }
        .onChange(of: code) { _, value in
            let digits = String(
                value.filter { $0.isASCII && $0.isNumber }.prefix(6)
            )
            if digits != value {
                code = digits
            }
        }
        .onDisappear { countdownTask?.cancel() }
    }

    private var brandHeader: some View {
        HStack(spacing: 9) {
            Image("BrandLogo")
                .resizable()
                .scaledToFill()
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .frame(width: 30, height: 30)

            Text(AppBrand.name)
                .font(.system(size: 14, weight: .medium, design: .serif))
                .tracking(1.4)
                .foregroundStyle(Theme.ink)
        }
    }

    private var introBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("欢迎回来")
                    .font(.system(size: 34, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.ink)
                Circle()
                    .fill(Theme.brand)
                    .frame(width: 7, height: 7)
                    .offset(y: -3)
            }

            Text("把值得的好物带进日常，也把生活过成自己喜欢的样子。")
                .font(.system(size: 13))
                .foregroundStyle(Theme.ink2)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var loginCard: some View {
        VStack(spacing: 0) {
            fields
        }
        .padding(.horizontal, 16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Color.black.opacity(0.07), radius: 18, y: 8)
    }

    @ViewBuilder
    private var feedback: some View {
        VStack(spacing: 8) {
            if let errorText {
                Label(errorText, systemImage: "exclamationmark.circle.fill")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.accent.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if let hintText {
                Label(hintText, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color(red: 0.16, green: 0.55, blue: 0.33))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.green.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(.top, errorText == nil && hintText == nil ? 0 : 10)
    }

    private var loginButton: some View {
        Button {
            Task { await submit() }
        } label: {
            HStack(spacing: 9) {
                if isLoading {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 17))
                }
                Text(isLoading ? "正在登录…" : "登录")
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                LinearGradient(
                    colors: hasAcceptedAgreements
                        ? [Theme.brand, Theme.accent]
                        : [Theme.ink3.opacity(0.75), Theme.ink3],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(Capsule())
            .shadow(
                color: hasAcceptedAgreements ? Theme.accent.opacity(0.18) : .clear,
                radius: 12,
                y: 6
            )
        }
        .buttonStyle(AppPressableButtonStyle())
        .opacity(isLoading ? 0.72 : 1)
        .disabled(isLoading)
    }

    private var modeSwitch: some View {
        HStack(spacing: 28) {
            modeButton("验证码登录", .code)
            modeButton("密码登录", .password)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var browseButton: some View {
        Button {
            router.returnHome(resetNavigation: true)
            dismiss()
        } label: {
            HStack(spacing: 5) {
                Text("先逛逛，稍后登录")
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(Theme.ink2)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(AppPressableButtonStyle())
        .accessibilityHint("不登录，直接浏览首页商品")
    }

    private func modeButton(_ title: String, _ value: Mode) -> some View {
        Button {
            guard mode != value else { return }
            focusedField = nil
            mode = value
            errorText = nil
        } label: {
            Text(title)
                .font(.system(size: 15, weight: mode == value ? .semibold : .medium))
                .foregroundStyle(mode == value ? Theme.accent : Theme.ink3)
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) {
                    Capsule()
                        .fill(Theme.accent)
                        .frame(height: 2.5)
                        .opacity(mode == value ? 1 : 0)
                }
        }
        .buttonStyle(AppPressableButtonStyle())
        .animation(.easeInOut(duration: 0.18), value: mode)
    }

    private var fields: some View {
        VStack(spacing: 0) {
            if mode == .code {
                inputField(
                    icon: "iphone",
                    placeholder: "请输入手机号",
                    text: $mobile,
                    keyboard: .numberPad,
                    field: .mobile
                )

                fieldDivider(active: focusedField == .code)
                codeField
            } else {
                inputField(
                    icon: "iphone",
                    placeholder: "请输入手机号",
                    text: $mobile,
                    keyboard: .numberPad,
                    field: .mobile
                )
                fieldDivider(active: focusedField == .password)
                passwordField
            }
        }
    }

    private var codeField: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.fill")
                .font(.system(size: 17))
                .foregroundStyle(focusedField == .code ? Theme.accent : Theme.ink3)
                .frame(width: 24)

            TextField("6 位验证码", text: $code)
                .font(.system(size: 15.5))
                .tracking(2)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .focused($focusedField, equals: .code)
                .onSubmit { focusedField = nil }

            Button(countdown > 0 ? "\(countdown) 秒" : "获取验证码") {
                Task { await sendCode() }
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(countdown > 0 ? Theme.ink3 : Theme.accent)
            .disabled(countdown > 0 || isSending)
        }
        .padding(.horizontal, 14)
        .frame(height: 58)
        .overlay(alignment: .bottom) {
            activeFieldLine(field: .code)
        }
    }

    private var passwordField: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.system(size: 16))
                .foregroundStyle(focusedField == .password ? Theme.accent : Theme.ink3)
                .frame(width: 24)

            Group {
                if showsPassword {
                    TextField("请输入密码", text: $password)
                } else {
                    SecureField("请输入密码", text: $password)
                }
            }
            .font(.system(size: 15))
            .textContentType(.password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .focused($focusedField, equals: .password)
            .onSubmit { focusedField = nil }

            Button {
                let shouldKeepFocus = focusedField == .password
                showsPassword.toggle()
                if shouldKeepFocus {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(50))
                        focusedField = .password
                    }
                }
            } label: {
                Image(systemName: showsPassword ? "eye.slash.fill" : "eye.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.ink3)
            }
            .buttonStyle(AppPressableButtonStyle())
            .accessibilityLabel(showsPassword ? "隐藏密码" : "显示密码")
        }
        .padding(.horizontal, 14)
        .frame(height: 58)
        .overlay(alignment: .bottom) {
            activeFieldLine(field: .password)
        }
    }

    private func inputField(
        icon: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default,
        field: Field
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(focusedField == field ? Theme.accent : Theme.ink3)
                .frame(width: 24)

            TextField(placeholder, text: text)
                .font(.system(size: 15))
                .keyboardType(keyboard)
                .textContentType(.telephoneNumber)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .focused($focusedField, equals: field)
                .onSubmit {
                    focusedField = mode == .code ? .code : .password
                }
        }
        .padding(.horizontal, 14)
        .frame(height: 58)
        .overlay(alignment: .bottom) {
            activeFieldLine(field: field)
        }
    }

    private func fieldDivider(active: Bool) -> some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: 1)
            .overlay(alignment: .leading) {
                LinearGradient(
                    colors: [Theme.accent, Theme.brand],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 1.5)
                .opacity(active ? 1 : 0)
            }
    }

    private func activeFieldLine(field: Field) -> some View {
        LinearGradient(
            colors: [Theme.accent, Theme.brand],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(height: 1.5)
        .opacity(focusedField == field ? 1 : 0)
    }

    private var agreementRow: some View {
        HStack(alignment: .top, spacing: 8) {
            Button {
                hasAcceptedAgreements.toggle()
                if hasAcceptedAgreements { errorText = nil }
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(hasAcceptedAgreements ? Theme.accent : Color.clear)
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(hasAcceptedAgreements ? Theme.accent : Theme.ink3, lineWidth: 1.4)
                    if hasAcceptedAgreements {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 24, height: 24)
                .appTouchTarget()
            }
            .buttonStyle(AppPressableButtonStyle())
            .accessibilityLabel(hasAcceptedAgreements ? "已同意协议" : "未同意协议")

            VStack(alignment: .leading, spacing: 4) {
                Text("登录前请阅读并同意")
                    .foregroundStyle(Theme.ink2)
                HStack(spacing: 2) {
                    LegalDocumentLink(document: .registration) {
                        Text("《用户注册协议》")
                            .foregroundStyle(Theme.accent)
                    }
                    Text("和")
                        .foregroundStyle(Theme.ink2)
                    LegalDocumentLink(document: .privacy) {
                        Text("《隐私政策》")
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .font(.system(size: 12))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sendCode() async {
        guard hasAcceptedAgreements else {
            errorText = "请先阅读并勾选用户注册协议和隐私政策"
            return
        }
        guard mobile.range(of: "^1\\d{10}$", options: .regularExpression) != nil else {
            errorText = "请输入正确的手机号"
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
        guard hasAcceptedAgreements else {
            errorText = "请先阅读并勾选用户注册协议和隐私政策"
            return
        }
        isLoading = true
        errorText = nil
        do {
            let result: LoginResult
            if mode == .code {
                guard mobile.range(of: "^1\\d{10}$", options: .regularExpression) != nil else {
                    isLoading = false
                    errorText = "请输入正确的手机号"
                    return
                }
                guard code.count == 6 else {
                    isLoading = false
                    errorText = "请输入 6 位验证码"
                    return
                }
                result = try await MallAPI.loginWithCode(mobile: mobile, code: code)
            } else {
                guard mobile.range(of: "^1\\d{10}$", options: .regularExpression) != nil else {
                    isLoading = false
                    errorText = "请输入正确的手机号"
                    return
                }
                guard !password.isEmpty else {
                    isLoading = false
                    errorText = "请输入密码"
                    return
                }
                result = try await MallAPI.login(userName: mobile, password: password)
            }

            guard let token = result.resolvedToken, !token.isEmpty else {
                isLoading = false
                errorText = "登录失败：未返回 token"
                return
            }
            APIConfig.token = token
            let profile = try? await MallAPI.userInfo()
            session.signIn(token: token, profile: profile)
            isLoading = false
            router.returnHome(resetNavigation: true)
            dismiss()
        } catch {
            isLoading = false
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
