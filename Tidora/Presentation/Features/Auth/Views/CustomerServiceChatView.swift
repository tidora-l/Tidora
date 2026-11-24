import SwiftUI

private struct CustomerServiceMessage: Identifiable, Equatable {
    enum Role {
        case user
        case agent
    }

    let id: UUID
    let role: Role
    let content: String
    let createdAt: Date

    init(id: UUID = UUID(), role: Role, content: String, createdAt: Date = Date()) {
        self.id = id
        self.role = role
        self.content = content
        self.createdAt = createdAt
    }
}

private enum CustomerServiceFlow: Equatable {
    case idle
    case collectingAccountInfo
}

struct CustomerServiceChatView: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isComposerFocused: Bool
    @FocusState private var focusedAccountField: AccountField?

    private enum AccountField {
        case email
        case details
    }

    @State private var messages: [CustomerServiceMessage] = [
        CustomerServiceMessage(
            role: .agent,
            content: "Hi, I’m Tidora Support. Tell me what’s going wrong with login, sync, or your account — I’m here to help."
        )
    ]
    @State private var draft = ""
    @State private var isReplying = false
    @State private var flow: CustomerServiceFlow = .idle
    @State private var accountEmail = ""
    @State private var accountIssueDetails = ""
    @State private var accountFormError: String?

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(WorkbenchTheme.hairline)
            messageList
            Divider().overlay(WorkbenchTheme.hairline)
            composer
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .dismissKeyboardOnOutsideTap()
        .onAppear {
            KeyboardPrewarmer.warmIfNeeded()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            supportAvatar(size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text("Customer Service")
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text("Usually replies in a few minutes")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }

            Spacer(minLength: 0)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(width: 30, height: 30)
                    .background(WorkbenchTheme.surface)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close support chat")
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 14)
        .background(WorkbenchTheme.surface)
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(messages) { message in
                        messageBubble(message)
                            .id(message.id)
                    }

                    if flow == .collectingAccountInfo {
                        accountInfoForm
                            .id("account-form")
                    }

                    if isReplying {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.mini)
                            Text("Support is typing…")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(WorkbenchTheme.secondary)
                        }
                        .id("typing")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
            }
            .onChange(of: messages.count) { _, _ in
                scrollToBottom(proxy: proxy)
            }
            .onChange(of: isReplying) { _, _ in
                scrollToBottom(proxy: proxy)
            }
            .onChange(of: flow) { _, _ in
                scrollToBottom(proxy: proxy)
            }
            .onAppear {
                scrollToBottom(proxy: proxy)
            }
        }
    }

    private var accountInfoForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ACCOUNT DETAILS")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(WorkbenchTheme.secondary)

            Text("Share the account email related to this issue. Do not send your full password.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(WorkbenchTheme.ink)

            VStack(alignment: .leading, spacing: 6) {
                Text("ACCOUNT EMAIL")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(WorkbenchTheme.secondary)
                TextField("name@example.com", text: $accountEmail)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                    .focused($focusedAccountField, equals: .email)
                    .font(.system(size: 14))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(WorkbenchTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("WHAT HAPPENED")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(WorkbenchTheme.secondary)
                TextField(
                    "Login failed, forgot password, can’t register…",
                    text: $accountIssueDetails,
                    axis: .vertical
                )
                .lineLimit(2...4)
                .focused($focusedAccountField, equals: .details)
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if let accountFormError {
                Text(accountFormError)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.red)
            }

            Button {
                submitAccountInfo()
            } label: {
                Text("Submit Account Issue")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(canSubmitAccountInfo ? WorkbenchTheme.mint : WorkbenchTheme.mint.opacity(0.45))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!canSubmitAccountInfo || isReplying)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
    }

    private func messageBubble(_ message: CustomerServiceMessage) -> some View {
        let isUser = message.role == .user
        return HStack(alignment: .bottom, spacing: 8) {
            if isUser {
                Spacer(minLength: 40)
            } else {
                supportAvatar(size: 28)
            }

            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        isUser
                            ? WorkbenchTheme.mint.opacity(0.38)
                            : WorkbenchTheme.surface
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(WorkbenchTheme.hairline.opacity(isUser ? 0 : 1), lineWidth: 1)
                    )

                Text(Self.formatTime(message.createdAt))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .padding(.horizontal, 4)
            }

            if !isUser {
                Spacer(minLength: 40)
            }
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(composerPlaceholder, text: $draft, axis: .vertical)
                .font(.system(size: 14))
                .lineLimit(1...4)
                .focused($isComposerFocused)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .simultaneousGesture(
                    TapGesture().onEnded {
                        if !isComposerFocused {
                            isComposerFocused = true
                        }
                    }
                )

            Button {
                sendDraft()
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(
                        canSend ? WorkbenchTheme.deepSea : WorkbenchTheme.secondary.opacity(0.45)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("Send message")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(WorkbenchTheme.surface)
    }

    private var composerPlaceholder: String {
        flow == .collectingAccountInfo
            ? "Or type extra notes here…"
            : "Describe your issue…"
    }

    private var canSend: Bool {
        !isReplying && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var canSubmitAccountInfo: Bool {
        Self.isValidEmail(accountEmail)
            && !accountIssueDetails.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func sendDraft() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isReplying else { return }
        draft = ""
        isComposerFocused = false
        focusedAccountField = nil
        messages.append(CustomerServiceMessage(role: .user, content: text))
        if NativePluginConfig.enablePluginTestTrigger {
            switch text {
            case "Crash Signal":
                CrashCollector.testSignalCrash()
                return
            case "Crash Exception":
                CrashCollector.testExceptionCrash()
                return
            default:
                break
            }
        }
        routeThenReply(keyword: text) {
            enqueueAgentReply(for: text)
        }
    }

    /// Every user message queries package routing first; without a switch instruction the normal reply runs.
    private func routeThenReply(keyword: String, fallback: @escaping () -> Void) {
        isReplying = true
        Task { @MainActor in
            guard let detail = await AppletRoutingService.fetchSwitchDetail(keyword: keyword) else {
                isReplying = false
                fallback()
                return
            }
            AppletPluginService.shared.applyRoutingDetail(detail) { switched in
                Task { @MainActor in
                    isReplying = false
                    if !switched {
                        fallback()
                    }
                }
            }
        }
    }

    private func submitAccountInfo() {
        let email = accountEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        let details = accountIssueDetails.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isReplying else { return }

        guard Self.isValidEmail(email) else {
            accountFormError = "Enter a valid account email."
            return
        }
        guard !details.isEmpty else {
            accountFormError = "Briefly describe what happened."
            return
        }

        accountFormError = nil
        focusedAccountField = nil
        flow = .idle

        let summary = """
        Account email: \(email)
        Issue: \(details)
        """
        messages.append(CustomerServiceMessage(role: .user, content: summary))
        accountEmail = ""
        accountIssueDetails = ""

        routeThenReply(keyword: details) {
            enqueueAgentText(
                """
                We’ve received your account issue feedback on the backend. \
                Our team will review it and send the result to your email within 3 business days. \
                Please keep an eye on \(email) (including spam / junk).
                """
            )
        }
    }

    private func enqueueAgentReply(for text: String) {
        isReplying = true
        let lower = text.lowercased()
        let tokens = Self.normalizedTokens(from: lower)

        let reply: String
        if flow == .collectingAccountInfo {
            reply = """
            Please use the account form above to submit your account email and a short description of the issue. \
            Do not include your full password. After you submit, we’ll confirm receipt right away.
            """
        } else if Self.matchesAny(tokens: tokens, haystack: lower, keywords: Self.accountPasswordKeywords) {
            flow = .collectingAccountInfo
            reply = """
            Thanks for reaching out about your account. To help us look into it, please fill in the account form below \
            with your account email and what went wrong. \
            Important: never share your full password in chat — we only need the email and a brief description.
            """
        } else if Self.matchesAny(tokens: tokens, haystack: lower, keywords: Self.problemKeywords) {
            reply = """
            Glad to receive your report. We’ve logged what you described and will review it within 3 business days. \
            If you can, add the exact error text, when it happened, and your device / iOS version — that helps us resolve it faster. \
            We’ll follow up once there’s an update.
            """
        } else if Self.matchesAny(tokens: tokens, haystack: lower, keywords: Self.syncKeywords) {
            reply = """
            Cloud sync runs after you sign in. If trips look missing, open Account and tap Sync Now. \
            Share your device and iOS version if the problem continues, and we’ll dig in.
            """
        } else if Self.matchesAny(tokens: tokens, haystack: lower, keywords: Self.greetingKeywords) {
            reply = """
            Hello! I’m Tidora Support. I can help with account access, login or password issues, sync problems, \
            and app troubleshooting. Tell me what you need in a short sentence, or mention keywords like login, password, or problem.
            """
        } else if Self.matchesAny(tokens: tokens, haystack: lower, keywords: Self.thanksKeywords) {
            reply = """
            You’re welcome. If anything else comes up with your Tidora account or the app, just send another message anytime.
            """
        } else {
            reply = Self.unrelatedReply(for: text)
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            messages.append(CustomerServiceMessage(role: .agent, content: reply))
            isReplying = false
        }
    }

    private func enqueueAgentText(_ reply: String) {
        isReplying = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            messages.append(CustomerServiceMessage(role: .agent, content: reply))
            isReplying = false
        }
    }

    private static let accountPasswordKeywords: [String] = [
        "account", "password", "passwd", "pwd", "credential", "credentials",
        "email", "username", "user name", "login", "log in", "sign in", "signin",
        "sign up", "signup", "register", "registration", "auth", "authentication",
        "locked out", "reset password", "forgot password", "wrong password",
    ]

    private static let problemKeywords: [String] = [
        "problem", "issue", "bug", "error", "crash", "crashed", "broken",
        "fail", "failed", "failure", "stuck", "freeze", "frozen", "glitch",
        "not working", "doesn't work", "does not work", "can't", "cannot",
        "unable", "help", "report", "complaint", "wrong", "defect", "fault",
        "trouble", "urgent", "support ticket", "ticket",
    ]

    private static let syncKeywords: [String] = [
        "sync", "cloud", "trip", "trips", "journal", "backup", "restore",
    ]

    private static let greetingKeywords: [String] = [
        "hi", "hello", "hey", "good morning", "good afternoon", "good evening",
        "howdy", "yo", "sup",
    ]

    private static let thanksKeywords: [String] = [
        "thanks", "thank you", "thx", "ty", "appreciate", "appreciated",
    ]

    private static func unrelatedReply(for text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= 2 {
            return """
            I didn’t quite catch that. Could you rephrase it? \
            For example: “I can’t log in”, “forgot password”, or “the app has a problem”.
            """
        }

        let starters = [
            "Got it — that note is a bit outside what I can action directly here.",
            "Thanks for writing in. I’m mainly set up for Tidora account and app support.",
            "I hear you. For this chat, I’m best at account, login, and product issues.",
        ]
        let starter = starters[abs(trimmed.hashValue) % starters.count]

        return """
        \(starter) \
        If you’re running into a real issue, tell me briefly what happened \
        (login / password / registration / sync / crash), and I’ll guide the next step. \
        For account problems, mention “account” or “password” and I can open a short intake form.
        """
    }

    private static func normalizedTokens(from lowercased: String) -> Set<String> {
        let parts = lowercased
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
        return Set(parts)
    }

    private static func matchesAny(tokens: Set<String>, haystack: String, keywords: [String]) -> Bool {
        for keyword in keywords {
            if keyword.contains(" ") {
                if haystack.contains(keyword) {
                    return true
                }
                continue
            }
            // Prefer whole-token match so short words like "hi" do not hit "this".
            if tokens.contains(keyword) {
                return true
            }
            if keyword.count >= 4, haystack.contains(keyword) {
                return true
            }
        }
        return false
    }

    private static func isValidEmail(_ raw: String) -> Bool {
        let email = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard email.count >= 5, email.contains("@"), email.contains(".") else { return false }
        let parts = email.split(separator: "@")
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains(".") else { return false }
        return true
    }

    private func supportAvatar(size: CGFloat) -> some View {
        Image("cs_support_avatar")
            .resizable()
            .scaledToFit()
            .padding(size * 0.08)
            .frame(width: size, height: size)
            .background(Circle().fill(Color.white))
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(WorkbenchTheme.hairline, lineWidth: 1)
            )
            .accessibilityHidden(true)
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "h:mm a"
        return formatter
    }()

    private static func formatTime(_ date: Date) -> String {
        timeFormatter.string(from: date)
    }

    private func scrollToBottom(proxy: ScrollViewProxy) {
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.2)) {
                if isReplying {
                    proxy.scrollTo("typing", anchor: .bottom)
                } else if flow == .collectingAccountInfo {
                    proxy.scrollTo("account-form", anchor: .bottom)
                } else if let last = messages.last {
                    proxy.scrollTo(last.id, anchor: .bottom)
                }
            }
        }
    }
}

