import SwiftUI

enum SkuPickerMode: String, Identifiable {
    case cart
    case buyNow

    var id: String { rawValue }
}

struct SkuSelectorSheet: View {
    let detail: ProductDetail
    let mode: SkuPickerMode
    /// (spuId, skuId, quantity)
    var onConfirm: (Int, Int, Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedSkuId: Int?
    @State private var quantity = 1

    private var skus: [Sku] { detail.skus ?? [] }

    private var selectedSku: Sku? {
        if let selectedSkuId {
            return skus.first { $0.skuId == selectedSkuId }
        }
        return skus.first(where: isAvailable) ?? skus.first
    }

    private var currentPrice: Double {
        selectedSku?.priceYuan ?? detail.priceYuan ?? 0
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(Theme.line).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !skus.isEmpty {
                        sectionTitle("选择规格")
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 100), spacing: 9)],
                            alignment: .leading,
                            spacing: 9
                        ) {
                            ForEach(skus) { sku in
                                let selected = sku.skuId == selectedSku?.skuId
                                Button {
                                    selectedSkuId = sku.skuId
                                    quantity = min(quantity, max(availableStock(for: sku), 1))
                                } label: {
                                    VStack(spacing: 3) {
                                        Text(sku.skuName?.isEmpty == false ? sku.skuName! : "默认规格")
                                            .font(.system(size: 13.5, weight: selected ? .semibold : .regular))
                                            .lineLimit(1)
                                        if let price = sku.priceYuan {
                                            Text("¥" + String(format: "%.2f", price))
                                                .font(.system(size: 11))
                                                .opacity(0.75)
                                        }
                                    }
                                    .foregroundStyle(selected ? Theme.accent : Theme.ink2)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(selected ? Theme.accent.opacity(0.08) : Color(white: 0.97))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(selected ? Theme.accent : Color.clear, lineWidth: 1.4)
                                    )
                                    .overlay(alignment: .topTrailing) {
                                        if !isAvailable(sku) {
                                            Text("缺货")
                                                .font(.system(size: 9, weight: .medium))
                                                .foregroundStyle(Theme.ink3)
                                                .padding(.horizontal, 5)
                                                .frame(height: 18)
                                                .background(Color.white.opacity(0.92))
                                                .clipShape(Capsule())
                                                .padding(5)
                                        }
                                    }
                                }
                                .buttonStyle(AppPressableButtonStyle())
                                .disabled(!isAvailable(sku))
                            }
                        }
                    }

                    sectionTitle("数量")
                    HStack {
                        Text(stockText)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.ink3)
                        Spacer()
                        stepper
                    }
                }
                .padding(20)
            }

            Button {
                confirm()
            } label: {
                Text(mode == .cart ? "加入购物车" : "立即购买")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Theme.accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())
            .disabled(!canConfirm)
            .opacity(canConfirm ? 1 : 0.5)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .background(Color.white)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            Color(white: 0.96)
                .frame(width: 82, height: 82)
                .overlay {
                    RemoteImage(path: selectedSku?.mainImgUrl ?? detail.mainImgUrl)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                Text("¥" + String(format: "%.2f", currentPrice))
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                Text(selectedSku?.skuName ?? detail.spuName)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(2)
                if let sku = selectedSku, !sku.propertyPairs.isEmpty {
                    Text(sku.propertyPairs.map { "\($0.0)：\($0.1)" }.joined(separator: " · "))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.ink3)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 44, height: 44)
                    .background(Color(white: 0.95))
                    .clipShape(Circle())
            }
            .buttonStyle(AppPressableButtonStyle())
        }
        .padding(20)
    }

    private var stepper: some View {
        HStack(spacing: 0) {
            stepButton("minus") {
                quantity = max(1, quantity - 1)
            }
            Text("\(quantity)")
                .font(.system(size: 15, weight: .medium))
                .frame(width: 44)
            stepButton("plus") {
                let limit = max(selectedSku.map(availableStock) ?? 1, 1)
                quantity = min(limit, quantity + 1)
            }
        }
        .frame(height: 44)
        .background(Color(white: 0.96))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func stepButton(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(AppPressableButtonStyle())
    }

    private var stockText: String {
        guard let sku = selectedSku else { return "请选择规格" }
        if !isAvailable(sku) { return "该规格暂时缺货" }
        let stock = availableStock(for: sku)
        if stock > 0 { return "库存 \(stock) 件" }
        return "有货"
    }

    private var canConfirm: Bool {
        selectedSku.map(isAvailable) == true
    }

    private func availableStock(for sku: Sku) -> Int {
        sku.availableStock(supplierDeliveryType: detail.supplierDeliveryType)
    }

    private func isAvailable(_ sku: Sku) -> Bool {
        sku.isAvailable(supplierDeliveryType: detail.supplierDeliveryType)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.ink2)
    }

    private func confirm() {
        guard let sku = selectedSku, isAvailable(sku) else { return }
        onConfirm(detail.spuId, sku.skuId, quantity)
        dismiss()
    }
}
