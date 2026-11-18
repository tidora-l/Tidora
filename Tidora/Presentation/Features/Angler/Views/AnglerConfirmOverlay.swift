import SwiftUI

struct AnglerConfirmOverlay: View {
    let icon: String
    let iconTint: Color
    let eyebrow: String
    let title: String
    let message: String
    let confirmTitle: String
    var confirmIsDestructive = true
    var isBusy = false
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(appeared ? 0.46 : 0)
                .ignoresSafeArea()
                .onTapGesture {
                    guard !isBusy else { return }
                    onCancel()
                }

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(
                                LinearGradient(
                                    colors: [
                                        iconTint,
                                        iconTint.opacity(0.72),
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .shadow(color: iconTint.opacity(0.28), radius: 10, y: 4)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(eyebrow.uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .tracking(1.1)
                                .foregroundStyle(WorkbenchTheme.secondary)
                            Text(title)
                                .font(.system(size: 22, weight: .bold, design: .serif))
                                .foregroundStyle(WorkbenchTheme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }

                    Text(message)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 10) {
                        Button {
                            onConfirm()
                        } label: {
                            HStack(spacing: 8) {
                                if isBusy {
                                    ProgressView()
                                        .tint(confirmIsDestructive ? .white : WorkbenchTheme.ink)
                                }
                                Text(confirmTitle)
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .foregroundStyle(confirmIsDestructive ? Color.white : WorkbenchTheme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(
                                        confirmIsDestructive
                                            ? LinearGradient(
                                                colors: [
                                                    Color(red: 0.78, green: 0.22, blue: 0.24),
                                                    Color(red: 0.58, green: 0.12, blue: 0.18),
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                            : LinearGradient(
                                                colors: [WorkbenchTheme.mint, WorkbenchTheme.mint],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                    )
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(isBusy)

                        Button {
                            onCancel()
                        } label: {
                            Text("Cancel")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.deepSea)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(WorkbenchTheme.pageBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(isBusy)
                    }
                    .padding(.top, 4)
                }
                .padding(20)
                .background(WorkbenchTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: .black.opacity(0.18), radius: 28, y: 14)
                .padding(.horizontal, 28)
                .scaleEffect(appeared ? 1 : 0.92)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 18)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                appeared = true
            }
        }
    }
}
