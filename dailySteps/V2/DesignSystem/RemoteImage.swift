//
//  RemoteImage.swift
//  dailySteps v2
//
//  Pictures from the Newsroom (comic strips, gossip photos), saved on the phone
//  after the first download so back issues and offline reading still show them.
//

import SwiftUI
import UIKit
import CryptoKit

actor RemoteImageCache {
    static let shared = RemoteImageCache()

    private var memory: [URL: UIImage] = [:]
    private let folder: URL = {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let folder = base.appendingPathComponent("EditorsDeskImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }()

    func image(for url: URL) async -> UIImage? {
        if let image = memory[url] { return image }
        let file = fileURL(for: url)
        if let data = try? Data(contentsOf: file), let image = UIImage(data: data) {
            memory[url] = image
            return image
        }
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let image = UIImage(data: data) else { return nil }
        try? data.write(to: file, options: .atomic)
        memory[url] = image
        return image
    }

    func prefetch(_ urls: [URL]) async {
        for url in urls { _ = await image(for: url) }
    }

    private func fileURL(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return folder.appendingPathComponent(name)
    }
}

/// Shows a Newsroom picture. While it loads (or if it can't), shows `placeholder`.
struct RemoteImage<Placeholder: View>: View {
    let url: URL
    var contentMode: ContentMode = .fill
    @ViewBuilder var placeholder: () -> Placeholder

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            image = await RemoteImageCache.shared.image(for: url)
        }
    }
}
