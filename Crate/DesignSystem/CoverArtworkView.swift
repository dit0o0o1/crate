import SwiftUI
import UIKit

// MARK: - Persistent + In-Memory Artwork Image Cache

/// Reliable async image cache backed by NSCache (RAM) + URLCache (disk).
/// Avoids SwiftUI AsyncImage's lazy-container cancellation bug where cover art
/// stays stuck on placeholders inside LazyHStack / LazyVGrid until opened.
actor ArtworkImageLoader {
    static let shared = ArtworkImageLoader()

    private let memoryCache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.countLimit = 250
        cache.totalCostLimit = 80 * 1024 * 1024
        return cache
    }()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(
            memoryCapacity: 30 * 1024 * 1024,
            diskCapacity: 150 * 1024 * 1024,
            diskPath: "crate_artwork_cache"
        )
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    nonisolated func cachedImage(for url: URL) -> UIImage? {
        memoryCache.object(forKey: url as NSURL)
    }

    func image(for url: URL) async -> UIImage? {
        if let cached = memoryCache.object(forKey: url as NSURL) {
            return cached
        }
        if let existing = inFlight[url] {
            return await existing.value
        }

        let task = Task<UIImage?, Never> {
            do {
                let (data, response) = try await session.data(from: url)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    return nil
                }
                guard let uiImage = UIImage(data: data) else { return nil }
                memoryCache.setObject(uiImage, forKey: url as NSURL, cost: data.count)
                return uiImage
            } catch {
                return nil
            }
        }
        inFlight[url] = task
        let result = await task.value
        inFlight[url] = nil
        return result
    }
}

/// SwiftUI view that renders cached remote artwork immediately when available
/// and fetches reliably inside lazy grids/stacks.
struct CachedRemoteImage<Placeholder: View>: View {
    let urlString: String?
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedImage: UIImage?
    @State private var loadedURLString: String?

    private var resolvedURL: URL? {
        guard let urlString, !urlString.isEmpty else { return nil }
        return URL(string: urlString)
    }

    var body: some View {
        let displayImage: UIImage? = {
            if loadedURLString == urlString, let loadedImage {
                return loadedImage
            }
            if let url = resolvedURL {
                return ArtworkImageLoader.shared.cachedImage(for: url)
            }
            return nil
        }()

        Group {
            if let displayImage {
                Image(uiImage: displayImage)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: urlString) {
            guard let url = resolvedURL else {
                loadedImage = nil
                loadedURLString = nil
                return
            }
            if let cached = ArtworkImageLoader.shared.cachedImage(for: url) {
                loadedImage = cached
                loadedURLString = urlString
                return
            }
            if let fetched = await ArtworkImageLoader.shared.image(for: url) {
                loadedImage = fetched
                loadedURLString = urlString
            }
        }
    }
}

// MARK: - Curated artwork palettes for offline/procedural fallback covers

struct ArtworkPalette {
    let background: Color
    let secondary: Color
    let accent: Color
    let ink: Color
    let style: Int

    private static let presets: [ArtworkPalette] = [
        ArtworkPalette(background: Color(hex: 0x1B232B), secondary: Color(hex: 0x433528), accent: Color(hex: 0xE29B47), ink: Color(hex: 0xF5EFE2), style: 0),
        ArtworkPalette(background: Color(hex: 0xEFE6D5), secondary: Color(hex: 0xC65B3A), accent: Color(hex: 0x2A2622), ink: Color(hex: 0x1F1B16), style: 1),
        ArtworkPalette(background: Color(hex: 0xB8C7CC), secondary: Color(hex: 0x7A8C87), accent: Color(hex: 0xE7DFD2), ink: Color(hex: 0x243133), style: 2),
        ArtworkPalette(background: Color(hex: 0x2B2118), secondary: Color(hex: 0xA86E3B), accent: Color(hex: 0xE8BE7D), ink: Color(hex: 0xF7EFE1), style: 3),
        ArtworkPalette(background: Color(hex: 0x23344F), secondary: Color(hex: 0xA25236), accent: Color(hex: 0xD7A455), ink: Color(hex: 0xF5EFE6), style: 4),
        ArtworkPalette(background: Color(hex: 0x3A3F32), secondary: Color(hex: 0x7B7D65), accent: Color(hex: 0xE5D9BE), ink: Color(hex: 0xF4EFE6), style: 5),
        ArtworkPalette(background: Color(hex: 0xE8DEC9), secondary: Color(hex: 0xB8A68C), accent: Color(hex: 0x2D2926), ink: Color(hex: 0x241F1B), style: 6),
        ArtworkPalette(background: Color(hex: 0x3D1E24), secondary: Color(hex: 0x76343B), accent: Color(hex: 0xDEB071), ink: Color(hex: 0xF6EDE2), style: 7),
    ]

    static func forSeed(_ seed: String) -> ArtworkPalette {
        presets[seed.stableHash % presets.count]
    }

    static func accent(for seed: String) -> Color {
        forSeed(seed).accent
    }

    static func glow(for seed: String) -> Color {
        forSeed(seed).accent
    }
}

// MARK: - Album cover artwork (strictly bounded square so it never overflows grids)

struct CoverArtworkView: View {
    let title: String
    let artist: String
    let artworkURL: String?
    let seed: String
    var size: CGFloat? = nil
    var cornerRadius: CGFloat = Theme.coverRadius

    var body: some View {
        squareBase
            .overlay {
                CachedRemoteImage(urlString: artworkURL) {
                    ProceduralAlbumCover(title: title, artist: artist, seed: seed)
                }
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.black.opacity(0.08), lineWidth: 0.6)
            )
    }

    @ViewBuilder
    private var squareBase: some View {
        if let size {
            Color.clear
                .frame(width: size, height: size)
        } else {
            Color.clear
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
        }
    }
}

/// Editorial record-cover art rendered when an album has no remote artwork URL
/// or while the artwork is loading for the first time.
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
                        let sun = CGRect(x: size.width * 0.52, y: size.height * 0.18, width: size.width * 0.34, height: size.width * 0.34)
                        ctx.fill(Path(ellipseIn: sun), with: .color(palette.accent.opacity(0.85)))
                        let band = CGRect(x: 0, y: size.height * 0.62, width: size.width, height: size.height * 0.38)
                        ctx.fill(Path(band), with: .color(Color.black.opacity(0.28)))
                    case 1:
                        let circle = CGRect(x: size.width * 0.18, y: size.height * 0.18, width: size.width * 0.64, height: size.width * 0.64)
                        ctx.fill(Path(ellipseIn: circle), with: .color(palette.accent.opacity(0.88)))
                        let inner = CGRect(x: size.width * 0.38, y: size.height * 0.38, width: size.width * 0.24, height: size.width * 0.24)
                        ctx.fill(Path(ellipseIn: inner), with: .color(palette.secondary))
                        let bar = CGRect(x: size.width * 0.08, y: size.height * 0.78, width: size.width * 0.55, height: size.height * 0.07)
                        ctx.fill(Path(bar), with: .color(palette.background.opacity(0.85)))
                    case 2:
                        for idx in 0..<4 {
                            let y = size.height * (0.28 + CGFloat(idx) * 0.18)
                            let rect = CGRect(x: 0, y: y, width: size.width, height: size.height * 0.20)
                            ctx.fill(Path(rect), with: .color(idx.isMultiple(of: 2) ? palette.accent.opacity(0.35) : palette.background.opacity(0.45)))
                        }
                    default:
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

// MARK: - Circular artist portrait (strictly bounded + cached)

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
        Color.clear
            .frame(width: size, height: size)
            .overlay {
                CachedRemoteImage(urlString: imageURL) {
                    fallbackPortrait
                }
            }
            .clipped()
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
