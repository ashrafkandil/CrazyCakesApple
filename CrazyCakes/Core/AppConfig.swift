import Foundation

/// App configuration constants
/// IMPORTANT: Replace the placeholder values below with your actual Turso credentials
enum AppConfig {
    /// Turso database URL - Get from your Turso dashboard
    /// Example: libsql://crazy-cakes-ashrafkandil.aws-us-east-1.turso.io
    static let tursoDatabaseURL = "libsql://crazy-cakes-ashrafkandil.aws-us-east-1.turso.io"

    /// Turso auth token - Get from your Turso dashboard
    /// IMPORTANT: Keep this secure! Consider using Keychain for production builds
    static let tursoAuthToken = "eyJhbGciOiJFZERTQSIsInR5cCI6IkpXVCJ9.eyJhIjoicnciLCJpYXQiOjE3OTUyOTQ0NTUsImlkIjoiMDFhMWZmZTEtYjgwMS03Y2Y0LWE1OGEtM2U2YTdmNjNhZDJmIiwia2lkIjoiRkZSR191U01CYnJGN29Oa0RMempuemxnTllzNkNpUEZ6WkVnZFZtMHo0ZyIsInJpZCI6ImIxMWMzNmI0LTAzZWYtNDQzMi1hMDE3LTI2MTdmNjg5ZjNkOCJ9.z-YH5ARu_4-Y8votICmYMrK3bax4AmQWDbuhA8Vy9EMSQKhvaH_XEOqkTkMcnOpktJYvp1l3EhYqL_Cas8itCA"

    /// Contact information
    static let supportEmail = "ashrafkandil1313@gmail.com"
    static let supportPhone = "416.275.5441"

    /// Base URL for the remotely published mobile content pack.
    static let contentBaseURL: String = {
        guard let url = Bundle.main.url(forResource: "AppConfig", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let propertyList = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let values = propertyList as? [String: Any],
              let value = values["MobileContentURL"] as? String else {
            return ""
        }
        return value
    }()

    /// App identification
    static let appId = "ios"
    static let appName = "CrazyCakes"
    static let appVersion = "1.0.0"
}
