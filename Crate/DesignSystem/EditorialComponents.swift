import SwiftUI
import UIKit

// MARK: - Haptics

enum CrateHaptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }
}

// MARK: - Paper background with subtle procedural grain

/// Warm paper (light) or espresso listening-room (dark) backdrop with a
/// subtle procedural grain texture and optional top ambient tint.
struct PaperBackground: View {
    var ambientColor: Color? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Theme.paper

            if let ambientColor {
                RadialGradient(
                    colors: [
                        ambientColor.opacity(colorScheme == .dark ? 0.28 : 0.20),
                        Color.clear,
                    ],
                    center: UnitPoint(x: 0.5, y: 0.14),
                    startRadius: 20,
                    endRadius: 340
                )
            } else if colorScheme == .dark {
                // Subtle warm amber listening-room glow at top in dark mode
                RadialGradient(
                    colors: [
                        Color(hex: 0xD9774F, opacity: 0.14),
                        Color.clear,
                    ],
                    center: UnitPoint(x: 0.5, y: 0.0),
                    startRadius: 10,
                    endRadius: 300
                )
            }

            PaperGrainOverlay()
                .opacity(colorScheme == .dark ? 0.045 : 0.038)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

/// Deterministic fine grain rendered once per layout size via Canvas.
private struct PaperGrainOverlay: View {
    var body: some View {
        Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: true) { context, size in
            var rng = SeededGenerator(seed: 0xC4A7E)
            let count = min(Int((size.width * size.height) / 140), 2600)
            for _ in 0..<count {
                let x = CGFloat(rng.next() % UInt64(max(1, Int(size.width))))
                let y = CGFloat(rng.next() % UInt64(max(1, Int(size.height))))
                let dark = (rng.next() & 1) == 0
                let dot = CGRect(x: x, y: y, width: 1.2, height: 1.2)
                context.fill(Path(dot), with: .color(dark ? .black : .white))
            }
        }
    }
}

// MARK: - Section header (small caps + hairline rule)

struct SectionRuleHeader: View {
    let title: String
    var trailingText: String? = nil
    var trailingAction: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold, design: .default))
                .tracking(1.6)
                .foregroundStyle(Theme.inkSecondary)

            Rectangle()
                .fill(Theme.rule)
                .frame(height: 0.75)

            if let trailingText {
                if let trailingAction {
                    Button(action: trailingAction) {
                        Text(trailingText)
                            .font(.caption)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(trailingText)
                        .font(.caption)
                        .foregroundStyle(Theme.inkTertiary)
                }
            }
        }
    }
}

// MARK: - Masking-tape tag chip

/// A tag chip styled like a torn strip of masking tape.
struct TapeTag: View {
    let text: String
    var isSelected: Bool = false
    var removable: Bool = false
    var onTap: (() -> Void)? = nil

    private var slightAngle: Double {
        let h = text.stableHash % 5
        return Double(h - 2) * 0.45
    }

    var body: some View {
        let content = HStack(spacing: 4) {
            Text(text)
                .font(.system(size: 12.5, weight: .medium, design: .default))
                .foregroundStyle(isSelected ? Color.white : Theme.tapeInk)
                .lineLimit(1)

            if removable {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Theme.tapeInk.opacity(0.65))
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5.5)
        .background(
            TornTapeShape(seed: UInt64(text.stableHash))
                .fill(isSelected ? Theme.accent : Theme.tape)
                .shadow(color: Color.black.opacity(0.06), radius: 1.5, x: 0, y: 1)
        )
        .rotationEffect(.degrees(slightAngle))

        if let onTap {
            Button(action: {
                CrateHaptics.selection()
                onTap()
            }) {
                content
            }
            .buttonStyle(.plain)
        } else {
            content
        }
    }
}

/// Rectangle with subtly jagged left & right torn-tape edges.
private struct TornTapeShape: Shape {
    let seed: UInt64

    func path(in rect: CGRect) -> Path {
        var rng = SeededGenerator(seed: seed)
        var path = Path()
        let steps = 5
        let stepH = rect.height / CGFloat(steps)

        func jitter() -> CGFloat {
            CGFloat(Int(rng.next() % 5) - 2) * 0.9
        }

        path.move(to: CGPoint(x: rect.minX + jitter(), y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX + jitter(), y: rect.minY))

        for i in 1...steps {
            let y = rect.minY + CGFloat(i) * stepH
            path.addLine(to: CGPoint(x: rect.maxX + jitter(), y: y))
        }

        path.addLine(to: CGPoint(x: rect.minX + jitter(), y: rect.maxY))

        for i in stride(from: steps - 1, through: 0, by: -1) {
            let y = rect.minY + CGFloat(i) * stepH
            path.addLine(to: CGPoint(x: rect.minX + jitter(), y: y))
        }

        path.closeSubpath()
        return path
    }
}

// MARK: - Whole-star ratings (1–5 only, no half stars)

/// Compact inline whole-star display (used in shelf rows, grids, and search).
struct CompactStarsView: View {
    let rating: Int
    var tint: Color = Theme.ink
    var size: CGFloat = 10

    var body: some View {
        if rating > 0 {
            HStack(spacing: 1.5) {
                ForEach(1...5, id: \.self) { star in
                    Image(systemName: star <= rating ? "star.fill" : "star")
                        .font(.system(size: size))
                        .foregroundStyle(star <= rating ? tint : Theme.inkTertiary.opacity(0.6))
                }
            }
            .accessibilityLabel("\(rating) out of 5 stars")
        }
    }
}

/// Interactive 1–5 whole-star picker. Tapping the active rating clears it to 0.
struct InteractiveStarsView: View {
    @Binding var rating: Int
    var starSize: CGFloat = 22
    var filledColor: Color = Theme.accent
    var emptyColor: Color = Theme.accent.opacity(0.45)

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...5, id: \.self) { star in
                Button {
                    CrateHaptics.light()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                        rating = (rating == star) ? 0 : star
                    }
                } label: {
                    Image(systemName: star <= rating ? "star.fill" : "star")
                        .font(.system(size: starSize))
                        .foregroundStyle(star <= rating ? filledColor : emptyColor)
                        .scaleEffect(star == rating ? 1.08 : 1.0)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(star) \(star == 1 ? "star" : "stars")")
            }
        }
    }
}

/// Sticky-note rating card with a tiny piece of masking tape at the top.
struct StickyRatingNote: View {
    @Binding var rating: Int

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 3) {
                ForEach(1...5, id: \.self) { star in
                    Button {
                        CrateHaptics.light()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                            rating = (rating == star) ? 0 : star
                        }
                    } label: {
                        Image(systemName: star <= rating ? "star.fill" : "star")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.stickyInk)
                    }
                    .buttonStyle(.plain)
                }
            }
            if rating == 0 {
                Text("Tap to rate")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(Theme.stickyInk.opacity(0.6))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(Theme.sticky)
                .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 2)
        )
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.tape.opacity(0.85))
                .frame(width: 28, height: 9)
                .offset(y: -4.5)
        }
        .rotationEffect(.degrees(-2.2))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Rating")
    }
}

// MARK: - Rubber-stamp "DISCOVERED" mark

struct DiscoveredStampView: View {
    let date: Date
    var size: CGFloat = 58

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.accent.opacity(0.65), lineWidth: 1.4)
            Circle()
                .stroke(Theme.accent.opacity(0.45), style: StrokeStyle(lineWidth: 0.8, dash: [2, 1.5]))
                .padding(3.5)

            VStack(spacing: 1) {
                Text("DISCOVERED")
                    .font(.system(size: 6.2, weight: .bold, design: .monospaced))
                    .tracking(0.6)
                Text(CrateFormat.stampDate.string(from: date))
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                Text("CRATE")
                    .font(.system(size: 5.8, weight: .semibold, design: .monospaced))
                    .tracking(1.0)
            }
            .foregroundStyle(Theme.accent.opacity(0.78))
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(-9))
        .accessibilityLabel("Discovered \(CrateFormat.shortDate(date))")
    }
}

// MARK: - Dotted leader (for printed-sleeve track lists)

struct DottedLeader: View {
    var body: some View {
        GeometryReader { geo in
            Path { path in
                let y = geo.size.height * 0.65
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: geo.size.width, y: y))
            }
            .stroke(
                Theme.inkTertiary.opacity(0.45),
                style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [1, 4])
            )
        }
        .frame(minWidth: 12, maxWidth: .infinity, minHeight: 12, maxHeight: 12)
    }
}

// MARK: - Vinyl record peeking out of an album sleeve

struct VinylSleeveView: View {
    let albumTitle: String
    let artistName: String
    let artworkURL: String?
    let artworkSeed: String
    let size: CGFloat
    var slideOut: Bool = true

    @State private var vinylOffset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .leading) {
            // Sliding black vinyl disc behind sleeve
            VinylDiscView(diameter: size * 0.92, labelTint: ArtworkPalette.accent(for: artworkSeed))
                .offset(x: vinylOffset)
                .shadow(color: Color.black.opacity(0.24), radius: 10, x: 4, y: 6)

            // Front cardboard record sleeve
            CoverArtworkView(
                title: albumTitle,
                artist: artistName,
                artworkURL: artworkURL,
                seed: artworkSeed,
                size: size,
                cornerRadius: 6
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(0.22), radius: 14, x: 0, y: 8)
        }
        .frame(width: size + (slideOut ? size * 0.34 : 0), height: size, alignment: .leading)
        .onAppear {
            guard slideOut else { return }
            vinylOffset = size * 0.08
            withAnimation(.spring(response: 0.72, dampingFraction: 0.78).delay(0.12)) {
                vinylOffset = size * 0.38
            }
        }
    }
}

private struct VinylDiscView: View {
    let diameter: CGFloat
    let labelTint: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: 0x262320), Color(hex: 0x11100E), Color(hex: 0x1D1A17), Color(hex: 0x0C0B0A)],
                        center: .center,
                        startRadius: diameter * 0.16,
                        endRadius: diameter * 0.5
                    )
                )

            // Subtle vinyl grooves
            ForEach([0.46, 0.41, 0.36, 0.31, 0.25], id: \.self) { ratio in
                Circle()
                    .stroke(Color.white.opacity(0.06), lineWidth: 0.7)
                    .frame(width: diameter * ratio * 2, height: diameter * ratio * 2)
            }

            // Light sheen across grooves
            Circle()
                .fill(
                    AngularGradient(
                        colors: [
                            .clear,
                            .white.opacity(0.11),
                            .clear,
                            .clear,
                            .white.opacity(0.08),
                            .clear,
                        ],
                        center: .center
                    )
                )

            // Center record label
            Circle()
                .fill(labelTint.opacity(0.88))
                .frame(width: diameter * 0.34, height: diameter * 0.34)
                .overlay(
                    Circle()
                        .stroke(Color(hex: 0xF4EFE6).opacity(0.65), lineWidth: 1)
                        .padding(4)
                )

            // Spindle hole
            Circle()
                .fill(Theme.paper)
                .frame(width: diameter * 0.045, height: diameter * 0.045)
        }
        .frame(width: diameter, height: diameter)
    }
}

// MARK: - Editorial buttons

struct CratePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.accent.opacity(configuration.isPressed ? 0.85 : 1))
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct CrateOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.paperRaised.opacity(configuration.isPressed ? 0.7 : 1))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(Theme.accent.opacity(0.65), lineWidth: 1.1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

// MARK: - FlowLayout (wrapping tag chips)

struct FlowLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widestRow: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                widestRow = max(widestRow, x - horizontalSpacing)
                x = 0
                y += rowHeight + verticalSpacing
                rowHeight = 0
            }
            x += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
        if x > 0 {
            widestRow = max(widestRow, x - horizontalSpacing)
        }
        let finalWidth = proposal.width ?? widestRow
        return CGSize(width: finalWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + verticalSpacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
