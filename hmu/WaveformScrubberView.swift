import SwiftUI

// Single API that prefers DSWaveformImage's SwiftUI WaveformView (waveform-only).
// If not available, uses JSWaveform's AudioPlayerView as a fallback.
// Otherwise falls back to our simple MiniWaveform + Slider.
struct WaveformScrubber: View {
    let url: URL
    let progress: Double
    let onScrub: (Double) -> Void
    let currentTimeText: String
    let durationText: String
    var onScrubBegan: (() -> Void)? = nil
    var onScrubEnded: (() -> Void)? = nil
    var accentColor: Color = Color("MainAccent")               // Primary brand color
    var waveformColor: Color? = nil                              // If nil, uses accentColor
    var progressOverlayColor: Color? = nil                       // If nil, uses accentColor.opacity(0.2)

    var body: some View {
        #if canImport(DSWaveformImageViews)
        WaveformDSInteractive(url: url,
                              progress: progress,
                              onScrub: onScrub,
                              onScrubBegan: onScrubBegan,
                              onScrubEnded: onScrubEnded,
                              currentTimeText: currentTimeText,
                              durationText: durationText,
                              accentColor: accentColor,
                              waveformColor: waveformColor ?? accentColor,
                              progressOverlayColor: progressOverlayColor ?? accentColor.opacity(0.2))
        #elseif canImport(JSWaveform)
        WaveformJSInteractive(url: url,
                              progress: progress,
                              onScrub: onScrub,
                              onScrubBegan: onScrubBegan,
                              onScrubEnded: onScrubEnded,
                              currentTimeText: currentTimeText,
                              durationText: durationText,
                              accentColor: accentColor)
        #else
        VStack(alignment: .leading, spacing: 6) {
            MiniWaveformView(progress: progress, level: 0, trackColor: (waveformColor ?? accentColor).opacity(0.35), progressColor: accentColor)
                .frame(height: 22)
            HStack(spacing: 8) {
                Text(currentTimeText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
                Slider(value: Binding(get: { progress }, set: { onScrub($0) }))
                    .tint(accentColor)
                Text(durationText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            // Notify parent to suppress back-swipe while dragging on fallback UI
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in onScrubBegan?() }
                    .onEnded { _ in onScrubEnded?() }
            )
        }
        .padding(.vertical, 6)
        .frame(minHeight: 48)
        #endif
    }
}

#if canImport(DSWaveformImageViews)
import DSWaveformImage
import DSWaveformImageViews

struct WaveformDSInteractive: View {
    let url: URL
    let progress: Double
    let onScrub: (Double) -> Void
    var onScrubBegan: (() -> Void)?
    var onScrubEnded: (() -> Void)?
    let currentTimeText: String
    let durationText: String
    var accentColor: Color
    var waveformColor: Color
    var progressOverlayColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                ZStack(alignment: .leading) {
                    WaveformView(audioURL: url)
                        .foregroundStyle(waveformColor)
                        .accentColor(waveformColor)
                        .colorMultiply(waveformColor)
                    Rectangle()
                        .fill(progressOverlayColor)
                        .frame(width: max(0, min(1, progress)) * width)
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            onScrubBegan?()
                            let x = max(0, min(width, value.location.x))
                            onScrub(x / width)
                        }
                        .onEnded { value in
                            let x = max(0, min(width, value.location.x))
                            onScrub(x / width)
                            onScrubEnded?()
                        }
                )
            }
            .frame(height: 36)
            .clipped(antialiased: false)
            .drawingGroup()
            HStack(spacing: 8) {
                Text(currentTimeText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
                Spacer(minLength: 0)
                Text(durationText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 6)
        .frame(minHeight: 48)
    }
}
#elseif canImport(JSWaveform)
import JSWaveform

struct WaveformJSInteractive: View {
    let url: URL
    let progress: Double
    let onScrub: (Double) -> Void
    var onScrubBegan: (() -> Void)?
    var onScrubEnded: (() -> Void)?
    let currentTimeText: String
    let durationText: String
    var accentColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // JSWaveform provides a ready-made player, but we still render labels beneath for consistency
            AudioPlayerView(audioURL: url)
                .tint(accentColor)
                // Track drag interactions over the player area to suppress back gesture
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in onScrubBegan?() }
                        .onEnded { _ in onScrubEnded?() }
                )
            HStack(spacing: 8) {
                Text(currentTimeText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
                Spacer(minLength: 0)
                Text(durationText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 6)
        .frame(minHeight: 48)
    }
}
#endif


