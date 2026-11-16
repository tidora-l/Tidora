import Foundation
import Observation

/// Runtime values loaded from Vercel via `GET /api/config`.
@Observable
@MainActor
final class RuntimeConfigStore {
    private(set) var aiEnabled: Bool = true
    private(set) var supabaseURL: URL?
    private(set) var supabaseAnonKey: String?
    private(set) var supabaseBucket: String?
    private(set) var lastLoadedAt: Date?
    private(set) var lastError: String?

    var isStorageConfigured: Bool {
        supabaseURL != nil
            && !(supabaseAnonKey ?? "").isEmpty
            && !(supabaseBucket ?? "").isEmpty
    }

    func apply(_ dto: PublicConfigDTO) {
        aiEnabled = dto.aiEnabled ?? true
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

        SupabaseStorageClient.shared.configure(
            baseURL: supabaseURL,
            anonKey: supabaseAnonKey,
            bucket: supabaseBucket
        )
    }

    func markFailed(_ message: String) {
        lastError = message
    }
}
