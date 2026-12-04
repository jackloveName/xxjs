import SwiftUI

struct ThirdPartyPageLoadingView: View {
    var title = "正在打开第三方服务"
    var message = "页面加载中，请稍候"

    @State private var isOrbiting = false
    @State private var isBreathing = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Theme.canvas,
                    Color(red: 0xFF / 255, green: 0xF4 / 255, blue: 0xEC / 255)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            Circle()
                .fill(Theme.brand.opacity(0.08))
                .frame(width: 280, height: 280)
                .blur(radius: 44)
                .offset(x: 130, y: -220)

            Circle()
                .fill(Theme.accent.opacity(0.06))
                .frame(width: 230, height: 230)
                .blur(radius: 38)
                .offset(x: -140, y: 270)

            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.58))
                        .frame(width: 126, height: 126)
                        .blur(radius: 0.5)
                        .scaleEffect(isBreathing ? 1.08 : 0.94)
                        .opacity(isBreathing ? 0.7 : 1)
                        .shadow(color: Theme.accent.opacity(0.12), radius: 20, y: 8)

                    Circle()
                        .stroke(Theme.accent.opacity(0.10), lineWidth: 2)
                        .frame(width: 104, height: 104)

                    Circle()
                        .trim(from: 0.06, to: 0.72)
                        .stroke(
                            AngularGradient(
                                colors: [
                                    Theme.accent.opacity(0.1),
                                    Theme.accent,
                                    Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255),
                                    Theme.accent.opacity(0.1)
                                ],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round)
                        )
                        .frame(width: 116, height: 116)
                        .rotationEffect(.degrees(isOrbiting ? 360 : 0))

                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 8, height: 8)
                        .offset(y: -58)
                        .rotationEffect(.degrees(isOrbiting ? 360 : 0))
                        .shadow(color: Theme.accent.opacity(0.32), radius: 5)

                    Image("BrandLogo")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.10), radius: 9, y: 4)
                }
                .frame(width: 132, height: 132)

                VStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.ink)

                    Text(message)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.ink2)
                }

                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(Theme.accent.opacity(0.22 + Double(index) * 0.2))
                            .frame(width: 5, height: 5)
                    }
                }
                .opacity(isBreathing ? 0.55 : 1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)，\(message)")
        .onAppear {
            withAnimation(.linear(duration: 1.9).repeatForever(autoreverses: false)) {
                isOrbiting = true
            }
            withAnimation(.easeInOut(duration: 1.25).repeatForever(autoreverses: true)) {
                isBreathing = true
            }
        }
    }
}

struct ThirdPartyPageLoadErrorView: View {
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(Theme.accent)
                .frame(width: 74, height: 74)
                .background(Theme.accent.opacity(0.08))
                .clipShape(Circle())

            VStack(spacing: 7) {
                Text("页面没有加载成功")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("请检查网络后重试")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.ink2)
            }

            Button(action: onRetry) {
                Text("重新加载")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 136, height: 42)
                    .background(Theme.accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas)
    }
}
