import Foundation
#if canImport(CoreKit)
import CoreKit
#endif

public enum AppLocalization {
    public static func setPreferredLanguage(_ language: AppLanguage) {
        LanguageState.shared.setPreferredLanguage(language)
    }

    public static func preferredLanguage() -> AppLanguage {
        LanguageState.shared.preferredLanguage()
    }

    public static func resolvedLanguage(for preferredLanguage: AppLanguage? = nil) -> AppLanguage {
        let language = preferredLanguage ?? LanguageState.shared.preferredLanguage()
        guard language == .system else {
            return language
        }

        let identifier = Locale.preferredLanguages.first ?? Locale.current.identifier
        if identifier.hasPrefix("zh") {
            return .zhHans
        }
        if identifier.hasPrefix("ja") {
            return .japanese
        }
        return .english
    }

    public static func locale(for preferredLanguage: AppLanguage? = nil) -> Locale {
        switch resolvedLanguage(for: preferredLanguage) {
        case .system:
            Locale.current
        case .zhHans:
            Locale(identifier: "zh-Hans")
        case .english:
            Locale(identifier: "en")
        case .japanese:
            Locale(identifier: "ja")
        }
    }

    public static func localizer(for preferredLanguage: AppLanguage? = nil) -> AppLocalizer {
        AppLocalizer(language: resolvedLanguage(for: preferredLanguage))
    }
}

public struct AppLocalizer: Sendable {
    public let language: AppLanguage
    public let locale: Locale

    init(language: AppLanguage) {
        self.language = language
        self.locale = AppLocalization.locale(for: language)
    }

    public func string(_ key: String, replacements: [String: String] = [:]) -> String {
        let table = LocalizationCatalog.shared.table(for: language)
        let fallback = LocalizationCatalog.shared.table(for: .english)
        let template = table[key] ?? fallback[key] ?? key

        return replacements.reduce(template) { partial, item in
            partial.replacingOccurrences(of: "{\(item.key)}", with: item.value)
        }
    }
}

private final class LanguageState: @unchecked Sendable {
    static let shared = LanguageState()

    private let lock = NSLock()
    private var storedPreferredLanguage: AppLanguage = .system

    func setPreferredLanguage(_ language: AppLanguage) {
        lock.lock()
        storedPreferredLanguage = language
        lock.unlock()
    }

    func preferredLanguage() -> AppLanguage {
        lock.lock()
        defer { lock.unlock() }
        return storedPreferredLanguage
    }
}

private struct LocalizationCatalog: Sendable {
    static let shared = load()

    let values: [String: [String: String]]

    func table(for language: AppLanguage) -> [String: String] {
        values[language.rawValue] ?? values["en"] ?? [:]
    }

    private static func load() -> LocalizationCatalog {
        guard let data = loadCatalogData(),
              let values = try? JSONDecoder().decode([String: [String: String]].self, from: data) else {
            return LocalizationCatalog(values: [:])
        }

        return LocalizationCatalog(values: values)
    }

    private static func loadCatalogData() -> Data? {
        for url in catalogCandidateURLs() {
            if let data = try? Data(contentsOf: url) {
                return data
            }
        }

        return nil
    }

    private static func catalogCandidateURLs() -> [URL] {
        var urls: [URL] = []
        var seen = Set<String>()

#if SWIFT_PACKAGE
        if let moduleURL = Bundle.module.url(forResource: "Localizations", withExtension: "json") {
            append(moduleURL, to: &urls, seen: &seen)
        }
#endif

        let bundles = [Bundle.main, Bundle(for: BundleSentinel.self)] + Bundle.allFrameworks + Bundle.allBundles

        for bundle in bundles {
            if let directURL = bundle.url(forResource: "Localizations", withExtension: "json") {
                append(directURL, to: &urls, seen: &seen)
            }

            if let resourceURL = bundle.resourceURL {
                append(
                    resourceURL
                        .appendingPathComponent("SupportKit_SupportKit.bundle", isDirectory: true)
                        .appendingPathComponent("Localizations.json"),
                    to: &urls,
                    seen: &seen
                )
            }

            append(
                bundle.bundleURL
                    .appendingPathComponent("SupportKit_SupportKit.bundle", isDirectory: true)
                    .appendingPathComponent("Localizations.json"),
                to: &urls,
                seen: &seen
            )
        }

        if let executableURL = Bundle.main.executableURL {
            append(
                executableURL
                    .deletingLastPathComponent()
                    .deletingLastPathComponent()
                    .appendingPathComponent("Resources/Localizations.json"),
                to: &urls,
                seen: &seen
            )

            append(
                executableURL
                    .deletingLastPathComponent()
                    .deletingLastPathComponent()
                    .appendingPathComponent("Resources/SupportKit_SupportKit.bundle", isDirectory: true)
                    .appendingPathComponent("Localizations.json"),
                to: &urls,
                seen: &seen
            )
        }

        return urls
    }

    private static func append(_ url: URL, to urls: inout [URL], seen: inout Set<String>) {
        let path = url.standardizedFileURL.path
        guard seen.insert(path).inserted else { return }
        urls.append(url)
    }
}

private final class BundleSentinel {}
