import Foundation
import Observation

@Observable
@MainActor
final class AuthViewModel {
    var email = ""
    var password = ""
    var confirmPassword = ""
    var isRegisterMode = false
    var agreedToTerms = false
    var isPasswordVisible = false
    var isConfirmPasswordVisible = false
    var isBusy = false
    var errorMessage: String?
    private(set) var isSyncing = false

    let termsURL: URL
    let privacyURL: URL

    private let authRemote: AuthRemote
    private let sessionTokenStore: SessionTokenStore
    private let authProfileStore: AuthProfileStore
    private let preferences: PreferencesStore
    private let cloudSync: CloudSyncCoordinator
    private let onAuthenticated: () -> Void

    init(
        authRemote: AuthRemote,
        sessionTokenStore: SessionTokenStore,
        authProfileStore: AuthProfileStore,
        preferences: PreferencesStore,
        cloudSync: CloudSyncCoordinator,
        onAuthenticated: @escaping () -> Void,
        termsURL: URL = AppEnvironment.termsOfServiceURL,
        privacyURL: URL = AppEnvironment.privacyPolicyURL
    ) {
        self.authRemote = authRemote
        self.sessionTokenStore = sessionTokenStore
        self.authProfileStore = authProfileStore
        self.preferences = preferences
        self.cloudSync = cloudSync
        self.onAuthenticated = onAuthenticated
        self.termsURL = termsURL
        self.privacyURL = privacyURL
    }

    func toggleMode() {
        isRegisterMode.toggle()
        errorMessage = nil
        agreedToTerms = false
        confirmPassword = ""
        isPasswordVisible = false
        isConfirmPasswordVisible = false
    }

    func submit() {
        guard !isBusy else { return }
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPassword = password

        guard isValidEmail(trimmedEmail) else {
            errorMessage = "Enter a valid email address in the Email field."
            return
        }

        guard trimmedPassword.count >= 6 else {
            errorMessage = "Password must be at least 6 characters."
            return
        }

        if isRegisterMode {
            guard trimmedPassword == confirmPassword else {
                errorMessage = "Password and confirmation do not match."
                return
            }
            guard agreedToTerms else {
                errorMessage = "Please agree to the Terms of Service and Privacy Policy to continue."
                return
            }
        }

        isBusy = true
        errorMessage = nil

        Task { @MainActor in
            do {
                let session: AuthSessionDTO
                if isRegisterMode {
                    session = try await authRemote.register(
                        email: trimmedEmail,
                        password: trimmedPassword
                    )
                } else {
                    session = try await authRemote.login(
                        email: trimmedEmail,
                        password: trimmedPassword
                    )
                }

                try sessionTokenStore.updateToken(session.accessToken)
                let remoteSignature = (session.user.signature ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                try authProfileStore.save(
                    AuthUserProfile(
                        id: session.user.id,
                        email: session.user.email,
                        displayName: session.user.displayName,
                        signature: remoteSignature.isEmpty ? nil : remoteSignature
                    )
                )
                // Keep local profile chrome aligned with the account so seeded
                // nickname / signature changes show up after login.
                let trimmedName = session.user.displayName
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                preferences.setString(
                    trimmedName.isEmpty ? nil : trimmedName,
                    forKey: AppPreferenceKey.localAnglerDisplayName
                )
                preferences.setString(
                    remoteSignature.isEmpty ? nil : String(remoteSignature.prefix(23)),
                    forKey: AppPreferenceKey.localAnglerSignature
                )

                isSyncing = true
                do {
                    try await cloudSync.syncNow()
                } catch {
                    AppLogger.error("Initial sync failed: \(error.localizedDescription)")
                }
                isSyncing = false
                isBusy = false
                onAuthenticated()
            } catch {
                isBusy = false
                isSyncing = false
                if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
            }
        }
    }

    private func isValidEmail(_ email: String) -> Bool {
        let pattern = #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#
        return email.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
