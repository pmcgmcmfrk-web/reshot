import SwiftUI
import Photos

struct OnboardingView: View {
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding = false
    @State private var currentPage = 0
    @State private var appeared = false
    @State private var photoPermissionGranted = false

    private let totalPages = 4

    var body: some View {
        ZStack {
            // Animated gradient mesh background
            AnimatedAuroraBackground()
                .ignoresSafeArea()

            VStack(spacing: 0) {
                TabView(selection: $currentPage) {
                    WelcomePage(appeared: appeared)
                        .tag(0)

                    HowItWorksPage(appeared: appeared, isActive: currentPage == 1)
                        .tag(1)

                    PermissionPage(
                        appeared: appeared,
                        isActive: currentPage == 2,
                        permissionGranted: $photoPermissionGranted
                    )
                    .tag(2)

                    ReadyPage(appeared: appeared, isActive: currentPage == 3) {
                        withAnimation(.easeInOut(duration: 0.4)) {
                            hasCompletedOnboarding = true
                        }
                    }
                    .tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut(duration: 0.3), value: currentPage)

                // Page indicator + navigation
                OnboardingNavigation(
                    currentPage: $currentPage,
                    totalPages: totalPages,
                    canAdvancePastPermission: photoPermissionGranted,
                    onFinish: {
                        withAnimation(.easeInOut(duration: 0.4)) {
                            hasCompletedOnboarding = true
                        }
                    }
                )
                .padding(.bottom, AppSpacing.xxl)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) {
                appeared = true
            }
        }
    }
}

// MARK: - Animated Aurora Background

private struct AnimatedAuroraBackground: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate

                // Dark base
                context.fill(
                    Path(CGRect(origin: .zero, size: size)),
                    with: .color(AppColors.bgPrimary)
                )

                // Aurora blobs
                let blobs: [(Color, Double, Double, Double)] = [
                    (Color(hex: "7C5CFC").opacity(0.3), 0.3, 0.25, 1.0),
                    (Color(hex: "3B82F6").opacity(0.25), 0.7, 0.35, 1.3),
                    (Color(hex: "6D28D9").opacity(0.2), 0.5, 0.65, 0.8),
                    (Color(hex: "2563EB").opacity(0.15), 0.2, 0.75, 1.1),
                ]

                for (color, baseX, baseY, speed) in blobs {
                    let x = size.width * (baseX + 0.15 * sin(time * speed * 0.4))
                    let y = size.height * (baseY + 0.1 * cos(time * speed * 0.3))
                    let radius = size.width * 0.4

                    let rect = CGRect(
                        x: x - radius,
                        y: y - radius,
                        width: radius * 2,
                        height: radius * 2
                    )
                    context.fill(
                        Path(ellipseIn: rect),
                        with: .color(color)
                    )
                }
            }
            .blur(radius: 80)
        }
    }
}

// MARK: - Welcome Page

private struct WelcomePage: View {
    let appeared: Bool
    @State private var logoScale: CGFloat = 0.3
    @State private var logoOpacity: Double = 0
    @State private var titleOffset: CGFloat = 30
    @State private var titleOpacity: Double = 0
    @State private var taglineOffset: CGFloat = 30
    @State private var taglineOpacity: Double = 0

    var body: some View {
        VStack(spacing: AppSpacing.xl) {
            Spacer()

            // Logo
            Image(systemName: "camera.viewfinder")
                .font(.system(size: 80, weight: .light))
                .foregroundStyle(AppColors.accentGradient)
                .scaleEffect(logoScale)
                .opacity(logoOpacity)

            VStack(spacing: AppSpacing.md) {
                Text("Reshot")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundColor(AppColors.textPrimary)
                    .offset(y: titleOffset)
                    .opacity(titleOpacity)

                Text("Your screenshots, automated.")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(AppColors.textSecondary)
                    .offset(y: taglineOffset)
                    .opacity(taglineOpacity)
            }

            Spacer()
            Spacer()
        }
        .onChange(of: appeared) { _, newValue in
            guard newValue else { return }
            withAnimation(.spring(response: 0.7, dampingFraction: 0.7).delay(0.2)) {
                logoScale = 1.0
                logoOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.6).delay(0.5)) {
                titleOffset = 0
                titleOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.6).delay(0.7)) {
                taglineOffset = 0
                taglineOpacity = 1.0
            }
        }
    }
}

// MARK: - How It Works Page

private struct HowItWorksPage: View {
    let appeared: Bool
    let isActive: Bool

    @State private var stepsVisible = [false, false, false]
    @State private var headerOpacity: Double = 0

    private let steps: [(icon: String, title: String, description: String)] = [
        ("camera.on.rectangle", "Screenshot", "Take a screenshot of anything interesting"),
        ("sparkles", "AI Analysis", "Our AI understands what you captured"),
        ("bolt.fill", "Smart Actions", "Get instant actions tailored to your intent"),
    ]

    var body: some View {
        VStack(spacing: AppSpacing.xxl) {
            Spacer()

            Text("How It Works")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(AppColors.textPrimary)
                .opacity(headerOpacity)

            VStack(spacing: AppSpacing.lg) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    StepCard(
                        icon: step.icon,
                        title: step.title,
                        description: step.description,
                        stepNumber: index + 1,
                        isVisible: stepsVisible[index]
                    )
                }
            }
            .padding(.horizontal, AppSpacing.xl)

            Spacer()
            Spacer()
        }
        .onChange(of: isActive) { _, active in
            guard active else { return }
            withAnimation(.easeOut(duration: 0.4)) {
                headerOpacity = 1.0
            }
            for i in 0..<3 {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8).delay(0.2 + Double(i) * 0.15)) {
                    stepsVisible[i] = true
                }
            }
        }
    }
}

private struct StepCard: View {
    let icon: String
    let title: String
    let description: String
    let stepNumber: Int
    let isVisible: Bool

    var body: some View {
        HStack(spacing: AppSpacing.lg) {
            ZStack {
                Circle()
                    .fill(AppColors.accentPrimary.opacity(0.15))
                    .frame(width: 52, height: 52)

                Image(systemName: icon)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(AppColors.accentGradient)
            }

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(title)
                    .font(AppTypography.cardTitle)
                    .foregroundColor(AppColors.textPrimary)

                Text(description)
                    .font(AppTypography.caption)
                    .foregroundColor(AppColors.textSecondary)
            }

            Spacer()
        }
        .padding(AppSpacing.cardPadding)
        .background(glassCardBackground)
        .scaleEffect(isVisible ? 1.0 : 0.9)
        .opacity(isVisible ? 1.0 : 0)
        .offset(x: isVisible ? 0 : -20)
    }

    @ViewBuilder
    private var glassCardBackground: some View {
        if #available(iOS 26, *) {
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: AppSpacing.cornerRadius))
        } else {
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(.ultraThinMaterial)
        }
    }
}

// MARK: - Permission Page

private struct PermissionPage: View {
    let appeared: Bool
    let isActive: Bool
    @Binding var permissionGranted: Bool

    @State private var contentOpacity: Double = 0
    @State private var buttonScale: CGFloat = 0.9
    @State private var showCheckmark = false
    @State private var isRequesting = false

    var body: some View {
        VStack(spacing: AppSpacing.xxl) {
            Spacer()

            VStack(spacing: AppSpacing.lg) {
                Image(systemName: permissionGranted ? "checkmark.shield.fill" : "photo.on.rectangle.angled")
                    .font(.system(size: 64, weight: .light))
                    .foregroundStyle(permissionGranted ? Color(hex: "34D399") : AppColors.accentPrimary)
                    .contentTransition(.symbolEffect(.replace))

                Text("Photo Library Access")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(AppColors.textPrimary)

                Text("We detect new screenshots instantly to analyze them with AI and create smart automations for you.")
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppSpacing.xxl)
            }
            .opacity(contentOpacity)

            // Benefits list
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                BenefitRow(icon: "bolt.fill", text: "Instant screenshot detection")
                BenefitRow(icon: "brain", text: "AI-powered content analysis")
                BenefitRow(icon: "lock.shield", text: "Your photos stay on device")
            }
            .padding(.horizontal, AppSpacing.xxl + AppSpacing.lg)
            .opacity(contentOpacity)

            Spacer()

            // Permission button
            if !permissionGranted {
                Button {
                    requestPhotoAccess()
                } label: {
                    HStack(spacing: AppSpacing.sm) {
                        if isRequesting {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "photo.badge.plus")
                            Text("Allow Access")
                        }
                    }
                    .font(AppTypography.button)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(AppSpacing.cardPadding)
                    .background(permissionButtonBackground)
                }
                .scaleEffect(buttonScale)
                .disabled(isRequesting)
                .padding(.horizontal, AppSpacing.xxl)
            } else {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(AppColors.success)
                    Text("Access Granted")
                        .font(AppTypography.button)
                        .foregroundColor(AppColors.success)
                }
                .transition(.scale.combined(with: .opacity))
            }

            Spacer()
        }
        .onChange(of: isActive) { _, active in
            guard active else { return }
            withAnimation(.easeOut(duration: 0.5).delay(0.1)) {
                contentOpacity = 1.0
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.3)) {
                buttonScale = 1.0
            }
            checkCurrentPermission()
        }
    }

    @ViewBuilder
    private var permissionButtonBackground: some View {
        if #available(iOS 26, *) {
            Capsule()
                .fill(AppColors.accentPrimary)
                .glassEffect(.regular.interactive(), in: .capsule)
        } else {
            Capsule()
                .fill(AppColors.accentPrimary)
        }
    }

    private func checkCurrentPermission() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if status == .authorized || status == .limited {
            permissionGranted = true
        }
    }

    private func requestPhotoAccess() {
        isRequesting = true
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            DispatchQueue.main.async {
                isRequesting = false
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    permissionGranted = (status == .authorized || status == .limited)
                }
            }
        }
    }
}

private struct BenefitRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppColors.accentGradient)
                .frame(width: 24)

            Text(text)
                .font(AppTypography.body)
                .foregroundColor(AppColors.textSecondary)
        }
    }
}

// MARK: - Ready Page

private struct ReadyPage: View {
    let appeared: Bool
    let isActive: Bool
    let onGetStarted: () -> Void

    @State private var checkmarkScale: CGFloat = 0
    @State private var checkmarkOpacity: Double = 0
    @State private var textOpacity: Double = 0
    @State private var buttonOpacity: Double = 0
    @State private var confettiVisible = false

    var body: some View {
        VStack(spacing: AppSpacing.xxl) {
            Spacer()

            ZStack {
                // Glow behind checkmark
                Circle()
                    .fill(AppColors.success.opacity(0.2))
                    .frame(width: 120, height: 120)
                    .blur(radius: 30)
                    .scaleEffect(checkmarkScale)

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 80, weight: .light))
                    .foregroundColor(AppColors.success)
                    .scaleEffect(checkmarkScale)
                    .opacity(checkmarkOpacity)
            }

            VStack(spacing: AppSpacing.md) {
                Text("You're All Set!")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(AppColors.textPrimary)

                Text("Start taking screenshots and let Reshot handle the rest.")
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppSpacing.xxl)
            }
            .opacity(textOpacity)

            Spacer()

            Button(action: onGetStarted) {
                Text("Get Started")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(AppSpacing.cardPadding)
                    .background(getStartedButtonBackground)
            }
            .opacity(buttonOpacity)
            .padding(.horizontal, AppSpacing.xxl)

            Spacer()
        }
        .onChange(of: isActive) { _, active in
            guard active else { return }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(0.1)) {
                checkmarkScale = 1.0
                checkmarkOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.4)) {
                textOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.6)) {
                buttonOpacity = 1.0
            }
        }
    }

    @ViewBuilder
    private var getStartedButtonBackground: some View {
        if #available(iOS 26, *) {
            Capsule()
                .fill(AppColors.accentPrimary)
                .glassEffect(.regular.interactive(), in: .capsule)
        } else {
            Capsule()
                .fill(AppColors.accentPrimary)
        }
    }
}

// MARK: - Navigation

private struct OnboardingNavigation: View {
    @Binding var currentPage: Int
    let totalPages: Int
    let canAdvancePastPermission: Bool
    let onFinish: () -> Void

    var body: some View {
        HStack {
            // Skip button (hidden on last page)
            if currentPage < totalPages - 1 {
                Button("Skip") {
                    withAnimation { currentPage = totalPages - 1 }
                }
                .font(AppTypography.button)
                .foregroundColor(AppColors.textSecondary)
            } else {
                Spacer().frame(width: 60)
            }

            Spacer()

            // Page indicators
            HStack(spacing: AppSpacing.sm) {
                ForEach(0..<totalPages, id: \.self) { index in
                    Capsule()
                        .fill(index == currentPage ? AppColors.accentPrimary : AppColors.textDisabled)
                        .frame(width: index == currentPage ? 24 : 8, height: 8)
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: currentPage)
                }
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
            .background(pageIndicatorBackground)

            Spacer()

            // Next button
            if currentPage < totalPages - 1 {
                Button {
                    withAnimation { currentPage += 1 }
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(AppColors.textPrimary)
                        .frame(width: 44, height: 44)
                        .background(nextButtonBackground)
                }
            } else {
                Spacer().frame(width: 60)
            }
        }
        .padding(.horizontal, AppSpacing.xl)
    }

    @ViewBuilder
    private var pageIndicatorBackground: some View {
        if #available(iOS 26, *) {
            Capsule()
                .fill(.clear)
                .glassEffect(.regular, in: .capsule)
        } else {
            Capsule()
                .fill(.ultraThinMaterial)
        }
    }

    @ViewBuilder
    private var nextButtonBackground: some View {
        if #available(iOS 26, *) {
            Circle()
                .fill(.clear)
                .glassEffect(.regular.interactive(), in: .circle)
        } else {
            Circle()
                .fill(.ultraThinMaterial)
        }
    }
}
