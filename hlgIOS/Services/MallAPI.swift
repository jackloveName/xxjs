import Foundation

enum MallAPI {
    /// 一级分类
    static func categories(shopId: Int = 0, parentId: Int = 0) async throws -> [Category] {
        try await APIClient.shared.get(
            "/mall_product/ua/category/category_list",
            query: ["shopId": "\(shopId)", "parentId": "\(parentId)"]
        )
    }

    /// 分类下的商品分页
    static func search(
        page: Int,
        pageSize: Int = 10,
        primaryCategoryId: Int,
        needActivity: Int = 1,
        sort: Int = 1,
        appDisplay: Int = 1,
        keyword: String? = nil
    ) async throws -> SearchPageData {
        var query = [
            "pageNum": "\(page)",
            "pageSize": "\(pageSize)",
            "needActivity": "\(needActivity)",
            "primaryCategoryId": "\(primaryCategoryId)",
            "sort": "\(sort)",
            "appDisplay": "\(appDisplay)"
        ]
        if let keyword, !keyword.isEmpty {
            query["keyword"] = keyword
        }
        return try await APIClient.shared.get(
            "/mall_search/ua/search/page",
            query: query
        )
    }

    /// 商品详情
    static func productDetail(
        spuId: Int,
        userId: String = "",
        areaId: String = "",
        stationId: String = ""
    ) async throws -> ProductDetail {
        try await APIClient.shared.get(
            "/mall_product/ma/spu/prod_info",
            query: [
                "spuId": "\(spuId)",
                "userId": userId,
                "areaId": areaId,
                "stationId": stationId
            ]
        )
    }

    /// 当前配送方式/门店下的 SKU 实时库存。
    static func skuList(
        spuId: Int,
        stationId: Int = 0,
        deliveryType: Int = 1
    ) async throws -> [Sku] {
        var query = [
            "spuId": "\(spuId)",
            "deliveryType": "\(deliveryType)"
        ]
        // 普通快递商品原项目不传 stationId；传 0 会触发部分后端数据异常。
        if stationId > 0 {
            query["stationId"] = "\(stationId)"
        }
        let result: [Sku] = try await APIClient.shared.get(
            "/mall_product/ma/spu/sku_list",
            query: query
        )
        return result
    }

    // MARK: - 账号

    static func login(userName: String, password: String) async throws -> LoginResult {
        guard let encrypted = AES.loginPassword(password) else {
            throw APIError.decoding("密码加密失败")
        }
        return try await APIClient.shared.post("/mall_auth/ua/login", body: [
            "sysType": 0,
            "socialType": 6,
            "tempUid": "",
            "userName": userName,
            "appBrand": AppBrand.loginParameter,
            "osName": "iOS",
            "loginStatus": 2,
            "passWord": encrypted,
        ])
    }

    /// 免滑块发送登录验证码（jianzhirj 同款接口）
    static func sendLoginCode(mobile: String) async throws {
        try await APIClient.shared.sendVoid(
            path: "/mall_biz/ua/sms/verification_code/login_wtocode",
            method: "PUT",
            body: ["mobile": mobile]
        )
    }

    static func loginWithCode(mobile: String, code: String) async throws -> LoginResult {
        try await APIClient.shared.post("/mall_auth/ua/login_with_code", body: [
            "sysType": 0,
            "socialType": 6,
            "tempUid": "",
            "userName": mobile,
            "appBrand": AppBrand.loginParameter,
            "osName": "iOS",
            "loginStatus": 1,
            "mobile": mobile,
            "validCode": code
        ])
    }

    /// 校验改密验证码，返回后续重置密码需要的标识
    static func checkUpdatePasswordCode(mobile: String, code: String) async throws -> String {
        try await APIClient.shared.put(
            "/mall_biz/ua/sms/verification_code/check_update_pwd",
            body: ["mobile": mobile, "validCode": code]
        )
    }

    static func resetPassword(mobile: String, newPassword: String, smsFlag: String) async throws {
        guard let encrypted = AES.loginPassword(newPassword) else {
            throw APIError.decoding("密码加密失败")
        }
        try await APIClient.shared.sendVoid(
            path: "/mall_auth/ua/forget_password",
            method: "PUT",
            body: [
                "checkUpdatePwdSmsFlag": smsFlag,
                "mobile": mobile,
                "newPassword": encrypted,
                "sysType": 0
            ]
        )
    }

    static func userInfo(fresh: Bool = false) async throws -> UserProfile {
        var query = [
            "version": Bundle.main.infoDictionary?["CFBundleShortVersionString"]
                as? String ?? AppVersion.current,
            "osname": "iOS"
        ]
        if fresh {
            query["t"] = "\(Int(Date().timeIntervalSince1970 * 1000))"
        }
        return try await APIClient.shared.get(
            "/mall_user/user/ma/user_detail_info",
            query: query
        )
    }

    static func destroyUser(forceDestroy: Bool = false) async throws {
        try await APIClient.shared.sendVoid(
            path: "/mall_user/user/destroy_user",
            method: "GET",
            query: ["forceDestroy": forceDestroy ? "true" : "false"]
        )
    }

    // MARK: - 地址

    static func addresses() async throws -> [Address] {
        try await APIClient.shared.get("/mall_user/user_addr/list")
    }

    static func saveAddress(_ body: [String: Any], addrId: Int?) async throws {
        if let addrId {
            try await APIClient.shared.sendVoid(
                path: "/mall_user/user_addr",
                method: "PUT",
                query: ["addrId": "\(addrId)"],
                body: body
            )
        } else {
            try await APIClient.shared.sendVoid(
                path: "/mall_user/user_addr",
                method: "POST",
                body: body
            )
        }
    }

    static func deleteAddress(addrId: Int) async throws {
        try await APIClient.shared.sendVoid(
            path: "/mall_user/user_addr",
            method: "DELETE",
            query: ["addrId": "\(addrId)"]
        )
    }

    /// 原项目同款：一次返回省、市、区三级树。
    static func administrativeRegionTree() async throws -> [AdministrativeRegion] {
        try await APIClient.shared.get("/mall_order/area/list")
    }

    // MARK: - 支付

    static func orderPayInfo(orderIds: String) async throws -> OrderPayInfo {
        try await APIClient.shared.get(
            "/mall_order/order/order_pay_info",
            query: ["orderIds": orderIds]
        )
    }

    /// 返回支付宝 orderInfo 字符串
    static func payOrder(
        orderIds: [String],
        returnUrl: String = "hlgios://pay/result"
    ) async throws -> String {
        try await APIClient.shared.postRawString(
            path: "/mall_payment/pay/order",
            body: [
                "payType": 2,
                "orderIds": orderIds,
                "returnUrl": returnUrl,
                "systemType": 2,
                "systemModel": 5
            ]
        )
    }

    /// 支付结果查询：orderStatus == 4 视为支付成功
    static func isPaid(orderIds: String, payEntry: Int = 0, payAmountType: Int = 0) async throws -> Bool {
        struct PayStatus: Decodable {
            let orderStatus: Int?
        }
        let status: PayStatus = try await APIClient.shared.get(
            "/mall_payment/pay/is_pay/\(payEntry)/\(orderIds)/\(payAmountType)"
        )
        return status.orderStatus == 4
    }

    // MARK: - 收藏

    static func isCollected(spuId: Int) async throws -> Bool {
        try await APIClient.shared.get(
            "/mall_product/spu_collection/ma/is_collection",
            query: ["spuId": "\(spuId)"]
        )
    }

    /// 返回操作后的收藏状态
    static func toggleCollection(spuId: Int) async throws -> Bool {
        let collected: Bool = try await APIClient.shared.post(
            "/mall_product/spu_collection/add_or_cancel",
            body: ["spuId": spuId, "operate": 1]
        )
        return collected
    }

    static func uncollect(spuId: Int) async throws {
        try await APIClient.shared.sendVoid(
            path: "/mall_product/spu_collection/add_or_cancel",
            method: "POST",
            body: ["spuId": spuId, "operate": 2]
        )
    }

    static func favorites(page: Int = 1, pageSize: Int = 20) async throws -> FavoritePageResponse {
        try await APIClient.shared.get(
            "/mall_product/spu_collection/page",
            query: [
                "pageNum": "\(page)",
                "pageSize": "\(pageSize)",
                "needActivity": "1"
            ]
        )
    }

    static func favoriteCount() async throws -> Int {
        try await APIClient.shared.get("/mall_product/spu_collection/count")
    }

    // MARK: - 客服（悟空 IM）

    static func imRegisterOrLogin() async throws -> ImUser {
        try await APIClient.shared.post(
            "/mall_biz/wukongim/register_or_login",
            body: ["deviceFlag": 1]
        )
    }

    static func shopChannel(shopId: Int = 0) async throws -> ShopChannel? {
        let value = try await APIClient.shared.postValue(
            path: "/mall_biz/wukongim/get_shop_channel_info?shopId=\(shopId)",
            body: [:]
        )
        return decodeChannel(value)
    }

    static func createShopChannel(shopId: Int = 0) async throws -> ShopChannel {
        let value = try await APIClient.shared.postValue(
            path: "/mall_biz/wukongim/create_channel?shopId=\(shopId)",
            body: [:]
        )
        guard let channel = decodeChannel(value) else {
            throw APIError.decoding("会话创建失败")
        }
        return channel
    }

    // MARK: - 订单详情 / 操作

    static func orderDetail(orderId: Int) async throws -> OrderDetail {
        try await APIClient.shared.get(
            "/mall_order/my_order/order_detail",
            query: ["orderId": "\(orderId)"]
        )
    }

    static func cancelOrder(orderId: Int) async throws {
        try await APIClient.shared.sendVoid(
            path: "/mall_order/my_order/cancel/\(orderId)",
            method: "PUT"
        )
    }

    static func confirmReceipt(orderId: Int) async throws {
        try await APIClient.shared.sendVoid(
            path: "/mall_order/my_order/receipt/\(orderId)",
            method: "PUT"
        )
    }

    // MARK: - 消息通知

    static func notifications(page: Int = 1, pageSize: Int = 20) async throws -> NotificationPage {
        try await APIClient.shared.get(
            "/mall_biz/notify_log/unread_count_list",
            query: [
                "pageNum": "\(page)",
                "pageSize": "\(pageSize)"
            ]
        )
    }

    // MARK: - 售后 / 退款

    static func refunds(page: Int = 1, pageSize: Int = 20) async throws -> RefundPage {
        try await APIClient.shared.get(
            "/mall_order/order_refund/user_page",
            query: ["pageNum": "\(page)", "pageSize": "\(pageSize)", "refundId": ""]
        )
    }

    static func refundDetail(refundId: Int) async throws -> RefundDetail {
        try await APIClient.shared.get(
            "/mall_order/order_refund/info",
            query: ["refundId": "\(refundId)"]
        )
    }

    static func cancelRefund(refundId: Int) async throws {
        try await APIClient.shared.sendVoid(
            path: "/mall_order/order_refund/cancel",
            method: "PUT",
            body: refundId
        )
    }

    static func applyRefund(
        orderId: Int,
        orderItemId: Int,
        amount: Double,
        count: Int,
        reason: Int,
        description: String,
        mobile: String,
        received: Bool,
        applyType: Int,
        refundType: Int
    ) async throws {
        try await APIClient.shared.sendVoid(
            path: "/mall_order/order_refund/apply",
            method: "POST",
            body: [
                "applyType": applyType,
                "buyerDesc": description,
                "buyerMobile": mobile,
                "buyerReason": reason,
                "imgUrls": "",
                "orderId": orderId,
                "orderItemId": orderItemId,
                "received": received ? 1 : 0,
                "refundAmount": amount,
                "refundCount": count,
                "refundType": refundType,
                "giveawayItemIds": []
            ]
        )
    }

    /// 下单前确认（锁定地址、门店和配送方式，并计算运费）
    static func orderConfirm(
        address: Address,
        deliveries: [OrderDeliveryType]
    ) async throws -> OrderConfirmResult {
        let types = deliveries.map { delivery -> [String: Any] in
            let type = delivery.dvyType ?? 1
            return [
                "shopId": delivery.shopId ?? 0,
                "stationId": delivery.stationId ?? 0,
                "dvyType": type,
                "lat": type == 2 || type == 4 ? (address.coordinate?.lat ?? 0) : 0,
                "lng": type == 2 || type == 4 ? (address.coordinate?.lng ?? 0) : 0
            ]
        }
        return try await APIClient.shared.post(
            "/mall_order/order/confirm",
            body: [
                "behalfCode": "",
                "addrId": address.addrId ?? 0,
                "dvyTypes": types,
                "couponParam": [],
                "userChangeCoupon": 0,
                "isScorePay": 0,
                "userUseScore": 0
            ]
        )
    }

    // MARK: - 用户资料

    static func legalDocument(configKey: String) async throws -> String {
        try await APIClient.shared.get(
            "/mall_admin/ua/app/sys_config/get/value/config/\(configKey)",
            authenticated: false
        )
    }

    static func appUpdateConfig() async throws -> Any {
        let encodedName = AppBrand.configParameter.addingPercentEncoding(
            withAllowedCharacters: .urlPathAllowed
        ) ?? AppBrand.configParameter
        return try await APIClient.shared.getValue(
            "/mall_admin/ua/app/sys_config/get/value/config/\(encodedName)",
            authenticated: false
        )
    }

    static func updateUserInfo(nickName: String?, pic: String?) async throws {
        var body: [String: Any] = [:]
        if let nickName { body["nickName"] = nickName }
        if let pic { body["pic"] = pic }
        guard !body.isEmpty else { return }
        try await APIClient.shared.sendVoid(
            path: "/mall_user/user/set_user_info",
            method: "PUT",
            body: body
        )
    }

    /// 先取 OSS 预签名地址，PUT 上传，返回可直接保存的相对路径
    static func uploadAvatar(_ data: Data, fileName: String) async throws -> String {
        struct PreSign: Decodable {
            let preSignUrl: String?
            let fileName: String?
            let dir: String?
        }

        let list: [PreSign] = try await APIClient.shared.get(
            "/mall_biz/ua/oss/get_batch_pre_sign_url",
            query: ["fileNames": fileName]
        )
        guard let item = list.first,
              let urlString = item.preSignUrl,
              let url = URL(string: urlString) else {
            throw APIError.decoding("获取上传地址失败")
        }

        _ = try await APIClient.shared.putData(
            to: url,
            contentType: "image/jpeg",
            body: data
        )

        let dir = (item.dir ?? "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let name = (item.fileName ?? fileName)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !name.isEmpty else {
            throw APIError.decoding("服务器未返回上传文件名")
        }
        return "/" + ([dir, name].filter { !$0.isEmpty }).joined(separator: "/")
    }

    private static func decodeChannel(_ value: Any) -> ShopChannel? {
        guard let dict = value as? [String: Any],
              let data = try? JSONSerialization.data(withJSONObject: dict) else { return nil }
        return try? JSONDecoder().decode(ShopChannel.self, from: data)
    }
}
