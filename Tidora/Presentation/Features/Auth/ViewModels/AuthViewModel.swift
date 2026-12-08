import Foundation
import Observation

enum AuthHighlightedField: Hashable {
    case email
    case password
    case confirmPassword
}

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
    private(set) var highlightedFields: Set<AuthHighlightedField> = []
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
        clearAuthFeedback()
        agreedToTerms = false
        confirmPassword = ""
        isPasswordVisible = false
        isConfirmPasswordVisible = false
    }

    func clearAuthFeedback() {
        errorMessage = nil
        highlightedFields = []
    }

    func submit() {
        guard !isBusy else { return }
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPassword = password

        guard isValidEmail(trimmedEmail) else {
            presentError(
                "Enter a valid email address in the Email field.",
                highlighting: [.email]
            )
            return
        }

        guard trimmedPassword.count >= 6 else {
            presentError(
                "Password must be at least 6 characters.",
                highlighting: [.password]
            )
            return
        }

        if isRegisterMode {
            guard trimmedPassword == confirmPassword else {
                presentError(
                    "Password and confirmation do not match.",
                    highlighting: [.password, .confirmPassword]
                )
                return
            }
            guard agreedToTerms else {
                presentError(
                    "Please agree to the Terms of Service and Privacy Policy to continue.",
                    highlighting: []
                )
                return
            }
        }

        isBusy = true
        clearAuthFeedback()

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
                guard !NetworkError.isCancellation(error) else { return }
                presentError(
                    Self.userFacingMessage(for: error),
                    highlighting: [.email, .password]
                )
            }
        }
    }

    private func presentError(_ message: String, highlighting fields: Set<AuthHighlightedField>) {
        errorMessage = message
        highlightedFields = fields
    }

    private static func userFacingMessage(for error: Error) -> String {
        let raw = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalized.contains("invalid email or password")
            || normalized.contains("authentication failed")
            || normalized == "unauthorized"
            || normalized.contains("http error (401)") {
            return "Incorrect email or password. Please try again."
        }
        if raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Unable to sign in. Please try again."
        }
        return raw
    }

    private func isValidEmail(_ email: String) -> Bool {
        let pattern = #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#
        return email.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
