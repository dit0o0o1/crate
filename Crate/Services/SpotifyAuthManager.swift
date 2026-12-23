import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

enum SpotifyAuthError: LocalizedError {
    case missingClientID
    case cancelled
    case invalidCallback
    case authDenied(String)
    case tokenExchangeFailed(String)
    case notAuthenticated

    var errorDescription: String? {
        switch self {
        case .missingClientID:
            return "Enter your Spotify Client ID first."
        case .cancelled:
            return "Spotify sign-in was cancelled."
        case .invalidCallback:
            return "Unexpected callback from Spotify."
        case .authDenied(let msg):
            return "Spotify sign-in declined: \(msg)"
        case .tokenExchangeFailed(let msg):
            return "Could not complete Spotify sign-in: \(msg)"
        case .notAuthenticated:
            return "Connect your Spotify account in Profile first."
        }
    }
}

struct SpotifyTokens: Codable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date

    var isExpiredOrExpiringSoon: Bool {
        Date.now.addingTimeInterval(60) >= expiresAt
    }
}

/// Handles Spotify Authorization Code Flow with PKCE via ASWebAuthenticationSession.
/// No Client Secret or backend server is required.
@MainActor
final class SpotifyAuthManager: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let callbackScheme = "crate-spotify-auth"
    static let redirectURI = "crate-spotify-auth://callback"
    static let scopes = [
        "user-read-currently-playing",
        "user-read-recently-played",
        "user-read-playback-state",
        "user-modify-playback-state",
    ].joined(separator: " ")

    private enum Keys {
        static let clientID = "spotify_client_id"
        static let tokens = "spotify_tokens_json"
        static let userDisplayName = "spotify_user_name"
    }

    private var activeSession: ASWebAuthenticationSession?

    var clientID: String {
        get {
            if let saved = KeychainStore.load(for: Keys.clientID), !saved.isEmpty {
                return saved
            }
            let bundled = (Bundle.main.object(forInfoDictionaryKey: "CrateSpotifyClientID") as? String) ?? ""
            return bundled.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                KeychainStore.delete(for: Keys.clientID)
            } else {
                KeychainStore.save(trimmed, for: Keys.clientID)
            }
        }
    }

    var cachedDisplayName: String? {
        get { KeychainStore.load(for: Keys.userDisplayName) }
        set {
            if let newValue, !newValue.isEmpty {
                KeychainStore.save(newValue, for: Keys.userDisplayName)
            } else {
                KeychainStore.delete(for: Keys.userDisplayName)
            }
        }
    }

    var storedTokens: SpotifyTokens? {
        get {
            guard let json = KeychainStore.load(for: Keys.tokens),
                  let data = json.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(SpotifyTokens.self, from: data)
        }
        set {
            if let newValue,
               let data = try? JSONEncoder().encode(newValue),
               let json = String(data: data, encoding: .utf8) {
                KeychainStore.save(json, for: Keys.tokens)
            } else {
                KeychainStore.delete(for: Keys.tokens)
            }
        }
    }

    var isSignedIn: Bool {
        storedTokens != nil && !clientID.isEmpty
    }

    func signOut() {
        storedTokens = nil
        cachedDisplayName = nil
    }

    /// Launches Spotify's PKCE OAuth sheet, exchanges the auth code for tokens,
    /// and saves them to Keychain.
    func signIn(clientID rawClientID: String) async throws -> SpotifyTokens {
        let trimmedID = rawClientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty else { throw SpotifyAuthError.missingClientID }
        self.clientID = trimmedID

        let verifier = Self.generateCodeVerifier()
        let challenge = Self.codeChallenge(for: verifier)
        let state = UUID().uuidString

        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: trimmedID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "scope", value: Self.scopes),
            URLQueryItem(name: "state", value: state),
        ]
        guard let authURL = components.url else { throw SpotifyAuthError.invalidCallback }

        let callbackURL = try await startWebAuthSession(url: authURL)
        guard let callbackComponents = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false) else {
            throw SpotifyAuthError.invalidCallback
        }
        let queryItems = callbackComponents.queryItems ?? []
        if let err = queryItems.first(where: { $0.name == "error" })?.value {
            throw SpotifyAuthError.authDenied(err)
        }
        guard queryItems.first(where: { $0.name == "state" })?.value == state,
              let code = queryItems.first(where: { $0.name == "code" })?.value else {
            throw SpotifyAuthError.invalidCallback
        }

        let tokens = try await exchangeCodeForTokens(
            code: code,
            verifier: verifier,
            clientID: trimmedID
        )
        self.storedTokens = tokens
        return tokens
    }

    /// Returns a valid access token, automatically refreshing if expired.
    func validAccessToken() async throws -> String {
        guard let current = storedTokens else { throw SpotifyAuthError.notAuthenticated }
        if !current.isExpiredOrExpiringSoon {
            return current.accessToken
        }
        let refreshed = try await refreshAccessToken(using: current.refreshToken, clientID: clientID)
        self.storedTokens = refreshed
        return refreshed.accessToken
    }

    // MARK: - ASWebAuthenticationSession

    private func startWebAuthSession(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: url,
                callbackURLScheme: Self.callbackScheme
            ) { [weak self] callbackURL, error in
                self?.activeSession = nil
                if let error = error as? ASWebAuthenticationSessionError,
                   error.code == .canceledLogin {
                    continuation.resume(throwing: SpotifyAuthError.cancelled)
                    return
                }
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let callbackURL else {
                    continuation.resume(throwing: SpotifyAuthError.invalidCallback)
                    return
                }
                continuation.resume(returning: callbackURL)
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.activeSession = session
            session.start()
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) {
            return keyWindow
        }
        if let window = scenes.flatMap(\.windows).first {
            return window
        }
        return ASPresentationAnchor()
    }

    // MARK: - Token endpoints

    private struct TokenResponse: Decodable {
        let access_token: String
        let expires_in: Int
        let refresh_token: String?
    }

    private func exchangeCodeForTokens(code: String, verifier: String, clientID: String) async throws -> SpotifyTokens {
        let body = [
            "client_id": clientID,
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectURI,
            "code_verifier": verifier,
        ]
        return try await postTokenForm(body, fallbackRefreshToken: nil)
    }

    private func refreshAccessToken(using refreshToken: String, clientID: String) async throws -> SpotifyTokens {
        let body = [
            "client_id": clientID,
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
        ]
        return try await postTokenForm(body, fallbackRefreshToken: refreshToken)
    }

    private func postTokenForm(_ params: [String: String], fallbackRefreshToken: String?) async throws -> SpotifyTokens {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formURLEncoded(params).data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyAuthError.tokenExchangeFailed("No HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw SpotifyAuthError.tokenExchangeFailed(msg)
        }
        let decoded = try JSONDecoder().decode(TokenResponse.self, from: data)
        let refresh = decoded.refresh_token ?? fallbackRefreshToken ?? ""
        return SpotifyTokens(
            accessToken: decoded.access_token,
            refreshToken: refresh,
            expiresAt: Date.now.addingTimeInterval(TimeInterval(decoded.expires_in))
        )
    }

    private func formURLEncoded(_ params: [String: String]) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=")
        return params.map { key, value in
            let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let v = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(k)=\(v)"
        }
        .joined(separator: "&")
    }

    // MARK: - PKCE helpers

    private static func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return base64URL(Data(bytes))
    }

    private static func codeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return base64URL(Data(digest))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
