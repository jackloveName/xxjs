import Combine
import Foundation

@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var token: String?
    @Published private(set) var profile: UserProfile?

    private let tokenKey = "session.token"
    private let profileKey = "session.profile"
    private let avatarOverrideKey = "session.avatar.override"
    private let nickNameOverrideKey = "session.nickName.override"
    private var avatarOverride: String?
    private var nickNameOverride: String?

    init() {
        token = UserDefaults.standard.string(forKey: tokenKey)
        avatarOverride = UserDefaults.standard.string(forKey: avatarOverrideKey)
        nickNameOverride = UserDefaults.standard.string(forKey: nickNameOverrideKey)
        if let data = UserDefaults.standard.data(forKey: profileKey) {
            profile = try? JSONDecoder().decode(UserProfile.self, from: data)
        }
        profile = profile.map(mergingLocalOverrides)
        APIConfig.token = token
    }

    var isLoggedIn: Bool {
        token?.isEmpty == false
    }

    var isBorrowEnabled: Bool {
        isLoggedIn && profile?.borrowFlag == 1
    }

    func signIn(token: String, profile: UserProfile?) {
        self.token = token
        if let profile {
            clearLocalOverridesMatchingServer(profile)
        }
        self.profile = profile.map(mergingLocalOverrides)
        APIConfig.token = token
        UserDefaults.standard.set(token, forKey: tokenKey)
        if let profile = self.profile, let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: profileKey)
        }
    }

    func update(profile: UserProfile) {
        let merged = mergingLocalOverrides(profile)
        self.profile = merged
        if let data = try? JSONEncoder().encode(merged) {
            UserDefaults.standard.set(data, forKey: profileKey)
        }
    }

    /// 保存资料后先在本地生效，避免后台缓存回包把刚换的昵称和头像盖回去。
    func patchProfile(nickName: String? = nil, pic: String? = nil) {
        if let nickName {
            nickNameOverride = nickName
            UserDefaults.standard.set(nickName, forKey: nickNameOverrideKey)
        }
        if let pic {
            avatarOverride = pic
            UserDefaults.standard.set(pic, forKey: avatarOverrideKey)
        }
        guard let profile else { return }
        update(profile: profile.patched(nickName: nickName, pic: pic))
    }

    func refreshProfile(fresh: Bool = false) async {
        guard isLoggedIn, let profile = try? await MallAPI.userInfo(fresh: fresh) else {
            return
        }
        clearLocalOverridesMatchingServer(profile)
        update(profile: profile)
    }

    func signOut() {
        token = nil
        profile = nil
        avatarOverride = nil
        nickNameOverride = nil
        APIConfig.token = nil
        UserDefaults.standard.removeObject(forKey: tokenKey)
        UserDefaults.standard.removeObject(forKey: profileKey)
        UserDefaults.standard.removeObject(forKey: avatarOverrideKey)
        UserDefaults.standard.removeObject(forKey: nickNameOverrideKey)
    }

    private func mergingLocalOverrides(_ profile: UserProfile) -> UserProfile {
        return profile.patched(
            nickName: nickNameOverride,
            pic: avatarOverride
        )
    }

    private func clearLocalOverridesMatchingServer(_ profile: UserProfile) {
        if let nickNameOverride, profile.nickName == nickNameOverride {
            self.nickNameOverride = nil
            UserDefaults.standard.removeObject(forKey: nickNameOverrideKey)
        }
        if let avatarOverride, profile.avatarPath == avatarOverride {
            self.avatarOverride = nil
            UserDefaults.standard.removeObject(forKey: avatarOverrideKey)
        }
    }
}
