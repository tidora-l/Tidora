import Foundation

enum ServicePulseMapper {
    static func map(_ dto: ServicePulseDTO) -> ServicePulse {
        ServicePulse(
            serviceName: dto.service,
            status: dto.status,
            product: dto.product
        )
    }
}
