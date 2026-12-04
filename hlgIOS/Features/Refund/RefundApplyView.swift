import SwiftUI

struct RefundApplyView: View {
    let orderId: Int
    let item: OrderDetailItem
    let defaultMobile: String

    @Environment(\.dismiss) private var dismiss

    @State private var applyType = 1
    @State private var received = false
    @State private var amount: String
    @State private var count: Int
    @State private var reason = 1
    @State private var description = ""
    @State private var mobile: String
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    private let reasons: [(Int, String)] = [
        (1, "不想要了"),
        (2, "商品质量问题"),
        (3, "商品与描述不符"),
        (4, "包装破损"),
        (5, "发错货"),
        (6, "其他")
    ]

    init(orderId: Int, item: OrderDetailItem, defaultMobile: String) {
        self.orderId = orderId
        self.item = item
        self.defaultMobile = defaultMobile
        let count = max(item.count ?? 1, 1)
        let total = item.priceYuan * Double(count)
        _amount = State(initialValue: String(format: "%.2f", total))
        _count = State(initialValue: count)
        _mobile = State(initialValue: defaultMobile)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    itemCard

                    VStack(spacing: 0) {
                        segmentRow
                        divider
                        toggleRow
                        divider
                        amountRow
                        divider
                        reasonRow
                        divider
                        mobileRow
                    }
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("退款说明")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.ink2)
                        TextField("请描述遇到的问题", text: $description, axis: .vertical)
                            .font(.system(size: 14))
                            .lineLimit(3...5)
                    }
                    .padding(14)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(16)
            }
            .background(Theme.canvas)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("申请售后")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(Theme.ink2)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await submit() }
                    } label: {
                        if isSubmitting { ProgressView() } else { Text("提交") }
                    }
                    .foregroundStyle(Theme.accent)
                    .disabled(isSubmitting)
                }
            }
        }
    }

    private var itemCard: some View {
        HStack(spacing: 12) {
            Color(white: 0.96)
                .frame(width: 62, height: 62)
                .overlay { RemoteImage(path: item.pic) }
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(item.spuName ?? "商品")
                    .font(.system(size: 13.5))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                Text(item.specText + " × \(item.count ?? 0)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.ink3)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var divider: some View {
        Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 14)
    }

    private var segmentRow: some View {
        HStack(spacing: 8) {
            Text("售后类型")
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink2)
                .frame(width: 78, alignment: .leading)
            ForEach([(1, "仅退款"), (2, "退货退款")], id: \.0) { option in
                Button {
                    applyType = option.0
                } label: {
                    Text(option.1)
                        .font(.system(size: 13.5, weight: applyType == option.0 ? .medium : .regular))
                        .foregroundStyle(applyType == option.0 ? Theme.accent : Theme.ink2)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(applyType == option.0 ? Theme.accent.opacity(0.10) : Color(white: 0.96))
                        .clipShape(Capsule())
                }
                .buttonStyle(AppPressableButtonStyle())
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .frame(height: 56)
    }

    private var toggleRow: some View {
        Toggle(isOn: $received) {
            Text("是否已收到货")
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink)
        }
        .tint(Theme.accent)
        .padding(.horizontal, 14)
        .frame(height: 52)
    }

    private var amountRow: some View {
        HStack {
            Text("退款金额")
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink2)
            Spacer()
            TextField("0.00", text: $amount)
                .font(.system(size: 15, weight: .medium))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 120)
            Text("元").font(.system(size: 13)).foregroundStyle(Theme.ink3)
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
    }

    private var reasonRow: some View {
        HStack {
            Text("退款原因")
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink2)
            Spacer()
            Menu {
                ForEach(reasons, id: \.0) { option in
                    Button(option.1) { reason = option.0 }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(reasons.first { $0.0 == reason }?.1 ?? "请选择")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.ink)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.ink3)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
    }

    private var mobileRow: some View {
        HStack {
            Text("联系电话")
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink2)
            Spacer()
            TextField("手机号", text: $mobile)
                .font(.system(size: 14))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 150)
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
    }

    private func submit() async {
        guard let orderItemId = item.orderItemId else {
            errorMessage = "商品信息缺失"
            return
        }
        guard let value = Double(amount), value > 0 else {
            errorMessage = "请输入退款金额"
            return
        }
        guard !description.trimmingCharacters(in: .whitespaces).isEmpty else {
            errorMessage = "请填写退款说明"
            return
        }
        guard mobile.range(of: "^1\\d{10}$", options: .regularExpression) != nil else {
            errorMessage = "手机号格式不正确"
            return
        }

        isSubmitting = true
        errorMessage = nil
        do {
            try await MallAPI.applyRefund(
                orderId: orderId,
                orderItemId: orderItemId,
                amount: value,
                count: count,
                reason: reason,
                description: description,
                mobile: mobile,
                received: received,
                applyType: applyType,
                refundType: 2
            )
            isSubmitting = false
            dismiss()
        } catch {
            isSubmitting = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
