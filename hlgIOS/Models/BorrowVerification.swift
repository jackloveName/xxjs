import Foundation

struct BorrowVerificationStep: Decodable, Hashable {
    let id: Int?
    let collectTitle: String?
    let collectType: String?
    let authenticationStatus: String?
    let orderNum: Int?

    private enum CodingKeys: String, CodingKey {
        case id
        case collectTitle
        case collectType
        case authenticationStatus
        case orderNum
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(Int.self, forKey: .id)
        collectTitle = try container.decodeIfPresent(String.self, forKey: .collectTitle)
        collectType = try container.decodeIfPresent(String.self, forKey: .collectType)
        orderNum = try container.decodeIfPresent(Int.self, forKey: .orderNum)

        if let value = try? container.decodeIfPresent(String.self, forKey: .authenticationStatus) {
            authenticationStatus = value
        } else if let value = try? container.decodeIfPresent(Int.self, forKey: .authenticationStatus) {
            authenticationStatus = String(value)
        } else {
            authenticationStatus = nil
        }
    }

    /// 2 = 认证通过；其余状态均不能展示固定可借额度。
    var isVerified: Bool {
        authenticationStatus == "2"
    }
}
