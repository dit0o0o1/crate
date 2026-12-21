import SwiftUI

// MARK: - Curated artwork palettes for offline/procedural covers

struct ArtworkPalette {
    let background: Color
    let secondary: Color
    let accent: Color
    let ink: Color
    let style: Int

    private static let presets: [ArtworkPalette] = [
        // Dusk streetlamp amber on slate indigo
        ArtworkPalette(background: Color(hex: 0x1B232B), secondary: Color(hex: 0x433528), accent: Color(hex: 0xE29B47), ink: Color(hex: 0xF5EFE2), style: 0),
        // Warm Bauhaus terracotta & cream
        ArtworkPalette(background: Color(hex: 0xEFE6D5), secondary: Color(hex: 0xC65B3A), accent: Color(hex: 0x2A2622), ink: Color(hex: 0x1F1B16), style: 1),
        // Coastal morning haze
        ArtworkPalette(background: Color(hex: 0xB8C7CC), secondary: Color(hex: 0x7A8C87), accent: Color(hex: 0xE7DFD2), ink: Color(hex: 0x243133), style: 2),
        // Warm sunbeam room
        ArtworkPalette(background: Color(hex: 0x2B2118), secondary: Color(hex: 0xA86E3B), accent: Color(hex: 0xE8BE7D), ink: Color(hex: 0xF7EFE1), style: 3),
        // Indigo painterly canvas
        ArtworkPalette(background: Color(hex: 0x23344F), secondary: Color(hex: 0xA25236), accent: Color(hex: 0xD7A455), ink: Color(hex: 0xF5EFE6), style: 4),
        // Olive & stone minimalist
        ArtworkPalette(background: Color(hex: 0x3A3F32), secondary: Color(hex: 0x7B7D65), accent: Color(hex: 0xE5D9BE), ink: Color(hex: 0xF4EFE6), style: 5),
        // Vintage letterpress cream
        ArtworkPalette(background: Color(hex: 0xE8DEC9), secondary: Color(hex: 0xB8A68C), accent: Color(hex: 0x2D2926), ink: Color(hex: 0x241F1B), style: 6),
        // Nocturne burgundy & gold
        ArtworkPalette(background: Color(hex: 0x3D1E24), secondary: Color(hex: 0x76343B), accent: Color(hex: 0xDEB071), ink: Color(hex: 0xF6EDE2), style: 7),
    ]

    static func forSeed(_ seed: String) -> ArtworkPalette {
        presets[seed.stableHash % presets.count]
    }

    static func accent(for seed: String) -> Color {
        forSeed(seed).accent
    }

    static func glow(for seed: String) -> Color {
        let p = forSeed(seed)
        return p.accent
    }
}

// MARK: - Album cover artwork (remote URL with bespoke editorial fallback)

struct CoverArtworkView: View {
    let title: String
    let artist: String
    let artworkURL: String?
    let seed: String
    var size: CGFloat? = nil
    var cornerRadius: CGFloat = Theme.coverRadius

    var body: some View {
        Group {
            if let urlString = artworkURL, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        ProceduralAlbumCover(title: title, artist: artist, seed: seed)
                    }
                }
            } else {
                ProceduralAlbumCover(title: title, artist: artist, seed: seed)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Color.black.opacity(0.08), lineWidth: 0.6)
        )
    }
}

/// Editorial record-cover art rendered with SwiftUI Canvas so sample albums
/// look warm, varied, and authentic offline.
private struct ProceduralAlbumCover: View {
    let title: String
    let artist: String
    let seed: String

    private var palette: ArtworkPalette { ArtworkPalette.forSeed(seed) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                LinearGradient(
                    colors: [palette.background, palette.secondary],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Canvas { ctx, size in
                    switch palette.style % 4 {
                    case 0:
                        // Glowing horizon / dusk circle
                        let sun = CGRect(x: size.width * 0.52, y: size.height * 0.18, width: size.width * 0.34, height: size.width * 0.34)
                        ctx.fill(Path(ellipseIn: sun), with: .color(palette.accent.opacity(0.85)))
                        let band = CGRect(x: 0, y: size.height * 0.62, width: size.width, height: size.height * 0.38)
                        ctx.fill(Path(band), with: .color(Color.black.opacity(0.28)))

                    case 1:
                        // Bauhaus geometric vinyl / quarter circles
                        let circle = CGRect(x: size.width * 0.18, y: size.height * 0.18, width: size.width * 0.64, height: size.width * 0.64)
                        ctx.fill(Path(ellipseIn: circle), with: .color(palette.accent.opacity(0.88)))
                        let inner = CGRect(x: size.width * 0.38, y: size.height * 0.38, width: size.width * 0.24, height: size.width * 0.24)
                        ctx.fill(Path(ellipseIn: inner), with: .color(palette.secondary))
                        let bar = CGRect(x: size.width * 0.08, y: size.height * 0.78, width: size.width * 0.55, height: size.height * 0.07)
                        ctx.fill(Path(bar), with: .color(palette.background.opacity(0.85)))

                    case 2:
                        // Layered horizontal landscape bands
                        for idx in 0..<4 {
                            let y = size.height * (0.28 + CGFloat(idx) * 0.18)
                            let rect = CGRect(x: 0, y: y, width: size.width, height: size.height * 0.20)
                            ctx.fill(Path(rect), with: .color(idx.isMultiple(of: 2) ? palette.accent.opacity(0.35) : palette.background.opacity(0.45)))
                        }

                    default:
                        // Diagonal sunlit architectural plane
                        var tri = Path()
                        tri.move(to: CGPoint(x: size.width * 0.12, y: size.height))
                        tri.addLine(to: CGPoint(x: size.width, y: size.height * 0.12))
                        tri.addLine(to: CGPoint(x: size.width, y: size.height))
                        tri.closeSubpath()
                        ctx.fill(tri, with: .color(palette.accent.opacity(0.55)))

                        let frame = CGRect(x: size.width * 0.10, y: size.height * 0.10, width: size.width * 0.80, height: size.height * 0.80)
                        ctx.stroke(Path(frame), with: .color(palette.ink.opacity(0.22)), lineWidth: 1)
                    }
                }

                // Typographic sleeve imprint (only when large enough to stay crisp)
                if w >= 88 {
                    VStack(alignment: .leading, spacing: 2) {
                        Spacer()
                        Text(title)
                            .font(.system(size: max(9, w * 0.095), weight: .bold, design: .serif))
                            .foregroundStyle(palette.ink)
                            .lineLimit(2)
                        Text(artist.uppercased())
                            .font(.system(size: max(6.5, w * 0.055), weight: .semibold, design: .default))
                            .tracking(0.8)
                            .foregroundStyle(palette.ink.opacity(0.75))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(w * 0.09)
                }
            }
            .frame(width: w, height: h)
        }
    }
}

// MARK: - Circular artist portrait

struct ArtistPortraitView: View {
    let name: String
    let imageURL: String?
    let seed: String
    var size: CGFloat = 64

    private var initials: String {
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        return String(letters).uppercased()
    }

    private var palette: ArtworkPalette { ArtworkPalette.forSeed(seed) }

    var body: some View {
        Group {
            if let urlString = imageURL, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        fallbackPortrait
                    }
                }
            } else {
                fallbackPortrait
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(Theme.paperRaised, lineWidth: size > 70 ? 3 : 1.5)
        )
        .shadow(color: Color.black.opacity(0.14), radius: size > 70 ? 8 : 3, x: 0, y: 2)
    }

    private var fallbackPortrait: some View {
        ZStack {
            LinearGradient(
                colors: [palette.background, palette.secondary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(palette.accent.opacity(0.28))
                .frame(width: size * 0.66, height: size * 0.66)
                .offset(x: size * 0.16, y: -size * 0.14)
            Text(initials)
                .font(.system(size: size * 0.34, weight: .semibold, design: .serif))
                .foregroundStyle(palette.ink)
        }
    }
}
