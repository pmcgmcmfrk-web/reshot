import SwiftUI

struct AuthView: View {
    @StateObject private var viewModel = AuthViewModel()

    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()

            VStack(spacing: AppSpacing.xl) {
                Spacer()

                // Logo
                VStack(spacing: AppSpacing.md) {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 64))
                        .foregroundStyle(AppColors.accentGradient)

                    Text("Reshot")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(AppColors.textPrimary)

                    Text("Screenshot intent, automated")
                        .font(AppTypography.body)
                        .foregroundColor(AppColors.textSecondary)
                }

                Spacer()

                // Form
                VStack(spacing: AppSpacing.md) {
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
                        )

                    SecureField("Password", text: $viewModel.password)
                        .font(AppTypography.body)
                        .foregroundColor(AppColors.textPrimary)
                        .textContentType(.password)
                        .padding(AppSpacing.cardPadding)
                        .background(
                            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                                .fill(AppColors.bgSurface)
                        )

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.danger)
                    }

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
                                .fill(AppColors.accentPrimary)
                        )
                    }
                    .disabled(viewModel.isLoading)

                    Button {
                        viewModel.isSignUp.toggle()
                        viewModel.errorMessage = nil
                    } label: {
                        Text(viewModel.isSignUp ? "Already have an account? Sign In" : "Don't have an account? Sign Up")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.accentPrimary)
                    }
                }
                .padding(.horizontal, AppSpacing.lg)

                Spacer()
            }
        }
    }
}
