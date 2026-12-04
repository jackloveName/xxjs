import SwiftUI

struct PaymentView: View {
    let orderIds: String
    let amount: Double
    var onPaymentResult: (Bool) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var state: PayState = .idle
    @State private var message: String?
    @State private var pollTask: Task<Void, Never>?
    @State private var reportedResult = false

    enum PayState {
        case idle
        case paying
        case waiting
        case success
        case failed
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    amountCard
                    methodCard

                    if let message {
                        Text(message)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }

                    Text("支付由支付宝完成，\(AppBrand.name)不保存你的支付账户信息。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                        .padding(.top, 4)
                }
                .padding(16)
            }
            .background(Theme.canvas)
            .navigationTitle(state == .success ? "支付结果" : "收银台")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") {
                        reportResult(state == .success)
                        dismiss()
                    }
                        .foregroundStyle(Theme.ink2)
                }
            }
            .safeAreaInset(edge: .bottom) {
                payBar
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active, state == .waiting {
                    Task { await checkStatus() }
                }
            }
            .onDisappear {
                pollTask?.cancel()
                reportResult(state == .success)
            }
            .overlay {
                if state == .success {
                    paymentSuccessPage
                        .background(Theme.canvas)
                }
            }
        }
    }

    private var paymentSuccessPage: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                Circle()
                    .fill(Color(red: 0.20, green: 0.70, blue: 0.35).opacity(0.12))
                Image(systemName: "checkmark")
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(Color(red: 0.20, green: 0.70, blue: 0.35))
            }
            .frame(width: 82, height: 82)

            Text("支付成功")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("¥" + String(format: "%.2f", amount))
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text("订单号 \(orderIds)")
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink3)

            Spacer()

            Button {
                reportResult(true)
                dismiss()
            } label: {
                Text("查看订单")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Theme.accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private var amountCard: some View {
        VStack(spacing: 8) {
            Text("支付金额")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.ink3)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("¥").font(.system(size: 18, weight: .semibold))
                Text(String(format: "%.2f", amount))
                    .font(.system(size: 36, weight: .semibold))
            }
            .foregroundStyle(Theme.ink)
            Text("订单号 \(orderIds)")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.ink3)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var methodCard: some View {
        HStack(spacing: 12) {
            Image("AlipayLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 30, height: 30)
            Text("支付宝")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.ink)
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 19))
                .foregroundStyle(Theme.accent)
        }
        .padding(.horizontal, 16)
        .frame(height: 60)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color(red: 22 / 255, green: 119 / 255, blue: 1).opacity(0.18), lineWidth: 1)
        }
    }

    private var payBar: some View {
        VStack(spacing: 8) {
            switch state {
            case .waiting:
                HStack(spacing: 8) {
                    ProgressView()
                    Text("等待支付宝返回结果…")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.ink2)
                }
            case .success:
                Text("支付成功")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(red: 0.20, green: 0.70, blue: 0.35))
            case .failed:
                Text("未确认到支付结果，可稍后在订单里重新支付")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.ink2)
                    .multilineTextAlignment(.center)
            case .idle, .paying:
                EmptyView()
            }

            Button {
                Task { await pay() }
            } label: {
                HStack(spacing: 8) {
                    if state == .paying { ProgressView().tint(.white) }
                    Text(state == .success ? "完成" : "确认支付 ¥" + String(format: "%.2f", amount))
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(state == .success ? Color(red: 0.20, green: 0.70, blue: 0.35) : Theme.accent)
                .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())
            .disabled(state == .paying || state == .waiting)
            .opacity(state == .paying || state == .waiting ? 0.75 : 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.regularMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }

    private func pay() async {
        if state == .success {
            reportResult(true)
            dismiss()
            return
        }
        state = .paying
        message = nil
        do {
            let ids = orderIds
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            let orderInfo = try await MallAPI.payOrder(orderIds: ids)
            guard !orderInfo.isEmpty else {
                state = .failed
                message = "支付参数为空，请确认后端支付宝配置"
                return
            }
            AlipayLauncher.open(orderInfo: orderInfo) { opened in
                Task { @MainActor in
                    if opened {
                        state = .waiting
                        startPolling()
                    } else {
                        state = .failed
                        message = "未能拉起支付宝，请确认已安装"
                    }
                }
            }
        } catch {
            state = .failed
            message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task {
            for _ in 0..<15 {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled { return }
                if await checkStatus() { return }
            }
            await MainActor.run {
                if state == .waiting { state = .failed }
            }
        }
    }

    @discardableResult
    private func checkStatus() async -> Bool {
        guard let paid = try? await MallAPI.isPaid(orderIds: orderIds) else { return false }
        if paid {
            await MainActor.run {
                state = .success
                reportResult(true)
            }
            pollTask?.cancel()
            return true
        }
        return false
    }

    private func reportResult(_ success: Bool) {
        guard !reportedResult else { return }
        reportedResult = true
        onPaymentResult(success)
    }
}
