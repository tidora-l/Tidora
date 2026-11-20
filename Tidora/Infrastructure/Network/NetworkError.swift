import Foundation

enum NetworkError: Error, LocalizedError, Equatable {
    case invalidURL
    case invalidResponse
    case httpStatus(Int)
    case decodingFailed(String = "Failed to decode server response")
    case transport(String)
    case unauthorized
    case serverMessage(String)
    /// The request was cancelled (view disappeared, task replaced). Never show to users.
    case cancelled

    static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let network = error as? NetworkError, network == .cancelled { return true }
        if (error as? URLError)?.code == .cancelled { return true }
        return false
    }

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid request URL"
        case .invalidResponse:
            return "Invalid server response"
        case .httpStatus(let code):
            return "HTTP error (\(code))"
        case .decodingFailed(let detail):
            return detail
        case .transport(let message):
            return message
        case .unauthorized:
            return "Unauthorized"
        case .serverMessage(let message):
            return message
        case .cancelled:
            return "Request cancelled"
        }
    }
}
