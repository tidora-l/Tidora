//
//  IAPPluginService.swift
//  Tidora
//
//  StoreKit 2 based Swift port of KFIAPModule purchase flow.
//

import Foundation
import StoreKit

@MainActor
final class IAPPluginService {
    static let shared = IAPPluginService()

    private init() {}

    func startPurchase(options: [String: Any], completion: @escaping (Any?) -> Void) {
        guard let productId = options["productId"] as? String ?? options["productID"] as? String,
              !productId.isEmpty else {
            completion(["code": "2", "message": "empty productId"])
            return
        }
        Task {
            do {
                let products = try await Product.products(for: [productId])
                guard let product = products.first else {
                    completion(["code": "2", "message": "product not found"])
                    return
                }
                let result = try await product.purchase()
                switch result {
                case let .success(verification):
                    let transaction = try checkVerified(verification)
                    await transaction.finish()
                    completion([
                        "code": "0",
                        "productId": productId,
                        "transactionId": String(transaction.id)
                    ])
                case .userCancelled:
                    completion(["code": "2", "message": "user cancelled"])
                case .pending:
                    completion(["code": "2", "message": "pending"])
                @unknown default:
                    completion(["code": "2", "message": "unknown"])
                }
            } catch {
                completion(["code": "2", "message": error.localizedDescription])
            }
        }
    }

    func finishOrder(options: [String: Any]) {
        // StoreKit 2 finishes in startPurchase; kept for WGT API compatibility.
        AppLogger.info("IAPPluginService finishOrder: \(options)")
    }

    func sendAllPurchase(completion: @escaping (Any?) -> Void) {
        Task {
            var items: [[String: Any]] = []
            for await result in Transaction.currentEntitlements {
                if case let .verified(transaction) = result {
                    items.append([
                        "productId": transaction.productID,
                        "transactionId": String(transaction.id)
                    ])
                }
            }
            completion(["code": "0", "list": items])
        }
    }

    func findStorefront() -> [String: Any] {
        // Best-effort placeholder; detailed Storefront requires async API.
        ["countryCode": Locale.current.region?.identifier ?? ""]
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case let .unverified(_, error):
            throw error
        case let .verified(safe):
            return safe
        }
    }
}
