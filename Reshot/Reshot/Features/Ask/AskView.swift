import SwiftUI

struct AskView: View {
    @StateObject private var viewModel = AskViewModel()
    @FocusState private var isInputFocused: Bool

    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                HStack {
                    Text("Ask")
                        .font(AppTypography.screenTitle)
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()
                    if !viewModel.messages.isEmpty {
                        Button {
                            viewModel.clearChat()
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .foregroundColor(AppColors.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.top, AppSpacing.sm)

                if viewModel.messages.isEmpty {
                    // Welcome state
                    Spacer()
                    VStack(spacing: AppSpacing.xl) {
                        ThinkingOrb()
                            .frame(width: 64, height: 64)

                        Text("Ask anything about\nyour screenshots")
                            .font(AppTypography.screenTitle)
                            .foregroundColor(AppColors.textPrimary)
                            .multilineTextAlignment(.center)

                        if #available(iOS 26, *) {
                            GlassEffectContainer(spacing: AppSpacing.sm) {
                                VStack(spacing: AppSpacing.sm) {
                                    SuggestionChip(text: "What products have I saved?") {
                                        viewModel.sendMessage("What products have I saved?")
                                    }
                                    SuggestionChip(text: "Summarize my travel plans") {
                                        viewModel.sendMessage("Summarize my travel plans")
                                    }
                                    SuggestionChip(text: "Find the recipe I screenshotted") {
                                        viewModel.sendMessage("Find the recipe I screenshotted")
                                    }
                                }
                            }
                        } else {
                            VStack(spacing: AppSpacing.sm) {
                                SuggestionChip(text: "What products have I saved?") {
                                    viewModel.sendMessage("What products have I saved?")
                                }
                                SuggestionChip(text: "Summarize my travel plans") {
                                    viewModel.sendMessage("Summarize my travel plans")
                                }
                                SuggestionChip(text: "Find the recipe I screenshotted") {
                                    viewModel.sendMessage("Find the recipe I screenshotted")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, AppSpacing.lg)
                    Spacer()
                } else {
                    // Chat messages
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: AppSpacing.md) {
                                ForEach(viewModel.messages) { message in
                                    ChatBubble(message: message)
                                        .id(message.id)
                                }
                                if viewModel.isThinking {
                                    HStack {
                                        ThinkingOrb()
                                            .frame(width: 32, height: 32)
                                        Text("Thinking...")
                                            .font(AppTypography.caption)
                                            .foregroundColor(AppColors.textSecondary)
                                        Spacer()
                                    }
                                    .padding(.horizontal, AppSpacing.lg)
                                    .id("thinking")
                                }
                            }
                            .padding(.vertical, AppSpacing.md)
                        }
                        .onChange(of: viewModel.messages.count) {
                            withAnimation {
                                proxy.scrollTo(viewModel.messages.last?.id, anchor: .bottom)
                            }
                        }
                        .onChange(of: viewModel.isThinking) {
                            if viewModel.isThinking {
                                withAnimation {
                                    proxy.scrollTo("thinking", anchor: .bottom)
                                }
                            }
                        }
                    }
                }

                // Input bar
                HStack(spacing: AppSpacing.sm) {
                    TextField("Ask about your screenshots...", text: $viewModel.inputText)
                        .font(AppTypography.body)
                        .foregroundColor(AppColors.textPrimary)
                        .padding(.horizontal, AppSpacing.md)
                        .padding(.vertical, AppSpacing.sm)
                        .background(
                            RoundedRectangle(cornerRadius: 20)
                                .fill(AppColors.bgSurface)
                        )
                        .focused($isInputFocused)
                        .onSubmit {
                            viewModel.sendMessage(viewModel.inputText)
                        }

                    Button {
                        viewModel.sendMessage(viewModel.inputText)
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(
                                viewModel.inputText.isEmpty
                                ? AnyShapeStyle(AppColors.textDisabled)
                                : AnyShapeStyle(AppColors.accentGradient)
                            )
                    }
                    .disabled(viewModel.inputText.isEmpty || viewModel.isThinking)
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.vertical, AppSpacing.sm)
                .modifier(GlassInputBarModifier())
            }
        }
    }
}

struct SuggestionChip: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if #available(iOS 26, *) {
                Text(text)
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textPrimary)
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.vertical, AppSpacing.sm)
                    .frame(maxWidth: .infinity)
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: AppSpacing.cornerRadius))
            } else {
                Text(text)
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textPrimary)
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.vertical, AppSpacing.sm)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                            .fill(AppColors.bgSurface)
                            .overlay(
                                RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
                            )
                    )
            }
        }
    }
}

struct ChatBubble: View {
    let message: LocalChatMessage

    var body: some View {
        HStack {
            if message.role == "user" { Spacer(minLength: 60) }

            VStack(alignment: message.role == "user" ? .trailing : .leading, spacing: AppSpacing.xs) {
                Text(message.content)
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textPrimary)
                    .padding(AppSpacing.cardPadding)
                    .background(
                        RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                            .fill(message.role == "user"
                                  ? AppColors.accentPrimary.opacity(0.3)
                                  : AppColors.bgSurface)
                    )
            }

            if message.role == "assistant" { Spacer(minLength: 60) }
        }
        .padding(.horizontal, AppSpacing.lg)
    }
}
