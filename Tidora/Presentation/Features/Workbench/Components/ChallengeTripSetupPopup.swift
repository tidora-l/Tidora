import SwiftUI

/// Forced in-trip setup: method and bait must be chosen before fishing continues.
struct ChallengeTripSetupPopup: View {
    @Bindable var viewModel: WorkbenchViewModel

    private var canConfirm: Bool {
        !viewModel.needsChallengeTripSetup
    }

    var body: some View {
        ChallengePKPopupChrome(
            title: "Set your trip",
            subtitle: "Choose method and bait to start your effective fishing time. Spot is optional.",
            allowsDismiss: false,
            onClose: {}
        ) {
            VStack(spacing: 10) {
                setupRow(
                    title: "Spot",
                    value: viewModel.challengeSetupSpotLabel,
                    isPlaceholder: viewModel.trip?.spot == nil && viewModel.selectedSpot == nil,
                    icon: .spot
                ) {
                    viewModel.present(.spotPicker)
                }

                setupRow(
                    title: viewModel.allowsSwitchMethod ? "Method" : "Method · Locked",
                    value: viewModel.challengeSetupMethodLabel,
                    isPlaceholder: !viewModel.challengeSetupMethodReady,
                    icon: .method,
                    method: viewModel.challengeSetupMethodReady
                        ? FishingMethodOption.option(
                            named: viewModel.trip?.methodName ?? viewModel.methodName
                        )
                        : nil
                ) {
                    guard viewModel.allowsSwitchMethod else { return }
                    viewModel.present(.switchMethod)
                }

                setupRow(
                    title: viewModel.allowsSwitchBait ? "Bait & Lures" : "Bait · Locked",
                    value: viewModel.challengeSetupBaitLabel,
                    isPlaceholder: !viewModel.challengeSetupBaitReady,
                    icon: .lure,
                    baitCategory: viewModel.challengeSetupBaitReady
                        ? (viewModel.trip?.currentSegment?.lure ?? viewModel.selectedLure).category
                        : nil
                ) {
                    guard viewModel.allowsSwitchBait else { return }
                    viewModel.present(.switchLure)
                }

                Button {
                    viewModel.dismissChallengeTripSetupPrompt()
                } label: {
                    Text("Continue Fishing")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(WorkbenchTheme.mint.opacity(canConfirm ? 1 : 0.45))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!canConfirm)
                .padding(.top, 6)
            }
        }
    }

    private func setupRow(
        title: String,
        value: String,
        isPlaceholder: Bool,
        icon: WorkbenchAssetIcon,
        method: FishingMethodOption? = nil,
        baitCategory: BaitCategory? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(WorkbenchTheme.pageBackground)
                        .frame(width: 40, height: 40)
                    if let method {
                        FishingMethodIcon(method: method, size: 22)
                    } else if let baitCategory {
                        BaitCategoryIcon(category: baitCategory, size: 18, color: WorkbenchTheme.deepSea)
                    } else {
                        WorkbenchIcon(icon: icon, size: 16, color: WorkbenchTheme.deepSea)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    Text(value)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(isPlaceholder ? WorkbenchTheme.secondary : WorkbenchTheme.ink)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)
                WorkbenchIcon(icon: .chevron, size: 14, color: WorkbenchTheme.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(WorkbenchTheme.pageBackground.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
