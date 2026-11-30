import Foundation

/// Normalizes database media URLs for image cache keys. Media is never bundled.
enum MediaRegistry {
    /// Normalizes a database media path the same way the React Native app does.
    static func normalizedPath(_ src: String) -> String {
        var value = src
        if let queryIndex = value.firstIndex(of: "?") {
            value = String(value[value.startIndex..<queryIndex])
        }
        value = value.replacingOccurrences(of: "\\", with: "/")
        if let decoded = value.removingPercentEncoding {
            value = decoded
        }
        guard let dot = value.lastIndex(of: "."), let slash = value.lastIndex(of: "/"),
              value.distance(from: value.startIndex, to: dot) > value.distance(from: value.startIndex, to: slash)
        else { return value }
        return String(value[value.startIndex..<dot]) + value[dot...].lowercased()
    }

}
