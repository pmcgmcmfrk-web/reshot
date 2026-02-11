import SwiftUI

struct AuthView: View {
    @StateObject private var viewModel = AuthViewModel()

    // Entrance animations
    @State private var logoVisible = false
    @State private var taglineVisible = false
    @State private var formVisible = false
    @State private var socialVisible = false

    // Animated background
    @State private var gradientPhase: CGFloat = 0

    var body: some View {
        ZStack {
            // Animated gradient background
            animatedBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // Logo section
                VStack(spacing: AppSpacing.md) {
                    // Animated icon with glow
                    ZStack {
                        // Glow layer
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 72, weight: .light))
                            .foregroundStyle(AppColors.accentGradient)
                            .blur(radius: 20)
                            .opacity(logoVisible ? 0.6 : 0)

                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 72, weight: .light))
                            .foregroundStyle(AppColors.accentGradient)
                    }
                    .scaleEffect(logoVisible ? 1 : 0.5)
                    .opacity(logoVisible ? 1 : 0)

                    Text("Reshot")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundColor(AppColors.textPrimary)
                        .opacity(taglineVisible ? 1 : 0)
                        .offset(y: taglineVisible ? 0 : 10)

                    Text("Screenshot intent, automated")
                        .font(AppTypography.body)
                        .foregroundColor(AppColors.textSecondary)
                        .opacity(taglineVisible ? 1 : 0)
                        .offset(y: taglineVisible ? 0 : 10)
                }
                .padding(.bottom, AppSpacing.xxl)

                Spacer()

                // Auth form
                VStack(spacing: AppSpacing.md) {
                    // Social auth buttons
                    VStack(spacing: AppSpacing.sm) {
                        // Apple Sign In
                        Button {
                            Task { await viewModel.signInWithApple() }
                        } label: {
                            HStack(spacing: AppSpacing.sm) {
                                Image(systemName: "apple.logo")
                                    .font(.system(size: 18))
                                Text("Continue with Apple")
                                    .font(AppTypography.button)
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(AppSpacing.cardPadding)
                            .background(
                                RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                    .fill(Color.white.opacity(0.12))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                                    )
                            )
                        }

                        // Google Sign In
                        Button {
                            Task { await viewModel.signInWithGoogle() }
                        } label: {
                            HStack(spacing: AppSpacing.sm) {
                                // Google "G" icon
                                Text("G")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.white)
                                Text("Continue with Google")
                                    .font(AppTypography.button)
                            }
                            .foregroundColor(AppColors.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(AppSpacing.cardPadding)
                            .background(
                                RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                    .fill(Color.white.opacity(0.08))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                    )
                            )
                        }
                    }
                    .opacity(socialVisible ? 1 : 0)
                    .offset(y: socialVisible ? 0 : 15)

                    // Divider
                    HStack {
                        Rectangle()
                            .fill(AppColors.textDisabled)
                            .frame(height: 0.5)
                        Text("or")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textDisabled)
                        Rectangle()
                            .fill(AppColors.textDisabled)
                            .frame(height: 0.5)
                    }
                    .opacity(formVisible ? 1 : 0)

                    // Email/password fields
                    VStack(spacing: AppSpacing.sm) {
                        TextField("Email", text: $viewModel.email)
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textPrimary)
                            .textContentType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(AppSpacing.cardPadding)
                            .background(
                                RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                    .fill(AppColors.bgSurface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                            .stroke(Color.white.opacity(0.06), lineWidth: 1)
                                    )
                            )

                        SecureField("Password", text: $viewModel.password)
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textPrimary)
                            .textContentType(.password)
                            .padding(AppSpacing.cardPadding)
                            .background(
                                RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                    .fill(AppColors.bgSurface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                            .stroke(Color.white.opacity(0.06), lineWidth: 1)
                                    )
                            )
                    }
                    .opacity(formVisible ? 1 : 0)
                    .offset(y: formVisible ? 0 : 15)

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.danger)
                            .transition(.opacity)
                    }

                    // Sign in button
                    Button {
                        Task { await viewModel.signIn() }
                    } label: {
                        Group {
                            if viewModel.isLoading {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text(viewModel.isSignUp ? "Create Account" : "Sign In")
                                    .font(AppTypography.button)
                            }
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(AppSpacing.cardPadding)
                        .background(
                            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                .fill(
                                    LinearGradient(
                                        colors: [AppColors.accentPrimary, AppColors.accentSecondary],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                    }
                    .disabled(viewModel.isLoading)
                    .opacity(formVisible ? 1 : 0)
                    .offset(y: formVisible ? 0 : 15)

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.isSignUp.toggle()
                            viewModel.errorMessage = nil
                        }
                    } label: {
                        Text(viewModel.isSignUp ? "Already have an account? Sign In" : "Don't have an account? Sign Up")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.accentPrimary)
                    }
                    .opacity(formVisible ? 1 : 0)
                }
                .padding(.horizontal, AppSpacing.xl)
                .padding(.bottom, AppSpacing.xxl)
            }
        }
        .onAppear {
            runEntranceAnimation()
        }
    }

    // MARK: - Animated Background

    private var animatedBackground: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                // Base dark background
                context.fill(
                    Path(CGRect(origin: .zero, size: size)),
                    with: .color(AppColors.bgPrimary)
                )

                // Animated aurora blobs
                let blobs: [(Color, CGFloat, CGFloat, CGFloat)] = [
                    (Color(hex: "7C5CFC"), 0.3, 0.25, 1.0),
                    (Color(hex: "3B82F6"), 0.7, 0.35, 1.5),
                    (Color(hex: "14B8A6"), 0.5, 0.65, 2.0),
                    (Color(hex: "7C5CFC"), 0.2, 0.75, 0.8),
                ]

                for (color, baseX, baseY, speed) in blobs {
                    let x = size.width * (baseX + 0.1 * sin(time * speed * 0.3))
                    let y = size.height * (baseY + 0.08 * cos(time * speed * 0.4))
                    let radius = size.width * 0.4

                    context.drawLayer { ctx in
                        ctx.opacity = 0.15
                        ctx.addFilter(.blur(radius: radius * 0.6))
                        ctx.fill(
                            Path(ellipseIn: CGRect(
                                x: x - radius / 2,
                                y: y - radius / 2,
                                width: radius,
                                height: radius
                            )),
                            with: .color(color)
                        )
                    }
                }
            }
        }
    }

    // MARK: - Entrance Animation

    private func runEntranceAnimation() {
        withAnimation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.2)) {
            logoVisible = true
        }
        withAnimation(.easeOut(duration: 0.6).delay(0.5)) {
            taglineVisible = true
        }
        withAnimation(.easeOut(duration: 0.6).delay(0.8)) {
            socialVisible = true
        }
        withAnimation(.easeOut(duration: 0.6).delay(1.0)) {
            formVisible = true
        }
    }
}
