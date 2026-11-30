import SwiftUI
import UIKit

/// Loads an image only from the URL supplied by the Turso images table.
struct LocalImage: View {
    let src: String
    var contentDescription: String? = nil
    var contentMode: ContentMode = .fill

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Palette.muted
            }
        }
        .clipped()
        .task(id: "\(src)#\(MediaLibrary.shared.version())") {
            await load()
        }
        .accessibilityLabel(contentDescription ?? "")
        .accessibilityHidden(contentDescription == nil)
    }

    private func load() async {
        if let cached = MediaLibrary.shared.cachedImage(for: src) {
            image = cached
            return
        }
        let loaded = await MediaLibrary.shared.image(for: src)
        guard !Task.isCancelled else { return }
        image = loaded
    }
}

/// Shows the video's own first frame as a tile preview. The tile's muted
/// background stays visible while the frame loads or when the URL is invalid.
struct VideoFirstFrame: View {
    let src: String
    var contentDescription: String? = nil
    var contentMode: ContentMode = .fill

    @State private var frame: UIImage?

    var body: some View {
        Group {
            if let frame {
                Image(uiImage: frame)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Palette.muted
            }
        }
        .clipped()
        .task(id: src) {
            frame = await MediaLibrary.shared.firstFrame(for: src)
        }
        .accessibilityLabel(contentDescription ?? "")
        .accessibilityHidden(contentDescription == nil)
    }
}

/// Loads a non-gallery brand or page image from the app's bundled image resources.
struct BrandAssetImage: View {
    let name: String
    let ext: String
    var contentDescription: String? = nil
    var contentMode: ContentMode = .fit

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Palette.muted
            }
        }
        .clipped()
        .task(id: "\(name).\(ext)") {
            guard let url = BundleResource.url(named: name, ext: ext) else {
                image = nil
                return
            }
            image = UIImage(contentsOfFile: url.path)
        }
        .accessibilityLabel(contentDescription ?? "")
        .accessibilityHidden(contentDescription == nil)
    }
}

/// A fixed aspect-ratio media box that crops like the React Native Image component.
struct AspectImage: View {
    let src: String
    var aspect: CGFloat = 16.0 / 9.0
    var contentMode: ContentMode = .fill
    var contentDescription: String? = nil

    var body: some View {
        Color.clear
            .aspectRatio(aspect, contentMode: .fit)
            .overlay(
                LocalImage(src: src, contentDescription: contentDescription, contentMode: contentMode)
            )
            .clipped()
    }
}

/// Flat backdrop layer. The repeating-logo texture was removed so every
/// screen sits on a single solid theme color: this layer is transparent and
/// the screen's own background shows through (WatermarkPattern in
/// src/components/ui.tsx). Stored properties are kept so call sites are
/// unchanged.
struct WatermarkPattern: View {
    var tileSize: CGFloat = 88
    var opacity: Double = 0.055

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct ScriptTitle: View {
    let text: String
    var size: CGFloat = 36
    var color: Color = Palette.primary
    var alignment: TextAlignment = .center

    var body: some View {
        Text(text)
            .font(AppFont.script(size))
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
    }
}

struct Eyebrow: View {
    let text: String
    var color: Color = Palette.mutedForeground
    var alignment: TextAlignment = .center

    var body: some View {
        Text(text.uppercased())
            .font(AppFont.serif(11))
            .tracking(Metrics.eyebrowLetterSpacing)
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
    }
}

struct SectionHeading: View {
    let title: String
    let eyebrow: String

    var body: some View {
        VStack(spacing: 10) {
            ScriptTitle(text: title, size: 38)
            Eyebrow(text: eyebrow)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
    }
}

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct PrimaryButton: View {
    let label: String
    var outline: Bool = false
    var wide: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(AppFont.interMedium(15))
                .foregroundStyle(outline ? Palette.primary : Palette.primaryForeground)
                .padding(.vertical, 12)
                .padding(.horizontal, 22)
                .frame(maxWidth: wide ? .infinity : nil)
                .background(Capsule().fill(outline ? Color.clear : Palette.primary))
                .overlay(
                    Capsule().strokeBorder(
                        outline ? Palette.primary : Color.clear,
                        lineWidth: outline ? 1 : 0
                    )
                )
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct SocialPill: View {
    let label: String
    let url: String
    var dark: Bool = false

    var body: some View {
        if let link = URL(string: url) {
            Link(destination: link) {
                Text(label)
                    .font(AppFont.interMedium(13))
                    .foregroundStyle(dark ? Palette.footerForeground : Palette.foreground)
                    .padding(.vertical, 9)
                    .padding(.horizontal, 14)
                    .overlay(
                        Capsule().strokeBorder(
                            dark ? Palette.footerForeground.opacity(0.35) : Palette.border,
                            lineWidth: 1
                        )
                    )
            }
            .buttonStyle(.plain)
        } else {
            Text(label)
                .font(AppFont.interMedium(13))
                .foregroundStyle(dark ? Palette.footerForeground : Palette.foreground)
                .padding(.vertical, 9)
                .padding(.horizontal, 14)
                .overlay(Capsule().strokeBorder(Palette.border, lineWidth: 1))
        }
    }
}

struct BrandFooter: View {
    let snapshot: ContentSnapshot

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Color.white)
                    BrandAssetImage(name: "logo", ext: "png")
                        .frame(width: 56, height: 56)
                }
                .frame(width: 64, height: 64)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Marwa Crazy Cakes")
                        .font(AppFont.script(28))
                        .foregroundStyle(Palette.footerForeground)
                    Text("Edible art. Unforgettable moments.")
                        .font(AppFont.serif(10))
                        .tracking(2)
                        .textCase(.uppercase)
                        .foregroundStyle(Palette.footerAlpha(0.7))
                }
            }

            HStack(spacing: 10) {
                ForEach(snapshot.socialLinks) { social in
                    SocialPill(label: social.label, url: social.href, dark: true)
                }
            }

            Text("© 2026 Marwa Crazy Cakes. All rights reserved.")
                .font(AppFont.inter(13))
                .foregroundStyle(Palette.footerAlpha(0.75))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 20)
        .background(Palette.footer)
    }
}

extension View {
    /// platformShadow in src/components/ui.tsx (iOS branch).
    func cardShadow() -> some View {
        shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 4)
    }
}
