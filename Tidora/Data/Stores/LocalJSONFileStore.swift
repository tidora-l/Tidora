import Foundation

final class LocalJSONFileStore {
    private let fileManager: FileManager
    private let folderURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(fileManager: FileManager = FileManager()) {
        self.fileManager = fileManager
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        folderURL = documents.appendingPathComponent("TidoraLocalData", isDirectory: true)
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if !fileManager.fileExists(atPath: folderURL.path) {
            try? fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
        }
    }

    func read<T: Decodable>(_ type: T.Type, from fileName: String) throws -> T? {
        let url = folderURL.appendingPathComponent(fileName)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        return try decoder.decode(T.self, from: data)
    }

    func write<T: Encodable>(_ value: T, to fileName: String) throws {
        let url = folderURL.appendingPathComponent(fileName)
        let data = try encoder.encode(value)
        try data.write(to: url, options: [.atomic])
    }

    func delete(fileName: String) throws {
        let url = folderURL.appendingPathComponent(fileName)
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
    }
}
