import AVFoundation
import CoreMedia
import Foundation
import ImageIO
import UIKit

/// Resolves Turso image URLs to Cloudflare objects, with a memory cache.
final class MediaLibrary {
    static let shared = MediaLibrary()

    private let cache = NSCache<NSString, UIImage>()
    private let frameCache = NSCache<NSString, UIImage>()
    private let lock = NSLock()
    private var contentVersion = ""
    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.urlCache = URLCache(
            memoryCapacity: 32 * 1024 * 1024,
            diskCapacity: 256 * 1024 * 1024,
            diskPath: "mobile-content-media"
        )
        session = URLSession(configuration: configuration)
        cache.countLimit = 240
    }

    func setVersion(_ version: String) {
        lock.lock()
        contentVersion = version
        lock.unlock()
    }

    func version() -> String {
        lock.lock()
        defer { lock.unlock() }
        return contentVersion
    }

    /// Returns only absolute Cloudflare URLs stored in Turso media rows.
    func remoteURL(for src: String) -> URL? {
        if let direct = URLComponents(string: src.replacingOccurrences(of: " ", with: "%20")),
           direct.scheme?.lowercased() == "https",
           direct.host?.lowercased().hasSuffix(".r2.dev") == true {
            return direct.url
        }

        return nil
    }

    func firstFrame(for src: String) async -> UIImage? {
        let key = cacheKey(for: src) + "#frame"
        if let cached = frameCache.object(forKey: key as NSString) { return cached }
        guard let remote = remoteURL(for: src) else { return nil }
        let asset = AVURLAsset(url: remote)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        do {
            let (cgImage, _) = try await generator.image(at: .zero)
            let image = UIImage(cgImage: cgImage)
            frameCache.setObject(image, forKey: key as NSString)
            return image
        } catch {
            return nil
        }
    }

    /// Fetches the database URL; a missing or failed URL yields the UI placeholder.
    func image(for src: String) async -> UIImage? {
        let key = cacheKey(for: src)
        if let cached = cache.object(forKey: key as NSString) { return cached }

        guard let remote = remoteURL(for: src) else { return nil }
        var request = URLRequest(url: remote, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 30)
        request.setValue("image/*", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let image = MediaLibrary.decode(data: data) else { return nil }
        cache.setObject(image, forKey: key as NSString)
        return image
    }

    func cachedImage(for src: String) -> UIImage? {
        cache.object(forKey: cacheKey(for: src) as NSString)
    }

    private func cacheKey(for src: String) -> String {
        "\(version())|\(MediaRegistry.normalizedPath(src))"
    }

    /// Down-samples large photographs so grids of 4000px originals stay in memory budget.
    private static func decode(data: Data, maxPixel: Int = 2048) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}
