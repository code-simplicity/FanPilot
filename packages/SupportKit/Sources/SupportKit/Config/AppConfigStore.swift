import Foundation
#if canImport(CoreKit)
import CoreKit
#endif

public actor AppConfigStore {
    private let fileURL: URL
    private let logger = FanPilotLogger(category: "config")
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(fileManager: FileManager = .default) {
        let baseURL = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/FanPilot", isDirectory: true)
        self.fileURL = baseURL.appendingPathComponent("config.json")
    }

    public func load() -> AppConfig {
        do {
            let data = try Data(contentsOf: fileURL)
            return try decoder.decode(AppConfig.self, from: data)
        } catch {
            logger.debug("使用默认配置：\(error.localizedDescription)")
            return .default
        }
    }

    public func save(_ config: AppConfig) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try encoder.encode(config)
        try data.write(to: fileURL, options: .atomic)
        logger.info("配置已保存到 \(fileURL.path)")
    }

    public func url() -> URL {
        fileURL
    }
}
