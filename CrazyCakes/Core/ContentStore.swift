import Combine
import Foundation

/// Owns the app-wide content snapshot and the background content-pack refresh -
/// the native twin of App.tsx's bootstrap plus AppRoot's content subscription.
@MainActor
final class ContentStore: ObservableObject {
    @Published private(set) var snapshot: ContentSnapshot = .empty
    @Published private(set) var ready = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var revision = 0
    @Published private(set) var galleryContent = GalleryContent.empty
    @Published private(set) var isGalleryLoading = false
    @Published private(set) var galleryErrorMessage: String?

    private let database = AppDatabase.shared

    func bootstrap() async {
        errorMessage = nil
        ready = false
        do {
            try database.installBundledDatabaseIfNeeded()
            try database.openActive()
            var initial = database.snapshot()
            initial.geminiAPIKey = await loadGeminiAPIKey()
            let telegramSettings = await loadTelegramSettings()
            initial.telegramContactNotificationsEnabled = telegramSettings["settings.telegram_notifications"] == "1" &&
                telegramSettings["settings.telegram_contact_notifications"] == "1"
            initial.telegramReviewNotificationsEnabled = telegramSettings["settings.telegram_notifications"] == "1" &&
                telegramSettings["settings.telegram_review_notifications"] == "1"
            initial.telegramBotToken = telegramSettings["settings.telegram_bot_token"] ?? ""
            initial.telegramChatId = telegramSettings["settings.telegram_chat_id"] ?? ""
            ApiClient.shared.configureTelegram(token: initial.telegramBotToken, chatId: initial.telegramChatId,
                contactEnabled: initial.telegramContactNotificationsEnabled, reviewEnabled: initial.telegramReviewNotificationsEnabled)
            apply(initial)
            ready = true
        } catch {
            print("Failed to bootstrap app", error)
            errorMessage = error.localizedDescription
            ready = false
            return
        }
        await checkForUpdates()
    }

    func retry() async {
        await bootstrap()
    }

    /// Runs whenever the app becomes active, like AppRoot's AppState listener.
    func checkForUpdates() async {
        guard ready else { return }
        await refreshGallery()
        let updated = await ContentUpdater.shared.check(database: database)
        if updated {
            var next = database.snapshot()
            next.geminiAPIKey = await loadGeminiAPIKey()
            let telegramSettings = await loadTelegramSettings()
            next.telegramContactNotificationsEnabled = telegramSettings["settings.telegram_notifications"] == "1" &&
                telegramSettings["settings.telegram_contact_notifications"] == "1"
            next.telegramReviewNotificationsEnabled = telegramSettings["settings.telegram_notifications"] == "1" &&
                telegramSettings["settings.telegram_review_notifications"] == "1"
            next.telegramBotToken = telegramSettings["settings.telegram_bot_token"] ?? ""
            next.telegramChatId = telegramSettings["settings.telegram_chat_id"] ?? ""
            ApiClient.shared.configureTelegram(token: next.telegramBotToken, chatId: next.telegramChatId,
                contactEnabled: next.telegramContactNotificationsEnabled, reviewEnabled: next.telegramReviewNotificationsEnabled)
            apply(next)
        }
    }

    func refreshGallery() async {
        guard !isGalleryLoading else { return }
        isGalleryLoading = true
        galleryErrorMessage = nil
        defer { isGalleryLoading = false }

        do {
            galleryContent = try await GalleryRepository.shared.load()
        } catch {
            print("Failed to load gallery from Turso", error)
            galleryErrorMessage = error.localizedDescription
        }
    }

    private func loadGeminiAPIKey() async -> String {
        do {
            let result = try await TursoClient.shared.query(
                "SELECT value FROM content WHERE key = ? LIMIT 1",
                params: ["GEMINI_API_KEY"]
            )
            return (result.rows.first?["value"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        } catch {
            print("Failed to load Gemini API key from Turso", error.localizedDescription)
            return ""
        }
    }

    private func loadTelegramSettings() async -> [String: String] {
        do {
            let result = try await TursoClient.shared.query(
                "SELECT key, value FROM content WHERE key IN (?, ?, ?, ?, ?)",
                params: ["settings.telegram_notifications", "settings.telegram_contact_notifications", "settings.telegram_review_notifications", "settings.telegram_bot_token", "settings.telegram_chat_id"]
            )
            return Dictionary(uniqueKeysWithValues: result.rows.compactMap { row -> (String, String)? in
                guard let key = row["key"] as? String, let value = row["value"] as? String else { return nil }
                return (key, value.trimmingCharacters(in: .whitespacesAndNewlines))
            })
        } catch {
            print("Failed to load Telegram notification settings", error.localizedDescription)
            return [:]
        }
    }

    private func apply(_ next: ContentSnapshot) {
        snapshot = next
        MediaLibrary.shared.setVersion(next.version)
        revision += 1
    }
}
