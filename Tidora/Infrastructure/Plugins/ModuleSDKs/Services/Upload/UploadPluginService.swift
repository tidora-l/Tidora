//
//  UploadPluginService.swift
//  Tidora
//
//  Swift port of KFUploadModule (OSS multipart POST / S3 PUT).
//

import Foundation

final class UploadPluginService {
    static let shared = UploadPluginService()

    typealias ResultHandler = ([String: Any]) -> Void

    private let session = URLSession(configuration: .default)

    private init() {}

    // MARK: - Exported

    func singleUpOss(options: [String: Any], completion: @escaping ResultHandler) {
        let res = addUploadFileToOSS(options) { completion($0) }
        if !res {
            completion(["success": false, "isCover": false, "msg": ""])
        }
    }

    func singleUpS3(options: [String: Any], completion: @escaping ResultHandler) {
        let res = addUploadFileToS3(options) { completion($0) }
        if !res {
            completion(["success": false, "isCover": false, "msg": ""])
        }
    }

    /// Callback may fire more than once (each failed item, plus a final success once every item has
    /// reported); the JS side only honors the first because the callback is not kept alive.
    func uploadList(options: [String: Any], completion: @escaping ResultHandler) {
        var type = 1
        if options["type"] != nil {
            type = (safeString(options["type"]) as NSString).integerValue
        }
        let fileList = options["fileList"] as? [Any] ?? []
        var mParams = options
        var uploadCount = fileList.count
        if uploadCount == 0 {
            mParams["status"] = 0
            completion(mParams)
            return
        }

        let itemHandler: ResultHandler = { [self] responseObject in
            uploadCount -= 1
            let success = (safeString(responseObject["success"]) as NSString).boolValue
            let isCover = (safeString(responseObject["isCover"]) as NSString).boolValue
            if !success {
                mParams["status"] = false
                mParams["isCover"] = isCover
                mParams["msg"] = safeString(responseObject["msg"])
                completion(mParams)
                return
            }
            if uploadCount <= 0 {
                mParams["status"] = true
                mParams["isCover"] = false
                mParams["msg"] = ""
                completion(mParams)
            }
        }

        for element in fileList {
            let itemObj = element as? [String: Any] ?? [:]
            let res = type == 1
                ? addUploadFileToOSS(itemObj, success: itemHandler)
                : addUploadFileToS3(itemObj, success: itemHandler)
            if !res {
                mParams["status"] = false
                mParams["isCover"] = false
                mParams["msg"] = "Failed to create upload, invalid parameters"
                completion(mParams)
                return
            }
        }
    }

    // MARK: - OSS

    private func addUploadFileToOSS(_ options: [String: Any], success: @escaping ResultHandler) -> Bool {
        guard options["filePath"] != nil, options["ossInfo"] != nil else { return false }
        let filePath = safeString(options["filePath"])
        guard FileManager.default.fileExists(atPath: filePath) else { return false }
        guard let ossInfo = options["ossInfo"] as? [String: Any] else { return false }

        var isBase64File = false
        if options["isBase64"] != nil {
            isBase64File = (safeString(options["isBase64"]) as NSString).boolValue
        }
        let uploadInfo = ossInfo["dir"] as? [String: Any]
        let coverFilePath = resolveCoverFilePath(options)
        let uploadPath = uploadInfo?["path"] as? String
        let uploadType = ossInfo["upload_type"] as? String

        postOssFile(filePath: filePath,
                    uploadPath: uploadPath,
                    isBase64: isBase64File,
                    uploadType: uploadType,
                    ossConfig: ossInfo,
                    success: { [self] in
            let successRes: [String: Any] = ["success": true, "isCover": false, "msg": ""]
            guard let coverFilePath, !coverFilePath.isEmpty else {
                success(successRes)
                return
            }
            var coverIsBase64File = false
            if options["coverIsBase64"] != nil {
                coverIsBase64File = (safeString(options["coverIsBase64"]) as NSString).boolValue
            }
            let coverUploadPath = uploadInfo?["cover_path"] as? String
            let coverUploadType = uploadInfo?["cover_upload_type"] as? String
            postOssFile(filePath: coverFilePath,
                        uploadPath: coverUploadPath,
                        isBase64: coverIsBase64File,
                        uploadType: coverUploadType,
                        ossConfig: ossInfo,
                        success: { success(successRes) },
                        failure: { error in
                success(["success": false, "isCover": true, "msg": error.localizedDescription])
            })
        }, failure: { error in
            success(["success": false, "isCover": false, "msg": error.localizedDescription])
        })
        return true
    }

    private func postOssFile(filePath: String,
                             uploadPath: String?,
                             isBase64: Bool,
                             uploadType: String?,
                             ossConfig: [String: Any],
                             success: @escaping () -> Void,
                             failure: @escaping (NSError) -> Void) {
        guard let url = URL(string: safeString(ossConfig["host"])) else {
            deliverOnMain { failure(NSError(domain: NSURLErrorDomain, code: NSURLErrorBadURL)) }
            return
        }
        let boundary = "Boundary+\(UUID().uuidString)"
        var request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var parts: [(headers: [(String, String)], body: Data)] = []
        func appendFormData(_ value: String, name: String) {
            parts.append(([("Content-Disposition", "form-data; name=\"\(name)\"")], Data(value.utf8)))
        }
        appendFormData(uploadPath ?? "", name: "key")
        appendFormData(safeString(ossConfig["access_id"]), name: "OSSAccessKeyId")
        appendFormData(safeString(ossConfig["policy"]), name: "policy")
        appendFormData(safeString(ossConfig["signature"]), name: "signature")
        var fileHeaders = [("Content-Disposition", "form-data; name=\"file\"; filename=\"file\"")]
        if let uploadType {
            fileHeaders.append(("Content-Type", uploadType))
        }
        parts.append((fileHeaders, loadFileData(filePath: filePath, isBase64: isBase64)))
        appendFormData("200", name: "success_action_status")

        var body = Data()
        for (index, part) in parts.enumerated() {
            body.append(Data((index == 0 ? "--\(boundary)\r\n" : "\r\n--\(boundary)\r\n").utf8))
            for (key, value) in part.headers {
                body.append(Data("\(key): \(value)\r\n".utf8))
            }
            body.append(Data("\r\n".utf8))
            body.append(part.body)
        }
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        let task = session.uploadTask(with: request, from: body) { [self] data, response, error in
            let resultError = (error as NSError?)
                ?? validationError(response: response, data: data ?? Data(), acceptableContentTypes: nil)
            deliverOnMain {
                if let resultError {
                    failure(resultError)
                } else {
                    success()
                }
            }
        }
        task.resume()
    }

    // MARK: - S3

    private func addUploadFileToS3(_ options: [String: Any], success: @escaping ResultHandler) -> Bool {
        guard options["filePath"] != nil else { return false }
        let filePath = safeString(options["filePath"])
        guard FileManager.default.fileExists(atPath: filePath) else { return false }
        var s3Value: Any?
        if options["ossInfo"] != nil {
            s3Value = options["ossInfo"]
        } else if options["s3Info"] != nil {
            s3Value = options["s3Info"]
        }
        guard let s3Info = s3Value as? [String: Any] else { return false }

        var isBase64File = false
        if options["isBase64"] != nil {
            isBase64File = (safeString(options["isBase64"]) as NSString).boolValue
        }
        let uploadInfo = s3Info["dir"] as? [String: Any]
        let coverFilePath = resolveCoverFilePath(options)
        let uploadToken = s3Info["token"] as? String
        let uploadPath = uploadInfo?["path"]
        let uploadType = s3Info["upload_type"] as? String

        putFileToS3(filePath: filePath,
                    uploadPath: uploadPath,
                    isBase64: isBase64File,
                    uploadType: uploadType,
                    uploadToken: uploadToken,
                    s3Config: s3Info,
                    success: { [self] in
            let successRes: [String: Any] = ["success": true, "isCover": false, "msg": ""]
            guard let coverFilePath, !coverFilePath.isEmpty else {
                success(successRes)
                return
            }
            var coverIsBase64File = false
            if options["coverIsBase64"] != nil {
                coverIsBase64File = (safeString(options["coverIsBase64"]) as NSString).boolValue
            }
            let coverUploadPath = uploadInfo?["cover_path"]
            let coverUploadType = s3Info["cover_upload_type"] as? String
            let coverUploadToken = s3Info["cover_token"] as? String
            putFileToS3(filePath: coverFilePath,
                        uploadPath: coverUploadPath,
                        isBase64: coverIsBase64File,
                        uploadType: coverUploadType,
                        uploadToken: coverUploadToken,
                        s3Config: s3Info,
                        success: { success(successRes) },
                        failure: { error in
                success(["success": false, "isCover": true, "msg": error.localizedDescription])
            })
        }, failure: { error in
            success(["success": false, "isCover": false, "msg": error.localizedDescription])
        })
        return true
    }

    private func putFileToS3(filePath: String,
                             uploadPath: Any?,
                             isBase64: Bool,
                             uploadType: String?,
                             uploadToken: String?,
                             s3Config: [String: Any],
                             success: @escaping () -> Void,
                             failure: @escaping (NSError) -> Void) {
        let requestURL = formatArgument(s3Config["host"]) + formatArgument(uploadPath)
        guard let url = URL(string: requestURL) else {
            deliverOnMain { failure(NSError(domain: NSURLErrorDomain, code: NSURLErrorBadURL)) }
            return
        }
        var request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30)
        request.httpMethod = "PUT"
        request.setValue(uploadToken, forHTTPHeaderField: "Authorization")
        request.setValue(safeString(s3Config["date"]), forHTTPHeaderField: "Date")
        request.setValue(uploadType, forHTTPHeaderField: "Content-Type")

        let imageData = loadFileData(filePath: filePath, isBase64: isBase64)
        let task = session.uploadTask(with: request, from: imageData) { [self] data, response, error in
            let resultError = (error as NSError?)
                ?? jsonSerializationError(response: response, data: data ?? Data())
            deliverOnMain {
                if let resultError {
                    failure(resultError)
                } else {
                    success()
                }
            }
        }
        task.resume()
    }

    // MARK: - Response validation (mirrors AFNetworking serializers used by the reference)

    private static let jsonContentTypes: Set<String> = ["application/json", "text/json", "text/javascript"]

    private func contentTypeError(_ response: HTTPURLResponse, data: Data,
                                  acceptableContentTypes: Set<String>?) -> NSError? {
        guard let acceptableContentTypes else { return nil }
        let mime = response.mimeType
        let accepted = mime.map { acceptableContentTypes.contains($0) } ?? false
        guard !accepted, !data.isEmpty, response.url != nil else { return nil }
        return NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotDecodeContentData, userInfo: [
            NSLocalizedDescriptionKey: "Request failed: unacceptable content-type: \(mime ?? "(null)")"
        ])
    }

    private func validationError(response: URLResponse?, data: Data,
                                 acceptableContentTypes: Set<String>?) -> NSError? {
        guard let http = response as? HTTPURLResponse else { return nil }
        var error = contentTypeError(http, data: data, acceptableContentTypes: acceptableContentTypes)
        if !(200..<300).contains(http.statusCode), http.url != nil {
            let reason = HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
            var userInfo: [String: Any] = [NSLocalizedDescriptionKey: "Request failed: \(reason) (\(http.statusCode))"]
            if let error { userInfo[NSUnderlyingErrorKey] = error }
            error = NSError(domain: NSURLErrorDomain, code: NSURLErrorBadServerResponse, userInfo: userInfo)
        }
        return error
    }

    private func jsonSerializationError(response: URLResponse?, data: Data) -> NSError? {
        let validation = validationError(response: response, data: data, acceptableContentTypes: Self.jsonContentTypes)
        if let http = response as? HTTPURLResponse,
           contentTypeError(http, data: data, acceptableContentTypes: Self.jsonContentTypes) != nil {
            return validation
        }
        if data.isEmpty || data == Data(" ".utf8) {
            return validation
        }
        do {
            _ = try JSONSerialization.jsonObject(with: data, options: [])
            return validation
        } catch {
            return error as NSError
        }
    }

    // MARK: - Helpers

    private func resolveCoverFilePath(_ options: [String: Any]) -> String? {
        guard let raw = options["coverFilePath"] as? String else { return nil }
        if !raw.isEmpty, !FileManager.default.fileExists(atPath: raw) {
            return nil
        }
        return raw
    }

    private func loadFileData(filePath: String, isBase64: Bool) -> Data {
        if isBase64 {
            let base64 = filePath.replacingOccurrences(of: "data:image/jpeg;base64,", with: "")
            return Data(base64Encoded: base64, options: .ignoreUnknownCharacters) ?? Data()
        }
        return (try? Data(contentsOf: URL(fileURLWithPath: filePath))) ?? Data()
    }

    private func deliverOnMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }

    /// Equivalent of SAFESTRING: nil / NSNull -> "", otherwise the "%@" description.
    private func safeString(_ value: Any?) -> String {
        guard let value, !(value is NSNull) else { return "" }
        return formatArgument(value)
    }

    /// Equivalent of formatting with "%@".
    private func formatArgument(_ value: Any?) -> String {
        guard let value else { return "(null)" }
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        if value is NSNull { return "<null>" }
        return String(describing: value)
    }
}
