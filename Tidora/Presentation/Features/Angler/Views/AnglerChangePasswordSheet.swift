import SwiftUI

struct AnglerChangePasswordSheet: View {
    var isBusy: Bool
    var onSubmit: (String, String) async -> String?

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var showCurrent = false
    @State private var showNew = false
    @State private var showConfirm = false
    @State private var localError: String?

    private enum Field: Hashable {
        case current, newPassword, confirm
    }

    private var canSubmit: Bool {
        !isBusy
            && !currentPassword.isEmpty
            && newPassword.count >= 6
            && newPassword == confirmPassword
            && newPassword != currentPassword
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    passwordRow(
                        title: "Current Password",
                        text: $currentPassword,
                        field: .current,
                        isVisible: $showCurrent
                    )
                    passwordRow(
                        title: "New Password",
                        text: $newPassword,
                        field: .newPassword,
                        isVisible: $showNew
                    )
                    passwordRow(
                        title: "Confirm New Password",
                        text: $confirmPassword,
                        field: .confirm,
                        isVisible: $showConfirm
                    )
                } footer: {
                    Text("Use at least 6 characters. Your current session stays signed in after the update.")
                }

                if let localError {
                    Section {
                        Text(localError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Change Password")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .dismissKeyboardOnOutsideTap()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isBusy)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Update") {
                        Task { await submit() }
                    }
                    .disabled(!canSubmit)
                }
            }
            .interactiveDismissDisabled(isBusy)
        }
    }

    private func passwordRow(
        title: String,
        text: Binding<String>,
        field: Field,
        isVisible: Binding<Bool>
    ) -> some View {
        HStack(spacing: 10) {
            Group {
                if isVisible.wrappedValue {
                    TextField(title, text: text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } else {
                    SecureField(title, text: text)
                }
            }
            .focused($focusedField, equals: field)
            .textContentType(field == .current ? .password : .newPassword)

            Button {
                isVisible.wrappedValue.toggle()
            } label: {
                Image(systemName: isVisible.wrappedValue ? "eye.slash.fill" : "eye.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isVisible.wrappedValue ? "Hide password" : "Show password")
        }
    }

    private func submit() async {
        localError = nil
        if newPassword.count < 6 {
            localError = "New password must be at least 6 characters."
            return
        }
        if newPassword != confirmPassword {
            localError = "New password and confirmation do not match."
            return
        }
        if newPassword == currentPassword {
            localError = "New password must be different from the current password."
            return
        }

        if let error = await onSubmit(currentPassword, newPassword) {
            localError = error
        } else {
            dismiss()
        }
    }
}
