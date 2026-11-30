import Foundation

/// Submit review result
struct SubmitReviewResult {
    let isSuccess: Bool
    let errorMessage: String?

    init(isSuccess: Bool, errorMessage: String? = nil) {
        self.isSuccess = isSuccess
        self.errorMessage = errorMessage
    }
}

/// Email notification result
struct EmailNotificationResult {
    let isSuccess: Bool
    let errorMessage: String?

    init(isSuccess: Bool, errorMessage: String? = nil) {
        self.isSuccess = isSuccess
        self.errorMessage = errorMessage
    }
}

/// Telegram notification result
struct NotificationResult {
    let isSuccess: Bool
    let errorMessage: String?

    init(isSuccess: Bool, errorMessage: String? = nil) {
        self.isSuccess = isSuccess
        self.errorMessage = errorMessage
    }
}

/// API client for server communication
final class ApiClient {
    static let shared = ApiClient()

    private var telegramToken = ""
    private var telegramChatId = ""
    private var telegramContactEnabled = false
    private var telegramReviewEnabled = false

    func configureTelegram(token: String, chatId: String, contactEnabled: Bool, reviewEnabled: Bool) {
        telegramToken = token
        telegramChatId = chatId
        telegramContactEnabled = contactEnabled
        telegramReviewEnabled = reviewEnabled
    }

    /// Submit a new review
    func submitReview(author: String, quote: String, rating: Int) async -> SubmitReviewResult {
        do {
            let parts = author.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: \.isWhitespace)
            let initials = (parts.count > 1 ? "\(parts.first!.first!)\(parts.last!.first!)" : String(parts.first?.first ?? "?"))
                .uppercased()
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyy-MM-dd"
            let result = try await TursoClient.shared.execute(
                "INSERT INTO testimonials (author, initials, review_date, quote, rating, published, sort) VALUES (?, ?, ?, ?, ?, 0, 0)",
                params: [author.trimmingCharacters(in: .whitespacesAndNewlines), initials, dateFormatter.string(from: Date()), quote.trimmingCharacters(in: .whitespacesAndNewlines), rating]
            )
            guard result.rowsAffected > 0 else {
                return SubmitReviewResult(isSuccess: false, errorMessage: "Could not save your review")
            }
            if telegramReviewEnabled {
                let message = ["New review awaiting approval", "Author: \(author)", "Rating: \(rating)/5", "Open /admin/reviews to moderate."].joined(separator: "\n")
                _ = await sendTelegramMessage(enabled: telegramReviewEnabled, text: message)
            }
            return SubmitReviewResult(isSuccess: true)
        } catch {
            return SubmitReviewResult(isSuccess: false, errorMessage: error.localizedDescription)
        }
    }

    /// Approve a pending review
    func approveReview(id: Int) async -> SubmitReviewResult {
        do {
            let result = try await TursoClient.shared.execute("UPDATE testimonials SET published = 1 WHERE id = ?", params: [id])
            return result.rowsAffected > 0
                ? SubmitReviewResult(isSuccess: true)
                : SubmitReviewResult(isSuccess: false, errorMessage: "Review was not found")
        } catch {
            return SubmitReviewResult(isSuccess: false, errorMessage: error.localizedDescription)
        }
    }

    /// Delete a review
    func deleteReview(id: Int) async -> SubmitReviewResult {
        do {
            let result = try await TursoClient.shared.execute("DELETE FROM testimonials WHERE id = ?", params: [id])
            return result.rowsAffected > 0
                ? SubmitReviewResult(isSuccess: true)
                : SubmitReviewResult(isSuccess: false, errorMessage: "Review was not found")
        } catch {
            return SubmitReviewResult(isSuccess: false, errorMessage: error.localizedDescription)
        }
    }

    /// Check if email notifications are enabled
    func areEmailNotificationsEnabled() async -> Bool {
        // This would typically call an API endpoint or check local settings
        // For now, return true as default (can be enhanced to check from server)
        return true
    }

    /// Send email notification for new review
    func sendEmailNotification(author: String, quote: String, rating: Int, reviewId: Int) async -> EmailNotificationResult {
        // Check if email notifications are enabled
        let enabled = await areEmailNotificationsEnabled()
        guard enabled else {
            return EmailNotificationResult(isSuccess: false, errorMessage: "Email notifications disabled")
        }

        // In a real implementation, this would call an API endpoint to send the email
        // For now, we'll just log it
        print("Email notification would be sent for review \(reviewId) from \(author)")
        return EmailNotificationResult(isSuccess: true)
    }

    /// Send a contact notification directly to Telegram.
    func sendTelegramNotification(name: String, eventType: String, eventDate: String) async -> NotificationResult {
        let text = ["New custom quote inquiry", "Name: \(name)", "Event: \(eventType)", "Date: \(eventDate)",
                    "Check the contact email for the full inquiry."].joined(separator: "\n")
        let sent = await sendTelegramMessage(enabled: telegramContactEnabled, text: text)
        return NotificationResult(isSuccess: sent, errorMessage: sent ? nil : "Failed to send notification")
    }

    private func sendTelegramMessage(enabled: Bool, text: String) async -> Bool {
        guard enabled, !telegramToken.isEmpty, !telegramChatId.isEmpty,
              let url = URL(string: "https://api.telegram.org/bot\(telegramToken)/sendMessage") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 15
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "chat_id": telegramChatId,
            "text": String(text.prefix(4096))
        ])
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
            return json["ok"] as? Bool == true
        } catch {
            return false
        }
    }
}
