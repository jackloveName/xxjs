import SwiftUI

/// In-house loan-service entry shown only when the signed-in profile has `borrowFlag == 1`.
/// It contains no third-party product, KYC, or external application logic.
struct BorrowFeatureCard: View {
    var quotaAmount: Int? = nil
    var isVerificationLoading = false
    let moduleCopy: BorrowModuleCopy
    var onApply: () -> Void = {}

    @ScaledMetric(relativeTo: .subheadline) private var serviceSize = 12.0
    @ScaledMetric(relativeTo: .subheadline) private var supportingSize = 12.5
    @ScaledMetric(relativeTo: .body) private var quotaSize = 32.0
    @ScaledMetric(relativeTo: .title) private var verifiedQuotaSize = 46.0
    @ScaledMetric(relativeTo: .subheadline) private var quotaCaptionSize = 12.0
    @ScaledMetric(relativeTo: .caption) private var detailSize = 11.0
    @ScaledMetric(relativeTo: .caption2) private var legalSize = 9.5
    @ScaledMetric(relativeTo: .body) private var buttonSize = 15.0

    private let accent = Theme.accent
    private let warmInk = Color(red: 0x7C / 255, green: 0x4D / 255, blue: 0x33 / 255)
    private let mutedWarmInk = Color(red: 0x8C / 255, green: 0x58 / 255, blue: 0x3A / 255)
    private let gaugeProgress = 0.78

    private var isVerified: Bool {
        quotaAmount != nil
    }

    private var stateCopy: BorrowModuleStateCopy {
        if isVerified {
            return moduleCopy.verified
        }
        return isVerificationLoading ? moduleCopy.loading : moduleCopy.unverified
    }

    private var quotaText: String {
        if isVerified, let quotaAmount = stateCopy.quotaAmount {
            return quotaAmount.formatted(.number.grouping(.automatic))
        }
        return stateCopy.amountText
    }

    var body: some View {
        VStack(spacing: 0) {
            sectionHeader
            dashboardCard
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0xFF / 255, green: 0xF4 / 255, blue: 0xEC / 255),
                            Color.white
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.78), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(
            color: Color(red: 0xC2 / 255, green: 0x41 / 255, blue: 0x0C / 255).opacity(0.07),
            radius: 18,
            y: 10
        )
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 12)
        .dynamicTypeSize(.small ... .xxxLarge)
    }

    private var sectionHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255))
                    .frame(width: 8, height: 8)
                Text(moduleCopy.serviceBadgeText)
                    .font(.system(size: serviceSize, weight: .bold))
                    .foregroundStyle(Color(red: 0xEA / 255, green: 0x58 / 255, blue: 0x0C / 255))
            }

            Spacer(minLength: 8)

            Text(moduleCopy.supportingText)
                .font(.system(size: detailSize, weight: .medium))
                .foregroundStyle(Theme.ink2)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 12)
        .accessibilityElement(children: .combine)
    }

    private var dashboardCard: some View {
        VStack(spacing: 0) {
            Text(moduleCopy.taglineText)
                .font(.system(size: supportingSize, weight: .regular))
                .foregroundStyle(Theme.ink3)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.top, 2)
                .padding(.bottom, 12)

            quotaDashboard

            proofPill
                .padding(.top, 12)

            Text(moduleCopy.legalText)
                .font(.system(size: legalSize, weight: .regular))
                .foregroundStyle(Theme.ink3)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.top, 7)

            HStack(spacing: 6) {
                Image(systemName: "checkmark.shield")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255))
                Text(moduleCopy.reassuranceText)
                    .font(.system(size: detailSize, weight: .semibold))
                    .foregroundStyle(warmInk)
            }
            .padding(.top, 8)
            .accessibilityElement(children: .combine)

            Button(action: onApply) {
                HStack(spacing: 7) {
                    Text(stateCopy.ctaText)
                        .font(.system(size: buttonSize, weight: .bold))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(
                    LinearGradient(
                        colors: [
                            accent,
                            Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(Capsule())
                .shadow(color: accent.opacity(0.24), radius: 12, y: 7)
            }
            .buttonStyle(BorrowApplyButtonStyle())
            .accessibilityHint(moduleCopy.interfaceCopy.accessibilityHint)
            .padding(.top, 14)
        }
        .padding(.horizontal, 18)
        .padding(.top, 17)
        .padding(.bottom, 18)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color(red: 0xFF / 255, green: 0xED / 255, blue: 0xD5 / 255), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(
            color: Color(red: 0xEA / 255, green: 0x58 / 255, blue: 0x0C / 255).opacity(0.12),
            radius: 18,
            y: 9
        )
    }

    private var quotaDashboard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0xFF / 255, green: 0xF6 / 255, blue: 0xEE / 255),
                            Color(red: 0xFF / 255, green: 0xFD / 255, blue: 0xFB / 255)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            Ellipse()
                .fill(accent.opacity(isVerified ? 0.11 : 0.07))
                .frame(width: 184, height: 58)
                .blur(radius: 20)
                .offset(y: 35)
                .accessibilityHidden(true)

            ZStack(alignment: .top) {
                GaugeArc()
                    .stroke(
                        Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255)
                            .opacity(0.13),
                        style: StrokeStyle(
                            lineWidth: 9,
                            lineCap: .round
                        )
                    )
                    .frame(width: 238, height: 112)

                if isVerified {
                    GaugeArc()
                        .trim(from: 0.02, to: gaugeProgress)
                        .stroke(
                            accent.opacity(0.2),
                            style: StrokeStyle(lineWidth: 16, lineCap: .round)
                        )
                        .blur(radius: 7)
                        .frame(width: 238, height: 112)

                    GaugeArc()
                        .trim(from: 0.02, to: gaugeProgress)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255).opacity(0.58),
                                    Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255),
                                    Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 8.5, lineCap: .round)
                        )
                        .frame(width: 238, height: 112)

                    GaugeFlightHead(progress: gaugeProgress)
                    .frame(width: 238, height: 112)
                }

                VStack(spacing: 3) {
                    Text(stateCopy.amountLabel)
                        .font(.system(size: quotaCaptionSize, weight: .bold))
                        .foregroundStyle(isVerified ? accent : warmInk)

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(quotaText)
                            .font(.system(size: isVerified ? verifiedQuotaSize : quotaSize, weight: .black))
                            .tracking(isVerified ? -2.1 : -1.1)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                            .contentTransition(.numericText())

                        if isVerified {
                            Text(moduleCopy.currencyUnit)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(accent)
                        }
                    }
                }
                .padding(.top, 43)
            }
            .frame(height: 132)
        }
        .frame(height: 146)
        .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(Color(red: 0xFF / 255, green: 0xED / 255, blue: 0xD5 / 255).opacity(0.8), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
        .animation(.easeInOut(duration: 0.65), value: isVerified)
    }

    private var proofPill: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255))
            Text(stateCopy.verificationText)
                .font(.system(size: detailSize, weight: .semibold))
                .foregroundStyle(mutedWarmInk)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(Color(red: 0xFF / 255, green: 0xF7 / 255, blue: 0xED / 255))
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
    }
}

private struct GaugeFlightHead: View {
    let progress: CGFloat

    @State private var pulse = false

    var body: some View {
        GeometryReader { proxy in
            let radius = min(proxy.size.width / 2, proxy.size.height)
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height)

            ZStack {
                trailDot(
                    progress: max(progress - 0.13, 0),
                    radius: radius,
                    center: center,
                    size: 4,
                    opacity: 0.28
                )

                trailDot(
                    progress: max(progress - 0.065, 0),
                    radius: radius,
                    center: center,
                    size: 5,
                    opacity: 0.52
                )

                ZStack {
                    Circle()
                        .fill(Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255).opacity(0.18))
                        .frame(width: 34, height: 34)
                        .scaleEffect(pulse ? 1.32 : 0.82)
                        .opacity(pulse ? 0 : 0.9)

                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0xEA / 255, green: 0x58 / 255, blue: 0x0C / 255),
                                    Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 26, height: 26)
                        .shadow(
                            color: Color(red: 0xC2 / 255, green: 0x41 / 255, blue: 0x0C / 255).opacity(0.28),
                            radius: 6,
                            y: 2
                        )

                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(.white)
                        .rotationEffect(.degrees(84))
                }
                .position(gaugePoint(progress: progress, radius: radius, center: center))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.easeOut(duration: 1.35).repeatForever(autoreverses: false)) {
                pulse = true
            }
        }
    }

    private func trailDot(
        progress: CGFloat,
        radius: CGFloat,
        center: CGPoint,
        size: CGFloat,
        opacity: Double
    ) -> some View {
        Circle()
            .fill(Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255).opacity(opacity))
            .frame(width: size, height: size)
            .position(gaugePoint(progress: progress, radius: radius, center: center))
    }

    private func gaugePoint(progress: CGFloat, radius: CGFloat, center: CGPoint) -> CGPoint {
        let angle = Angle.degrees(180 + 180 * progress).radians
        return CGPoint(
            x: center.x + cos(angle) * radius,
            y: center.y + sin(angle) * radius
        )
    }
}

private struct GaugeArc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.maxY),
            radius: min(rect.width / 2, rect.height),
            startAngle: .degrees(180),
            endAngle: .degrees(360),
            clockwise: false
        )
        return path
    }
}

private struct BorrowApplyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
