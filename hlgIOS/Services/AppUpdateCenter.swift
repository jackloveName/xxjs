import Combine
import SwiftUI
import UIKit

struct AppUpdateInfo {
    let currentVersion: String
    let targetVersion: String
    let updateType: Int
    let updateWay: Int
    let downloadURL: URL
    let details: String

    var isMandatory: Bool { updateType == 2 }
}

@MainActor
final class AppUpdateCenter: ObservableObject {
    static let shared = AppUpdateCenter()

    private let skipDuration: TimeInterval = 24 * 60 * 60
    private let minimumCheckInterval: TimeInterval = 10
    private let skippedVersionKey = "app.update.skipped.version"
    private let skippedUntilKey = "app.update.skipped.until"

    private var updateWindow: UIWindow?
    private weak var previousKeyWindow: UIWindow?
    private var currentUpdate: AppUpdateInfo?
    private var isChecking = false
    private var lastCheckStartedAt = Date.distantPast

    private init() {}

    func check() async {
        guard !isChecking, updateWindow == nil else { return }
        guard Date().timeIntervalSince(lastCheckStartedAt) >= minimumCheckInterval else {
            return
        }

        isChecking = true
        lastCheckStartedAt = Date()
        defer { isChecking = false }

        do {
            let value = try await MallAPI.appUpdateConfig()
            guard let payload = try payloadDictionary(from: value),
                  let update = try updateInfo(from: payload) else {
                return
            }
            guard !shouldSkip(update) else { return }
            present(update)
        } catch is CancellationError {
            return
        } catch {
#if DEBUG
            print("App update check skipped: \(error.localizedDescription)")
#endif
        }
    }

    private func payloadDictionary(from value: Any) throws -> [String: Any]? {
        if value is NSNull {
            return nil
        }
        if let dictionary = value as? [String: Any] {
            return dictionary
        }
        if let text = value as? String {
            guard let data = text.data(using: .utf8) else { return nil }
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        }
        return nil
    }

    private func updateInfo(from payload: [String: Any]) throws -> AppUpdateInfo? {
        let updateType = intValue(payload["iosUpdateType"]) ?? 0
        let updateWay = intValue(payload["iosUpdateWay"]) ?? 1
        let rawURL = stringValue(payload["iosAppDownloadUrl"])
            ?? stringValue(payload["h5DownloadUrl"])
        let details = stringValue(payload["iosVersionDesc"])
            ?? stringValue(payload["versionDesc"])
            ?? "优化使用体验并修复已知问题。"

        guard let targetVersion = stringValue(payload["iosAppVersion"]),
              updateType == 1 || updateType == 2,
              !targetVersion.isEmpty,
              let rawURL,
              let downloadURL = URL(string: rawURL),
              downloadURL.scheme != nil else {
            return nil
        }

        let currentVersion = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "1.0"
        guard Self.isVersion(targetVersion, newerThan: currentVersion) else {
            return nil
        }

        return AppUpdateInfo(
            currentVersion: currentVersion,
            targetVersion: targetVersion,
            updateType: updateType,
            updateWay: updateWay,
            downloadURL: downloadURL,
            details: details
        )
    }

    private func shouldSkip(_ update: AppUpdateInfo) -> Bool {
        guard !update.isMandatory else { return false }
        let defaults = UserDefaults.standard
        let skippedVersion = defaults.string(forKey: skippedVersionKey)
        let skippedUntil = defaults.double(forKey: skippedUntilKey)
        return skippedVersion == update.targetVersion && skippedUntil > Date().timeIntervalSince1970
    }

    private func present(_ update: AppUpdateInfo) {
        guard let windowScene = activeWindowScene() else { return }
        currentUpdate = update
        previousKeyWindow = windowScene.windows.first(where: \.isKeyWindow)

        let rootView = AppUpdateView(
            info: update,
            onDismiss: { [weak self] in
                self?.dismissOptionalUpdate()
            }
        )
        let hostingController = UIHostingController(rootView: rootView)
        hostingController.view.backgroundColor = .clear

        let window = UIWindow(windowScene: windowScene)
        window.windowLevel = .alert + 1
        window.backgroundColor = .clear
        window.rootViewController = hostingController
        updateWindow = window
        window.makeKeyAndVisible()
    }

    private func dismissOptionalUpdate() {
        guard let update = currentUpdate, !update.isMandatory else { return }
        let defaults = UserDefaults.standard
        defaults.set(update.targetVersion, forKey: skippedVersionKey)
        defaults.set(
            Date().addingTimeInterval(skipDuration).timeIntervalSince1970,
            forKey: skippedUntilKey
        )
        closeWindow()
    }

    private func closeWindow() {
        updateWindow?.isHidden = true
        updateWindow?.rootViewController = nil
        updateWindow = nil
        currentUpdate = nil
        previousKeyWindow?.makeKey()
        previousKeyWindow = nil
    }

    private func activeWindowScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap {
            $0 as? UIWindowScene
        }
        return scenes.first { $0.activationState == .foregroundActive }
            ?? scenes.first
    }

    private func stringValue(_ value: Any?) -> String? {
        if let string = value as? String {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        return nil
    }

    private func intValue(_ value: Any?) -> Int? {
        if let number = value as? NSNumber {
            return number.intValue
        }
        if let string = value as? String {
            return Int(string.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }

    private static func isVersion(_ target: String, newerThan current: String) -> Bool {
        let targetParts = numericParts(target)
        let currentParts = numericParts(current)
        guard !targetParts.isEmpty, !currentParts.isEmpty else {
            return target.trimmingCharacters(in: .whitespacesAndNewlines)
                != current.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let count = max(targetParts.count, currentParts.count)
        for index in 0..<count {
            let targetValue = index < targetParts.count ? targetParts[index] : 0
            let currentValue = index < currentParts.count ? currentParts[index] : 0
            if targetValue != currentValue {
                return targetValue > currentValue
            }
        }
        return false
    }

    private static func numericParts(_ version: String) -> [Int] {
        version.split(separator: ".").compactMap {
            Int($0.prefix(while: \.isNumber))
        }
    }
}

private struct AppUpdateView: View {
    let info: AppUpdateInfo
    let onDismiss: () -> Void

    @State private var openError: String?

    var body: some View {
        ZStack {
            Color.black.opacity(0.52)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                hero
                updateDetails
            }
            .frame(maxWidth: 430)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.22), radius: 28, y: 12)
            .overlay(alignment: .topTrailing) {
                if !info.isMandatory {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                            .frame(width: 44, height: 44)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                    .buttonStyle(AppPressableButtonStyle())
                    .accessibilityLabel("稍后更新")
                    .padding(14)
                }
            }
            .padding(.horizontal, 24)
        }
        .accessibilityElement(children: .contain)
    }

    private var hero: some View {
        VStack(spacing: 10) {
            Image("BrandLogo")
                .resizable()
                .scaledToFill()
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 5)

            Label("版本更新", systemImage: "sparkles")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.accent)

            Text("应用有新版本了")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("当前 \(info.currentVersion) · 最新 \(info.targetVersion)")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.ink2)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 28)
        .padding(.bottom, 24)
        .background(
            LinearGradient(
                colors: [
                    Theme.accent.opacity(0.14),
                    Color.white
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private var updateDetails: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("版本 \(info.targetVersion)")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(info.isMandatory ? "需要更新后继续使用" : "更新后体验更稳定")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.ink2)
                }
                Spacer()
                Text(info.isMandatory ? "必须更新" : "新版本")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(info.isMandatory ? .white : Theme.accent)
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .background(
                        info.isMandatory
                            ? Theme.accent
                            : Theme.accent.opacity(0.10)
                    )
                    .clipShape(Capsule())
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("本次更新", systemImage: "doc.text")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                ScrollView {
                    Text(info.details)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Theme.ink2)
                        .lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 124)
            }
            .padding(14)
            .background(Theme.canvas)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

            if let openError {
                Text(openError)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.accent)
            }

            HStack(spacing: 10) {
                if !info.isMandatory {
                    Button(action: onDismiss) {
                        Text("稍后更新")
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundStyle(Theme.ink2)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(Color(white: 0.95))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(AppPressableButtonStyle())
                }

                Button(action: openDownloadURL) {
                    Label("前往 App Store", systemImage: "arrow.up.forward.app")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Theme.accent)
                        .clipShape(Capsule())
                }
                .buttonStyle(AppPressableButtonStyle())
            }

            Label(
                "更新由官方版本配置提供，账号和订单数据不会丢失",
                systemImage: "checkmark.shield"
            )
            .font(.system(size: 11.5))
            .foregroundStyle(Theme.ink3)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(18)
    }

    private func openDownloadURL() {
        UIApplication.shared.open(info.downloadURL, options: [:]) { opened in
            if !opened {
                Task { @MainActor in
                    openError = "无法打开更新地址，请稍后重试。"
                }
            }
        }
    }
}
