import Foundation

enum GalleryRepositoryError: LocalizedError {
    case invalidValue(table: String, column: String)
    case invalidMediaURL(table: String, id: Int)

    var errorDescription: String? {
        switch self {
        case .invalidValue(let table, let column):
            return "Turso returned an invalid \(table).\(column) value."
        case .invalidMediaURL(let table, let id):
            return "Turso returned an unsupported media URL for \(table) row \(id)."
        }
    }
}

final class GalleryRepository {
    static let shared = GalleryRepository()

    private init() {}

    func load() async throws -> GalleryContent {
        async let categoryResult = TursoClient.shared.query(
            "SELECT id, slug, title, sort FROM categories ORDER BY sort, id"
        )
        async let imageResult = TursoClient.shared.query("""
            SELECT i.id, i.src, i.alt, i.width, i.height, i.sort, i.featured,
                   c.slug AS category_slug, c.title AS category_title
            FROM images i
            JOIN categories c ON c.id = i.category_id
            ORDER BY i.sort, i.id
            """)
        async let videoResult = TursoClient.shared.query(
            "SELECT id, src, title, sort FROM videos ORDER BY sort, id"
        )

        let (categoryRows, imageRows, videoRows) = try await (
            categoryResult.rows,
            imageResult.rows,
            videoResult.rows
        )

        return GalleryContent(
            categories: try categoryRows.map { row in
                GalleryCategory(
                    id: try integer(row, key: "id", table: "categories"),
                    slug: try string(row, key: "slug", table: "categories"),
                    title: try string(row, key: "title", table: "categories"),
                    sort: try integer(row, key: "sort", table: "categories")
                )
            },
            images: try imageRows.map { row in
                let id = try integer(row, key: "id", table: "images")
                let src = try string(row, key: "src", table: "images")
                guard MediaLibrary.shared.remoteURL(for: src) != nil else {
                    throw GalleryRepositoryError.invalidMediaURL(table: "images", id: id)
                }
                return GalleryImage(
                    id: id,
                    src: src,
                    alt: try string(row, key: "alt", table: "images"),
                    width: try optionalInteger(row, key: "width", table: "images"),
                    height: try optionalInteger(row, key: "height", table: "images"),
                    sort: try integer(row, key: "sort", table: "images"),
                    featured: try integer(row, key: "featured", table: "images") == 1,
                    categorySlug: try string(row, key: "category_slug", table: "images"),
                    categoryTitle: try string(row, key: "category_title", table: "images")
                )
            },
            videos: try videoRows.map { row in
                let id = try integer(row, key: "id", table: "videos")
                let src = try string(row, key: "src", table: "videos")
                guard MediaLibrary.shared.remoteURL(for: src) != nil else {
                    throw GalleryRepositoryError.invalidMediaURL(table: "videos", id: id)
                }
                let storedTitle = try string(row, key: "title", table: "videos")
                return GalleryVideo(
                    id: id,
                    src: src,
                    title: storedTitle.isEmpty ? AppDatabase.videoDisplayName(for: src) : storedTitle,
                    sort: try integer(row, key: "sort", table: "videos")
                )
            }
        )
    }

    private func string(_ row: [String: Any], key: String, table: String) throws -> String {
        guard let value = row[key] as? String else {
            throw GalleryRepositoryError.invalidValue(table: table, column: key)
        }
        return value
    }

    private func integer(_ row: [String: Any], key: String, table: String) throws -> Int {
        guard let value = row[key] else {
            throw GalleryRepositoryError.invalidValue(table: table, column: key)
        }
        if let integer = value as? Int { return integer }
        if let integer = value as? Int64, let exact = Int(exactly: integer) { return exact }
        throw GalleryRepositoryError.invalidValue(table: table, column: key)
    }

    private func optionalInteger(_ row: [String: Any], key: String, table: String) throws -> Int? {
        guard row[key] != nil else { return nil }
        return try integer(row, key: key, table: table)
    }
}
