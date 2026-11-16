import Foundation

enum NetworkError: Error, LocalizedError, Equatable {
    case invalidURL
    case invalidResponse
    case httpStatus(Int)
    case decodingFailed(String = "Failed to decode server response")
    case transport(String)
    case unauthorized
    case serverMessage(String)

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
        }
    }
}
