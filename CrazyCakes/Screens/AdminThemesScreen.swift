import SwiftUI

/// User-facing theme selector for the iOS app.
struct AdminThemesScreen: View {
    let snapshot: ContentSnapshot
    @StateObject private var paletteManager = PaletteManager.shared
    @State private var savingThemeId: Int?

    var body: some View {
        NavigationStack {
            List {
                ForEach(paletteManager.themes) { theme in
                Button {
                    guard savingThemeId == nil else { return }
                    savingThemeId = theme.id
                    Task {
                        await paletteManager.setDefaultTheme(theme)
                        savingThemeId = nil
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            Circle().fill(theme.primaryColor)
                                .frame(width: 44, height: 44)
                                .overlay(Circle().stroke(theme.borderColor, lineWidth: 1))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(theme.name).font(AppFont.interSemiBold(17))
                                    .foregroundStyle(Palette.primary)
                                Text(theme.id == paletteManager.currentTheme.id ? "Currently applied" : "Tap to apply")
                                    .font(AppFont.inter(13)).foregroundStyle(Palette.mutedForeground)
                            }
                            Spacer()
                            if theme.id == paletteManager.currentTheme.id {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.primary)
                            }
                            if savingThemeId == theme.id { ProgressView() }
                        }
                        HStack(spacing: 8) {
                            ForEach(0..<4, id: \.self) { index in
                                let colors = [theme.primaryColor, theme.secondaryColor, theme.backgroundColor, theme.goldColor]
                                RoundedRectangle(cornerRadius: 6).fill(colors[index]).frame(height: 22)
                            }
                        }
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(savingThemeId != nil)
                }
            }
            .overlay {
                if paletteManager.themes.isEmpty {
                    VStack(spacing: 12) {
                        Label("No themes available", systemImage: "paintpalette")
                            .font(.headline)
                        Text(paletteManager.loadError ?? "Themes could not be loaded from Turso.")
                            .foregroundStyle(Palette.secondary)
                        if paletteManager.loadError != nil {
                            Button("Try again") { paletteManager.loadThemes() }
                                .font(.body)
                                .foregroundStyle(Palette.primary)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle("Choose a theme")
        }
    }
}
