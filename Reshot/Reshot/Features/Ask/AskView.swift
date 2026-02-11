import SwiftUI

struct AskView: View {
    @StateObject private var viewModel = AskViewModel()
    @FocusState private var isInputFocused: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isDemoMode) private var isDemoMode

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    if viewModel.messages.isEmpty {
                        // Welcome state
                        Spacer()
                        VStack(spacing: AppSpacing.xl) {
                            ThinkingOrb()
                                .frame(width: 64, height: 64)

                            Text("Ask anything about\nyour screenshots")
                                .font(AppTypography.title2)
                                .foregroundColor(AppColors.textPrimary)
                                .multilineTextAlignment(.center)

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
                                    .fill(AppColors.backgroundSecondary)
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
                                    ? AnyShapeStyle(AppColors.textTertiary)
                                    : AnyShapeStyle(AppColors.accentGradient)
                                )
                        }
                        .disabled(viewModel.inputText.isEmpty || viewModel.isThinking)
                    }
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.vertical, AppSpacing.sm)
                    .background(AppColors.background)
                }
            }
            .navigationTitle("Ask")
            .onAppear {
                viewModel.isDemoMode = isDemoMode
            }
            .toolbar {
                if !viewModel.messages.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            viewModel.clearChat()
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .foregroundColor(AppColors.textSecondary)
                        }
                    }
                }
            }
        }
    }
}

struct SuggestionChip: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(AppTypography.body)
                .foregroundColor(AppColors.textSecondary)
                .padding(.horizontal, AppSpacing.lg)
                .padding(.vertical, AppSpacing.sm)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .fill(AppColors.backgroundSecondary)
                )
        }
    }
}

struct ChatBubble: View {
    let message: LocalChatMessage
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack {
            if message.role == "user" { Spacer(minLength: 60) }

            VStack(alignment: message.role == "user" ? .trailing : .leading, spacing: AppSpacing.xs) {
                Text(message.content)
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textPrimary)
                    .padding(AppSpacing.cardPadding)
                    .background(bubbleBackground)
            }

            if message.role == "assistant" { Spacer(minLength: 60) }
        }
        .padding(.horizontal, AppSpacing.lg)
    }

    @ViewBuilder
    private var bubbleBackground: some View {
        if message.role == "user" {
            // User: grey bubble
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.backgroundSecondary)
        } else {
            // AI: white/dark bubble with accent left bar and border
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.cardBackground)
                .overlay(
                    HStack(spacing: 0) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(AppColors.accentPrimary)
                            .frame(width: 3)
                        Spacer()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadius))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .stroke(AppColors.separator, lineWidth: 0.5)
                )
        }
    }
}
