//
//  TipService.swift
//  dailySteps v2
//
//  Sends a reader's gossip tip (and up to 3 photos) to the Newsroom's private inbox in Supabase.
//  Readers can only send: nobody can read tips from the app. Photos are shrunk and re-encoded
//  before upload, which also strips their hidden location data.
//

import Foundation
import UIKit

enum TipError: LocalizedError {
    case notSetUp, tooManyToday, failed

    var errorDescription: String? {
        switch self {
        case .notSetUp: return "Tips aren't open yet. Try again soon."
        case .tooManyToday: return "That's a lot of scoops for one day! Pip can take more tomorrow."
        case .failed: return "The tip didn't reach the newsroom. Check your connection and try again."
        }
    }
}

final class TipService: @unchecked Sendable {
    static let shared = TipService()

    static let maxPhotos = 3
    static let maxLength = 400
    static let maxNameLength = 40

    /// An anonymous ID for this phone, so the server can limit tips per day. It's not linked to the reader.
    private var deviceID: String {
        let key = "v2.tipDeviceID"
        if let id = UserDefaults.standard.string(forKey: key) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: key)
        return id
    }

    func send(body: String, signedName: String?, photos: [UIImage]) async throws {
        guard SupabaseConfig.isConfigured else { throw TipError.notSetUp }
        let tipID = UUID().uuidString.lowercased()

        // 1. Photos first, into the private tip-photos bucket.
        var paths: [String] = []
        for (index, photo) in photos.prefix(Self.maxPhotos).enumerated() {
            guard let data = Self.prepare(photo) else { continue }
            let path = "tips/\(tipID)/\(index + 1).jpg"
            try await upload(data, to: path)
            paths.append(path)
        }

        // 2. Then the tip itself.
        let name = signedName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let row: [String: Any] = [
            "body": String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxLength)),
            "signed_name": (name?.isEmpty == false) ? String(name!.prefix(Self.maxNameLength)) : NSNull(),
            "photo_paths": paths,
            "device_id": deviceID
        ]
        var request = authorized(URLRequest(url: URL(string: SupabaseConfig.url + "/rest/v1/tips")!))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")   // readers can't read tips back
        request.httpBody = try JSONSerialization.data(withJSONObject: row)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            print("tips: send failed \(status): \(text)")
            throw text.contains("too many tips") ? TipError.tooManyToday : TipError.failed
        }
    }

    // MARK: - Helpers

    private func upload(_ data: Data, to path: String) async throws {
        var request = authorized(URLRequest(url: URL(string: SupabaseConfig.url + "/storage/v1/object/tip-photos/" + path)!))
        request.httpMethod = "POST"
        request.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
        request.setValue("false", forHTTPHeaderField: "x-upsert")
        let (body, response) = try await URLSession.shared.upload(for: request, from: data)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            print("tips: photo upload failed \(status): \(String(data: body, encoding: .utf8) ?? "")")
            throw TipError.failed
        }
    }

    private func authorized(_ request: URLRequest) -> URLRequest {
        var request = request
        request.timeoutInterval = 30
        request.setValue(SupabaseConfig.anonKey, forHTTPHeaderField: "apikey")
        if SupabaseConfig.anonKey.hasPrefix("eyJ") {
            request.setValue("Bearer \(SupabaseConfig.anonKey)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    /// Longest side 1600 px, JPEG. Re-encoding drops the photo's metadata, including where it was taken.
    static func prepare(_ image: UIImage) -> Data? {
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, 1600 / max(longest, 1))
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }
}
