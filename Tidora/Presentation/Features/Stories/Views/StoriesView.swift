import SwiftUI

struct StoriesView: View {
    @Bindable var viewModel: StoriesViewModel
    @State private var showComposer = false
    @State private var selectedStory: FishingStory?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    if viewModel.stories.isEmpty {
                        emptyState
                    } else {
                        LazyVStack(spacing: 14) {
                            ForEach(viewModel.stories) { story in
                                Button {
                                    selectedStory = story
                                } label: {
                                    storyCard(story)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { viewModel.onAppear() }
            .sheet(isPresented: $showComposer) {
                ComposeStorySheet(viewModel: viewModel) {
                    showComposer = false
                }
            }
            .sheet(item: $selectedStory) { story in
                StoryDetailSheet(story: story) {
                    viewModel.deleteStory(story)
                    selectedStory = nil
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                Text("Fishing experience")
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                Spacer(minLength: 8)
                Button {
                    viewModel.resetDraft()
                    showComposer = true
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        .frame(width: 40, height: 40)
                        .background(WorkbenchTheme.surface)
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Share experience")
            }
            Text("Share what worked, what failed, and what you would try again.")
                .font(.system(size: 15))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 14) {
            PaperPlaceholderImage()
                .frame(height: 160)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            Text("No stories yet")
                .font(.system(size: 18, weight: .semibold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            Text("Write your first tip after a trip — techniques, water reads, or lure notes for other anglers.")
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)

            Button {
                viewModel.resetDraft()
                showComposer = true
            } label: {
                Text("Share an Experience")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(WorkbenchTheme.mint)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(16)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func storyCard(_ story: FishingStory) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PaperPlaceholderImage()
                .frame(height: 140)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            Text(story.title)
                .font(.system(size: 18, weight: .semibold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
                .multilineTextAlignment(.leading)

            Text(story.body)
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)

            HStack(spacing: 8) {
                if let species = story.speciesHint, !species.isEmpty {
                    metaChip(species)
                }
                if let location = story.locationHint, !location.isEmpty {
                    metaChip(location)
                }
                Spacer()
                Text(dateLine(story.createdAt))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
        }
        .padding(14)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 10, y: 3)
        .contentShape(Rectangle())
    }

    private func metaChip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(WorkbenchTheme.deepSea)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(WorkbenchTheme.pageBackground)
            .clipShape(Capsule())
    }

    private func dateLine(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
}

struct ComposeStorySheet: View {
    @Bindable var viewModel: StoriesViewModel
    var onDone: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Story") {
                    TextField("Title", text: $viewModel.draftTitle)
                    TextField("What did you learn?", text: $viewModel.draftBody, axis: .vertical)
                        .lineLimit(5...10)
                }
                Section("Optional") {
                    TextField("Species", text: $viewModel.draftSpecies)
                    TextField("Location or water type", text: $viewModel.draftLocation)
                }
            }
            .scrollContentBackground(.hidden)
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .navigationTitle("Share Experience")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        viewModel.resetDraft()
                        dismiss()
                        onDone()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Publish") {
                        if viewModel.publishDraft() {
                            dismiss()
                            onDone()
                        }
                    }
                    .disabled(!viewModel.canPublish)
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
    }
}

struct StoryDetailSheet: View {
    let story: FishingStory
    var onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PaperPlaceholderImage()
                        .frame(height: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    Text(story.title)
                        .font(.system(size: 26, weight: .bold, design: .serif))
                        .foregroundStyle(WorkbenchTheme.ink)

                    Text("By \(story.authorName)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)

                    if story.speciesHint != nil || story.locationHint != nil {
                        HStack(spacing: 8) {
                            if let species = story.speciesHint {
                                chip(species)
                            }
                            if let location = story.locationHint {
                                chip(location)
                            }
                        }
                    }

                    Text(story.body)
                        .font(.system(size: 16))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(20)
            }
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .navigationTitle("Story")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .destructiveAction) {
                    Button("Delete", role: .destructive, action: onDelete)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(WorkbenchTheme.deepSea)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(WorkbenchTheme.surface)
            .clipShape(Capsule())
    }
}
