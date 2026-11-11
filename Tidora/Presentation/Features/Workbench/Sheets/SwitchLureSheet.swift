import SwiftUI

struct SwitchLureSheet: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    notRecordedCard

                    if !viewModel.recentUniqueBaits.isEmpty {
                        recentSection
                    }

                    categoriesSection
                    noteSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(WorkbenchTheme.pageBackground)
            .dismissKeyboardOnOutsideTap()
            .safeAreaInset(edge: .bottom) {
                Button {
                    if viewModel.phase == .ready {
                        viewModel.applySelectedBaitForReady()
                    } else {
                        viewModel.confirmSwitchLure()
                    }
                } label: {
                    Text("Use This Bait / Lure")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(WorkbenchTheme.mint)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 8)
                .background(WorkbenchTheme.pageBackground)
            }
            .navigationTitle(viewModel.phase == .ready ? "Bait & Lures" : "Change Bait / Lure")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { viewModel.dismissSheet() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var notRecordedCard: some View {
        Button {
            viewModel.selectNotRecordedBait()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "minus.circle")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(width: 36, height: 36)
                    .background(WorkbenchTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Not Recorded")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                    Text("Skip bait for now")
                        .font(.system(size: 13))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
                Spacer()
                if viewModel.switchSelectedLure?.isUnrecorded == true {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(WorkbenchTheme.mint)
                }
            }
            .padding(14)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("RECENT")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(WorkbenchTheme.secondary)

            VStack(spacing: 0) {
                ForEach(Array(viewModel.recentUniqueBaits.enumerated()), id: \.element.id) { index, ref in
                    Button {
                        viewModel.selectRecentBait(ref)
                    } label: {
                        HStack(spacing: 12) {
                            LureSilhouetteView(lure: ref)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ref.name)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(WorkbenchTheme.ink)
                                if let category = ref.categoryTitle, category != ref.name {
                                    Text(category)
                                        .font(.system(size: 12))
                                        .foregroundStyle(WorkbenchTheme.secondary)
                                } else if let hint = ref.category?.hint {
                                    Text(hint)
                                        .font(.system(size: 12))
                                        .foregroundStyle(WorkbenchTheme.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            if isRecentSelected(ref) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(WorkbenchTheme.mint)
                            }
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if index < viewModel.recentUniqueBaits.count - 1 {
                        Divider().overlay(WorkbenchTheme.hairline)
                    }
                }
            }
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("BAIT & LURES")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(WorkbenchTheme.secondary)

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                ForEach(BaitCategory.allCases) { category in
                    Button {
                        viewModel.selectBaitCategory(category)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            BaitCategoryIcon(category: category, size: 22, color: WorkbenchTheme.deepSea)
                            Text(category.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.ink)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                            Text(category.hint)
                                .font(.system(size: 11))
                                .foregroundStyle(WorkbenchTheme.secondary)
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
                        .background(
                            viewModel.selectedBaitCategory == category
                                && viewModel.switchSelectedLure?.isUnrecorded != true
                                ? WorkbenchTheme.mint.opacity(0.18)
                                : WorkbenchTheme.surface
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(
                                    viewModel.selectedBaitCategory == category
                                        && viewModel.switchSelectedLure?.isUnrecorded != true
                                        ? WorkbenchTheme.mint
                                        : WorkbenchTheme.hairline,
                                    lineWidth: viewModel.selectedBaitCategory == category
                                        && viewModel.switchSelectedLure?.isUnrecorded != true ? 1.5 : 1
                                )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("OPTIONAL NOTE")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(WorkbenchTheme.secondary)

            TextField(
                viewModel.selectedBaitCategory?.notePlaceholder
                    ?? "Describe this bait for this trip (optional)",
                text: $viewModel.baitUsageNote,
                axis: .vertical
            )
            .lineLimit(2...4)
            .padding(14)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .foregroundStyle(WorkbenchTheme.ink)
            .disabled(viewModel.switchSelectedLure?.isUnrecorded == true)

            Text("Add a short note about how you are using this bait on this trip.")
                .font(.system(size: 12))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
    }

    private func isRecentSelected(_ ref: LureRef) -> Bool {
        guard viewModel.switchSelectedLure?.isUnrecorded != true else { return false }
        if let selected = viewModel.switchSelectedLure {
            return selected.id == ref.id || selected.categoryID == ref.categoryID
        }
        return viewModel.selectedBaitCategory?.rawValue == ref.categoryID
    }
}
