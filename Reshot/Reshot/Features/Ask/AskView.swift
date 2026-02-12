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
                                SuggestionChip(text: "📊 Summarize my week") {
                                    viewModel.sendMessage("Summarize my week in screenshots")
                                }
                                SuggestionChip(text: "🛍️ What products have I saved?") {
                                    viewModel.sendMessage("What products have I saved?")
                                }
                                SuggestionChip(text: "✈️ Any upcoming travel?") {
                                    viewModel.sendMessage("Do I have any upcoming flights or travel?")
                                }
                                SuggestionChip(text: "🍝 Find my saved recipe") {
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
                                    
                                    // Tool action indicator
                                    if let toolAction = viewModel.currentToolAction {
                                        HStack(spacing: 8) {
                                            ProgressView()
                                                .controlSize(.small)
                                            Text(toolAction)
                                                .font(AppTypography.caption)
                                                .foregroundColor(AppColors.accentPrimary)
                                            Spacer()
                                        }
                                        .padding(.horizontal, AppSpacing.lg)
                                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                                        .id("tool-action")
                                    } else if viewModel.isThinking {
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
                            .onChange(of: viewModel.messages.last?.content) {
                                // Auto-scroll during streaming
                                if viewModel.messages.last?.isStreaming == true {
                                    proxy.scrollTo(viewModel.messages.last?.id, anchor: .bottom)
                                }
                            }
                            .onChange(of: viewModel.currentToolAction) {
                                if viewModel.currentToolAction != nil {
                                    withAnimation {
                                        proxy.scrollTo("tool-action", anchor: .bottom)
                                    }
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
        Button {
            let impact = UIImpactFeedbackGenerator(style: .light)
            impact.impactOccurred()
            action()
        } label: {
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
                .overlay(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .stroke(AppColors.separator, lineWidth: 0.5)
                )
        }
        .buttonStyle(ChipButtonStyle())
    }
}

private struct ChipButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.7 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct ChatBubble: View {
    let message: LocalChatMessage
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack {
            if message.role == "user" { Spacer(minLength: 60) }

            VStack(alignment: message.role == "user" ? .trailing : .leading, spacing: AppSpacing.xs) {
                // Tool actions (show above the message for assistant)
                if message.role == "assistant" && !message.toolActions.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(message.toolActions) { action in
                            HStack(spacing: 6) {
                                Image(systemName: toolIcon(for: action.tool))
                                    .font(.system(size: 10))
                                    .foregroundColor(AppColors.accentPrimary)
                                Text(action.description)
                                    .font(.system(size: 11))
                                    .foregroundColor(AppColors.textTertiary)
                                if let result = action.result {
                                    Text("· \(result)")
                                        .font(.system(size: 11))
                                        .foregroundColor(AppColors.textTertiary)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 2)
                }
                
                Group {
                    if message.isStreaming {
                        Text(message.content + "▊")
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textPrimary)
                    } else {
                        Text(markdownAttributed(message.content))
                            .font(AppTypography.body)
                    }
                }
                .tint(AppColors.accentPrimary)
                .padding(AppSpacing.cardPadding)
                .background(bubbleBackground)
            }

            if message.role == "assistant" { Spacer(minLength: 60) }
        }
        .padding(.horizontal, AppSpacing.lg)
    }
    
    private func markdownAttributed(_ string: String) -> AttributedString {
        // Convert _italic_ (underscore) to *italic* (asterisk) for CommonMark compatibility
        let normalized = string.replacingOccurrences(
            of: #"(?<!\w)_(.+?)_(?!\w)"#,
            with: "*$1*",
            options: .regularExpression
        )
        if let attributed = try? AttributedString(markdown: normalized, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            return attributed
        }
        return AttributedString(string)
    }

    private func toolIcon(for tool: String) -> String {
        switch tool {
        case "web_search": return "magnifyingglass"
        case "web_fetch": return "globe"
        case "query_screenshots": return "photo.stack"
        case "get_screenshot_detail": return "doc.text.magnifyingglass"
        case "create_automation": return "bolt.fill"
        case "manage_collection": return "folder.badge.plus"
        default: return "gear"
        }
    }

    @ViewBuilder
    private var bubbleBackground: some View {
        if message.role == "user" {
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.backgroundSecondary)
        } else {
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
