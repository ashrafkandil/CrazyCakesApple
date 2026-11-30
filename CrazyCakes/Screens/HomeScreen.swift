import Combine
import SwiftUI

struct HomeScreen: View {
    let snapshot: ContentSnapshot
    let onNavigate: (Destination) -> Void

    private struct DestinationCard {
        let screen: Destination
        let keyId: String
    }

    private struct HeroSlide {
        let name: String
        let alt: String
    }

    private static let heroSlides = [
        HeroSlide(name: "hero-1", alt: "Sculpted cake masterpiece"),
        HeroSlide(name: "hero-2", alt: "Decorated wedding cake"),
        HeroSlide(name: "hero-3", alt: "Whimsical custom cake"),
        HeroSlide(name: "hero-4", alt: "Handcrafted sugar flowers"),
    ]

    private static let cards = [
        DestinationCard(screen: .about, keyId: "about"),
        DestinationCard(screen: .gallery, keyId: "gallery"),
        DestinationCard(screen: .reviews, keyId: "reviews"),
        DestinationCard(screen: .pricing, keyId: "pricing"),
    ]

    @State private var heroIndex = 0
    private let timer = Timer.publish(every: 6.5, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width >= 720
            ScrollView {
                VStack(spacing: 0) {
                    hero(width: proxy.size.width, height: heroHeight(proxy.size))
                    heroCopy(isWide: isWide)
                    teasers(isWide: isWide)
                }
            }
        }
    }

    /// The same responsive height formula as HomeScreen.tsx.
    private func heroHeight(_ size: CGSize) -> CGFloat {
        let isPortrait = size.height >= size.width
        let primary = isPortrait ? size.width * 0.9 : size.height * 0.86
        let secondary = isPortrait ? size.height * 0.56 : size.width * 0.45
        return min(min(primary, secondary), 560)
    }

    private func hero(width: CGFloat, height: CGFloat) -> some View {
        let heroImages = Self.heroSlides
        return Group {
            if heroImages.isEmpty {
                Palette.muted
            } else {
                TabView(selection: $heroIndex) {
                    ForEach(heroImages.indices, id: \.self) { index in
                        BrandAssetImage(
                            name: heroImages[index].name,
                            ext: "jpg",
                            contentDescription: heroImages[index].alt,
                            contentMode: .fill
                        )
                            .frame(width: width, height: height)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
        }
        .background(Palette.muted)
        .overlay(WatermarkPattern(tileSize: 88, opacity: 0.055))
        .frame(width: width, height: height)
        .onReceive(timer) { _ in
            guard heroImages.count > 1 else { return }
            let next = (heroIndex + 1) % heroImages.count
            withAnimation { heroIndex = next }
        }
    }

    private func heroCopy(isWide: Bool) -> some View {
        VStack(spacing: 8) {
            // The title includes the two sparkle glyphs and must stay on one line at
            // every width (portrait, landscape, split view, iPhone and iPad). The
            // font starts at the design size and shrinks only as far as needed.
            Text(snapshot.text("home.hero.title"))
                .font(AppFont.script(isWide ? 52 : 38))
                .foregroundStyle(Palette.primary)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.2)
                .allowsTightening(true)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)

            Eyebrow(text: snapshot.text("home.hero.tagline"))

            Text(snapshot.text("home.hero.body"))
                .font(AppFont.inter(15))
                .lineSpacing(6)
                .foregroundStyle(Palette.mutedForeground)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 640)
                .padding(.top, 12)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                PrimaryButton(label: snapshot.text("home.hero.cta.gallery")) {
                    onNavigate(.gallery)
                }
                PrimaryButton(label: snapshot.text("home.hero.cta.contact")) {
                    onNavigate(.contact)
                }
            }
            .padding(.top, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        .padding(.top, 32)
        .padding(.bottom, 40)
        .background(Palette.background)
    }

    private func teasers(isWide: Bool) -> some View {
        VStack(spacing: 0) {
            SectionHeading(
                title: snapshot.text("home.teaser.title"),
                eyebrow: snapshot.text("home.teaser.eyebrow")
            )

            LazyVGrid(
                columns: isWide
                    ? [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]
                    : [GridItem(.flexible())],
                spacing: 16
            ) {
                ForEach(Self.cards, id: \.keyId) { card in
                    teaserCard(card)
                }
            }
            .frame(maxWidth: 720)
            .padding(.top, 40)

            VStack(spacing: 16) {
                Text(snapshot.text("home.cta.text"))
                    .font(AppFont.inter(16))
                    .foregroundStyle(Palette.mutedForeground)
                PrimaryButton(label: snapshot.text("home.cta.label")) {
                    onNavigate(.contact)
                }
            }
            .padding(.top, 44)
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 20)
    }

    private func teaserCard(_ card: DestinationCard) -> some View {
        let imageIndex = ["about": 4, "gallery": 5, "reviews": 6, "pricing": 7][card.keyId] ?? 0
        let image = snapshot.imageURL(at: imageIndex)

        return Button {
            onNavigate(card.screen)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                if let image {
                    AspectImage(
                        src: image,
                        aspect: 16.0 / 9.0,
                        contentMode: .fill,
                        contentDescription: snapshot.text("home.card.\(card.keyId).alt")
                    )
                } else {
                    Palette.muted.aspectRatio(16.0 / 9.0, contentMode: .fit)
                }

                VStack(alignment: .leading, spacing: 10) {
                    ScriptTitle(
                        text: snapshot.text("home.card.\(card.keyId).title"),
                        size: 28,
                        alignment: .leading
                    )
                    Text(snapshot.text("home.card.\(card.keyId).blurb"))
                        .font(AppFont.inter(14))
                        .lineSpacing(6)
                        .foregroundStyle(Palette.mutedForeground)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(snapshot.text("home.cards.link") + " →")
                        .font(AppFont.interMedium(13))
                        .foregroundStyle(Palette.primary)
                        .padding(.top, 16)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .background(RoundedRectangle(cornerRadius: 8).fill(Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .cardShadow()
        }
        .buttonStyle(.plain)
    }
}
