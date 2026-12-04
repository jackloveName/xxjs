import Foundation

struct UserProfile: Codable, Hashable {
    let userId: Int?
    let nickName: String?
    let mobile: String?
    let avatar: String?
    let pic: String?
    let borrowFlag: Int?

    init(
        userId: Int?,
        nickName: String?,
        mobile: String?,
        avatar: String?,
        pic: String?,
        borrowFlag: Int?
    ) {
        self.userId = userId
        self.nickName = nickName
        self.mobile = mobile
        self.avatar = avatar
        self.pic = pic
        self.borrowFlag = borrowFlag
    }

    private enum CodingKeys: String, CodingKey {
        case userId
        case nickName
        case mobile
        case userMobile
        case avatar
        case pic
        case borrowFlag
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        userId = try container.decodeIfPresent(Int.self, forKey: .userId)
        nickName = try container.decodeIfPresent(String.self, forKey: .nickName)
        mobile = try container.decodeIfPresent(String.self, forKey: .userMobile)
            ?? container.decodeIfPresent(String.self, forKey: .mobile)
        avatar = try container.decodeIfPresent(String.self, forKey: .avatar)
        pic = try container.decodeIfPresent(String.self, forKey: .pic)
        borrowFlag = try container.decodeIfPresent(Int.self, forKey: .borrowFlag)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(userId, forKey: .userId)
        try container.encodeIfPresent(nickName, forKey: .nickName)
        try container.encodeIfPresent(mobile, forKey: .mobile)
        try container.encodeIfPresent(avatar, forKey: .avatar)
        try container.encodeIfPresent(pic, forKey: .pic)
        try container.encodeIfPresent(borrowFlag, forKey: .borrowFlag)
    }

    var displayName: String {
        if let nickName, !nickName.isEmpty { return nickName }
        if let mobile, mobile.count == 11 {
            return mobile.prefix(3) + "****" + mobile.suffix(4)
        }
        return "小花心选用户"
    }

    var avatarPath: String? {
        if let pic, !pic.isEmpty { return pic }
        if let avatar, !avatar.isEmpty { return avatar }
        return nil
    }

    func patched(nickName: String? = nil, pic: String? = nil) -> UserProfile {
        UserProfile(
            userId: userId,
            nickName: nickName ?? self.nickName,
            mobile: mobile,
            avatar: avatar,
            pic: pic ?? self.pic,
            borrowFlag: borrowFlag
        )
    }
}

struct LoginResult: Decodable {
    let accessToken: String?
    let refreshToken: String?
    let expiresIn: Int?
    let tokenInfo: Token?

    struct Token: Decodable {
        let accessToken: String?
        let refreshToken: String?
        let expiresIn: Int?
    }

    var resolvedToken: String? { tokenInfo?.accessToken ?? accessToken }
    var resolvedRefreshToken: String? { tokenInfo?.refreshToken ?? refreshToken }
    var resolvedExpiresIn: Int? { tokenInfo?.expiresIn ?? expiresIn }
}
