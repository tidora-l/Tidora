import Foundation
import Observation

/// Runtime values loaded from Vercel via `GET /api/config`.
@Observable
@MainActor
final class RuntimeConfigStore {
    private(set) var aiEnabled: Bool = true
    private(set) var storagePublicBaseURL: URL?
    private(set) var storageBucket: String?
    private(set) var storageEnabled: Bool = false
    private(set) var supabaseURL: URL?
    private(set) var supabaseAnonKey: String?
    private(set) var supabaseBucket: String?
    private(set) var lastLoadedAt: Date?
    private(set) var lastError: String?

    var isStorageConfigured: Bool {
        if storageEnabled && storagePublicBaseURL != nil {
            return true
        }
        return supabaseURL != nil
            && !(supabaseAnonKey ?? "").isEmpty
            && !(supabaseBucket ?? "").isEmpty
    }

    func apply(_ dto: PublicConfigDTO) {
        aiEnabled = dto.aiEnabled ?? true
        if let rawPublicBase = dto.storagePublicBaseUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawPublicBase.isEmpty,
           let url = URL(string: rawPublicBase) {
            storagePublicBaseURL = url
        } else {
            storagePublicBaseURL = nil
        }
        let neonBucket = dto.storageBucket?.trimmingCharacters(in: .whitespacesAndNewlines)
        storageBucket = (neonBucket?.isEmpty == false) ? neonBucket : nil
        storageEnabled = dto.storageConfigured == true

        if let raw = dto.supabaseUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty,
           let url = URL(string: raw) {
            supabaseURL = url
        } else {
            supabaseURL = nil
        }
        let anon = dto.supabaseAnonKey?.trimmingCharacters(in: .whitespacesAndNewlines)
        supabaseAnonKey = (anon?.isEmpty == false) ? anon : nil
        let bucket = dto.supabaseBucket?.trimmingCharacters(in: .whitespacesAndNewlines)
        supabaseBucket = (bucket?.isEmpty == false) ? bucket : nil
        lastLoadedAt = Date()
        lastError = nil

        SupabaseStorageClient.shared.configureStorage(
            publicBaseURL: storagePublicBaseURL,
            isNeonConfigured: storageEnabled,
            legacyBaseURL: supabaseURL,
            legacyAnonKey: supabaseAnonKey,
            legacyBucket: supabaseBucket
        )
    }

    func markFailed(_ message: String) {
        lastError = message
    }
}
