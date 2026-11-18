import SwiftUI
import UIKit

/// Shown when Dockside asks to reuse the host Tidora identity (name + avatar) for posting.
struct KnowledgePlazaAccessSheet: View {
    let displayName: String
    let avatarImage: UIImage?
    let onContinue: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 14) {
                    avatar
                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayName)
                            .font(.system(size: 18, weight: .semibold, design: .serif))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .lineLimit(1)
                        Text("Tidora profile")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("Continue to Dockside")
                        .font(.system(size: 22, weight: .bold, design: .serif))
                        .foregroundStyle(WorkbenchTheme.ink)

                    Text(
                        "Dockside will use your Tidora display name and avatar on posts you share. Trip details and photos are only included when you choose them later. Exact spot coordinates stay in Tidora."
                    )
                    .font(.system(size: 14))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                VStack(spacing: 10) {
                    Button(action: onContinue) {
                        Text("Continue to Dockside")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(WorkbenchTheme.mint)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button(action: onCancel) {
                        Text("Not now")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.deepSea)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(WorkbenchTheme.pageBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(WorkbenchTheme.surface.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
            }
            .navigationTitle("Dockside")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var avatar: some View {
        Group {
            if let avatarImage {
                Image(uiImage: avatarImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Image("icon-app")
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(WorkbenchTheme.deepSea.opacity(0.18), lineWidth: 1))
    }
}
