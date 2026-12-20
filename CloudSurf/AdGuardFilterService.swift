import Foundation
import Combine
import WebKit

@MainActor
final class AdGuardFilterService: ObservableObject {
    static let shared = AdGuardFilterService()

    @Published private(set) var subscriptionURL: String
    @Published private(set) var status = "No custom filter list configured."
    @Published private(set) var ruleList: WKContentRuleList?
    @Published private(set) var revision = 0

    private let defaults = UserDefaults.standard
    private let storageKey = "cloudsurf.adguard.subscriptionURL"

    private init() {
        subscriptionURL = UserDefaults.standard.string(forKey: "cloudsurf.adguard.subscriptionURL") ?? ""
        if !subscriptionURL.isEmpty {
            Task { await refresh() }
        }
    }

    func updateSubscription(_ rawValue: String) async {
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            subscriptionURL = ""
            defaults.removeObject(forKey: storageKey)
            ruleList = nil
            revision += 1
            status = "Custom filter list removed. Built-in blocking remains active."
            return
        }
        guard let url = URL(string: value), url.scheme == "https", url.host != nil else {
            status = "Enter a valid HTTPS filter-list URL."
            return
        }
        subscriptionURL = url.absoluteString
        defaults.set(subscriptionURL, forKey: storageKey)
        await refresh()
    }

    func refresh() async {
        guard let url = URL(string: subscriptionURL), url.scheme == "https" else {
            status = "Add an HTTPS filter-list URL."
            return
        }
        status = "Downloading filter list…"
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 30
            request.setValue("CloudSurf/1.0 (WebKit content blocker)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw FilterError.downloadFailed
            }
            guard let text = String(data: data, encoding: .utf8) else {
                throw FilterError.invalidEncoding
            }
            let rules = Self.convertSupportedRules(from: text)
            guard !rules.isEmpty else { throw FilterError.noSupportedRules }
            let jsonData = try JSONSerialization.data(withJSONObject: rules)
            guard let json = String(data: jsonData, encoding: .utf8) else {
                throw FilterError.invalidEncoding
            }
            let compiled = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<WKContentRuleList, Error>) in
                WKContentRuleListStore.default().compileContentRuleList(
                    forIdentifier: "CloudSurf.AdGuardSubscription",
                    encodedContentRuleList: json
                ) { list, error in
                    if let list {
                        continuation.resume(returning: list)
                    } else {
                        continuation.resume(throwing: error ?? FilterError.compilationFailed)
                    }
                }
            }
            ruleList = compiled
            revision += 1
            status = "Active: \(rules.count) supported network rules loaded."
        } catch {
            status = "Filter update failed: \(error.localizedDescription)"
        }
    }

    private static func convertSupportedRules(from text: String) -> [[String: Any]] {
        let resourceTypes = ["script", "image", "style-sheet", "font", "media", "raw"]
        var seen = Set<String>()
        var output: [[String: Any]] = []

        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = String(rawLine).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty,
                  !line.hasPrefix("!"),
                  !line.hasPrefix("#"),
                  !line.hasPrefix("@@"),
                  !line.contains("##"),
                  line.hasPrefix("||") else { continue }

            let body = String(line.dropFirst(2))
            let domain = String(body.prefix {
                $0.isLetter || $0.isNumber || $0 == "." || $0 == "-"
            }).lowercased()
            guard domain.contains("."),
                  !domain.hasPrefix("."),
                  !domain.hasSuffix("."),
                  !domain.contains(".."),
                  !seen.contains(line),
                  body.dropFirst(domain.count).first == "^" else { continue }

            seen.insert(line)
            let options = body.split(separator: "$", maxSplits: 1).dropFirst().first.map(String.init) ?? ""
            var selectedTypes: [String] = []
            for option in options.split(separator: ",") {
                switch option.split(separator: "=", maxSplits: 1).first.map(String.init) ?? "" {
                case "script": selectedTypes.append("script")
                case "image": selectedTypes.append("image")
                case "stylesheet": selectedTypes.append("style-sheet")
                case "font": selectedTypes.append("font")
                case "media": selectedTypes.append("media")
                case "xmlhttprequest", "xhr", "fetch": selectedTypes.append("raw")
                default: break
                }
            }
            let trigger: [String: Any] = [
                "url-filter": ".*",
                "if-domain": [domain, "*." + domain],
                "resource-type": selectedTypes.isEmpty ? resourceTypes : Array(Set(selectedTypes)).sorted()
            ]
            output.append([
                "trigger": trigger,
                "action": ["type": "block"]
            ])
            if output.count >= 10_000 { break }
        }
        return output
    }

    private enum FilterError: LocalizedError {
        case downloadFailed, invalidEncoding, noSupportedRules, compilationFailed

        var errorDescription: String? {
            switch self {
            case .downloadFailed: "The filter server returned an unsuccessful response."
            case .invalidEncoding: "The filter list could not be read as UTF-8 text."
            case .noSupportedRules: "No supported AdGuard host rules were found in this list."
            case .compilationFailed: "WebKit could not compile the filter rules."
            }
        }
    }
}
