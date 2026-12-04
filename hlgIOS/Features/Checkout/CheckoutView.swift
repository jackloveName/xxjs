import SwiftUI

struct CheckoutView: View {
    @EnvironmentObject private var cart: CartStore
    @EnvironmentObject private var session: SessionStore

    @State private var remarks = ""
    @State private var isSubmitting = false
    @State private var errorText: String?
    @State private var orderIds: String?
    @State private var showsPayment = false
    @State private var paymentSucceeded = false
    @State private var showsOrderList = false
    @State private var amount: Double = 0
    @State private var addresses: [Address] = []
    @State private var selectedAddress: Address?
    @State private var showsAddressPicker = false
    @State private var showsAddressEditor = false
    @State private var addressIDsBeforeAdd: Set<Int> = []

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                addressCard
                itemsCard
                remarksCard

                if let errorText {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.accent)
                            .padding(.top, 1)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("订单提交失败")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            Text(errorText)
                                .font(.system(size: 12.5))
                                .foregroundStyle(Theme.ink2)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(14)
                    .background(Theme.accent.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Text("提交后生成订单，可在收银台用支付宝完成支付。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
            }
            .padding(16)
        }
        .background(Theme.canvas)
        .navigationTitle("确认订单")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom) { submitBar }
        .task { await loadAddresses() }
        .navigationDestination(isPresented: $showsAddressPicker) {
            addressPicker
        }
        .sheet(isPresented: $showsPayment, onDismiss: {
            guard orderIds != nil else { return }
            orderIds = nil
            showsOrderList = true
        }) {
            PaymentView(
                orderIds: orderIds ?? "",
                amount: amount,
                onPaymentResult: { paymentSucceeded = $0 }
            )
        }
        .navigationDestination(isPresented: $showsOrderList) {
            OrdersView(startsUnpaid: !paymentSucceeded)
                .environmentObject(session)
        }
    }

    private var addressCard: some View {
        Button {
            showsAddressPicker = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 4) {
                    if let address = selectedAddress {
                        HStack(spacing: 8) {
                            Text(address.consignee ?? "-")
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Text(address.mobile ?? "")
                                .font(.system(size: 12.5))
                                .foregroundStyle(Theme.ink2)
                        }
                        Text(address.fullAddress)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.ink3)
                            .lineLimit(2)
                    } else {
                        Text("请选择收货地址")
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Text("点击选择或新增收货地址")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.ink3)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(white: 0.8))
            }
            .padding(14)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(AppPressableButtonStyle())
    }

    private var addressPicker: some View {
        List {
                if addresses.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 30, weight: .light))
                            .foregroundStyle(Theme.accent)
                        Text("还没有收货地址")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Text("在这里添加地址后会直接用于当前订单。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.ink3)
                            .multilineTextAlignment(.center)
                        Button("新增收货地址") {
                            beginAddingAddress()
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .frame(height: 44)
                        .background(Theme.accent)
                        .clipShape(Capsule())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
                    .listRowSeparator(.hidden)
                } else {
                    ForEach(addresses) { address in
                        Button {
                            selectedAddress = address
                            showsAddressPicker = false
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) {
                                        Text(address.consignee ?? "-")
                                            .font(.system(size: 15, weight: .medium))
                                        Text(address.mobile ?? "")
                                            .font(.system(size: 12.5))
                                            .foregroundStyle(Theme.ink2)
                                        if address.isDefaultValue {
                                            Text("默认")
                                                .font(.system(size: 10))
                                                .foregroundStyle(Theme.accent)
                                                .padding(.horizontal, 5)
                                                .background(Theme.accent.opacity(0.10))
                                                .clipShape(RoundedRectangle(cornerRadius: 3))
                                        }
                                    }
                                    Text(address.fullAddress)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(Theme.ink3)
                                        .lineLimit(2)
                                }
                                Spacer()
                                if selectedAddress?.id == address.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Theme.accent)
                                }
                            }
                        }
                        .buttonStyle(AppPressableButtonStyle())
                    }
                }
        }
        .navigationTitle("选择收货地址")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("新增地址") {
                    beginAddingAddress()
                }
                .foregroundStyle(Theme.accent)
            }
        }
        .navigationDestination(isPresented: $showsAddressEditor) {
            AddressEditView(address: nil)
                .environmentObject(session)
        }
        .onChange(of: showsAddressEditor) {
            if !showsAddressEditor {
                Task { await selectNewAddressAfterAdding() }
            }
        }
    }

    private var itemsCard: some View {
        VStack(spacing: 0) {
            ForEach(cart.selectedProducts) { product in
                HStack(spacing: 12) {
                    Color(white: 0.96)
                        .frame(width: 56, height: 56)
                        .overlay { RemoteImage(path: product.imgUrl) }
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(product.spuName ?? "商品")
                            .font(.system(size: 13.5))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        Text(product.specText + " × \(product.countValue)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.ink3)
                    }
                    Spacer()
                    if AppConfig.showsPrice {
                        Text("¥" + String(format: "%.2f", product.lineTotal))
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(Theme.ink)
                    }
                }
                .padding(.vertical, 8)

                if product.id != cart.selectedProducts.last?.id {
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var remarksCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("订单备注")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.ink2)
            TextField("选填，可备注收货时间等", text: $remarks, axis: .vertical)
                .font(.system(size: 14))
                .lineLimit(2...4)
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var submitBar: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("共 \(cart.selectedCount) 件")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.ink3)
                Text("¥" + String(format: "%.2f", cart.selectedTotal))
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            Spacer()
            Button {
                Task { await submit() }
            } label: {
                HStack(spacing: 8) {
                    if isSubmitting { ProgressView().tint(.white) }
                    Text("提交订单")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 30)
                .frame(height: 46)
                .background(Theme.accent)
                .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())
            .disabled(isSubmitting || cart.selectedProducts.isEmpty)
            .opacity(isSubmitting || cart.selectedProducts.isEmpty ? 0.7 : 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.regularMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }

    private func submit() async {
        guard !cart.selectedProducts.isEmpty else { return }
        guard let address = selectedAddress else {
            errorText = "请先选择收货地址"
            return
        }
        isSubmitting = true
        errorText = nil
        let total = cart.selectedTotal
        do {
            let initialDeliveries = cart.selectedDeliveryOptions
            guard !initialDeliveries.isEmpty else {
                throw APIError.decoding("未找到可结算的门店")
            }
            if initialDeliveries.contains(where: { $0.dvyType == 4 }),
               address.coordinate == nil {
                throw APIError.decoding("同城配送地址缺少定位，请重新在地图上选择地址")
            }
            try await validateSelectedStock()
            let confirmation = try await MallAPI.orderConfirm(
                address: address,
                deliveries: initialDeliveries
            )
            let deliveries = resolvedDeliveries(
                confirmed: confirmation.dvyTypes,
                fallback: initialDeliveries
            )
            let ids = try await cart.submitOrder(
                remarks: remarks,
                deliveries: deliveries,
                pickupContact: (address.consignee, address.mobile)
            )
            guard !ids.isEmpty else {
                isSubmitting = false
                errorText = "下单失败：未返回订单号"
                return
            }
            amount = total
            orderIds = ids.joined(separator: ",")
            if let confirmedTotal = confirmation.actualTotal?.value, confirmedTotal > 0 {
                amount = confirmedTotal / 100
            }
            paymentSucceeded = false
            await cart.load()
            isSubmitting = false
            showsPayment = true
        } catch {
            isSubmitting = false
            if let requestError = error as? APIRequestError {
                errorText = requestError.displayMessage
            } else {
                errorText = (error as? LocalizedError)?.errorDescription
                    ?? error.localizedDescription
            }
        }
    }

    private func validateSelectedStock() async throws {
        for product in cart.selectedProducts {
            guard let spuId = product.spuId,
                  let skuId = product.skuId else {
                throw APIError.decoding("购物车商品规格信息不完整")
            }
            let delivery = cart.deliveryOption(for: product)
            let deliveryType = delivery?.dvyType ?? 1
            let stationId = deliveryType == 2 || deliveryType == 4
                ? (delivery?.stationId ?? 0)
                : 0
            let skuList = try await MallAPI.skuList(
                spuId: spuId,
                stationId: stationId,
                deliveryType: deliveryType
            )
            guard let sku = skuList.first(where: { $0.skuId == skuId }) else {
                throw APIError.decoding("商品规格已失效，请重新加入购物车")
            }
            let stock = sku.availableStock()
            guard sku.isAvailable(), stock >= product.countValue else {
                throw APIError.decoding(
                    "「\(product.spuName ?? "商品")」库存不足，当前仅剩 \(max(stock, 0)) 件"
                )
            }
        }
    }

    private func resolvedDeliveries(
        confirmed: [OrderDeliveryType]?,
        fallback: [OrderDeliveryType]
    ) -> [OrderDeliveryType] {
        guard let confirmed, !confirmed.isEmpty else { return fallback }
        return confirmed.map { item in
            let original = fallback.first {
                $0.shopId == item.shopId
                    && ($0.stationId ?? 0) == (item.stationId ?? $0.stationId ?? 0)
            }
                ?? fallback.first {
                    $0.shopId == item.shopId
            }
            return OrderDeliveryType(
                shopId: item.shopId ?? original?.shopId ?? 0,
                stationId: item.stationId ?? original?.stationId ?? 0,
                dvyType: item.dvyType ?? original?.dvyType ?? 1
            )
        }
    }

    private func loadAddresses() async {
        guard APIConfig.token?.isEmpty == false else { return }
        do {
            addresses = try await MallAPI.addresses()
            addresses.sort { ($0.isDefaultValue ? 0 : 1) < ($1.isDefaultValue ? 0 : 1) }
            if selectedAddress == nil {
                selectedAddress = addresses.first(where: \.isDefaultValue) ?? addresses.first
            }
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func beginAddingAddress() {
        addressIDsBeforeAdd = Set(addresses.compactMap(\.addrId))
        showsAddressEditor = true
    }

    private func selectNewAddressAfterAdding() async {
        let previousIDs = addressIDsBeforeAdd
        await loadAddresses()
        let newAddress = addresses.first { address in
            guard let id = address.addrId else { return false }
            return !previousIDs.contains(id)
        }
        if let newAddress {
            selectedAddress = newAddress
            showsAddressPicker = false
        }
        addressIDsBeforeAdd = []
    }
}
