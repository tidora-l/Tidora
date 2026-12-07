import SwiftUI

struct FishingChatOverlay: View {
    @Bindable var viewModel: WorkbenchViewModel
    @FocusState private var isComposerFocused: Bool
    @State private var detailTrip: TripSession?

    var body: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture {
                    if isComposerFocused {
                        isComposerFocused = false
                    } else {
                        viewModel.closeFishingChat()
                    }
                }

            VStack(spacing: 0) {
                header
                Divider().overlay(WorkbenchTheme.hairline)
                messageList
                Divider().overlay(WorkbenchTheme.hairline)
                recommendationChip
                composer
            }
            .frame(maxWidth: 360)
            .frame(maxHeight: 520)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: .black.opacity(0.22), radius: 28, y: 12)
            .padding(.horizontal, 22)
            .transition(.scale(scale: 0.94).combined(with: .opacity))
            .dismissKeyboardOnOutsideTap()
        }
        .sheet(item: $detailTrip) { trip in
            SavedTripDetailView(
                trip: trip,
                weatherSnapshot: viewModel.chatWeatherSnapshot(for: trip.id)
            )
        }
    }

    private var recommendationChip: some View {
        Button {
            isComposerFocused = false
            viewModel.sendSpotRecommendation()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 11, weight: .semibold))
                Text(WorkbenchViewModel.spotRecommendationChipTitle)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(WorkbenchTheme.deepSea)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(WorkbenchTheme.mint.opacity(0.22))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isSendingChat)
        .opacity(viewModel.isSendingChat ? 0.5 : 1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .accessibilityLabel(WorkbenchViewModel.spotRecommendationChipTitle)
    }

    private func recommendedTripCard(_ trip: TripSession) -> some View {
        let catchCount = trip.catches.reduce(0) { $0 + $1.quantity }
        return Button {
            isComposerFocused = false
            detailTrip = trip
        } label: {
            HStack(spacing: 12) {
                Group {
                    if trip.catches.isEmpty {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(WorkbenchTheme.mint.opacity(0.16))
                                .frame(width: 44, height: 44)
                            WorkbenchIcon(icon: .bucket, size: 22, color: WorkbenchTheme.deepSea.opacity(0.45))
                        }
                    } else {
                        CatchPhotoStack(catches: trip.catches, size: 44, maxVisible: 2)
                    }
                }
                .frame(width: 52, height: 48, alignment: .bottomLeading)

                VStack(alignment: .leading, spacing: 3) {
                    Text(trip.spot?.name ?? "Unspecified spot")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .lineLimit(1)
                    Text(Self.formatTripDate(trip.startedAt))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    Text(catchCount == 0 ? "Skunked" : (catchCount == 1 ? "1 catch" : "\(catchCount) catches"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            .padding(10)
            .background(WorkbenchTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(WorkbenchTheme.hairline, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open trip at \(trip.spot?.name ?? "unspecified spot")")
    }

    private static func formatTripDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, yyyy · h:mm a"
        return formatter.string(from: date)
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(WorkbenchTheme.mint.opacity(0.28))
                    .frame(width: 34, height: 34)
                WorkbenchIcon(icon: .aiRobot, size: 18, color: WorkbenchTheme.deepSea)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Tidora AI")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text("Ask about spots, weather, and catches")
                    .font(.system(size: 12))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Button {
                viewModel.closeFishingChat()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(width: 28, height: 28)
                    .background(WorkbenchTheme.pageBackground)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close chat")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if viewModel.chatMessages.isEmpty {
                        Text("Today’s tip will appear here. Ask where to fish next.")
                            .font(.system(size: 13))
                            .foregroundStyle(WorkbenchTheme.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                    }

                    ForEach(viewModel.chatMessages) { message in
                        messageBubble(message)
                            .id(message.id)
                    }

                    if viewModel.isSendingChat {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.mini)
                            Text("Thinking…")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(WorkbenchTheme.secondary)
                        }
                        .id("sending")
                    }

                    if let error = viewModel.chatErrorMessage {
                        Text(error)
                            .font(.system(size: 12))
                            .foregroundStyle(.red)
                    }
                }
                .padding(16)
            }
            .onChange(of: viewModel.chatMessages.count) { _, _ in
                scrollToBottom(proxy: proxy)
            }
            .onChange(of: viewModel.isSendingChat) { _, _ in
                scrollToBottom(proxy: proxy)
            }
            .onAppear {
                scrollToBottom(proxy: proxy)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func messageBubble(_ message: FishingChatMessageItem) -> some View {
        let isUser = message.role == .user
        return HStack(alignment: .bottom) {
            if isUser { Spacer(minLength: 36) }
            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        isUser
                            ? WorkbenchTheme.mint.opacity(0.35)
                            : WorkbenchTheme.pageBackground
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                if !isUser, let trip = viewModel.chatTrip(for: message.tripID) {
                    recommendedTripCard(trip)
                }

                Text(Self.formatMessageTime(message.createdAt))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .padding(.horizontal, 4)
            }
            if !isUser { Spacer(minLength: 36) }
        }
    }

    private static func formatMessageTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "h:mm a"
        } else {
            formatter.dateFormat = "MMM d, h:mm a"
        }
        return formatter.string(from: date)
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(
                "Ask about today’s best spot…",
                text: $viewModel.chatDraft,
                axis: .vertical
            )
            .font(.system(size: 14))
            .lineLimit(1...4)
            .focused($isComposerFocused)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(WorkbenchTheme.pageBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Button {
                viewModel.sendChatMessage()
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(
                        canSend ? WorkbenchTheme.deepSea : WorkbenchTheme.secondary.opacity(0.45)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("Send message")
        }
        .padding(14)
    }

    private var canSend: Bool {
        !viewModel.isSendingChat
            && !viewModel.chatDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func scrollToBottom(proxy: ScrollViewProxy) {
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.2)) {
                if viewModel.isSendingChat {
                    proxy.scrollTo("sending", anchor: .bottom)
                } else if let last = viewModel.chatMessages.last {
                    proxy.scrollTo(last.id, anchor: .bottom)
                }
            }
        }
    }
}
