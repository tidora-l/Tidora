//
//  InterfaceAgentPluginService.swift
//  Tidora
//

import Foundation

final class InterfaceAgentPluginService {
    static let shared = InterfaceAgentPluginService()

    private init() {}

    func request(options: [String: Any], completion: @escaping (Any?) -> Void) {
        guard let urlString = options["url"] as? String, let url = URL(string: urlString) else {
            completion(["code": "2", "message": "invalid url"])
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = ((options["method"] as? String) ?? "GET").uppercased()
        if let headers = options["headers"] as? [String: String] {
            for (key, value) in headers {
                request.setValue(value, forHTTPHeaderField: key)
            }
        }
        if let body = options["body"] as? String {
            request.httpBody = body.data(using: .utf8)
        } else if let body = options["data"] as? [String: Any],
                  let data = try? JSONSerialization.data(withJSONObject: body) {
            request.httpBody = data
            if request.value(forHTTPHeaderField: "Content-Type") == nil {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error {
                completion(["code": "2", "message": error.localizedDescription])
                return
            }
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            let bodyString = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            completion([
                "code": "0",
                "status": status,
                "data": bodyString
            ])
        }.resume()
    }
}
