import ImageIO
import SwiftUI
import UIKit
import WidgetKit

// Build 84: live Car Player widget. Shows On/Off, car connection, playing state,
// time, quality and volume; buttons control the car player through the phone's
// loopback endpoint (CarPlayerIntent). Start/Stop open ScreenLink (iOS requires the
// app for PiP and the VPN). Video playback code is unchanged.

private let startURL = URL(string: "screenlink://start-youtube")!
private let stopURL = URL(string: "screenlink://disconnect-all")!
private let openURL = URL(string: "screenlink://open")!

struct CarPlayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ScreenLink.CarPlayer", provider: CarPlayerProvider()) { entry in
            CarPlayerWidgetView(entry: entry)
        }
        .configurationDisplayName("ScreenLink Car Player")
        .description("See and control the car video: play, pause, skip, volume, quality and sound.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct CarPlayerEntry: TimelineEntry {
    let date: Date
    let state: CarPlayerState?
}

struct CarPlayerProvider: TimelineProvider {
    func placeholder(in context: Context) -> CarPlayerEntry {
        CarPlayerEntry(date: Date(), state: CarPlayerState(running: true, active: true, paused: false, position: 83,
                                                           duration: 296, quality: "auto", volume: 0.8, eq: "normal", car: true))
    }

    func getSnapshot(in context: Context, completion: @escaping (CarPlayerEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        Task { completion(CarPlayerEntry(date: Date(), state: await CarPlayerConnection.state())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CarPlayerEntry>) -> Void) {
        Task {
            let state = await CarPlayerConnection.state()
            // Buttons refresh the widget right after each tap; otherwise check every few minutes.
            let next = Date().addingTimeInterval(state?.running == true ? 120 : 900)
            completion(Timeline(entries: [CarPlayerEntry(date: Date(), state: state)], policy: .after(next)))
        }
    }
}

private func clock(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds > 0 else { return "0:00" }
    let total = Int(seconds.rounded(.down))
    let hours = total / 3600, minutes = (total % 3600) / 60, secs = total % 60
    return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, secs) : String(format: "%d:%02d", minutes, secs)
}

private let accent = Color(red: 0.32, green: 0.86, blue: 0.72)

private struct StatusPill: View {
    let state: CarPlayerState?
    var body: some View {
        let (text, color): (String, Color) = {
            guard let state, state.running else { return ("Off", .gray) }
            if !state.active { return ("Waiting for YouTube", .orange) }
            if !state.car { return ("Waiting for car", .orange) }
            return (state.paused ? "Paused" : "Playing", state.paused ? .yellow : accent)
        }()
        return HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).font(.caption2.weight(.semibold)).lineLimit(1)
        }
        .padding(.horizontal, 7).padding(.vertical, 3)
        .background(.white.opacity(0.12), in: Capsule())
    }
}

private struct ControlButton: View {
    let action: CarPlayerAction
    let symbol: String?
    let title: String
    var selected = false
    var big = false
    var body: some View {
        Button(intent: CarPlayerIntent(action)) {
            Group {
                if let symbol { Image(systemName: symbol).font(big ? .title2.weight(.bold) : .subheadline.weight(.semibold)) }
                else { Text(title).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7) }
            }
            .frame(maxWidth: .infinity, minHeight: big ? 44 : 30)
            .foregroundStyle(selected ? Color.black : Color.white)
            .background(selected ? accent : Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: big ? 14 : 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }
}

private struct OffView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Spacer(minLength: 0)
            Text("ScreenLink is off").font(.headline)
            Text("Start YouTube + PiP to control the car video here.").font(.caption).foregroundStyle(.white.opacity(0.7))
            Link(destination: startURL) {
                Label("Start", systemImage: "power").font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .foregroundStyle(.black).background(accent, in: Capsule())
            }
        }
    }
}

// Build 174: Tesla-app style widget. Dark card, big name and status on the left, the user's car on the
// right (the Car-*.png pictures added to the user's own app file, the "53" car first), and a row of four
// square buttons along the bottom.
private let card = Color(red: 0.11, green: 0.11, blue: 0.12)
private let grey = Color(white: 0.62)

enum CarPicture {
    /// The car picture from the ScreenLink app (the widget lives inside it), made small for the widget.
    static let image: UIImage? = {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        var files = ((try? FileManager.default.contentsOfDirectory(at: app, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("Car-") && $0.pathExtension.lowercased() == "png" }
            .sorted { a, b in
                let a53 = a.lastPathComponent.contains("53"), b53 = b.lastPathComponent.contains("53")
                return a53 != b53 ? a53 : a.lastPathComponent < b.lastPathComponent
            }
        if files.isEmpty { files = [app.appendingPathComponent("CarPoster.jpg")] }
        guard let url = files.first, let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 720,
                                        kCGImageSourceCreateThumbnailWithTransform: true]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }()
}

/// Build 175: "water glass" background: deep blue-grey glass, a light shine in the top corner,
/// a soft diagonal glare and a thin bright edge.
private struct GlassCard: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.20, green: 0.25, blue: 0.33), Color(red: 0.08, green: 0.10, blue: 0.14)], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Color.white.opacity(0.22), .clear], center: .topLeading, startRadius: 0, endRadius: 260)
            RadialGradient(colors: [Color(red: 0.45, green: 0.65, blue: 0.95).opacity(0.18), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 280)
            LinearGradient(stops: [.init(color: .clear, location: 0.35), .init(color: Color.white.opacity(0.07), location: 0.5), .init(color: .clear, location: 0.62)], startPoint: .topLeading, endPoint: .bottomTrailing)
            ContainerRelativeShape().strokeBorder(LinearGradient(colors: [Color.white.opacity(0.45), Color.white.opacity(0.05), Color.white.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2)
        }
    }
}

/// One square in the Tesla-style button row.
private struct TeslaKey<C: View>: View {
    let content: C
    var body: some View {
        content.font(.system(size: 22, weight: .semibold)).foregroundStyle(grey)
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
    }
}
private struct KeyRow: View {
    let keys: [AnyView]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(keys.indices, id: \.self) { i in
                keys[i]
                if i < keys.count - 1 { Rectangle().fill(Color.white.opacity(0.10)).frame(width: 1) }
            }
        }
        .background(LinearGradient(colors: [Color.white.opacity(0.14), Color.white.opacity(0.03)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(LinearGradient(colors: [Color.white.opacity(0.35), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct CarPlayerWidgetView: View {
    let entry: CarPlayerEntry
    @Environment(\.widgetFamily) private var family

    private var state: CarPlayerState? { entry.state }
    private var running: Bool { state?.running == true }
    private var playSymbol: String { (state?.paused ?? true) ? "play.fill" : "pause.fill" }
    private var muted: Bool { (state?.volume ?? 1) <= 0.001 }
    private var fraction: Double {
        guard let d = state?.duration, d > 0 else { return 0 }
        return min(1, max(0, (state?.position ?? 0) / d))
    }
    private var statusText: String {
        guard let state, state.running else { return "Off" }
        if !state.active { return "Waiting for YouTube" }
        if !state.car { return "Waiting for car" }
        return state.paused ? "Paused" : "Playing"
    }
    private var detailText: String {
        guard running, state?.active == true else { return running ? "Choose a video in YouTube" : "Tap Start to connect" }
        let q = (state?.quality ?? "auto") == "auto" ? "Auto" : "\(state?.quality ?? "")p"
        return "\(q) · \(muted ? "Muted" : "Volume \(Int(((state?.volume ?? 1) * 100).rounded()))%")"
    }

    private func intentKey(_ action: CarPlayerAction, _ symbol: String, _ title: String) -> AnyView {
        AnyView(Button(intent: CarPlayerIntent(action)) { TeslaKey(content: Image(systemName: symbol)) }
            .buttonStyle(.plain).accessibilityLabel(Text(title)))
    }
    private func linkKey(_ url: URL, _ symbol: String, _ title: String, tint: Color? = nil) -> AnyView {
        AnyView(Link(destination: url) { TeslaKey(content: Image(systemName: symbol).foregroundStyle(tint ?? grey)) }
            .accessibilityLabel(Text(title)))
    }
    private var keys: [AnyView] {
        if !running { return [linkKey(startURL, "power", "Start ScreenLink", tint: accent), linkKey(URL(string: "screenlink://resume")!, "pip.enter", "Resume small window"),
                              linkKey(openURL, "iphone", "Open ScreenLink"), linkKey(stopURL, "xmark", "Stop")] }
        return [intentKey(.back, "gobackward.10", "Back 10 seconds"), intentKey(.playPause, playSymbol, "Play or pause"),
                intentKey(.forward, "goforward.10", "Forward 10 seconds"), intentKey(.toggleMute, muted ? "speaker.slash.fill" : "speaker.wave.2.fill", "Mute or unmute")]
    }

    /// Like Tesla's battery bar: a small rounded bar that fills with the video's progress.
    private var bar: some View {
        HStack(spacing: 8) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.10))
                RoundedRectangle(cornerRadius: 4).fill(running && state?.active == true ? Color(white: 0.55) : Color(white: 0.35))
                    .frame(width: max(8, 64 * fraction))
            }.frame(width: 64, height: 16)
            Text(running && state?.active == true ? clock(state?.position ?? 0) : statusText)
                .font(.system(size: 20, weight: .medium).monospacedDigit()).foregroundStyle(grey).lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private var nameBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("ScreenLink").font(.system(size: family == .systemSmall ? 20 : 26, weight: .bold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            bar
            Text(family == .systemSmall ? statusText : "\(statusText) · \(detailText)").font(.system(size: 13, weight: .medium)).foregroundStyle(grey).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private var carPicture: some View {
        Group {
            if let car = CarPicture.image { Image(uiImage: car).resizable().aspectRatio(contentMode: .fit) }
            else { Image(systemName: "car.side.fill").resizable().aspectRatio(contentMode: .fit).foregroundStyle(grey).padding(12) }
        }
    }
    /// Build 175: the car floats above a glass floor: a soft shadow below it and a faint reflection.
    private var carView: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack {
                Ellipse().fill(Color.black.opacity(0.55)).frame(width: geo.size.width * 0.78, height: h * 0.13)
                    .blur(radius: 7).offset(y: h * 0.40)
                carPicture.scaleEffect(x: 1, y: -1).opacity(0.22).frame(height: h * 0.80).offset(y: h * 0.62)
                    .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center))
                carPicture.frame(height: h * 0.80).offset(y: -h * 0.06)
                    .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 10)
            }
            .frame(width: geo.size.width, height: h)
        }
    }

    private var timeNote: some View {
        Text(running && state?.active == true ? "\(clock(state?.position ?? 0)) of \(clock(state?.duration ?? 0))" : "ScreenLink car")
            .font(.system(size: 12, weight: .semibold).monospacedDigit()).foregroundStyle(grey)
    }

    private func square<C: View>(_ content: C, on: Bool = false, tint: Color? = nil) -> some View {
        content.frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(on ? Color.black : (tint ?? grey))
            .background(on ? AnyShapeStyle(accent) : AnyShapeStyle(LinearGradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0.04)], startPoint: .top, endPoint: .bottom)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(LinearGradient(colors: [Color.white.opacity(0.35), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
            .contentShape(Rectangle())
    }
    private func squareFace(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 18, weight: .semibold))
            Text(title).font(.system(size: 10, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }
    }
    private func sq(_ action: CarPlayerAction, _ symbol: String, _ title: String, on: Bool = false) -> some View {
        Button(intent: CarPlayerIntent(action)) { square(squareFace(symbol, title), on: on) }.buttonStyle(.plain).accessibilityLabel(Text(title))
    }
    private func sqLink(_ url: URL, _ symbol: String, _ title: String, tint: Color? = nil) -> some View {
        Link(destination: url) { square(squareFace(symbol, title), tint: tint) }.accessibilityLabel(Text(title))
    }
    private var carLight: some View {
        let color: Color = !running ? Color(white: 0.4) : (state?.car == true ? accent : .orange)
        return square(VStack(spacing: 4) {
            Circle().fill(color).frame(width: 14, height: 14).shadow(color: color.opacity(0.8), radius: 5)
            Text(!running ? "Off" : (state?.car == true ? "Car OK" : "No car")).font(.system(size: 10, weight: .semibold)).lineLimit(1)
        })
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                VStack(alignment: .leading, spacing: 4) {
                    nameBlock
                    carView.frame(maxWidth: .infinity, maxHeight: .infinity)
                    KeyRow(keys: running ? [intentKey(.playPause, playSymbol, "Play or pause"), intentKey(.toggleMute, muted ? "speaker.slash.fill" : "speaker.wave.2.fill", "Mute or unmute")]
                                         : [linkKey(startURL, "power", "Start ScreenLink", tint: accent), linkKey(openURL, "iphone", "Open ScreenLink")]).frame(height: 38)
                }
            case .systemLarge:
                // Build 175: big widget. Name and car on top, then 4 x 4 square buttons:
                // player, sound, quality, and Connect / Disconnect / Open / car light.
                VStack(spacing: 10) {
                    HStack(alignment: .top, spacing: 0) {
                        nameBlock.frame(maxWidth: 175, alignment: .leading)
                        Spacer(minLength: 0)
                        carView.frame(width: 170, height: 84).offset(x: 8)
                    }
                    Grid(horizontalSpacing: 7, verticalSpacing: 7) {
                        GridRow { sq(.back, "gobackward.10", "−10 s"); sq(.playPause, playSymbol, (state?.paused ?? true) ? "Play" : "Pause"); sq(.forward, "goforward.10", "+10 s"); sq(.toggleMute, muted ? "speaker.slash.fill" : "speaker.wave.2.fill", muted ? "Muted" : "Sound", on: muted) }
                        GridRow { sq(.volumeDown, "speaker.minus.fill", "Vol −"); sq(.volumeUp, "speaker.plus.fill", "Vol +"); sq(.normalSound, "waveform", "Normal", on: running && (state?.eq ?? "normal") != "music"); sq(.music, "music.note", "Music", on: state?.eq == "music") }
                        GridRow { sq(.auto, "a.circle", "Auto", on: running && (state?.quality ?? "auto") == "auto"); sq(.hd720, "tv", "720p", on: state?.quality == "720"); sq(.hd1080, "sparkles.tv", "1080p", on: state?.quality == "1080"); sqLink(URL(string: "screenlink://resume")!, "pip.enter", "Window") }
                        GridRow { sqLink(startURL, "power", running ? "Reconnect" : "Connect", tint: accent); sqLink(stopURL, "xmark.circle.fill", "Disconnect", tint: Color(red: 1, green: 0.42, blue: 0.4)); sqLink(openURL, "iphone", "Open"); carLight }
                    }
                }
            default:
                // Build 175: bigger car, it reaches past the edge of the name side like the Tesla widget.
                VStack(spacing: 6) {
                    ZStack(alignment: .topLeading) {
                        HStack(spacing: 0) {
                            Spacer(minLength: 0)
                            carView.frame(width: 215, height: 104).offset(x: 10, y: -4)
                        }
                        nameBlock.frame(maxWidth: 170, alignment: .leading)
                        VStack { Spacer(minLength: 0); HStack { Spacer(); timeNote } }
                    }
                    .frame(maxHeight: .infinity)
                    KeyRow(keys: keys).frame(height: 46)
                }
            }
        }
        .containerBackground(for: .widget) { GlassCard() }
        .widgetURL(openURL)
    }
}
