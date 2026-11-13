import SwiftUI

struct SwitchMethodSheet: View {
    @Bindable var viewModel: WorkbenchViewModel

    private var currentMethod: String {
        viewModel.trip?.methodName ?? viewModel.methodName
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Choose the technique you are using now. This updates the active trip.")
                    .font(.system(size: 14))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .padding(.horizontal, 4)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(FishingMethodOption.allCases) { method in
                            let selected = currentMethod == method.rawValue
                            Button {
                                viewModel.switchMethod(method.rawValue)
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(selected ? WorkbenchTheme.mint.opacity(0.28) : WorkbenchTheme.pageBackground)
                                            .frame(width: 48, height: 48)
                                        FishingMethodIcon(method: method, size: 36)
                                    }

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(method.rawValue)
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(WorkbenchTheme.ink)
                                        Text(method.subtitle)
                                            .font(.system(size: 12))
                                            .foregroundStyle(WorkbenchTheme.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }

                                    Spacer(minLength: 8)

                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 18))
                                            .foregroundStyle(WorkbenchTheme.mint)
                                    }
                                }
                                .padding(14)
                                .background(WorkbenchTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(
                                            selected ? WorkbenchTheme.mint.opacity(0.7) : WorkbenchTheme.hairline,
                                            lineWidth: 1
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(20)
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .navigationTitle("Switch Method")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { viewModel.dismissSheet() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
