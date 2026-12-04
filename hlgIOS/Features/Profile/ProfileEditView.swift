import PhotosUI
import SwiftUI
import UIKit

struct ProfileEditView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var nickName = ""
    @State private var avatarPath: String?
    @State private var pickedItem: PhotosPickerItem?
    @State private var avatarData: Data?
    @State private var preview: UIImage?
    @State private var compressedSize = ""
    @State private var isSaving = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    PhotosPicker(selection: $pickedItem, matching: .images) {
                        VStack(spacing: 10) {
                            avatarPreview
                            Text("点击更换头像")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(Theme.accent)
                            if !compressedSize.isEmpty {
                                Text("已压缩至 \(compressedSize)")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.ink3)
                            }
                        }
                    }
                    .buttonStyle(AppPressableButtonStyle())

                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            Text("昵称")
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.ink2)
                                .frame(width: 48, alignment: .leading)
                            TextField("请输入昵称", text: $nickName)
                                .font(.system(size: 15))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 54)

                        Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 14)

                        HStack {
                            Text("手机号")
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.ink2)
                            Spacer()
                            Text(maskedMobile)
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.ink3)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 54)
                    }
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    if let errorText {
                        Text(errorText)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Text("头像和昵称会同步展示在客服会话与订单页。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
            .background(Theme.canvas)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("编辑资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(Theme.ink2)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await save() }
                    } label: {
                        if isSaving { ProgressView() } else { Text("保存") }
                    }
                    .foregroundStyle(Theme.accent)
                    .disabled(isSaving)
                }
            }
            .task {
                nickName = session.profile?.nickName ?? ""
                avatarPath = session.profile?.avatarPath
            }
            .onChange(of: pickedItem) { _, item in
                guard let item else { return }
                Task {
                    do {
                        guard let data = try await item.loadTransferable(type: Data.self) else {
                            throw APIError.decoding("无法读取所选图片")
                        }
                        // 只压缩、不裁剪
                        guard let compressed = ImageCompressor.compress(data) else {
                            throw APIError.decoding("图片压缩失败，请换一张图片")
                        }
                        avatarData = compressed
                        preview = UIImage(data: compressed)
                        compressedSize = ImageCompressor.sizeText(compressed)
                        errorText = nil
                    } catch {
                        errorText = (error as? LocalizedError)?.errorDescription
                            ?? error.localizedDescription
                    }
                }
            }
        }
    }

    private var avatarPreview: some View {
        ZStack {
            Circle().fill(Color.white)
            if let preview {
                Image(uiImage: preview)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else if let avatarPath {
                RemoteImage(path: avatarPath)
            } else {
                Text(String((session.profile?.displayName ?? "心").prefix(1)))
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .frame(width: 88, height: 88)
        .clipShape(Circle())
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: "camera.fill")
                .font(.system(size: 11))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Theme.accent)
                .clipShape(Circle())
                .offset(x: 2, y: 2)
        }
    }

    private var maskedMobile: String {
        guard let mobile = session.profile?.mobile, mobile.count == 11 else {
            return session.profile?.mobile ?? "-"
        }
        return mobile.prefix(3) + "****" + mobile.suffix(4)
    }

    private func save() async {
        let trimmed = nickName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorText = "昵称不能为空"
            return
        }
        guard trimmed.count <= 20 else {
            errorText = "昵称最多 20 个字符"
            return
        }

        isSaving = true
        errorText = nil
        do {
            var finalPic = avatarPath
            if let avatarData {
                finalPic = try await MallAPI.uploadAvatar(
                    avatarData,
                    fileName: "avatar-\(Int(Date().timeIntervalSince1970)).jpg"
                )
            }
            try await MallAPI.updateUserInfo(nickName: trimmed, pic: finalPic)

            // 资料查询有缓存，保存成功后先让本次修改立即生效。
            session.patchProfile(nickName: trimmed, pic: finalPic)
            await session.refreshProfile(fresh: true)
            isSaving = false
            dismiss()
        } catch {
            isSaving = false
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
