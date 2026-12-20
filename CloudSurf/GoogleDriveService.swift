import Foundation
import Combine
import AuthenticationServices
import CryptoKit
import Security
import UIKit
import UniformTypeIdentifiers

struct DriveFolder: Codable, Identifiable, Hashable {
    let id: String
    let name: String
}

@MainActor
final class GoogleDriveService: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GoogleDriveService()

    @Published private(set) var isSignedIn = false
    @Published private(set) var folders: [DriveFolder] = []
    @Published var errorMessage: String?

    private let clientID = Bundle.main.object(forInfoDictionaryKey: "GoogleOAuthClientID") as? String ?? ""
    private let keychainKey = "CloudSurf.GoogleDrive.RefreshToken"
    private var accessToken: String?
    private var accessTokenExpiresAt: Date?
    private var authSession: ASWebAuthenticationSession?

    private var callbackScheme: String {
        let clientPrefix = clientID.replacingOccurrences(of: ".apps.googleusercontent.com", with: "")
        return "com.googleusercontent.apps.\(clientPrefix)"
    }

    private var redirectURI: String { "\(callbackScheme):/oauth2redirect" }

    override private init() {
        super.init()
        isSignedIn = KeychainTokenStore.read(key: keychainKey) != nil
    }

    func signIn() async throws {
        guard !clientID.isEmpty, !clientID.contains("YOUR_"), !clientID.contains("REPLACE_WITH") else {
            throw DriveError.missingClientID
        }

        let verifier = Self.randomString(length: 64)
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8)))
            .base64URLEncodedString()
        let state = Self.randomString(length: 24)

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "https://www.googleapis.com/auth/drive"),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256")
        ]
        guard let authURL = components.url else { throw DriveError.invalidAuthorizationURL }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            authSession = ASWebAuthenticationSession(url: authURL, callbackURLScheme: callbackScheme) { [weak self] callback, error in
                guard let self else {
                    continuation.resume(throwing: DriveError.authenticationCancelled)
                    return
                }
                Task { @MainActor in
                    if let error {
                        continuation.resume(throwing: error)
                        return
                    }
                    guard let callback,
                          let values = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems,
                          let returnedState = values.first(where: { $0.name == "state" })?.value,
                          returnedState == state,
                          let code = values.first(where: { $0.name == "code" })?.value else {
                        continuation.resume(throwing: DriveError.invalidOAuthResponse)
                        return
                    }
                    do {
                        let tokens = try await self.exchangeAuthorizationCode(code, verifier: verifier)
                        self.accessToken = tokens.accessToken
                        self.accessTokenExpiresAt = Date().addingTimeInterval(tokens.expiresIn ?? 3600)
                        if let refreshToken = tokens.refreshToken {
                            KeychainTokenStore.save(refreshToken, key: self.keychainKey)
                        }
                        self.isSignedIn = true
                        continuation.resume()
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
            authSession?.presentationContextProvider = self
            authSession?.prefersEphemeralWebBrowserSession = false
            if authSession?.start() != true {
                continuation.resume(throwing: DriveError.authenticationCouldNotStart)
            }
        }
    }

    func signOut() {
        accessToken = nil
        accessTokenExpiresAt = nil
        KeychainTokenStore.delete(key: keychainKey)
        isSignedIn = false
        folders = []
    }

    func listFolders(parentID: String = "root") async throws -> [DriveFolder] {
        let token = try await validAccessToken()
        var components = URLComponents(string: "https://www.googleapis.com/drive/v3/files")!
        components.queryItems = [
            URLQueryItem(name: "q", value: "mimeType = 'application/vnd.google-apps.folder' and '\(parentID)' in parents and trashed = false"),
            URLQueryItem(name: "fields", value: "files(id,name)"),
            URLQueryItem(name: "orderBy", value: "name"),
            URLQueryItem(name: "pageSize", value: "1000")
        ]
        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.validate(response)
        let result = try JSONDecoder().decode(FolderListResponse.self, from: data)
        let resultFolders = result.files.map { DriveFolder(id: $0.id, name: $0.name) }
        folders = resultFolders
        return resultFolders
    }

    func createFolder(name: String, parentID: String = "root") async throws -> DriveFolder {
        let token = try await validAccessToken()
        var request = URLRequest(url: URL(string: "https://www.googleapis.com/drive/v3/files?fields=id,name")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "name": name,
            "mimeType": "application/vnd.google-apps.folder",
            "parents": [parentID]
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.validate(response)
        return try JSONDecoder().decode(DriveFolder.self, from: data)
    }

    func upload(fileURL: URL, fileName: String, parentID: String) async throws {
        let token = try await validAccessToken()
        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        let mime = Self.mimeType(for: fileURL)

        var start = URLRequest(url: URL(string: "https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&fields=id,name")!)
        start.httpMethod = "POST"
        start.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        start.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        start.setValue(mime, forHTTPHeaderField: "X-Upload-Content-Type")
        start.setValue(String(size), forHTTPHeaderField: "X-Upload-Content-Length")
        start.httpBody = try JSONSerialization.data(withJSONObject: [
            "name": fileName,
            "parents": [parentID]
        ])
        let (_, startResponse) = try await URLSession.shared.data(for: start)
        guard let http = startResponse as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let uploadURLString = http.value(forHTTPHeaderField: "Location"),
              let uploadURL = URL(string: uploadURLString) else {
            throw DriveError.uploadSessionFailed
        }

        var uploadRequest = URLRequest(url: uploadURL)
        uploadRequest.httpMethod = "PUT"
        uploadRequest.setValue(mime, forHTTPHeaderField: "Content-Type")
        uploadRequest.setValue(size > 0 ? "bytes 0-\(size - 1)/\(size)" : "bytes */0", forHTTPHeaderField: "Content-Range")
        let (_, uploadResponse) = try await URLSession.shared.upload(for: uploadRequest, fromFile: fileURL)
        try Self.validate(uploadResponse)
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? UIWindow()
    }

    private func validAccessToken() async throws -> String {
        if let accessToken, let expiry = accessTokenExpiresAt, expiry.timeIntervalSinceNow > 60 {
            return accessToken
        }
        guard let refreshToken = KeychainTokenStore.read(key: keychainKey) else {
            throw DriveError.notSignedIn
        }
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formBody([
            "client_id": clientID,
            "refresh_token": refreshToken,
            "grant_type": "refresh_token"
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.validate(response)
        let tokens = try JSONDecoder().decode(TokenResponse.self, from: data)
        accessToken = tokens.accessToken
        accessTokenExpiresAt = Date().addingTimeInterval(tokens.expiresIn ?? 3600)
        return tokens.accessToken
    }

    private func exchangeAuthorizationCode(_ code: String, verifier: String) async throws -> TokenResponse {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formBody([
            "client_id": clientID,
            "code": code,
            "code_verifier": verifier,
            "grant_type": "authorization_code",
            "redirect_uri": redirectURI
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.validate(response)
        return try JSONDecoder().decode(TokenResponse.self, from: data)
    }

    private static func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw DriveError.serverRejectedRequest
        }
    }

    private static func formBody(_ values: [String: String]) -> Data {
        var components = URLComponents()
        components.queryItems = values.map { URLQueryItem(name: $0.key, value: $0.value) }
        return Data((components.percentEncodedQuery ?? "").utf8)
    }

    private static func randomString(length: Int) -> String {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        return String((0..<length).compactMap { _ in alphabet.randomElement() })
    }

    private static func mimeType(for url: URL) -> String {
        UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
    }

    private struct FolderListResponse: Decodable {
        struct Item: Decodable { let id: String; let name: String }
        let files: [Item]
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let refreshToken: String?
        let expiresIn: Double?
        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
        }
    }

    enum DriveError: LocalizedError {
        case missingClientID, invalidAuthorizationURL, authenticationCancelled
        case invalidOAuthResponse, authenticationCouldNotStart, notSignedIn
        case uploadSessionFailed, serverRejectedRequest

        var errorDescription: String? {
            switch self {
            case .missingClientID: "Add a Google OAuth iOS client ID to the app configuration."
            case .invalidAuthorizationURL: "Could not create the Google sign-in URL."
            case .authenticationCancelled: "Google sign-in was cancelled."
            case .invalidOAuthResponse: "Google returned an invalid sign-in response."
            case .authenticationCouldNotStart: "Google sign-in could not be started."
            case .notSignedIn: "Connect a Google Drive account first."
            case .uploadSessionFailed: "Google Drive could not create an upload session."
            case .serverRejectedRequest: "Google Drive rejected the request. Check account permissions and configuration."
            }
        }
    }
}

private enum KeychainTokenStore {
    static func save(_ value: String, key: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data
        ]
        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }

    static func read(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(key: String) {
        SecItemDelete([
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key
        ] as CFDictionary)
    }
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
