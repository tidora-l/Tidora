import SwiftUI

private enum ChallengeSafetyMode: Equatable {
    case menu
    case confirm(ChallengeSafetyAction)
}

enum ChallengeSafetyAction: Equatable {
    case kick
    case block
    case report
}

struct ChallengeSafetySheet: View {
    let displayName: String
    var canKick: Bool
    var canRemoveOnBlock: Bool
    var isBusy: Bool
    var onConfirm: (ChallengeSafetyAction) -> Void
    var onClose: () -> Void

    @State private var mode: ChallengeSafetyMode = .menu
    @State private var appeared = false

    private var resolvedName: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Opponent" : trimmed
    }

    private func dismissThen(_ action: @escaping () -> Void) {
        withAnimation(.easeIn(duration: 0.2)) {
            appeared = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.21, execute: action)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(appeared ? 0.38 : 0)
                .ignoresSafeArea()
                .onTapGesture { dismissThen(onClose) }

            VStack(spacing: 0) {
                Capsule()
                    .fill(WorkbenchTheme.secondary.opacity(0.28))
                    .frame(width: 36, height: 4)
                    .padding(.top, 10)
                    .padding(.bottom, 12)

                header
                    .padding(.horizontal, 18)
                    .padding(.bottom, 14)

                Group {
                    switch mode {
                    case .menu:
                        menuList
                    case .confirm(let action):
                        confirmPanel(action)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)

                Button {
                    dismissThen(onClose)
                } label: {
                    Text("Cancel")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 24,
                    topTrailingRadius: 24,
                    style: .continuous
                )
                .fill(WorkbenchTheme.surface)
                .shadow(color: .black.opacity(0.12), radius: 20, y: -4)
                .ignoresSafeArea(edges: .bottom)
            )
            .offset(y: appeared ? 0 : 420)
        }
        .onAppear {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
                appeared = true
            }
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(headerTitle)
                .font(.system(size: 17, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
            Text(headerSubtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private var headerTitle: String {
        switch mode {
        case .menu:
            return resolvedName
        case .confirm(.kick):
            return "Remove participant"
        case .confirm(.block):
            return canRemoveOnBlock ? "Block & remove" : "Block angler"
        case .confirm(.report):
            return "Report angler"
        }
    }

    private var headerSubtitle: String {
        switch mode {
        case .menu:
            return "Choose an action"
        case .confirm(.kick):
            return "\(resolvedName) will leave this matchup."
        case .confirm(.block):
            return canRemoveOnBlock
                ? "\(resolvedName) will be blocked and removed from this matchup."
                : "\(resolvedName) will be blocked from social features."
        case .confirm(.report):
            return "Submit a report for \(resolvedName)? Tidora will review it."
        }
    }

    private var menuList: some View {
        VStack(spacing: 0) {
            if canKick {
                actionRow(
                    icon: "person.badge.minus",
                    title: "Kick from challenge",
                    tint: Color(red: 0.86, green: 0.24, blue: 0.24),
                    showsDivider: true
                ) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        mode = .confirm(.kick)
                    }
                }
            }
            actionRow(
                icon: "hand.raised.fill",
                title: canRemoveOnBlock ? "Block & remove" : "Block",
                tint: Color(red: 0.86, green: 0.24, blue: 0.24),
                showsDivider: true
            ) {
                withAnimation(.easeInOut(duration: 0.18)) {
                    mode = .confirm(.block)
                }
            }
            actionRow(
                icon: "flag.fill",
                title: "Report",
                tint: WorkbenchTheme.deepSea,
                showsDivider: false
            ) {
                withAnimation(.easeInOut(duration: 0.18)) {
                    mode = .confirm(.report)
                }
            }
        }
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func confirmPanel(_ action: ChallengeSafetyAction) -> some View {
        let destructive = action == .kick || action == .block
        let confirmLabel: String = {
            switch action {
            case .kick: return "Remove"
            case .block: return canRemoveOnBlock ? "Block & remove" : "Block"
            case .report: return "Report"
            }
        }()
        let base = destructive
            ? Color(red: 0.86, green: 0.24, blue: 0.24)
            : WorkbenchTheme.deepSea

        return VStack(spacing: 8) {
            Button {
                guard !isBusy else { return }
                dismissThen { onConfirm(action) }
            } label: {
                Text(isBusy ? "Working…" : confirmLabel)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(isBusy ? base.opacity(0.45) : base)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isBusy)

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    mode = .menu
                }
            } label: {
                Text("Back")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .disabled(isBusy)
        }
    }

    private func actionRow(
        icon: String,
        title: String,
        tint: Color,
        showsDivider: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(tint.opacity(0.12))
                    .clipShape(Circle())

                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary.opacity(0.45))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle()
                    .fill(WorkbenchTheme.hairline)
                    .frame(height: 1)
                    .padding(.leading, 54)
            }
        }
    }
}
