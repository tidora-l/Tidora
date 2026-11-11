import Foundation

struct ServicePulseDTO: Decodable {
    let service: String
    let status: String
    let product: String
}
