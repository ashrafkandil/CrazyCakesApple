import Foundation
import CoreFoundation

/// Turso libSQL client using the Hrana HTTP pipeline protocol.
final class TursoClient {
    static let shared = TursoClient()
    private let baseURL: String
    private let authToken: String
    private init() {
        let configured = AppConfig.tursoDatabaseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if configured.lowercased().hasPrefix("libsql://") {
            self.baseURL = "https://" + String(configured.dropFirst("libsql://".count))
        } else {
            self.baseURL = configured
        }
        self.authToken = AppConfig.tursoAuthToken
    }

    struct QueryResult { let rows: [[String: Any]] }
    struct ExecuteResult { let rowsAffected: Int }

    private func hranaValue(_ value: Any) throws -> [String: Any] {
        if value is NSNull { return ["type": "null"] }
        if let value = value as? String { return ["type": "text", "value": value] }
        if let value = value as? Data { return ["type": "blob", "base64": value.base64EncodedString()] }
        if let value = value as? NSNumber {
            if CFGetTypeID(value) == CFBooleanGetTypeID() {
                return ["type": "integer", "value": value.boolValue ? "1" : "0"]
            }
            let numberType = String(cString: value.objCType)
            if numberType == "f" || numberType == "d" { return ["type": "float", "value": value.doubleValue] }
            return ["type": "integer", "value": value.stringValue]
        }
        throw TursoError.executionFailed("Unsupported SQL argument type")
    }

    private func decode(_ value: Any) throws -> Any? {
        guard let item = value as? [String: Any], let type = item["type"] as? String else {
            throw TursoError.invalidResponse
        }
        switch type {
        case "null": return nil
        case "text": return item["value"] as? String
        case "integer":
            guard let value = item["value"] as? String, let integer = Int64(value) else { throw TursoError.invalidResponse }
            if let exact = Int(exactly: integer) { return exact }
            return integer
        case "float": return item["value"] as? Double
        case "blob":
            guard let value = item["base64"] as? String, let data = Data(base64Encoded: value) else { throw TursoError.invalidResponse }
            return data
        default: throw TursoError.invalidResponse
        }
    }

    private func run(_ sql: String, params: [Any]) async throws -> [String: Any] {
        guard let url = URL(string: "\(baseURL)/v2/pipeline"),
              ["https", "http"].contains(url.scheme?.lowercased() ?? "") else {
            throw TursoError.executionFailed("Turso URL must use libsql:// or https://")
        }
        let args = try params.map(hranaValue)
        var statement: [String: Any] = ["sql": sql]
        if !args.isEmpty { statement["args"] = args }
        let body: [String: Any] = [
            "baton": NSNull(),
            "requests": [
                ["type": "execute", "stmt": statement],
                ["type": "close"]
            ]
        ]
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw TursoError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw TursoError.httpError(http.statusCode, String(data: data, encoding: .utf8))
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]], let first = results.first else {
            throw TursoError.invalidResponse
        }
        guard first["type"] as? String == "ok",
              let response = first["response"] as? [String: Any],
              let result = response["result"] as? [String: Any] else {
            let error = first["error"] as? [String: Any]
            throw TursoError.executionFailed(error?["message"] as? String ?? "Turso query failed")
        }
        return result
    }

    func query(_ sql: String, params: [Any] = []) async throws -> QueryResult {
        let result = try await run(sql, params: params)
        let columns = (result["cols"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
        let rows = result["rows"] as? [[Any]] ?? []
        let decoded = try rows.map { row -> [String: Any] in
            guard row.count == columns.count else { throw TursoError.invalidResponse }
            var mapped: [String: Any] = [:]
            for (index, cell) in row.enumerated() {
                if let value = try decode(cell) { mapped[columns[index]] = value }
            }
            return mapped
        }
        return QueryResult(rows: decoded)
    }

    func execute(_ sql: String, params: [Any] = []) async throws -> ExecuteResult {
        let result = try await run(sql, params: params)
        return ExecuteResult(rowsAffected: (result["affected_row_count"] as? Int) ?? 0)
    }

    enum TursoError: LocalizedError {
        case executionFailed(String)
        case invalidResponse
        case httpError(Int, String?)
        var errorDescription: String? {
            switch self {
            case .executionFailed(let message): return message
            case .invalidResponse: return "Invalid response from Turso"
            case .httpError(let code, let message): return "HTTP \(code): \(message ?? "unknown error")"
            }
        }
    }
}

