import Foundation

/// Loads the theme catalog and the iOS-specific selection directly from Turso.
final class ThemeRepository {
    static let shared = ThemeRepository()
    private var cachedThemes: [Theme] = []
    private var selectedTheme: Theme?
    private let queue = DispatchQueue(label: "com.marwacrazycakes.theme.repository")
    private init() {}

    func loadThemes() async throws {
        let rows = try await TursoClient.shared.query("""
            SELECT id, name, primary_color, primary_foreground, secondary_color, secondary_foreground,
                   background, surface, muted, muted_foreground, border, gold, overlay, blush, sort
            FROM themes ORDER BY sort, id
            """).rows
        let selection = try await TursoClient.shared.query("""
            SELECT default_theme_id FROM app_themes WHERE app_id = ? LIMIT 1
            """, params: ["ios"]).rows.first?["default_theme_id"] as? Int
        let themes = rows.compactMap { row -> Theme? in
            guard let id = row["id"] as? Int, let name = row["name"] as? String else { return nil }
            return Theme(
                id: id,
                name: name,
                primaryColorHex: row["primary_color"] as? String ?? "#e8b4b8",
                primaryForegroundHex: row["primary_foreground"] as? String ?? "#ffffff",
                secondaryColorHex: row["secondary_color"] as? String ?? "#fce4ec",
                secondaryForegroundHex: row["secondary_foreground"] as? String ?? "#4a2c2e",
                backgroundHex: row["background"] as? String ?? "#fdf8f8",
                surfaceHex: row["surface"] as? String ?? "#ffffff",
                mutedHex: row["muted"] as? String ?? "#f5e6e6",
                mutedForegroundHex: row["muted_foreground"] as? String ?? "#8b6b6b",
                borderHex: row["border"] as? String ?? "#e8b4b8",
                goldHex: row["gold"] as? String ?? "#d4a574",
                overlayHex: row["overlay"] as? String ?? "#00000040",
                blushHex: row["blush"] as? String ?? "#ffe4e6",
                isDefault: id == selection,
                sort: row["sort"] as? Int ?? 0
            )
        }
        queue.sync {
            cachedThemes = themes
            selectedTheme = themes.first(where: { $0.id == selection }) ?? themes.first
        }
    }

    var themes: [Theme] { queue.sync { cachedThemes } }
    var defaultTheme: Theme? { queue.sync { selectedTheme } }
    var allThemes: [Theme] { queue.sync { cachedThemes } }

    func setDefaultTheme(id: Int) async throws {
        let result = try await TursoClient.shared.execute(
            "UPDATE app_themes SET default_theme_id = ? WHERE app_id = ?",
            params: [id, "ios"]
        )
        guard result.rowsAffected > 0 else { throw TursoClient.TursoError.executionFailed("The iOS theme selection could not be saved") }
        try await loadThemes()
    }
}
