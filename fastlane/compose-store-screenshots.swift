// Composes the App Store screenshots (2560 x 1600) from captures of the app.
// Usage: swift compose-store-screenshots.swift <captures> <output>
import AppKit
import SwiftUI

let captures = CommandLine.arguments[1]
let output = CommandLine.arguments[2]

func rgb(_ hex: Int) -> Color {
    Color(
        red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
        blue: Double(hex & 255) / 255)
}

/// Loads a 2x capture and gives it its logical size in points.
func capture(_ name: String, _ language: String) -> NSImage {
    let path = "\(captures)/store-\(language)-\(name).png"
    guard let image = NSImage(contentsOfFile: path) else {
        fatalError("Missing capture \(path). Run fastlane/store-screenshots.sh first.")
    }
    let pixels = image.representations.max { $0.pixelsWide < $1.pixelsWide }!
    image.size = CGSize(width: CGFloat(pixels.pixelsWide) / 2, height: CGFloat(pixels.pixelsHigh) / 2)
    return image
}

func menuBarIcon(_ language: String) -> NSImage? {
    let path = "\(captures)/store-\(language)-menubar.png"
    guard let image = NSImage(contentsOfFile: path) else { return nil }
    let pixels = image.representations.max { $0.pixelsWide < $1.pixelsWide }!
    image.size = CGSize(width: CGFloat(pixels.pixelsWide) / 2, height: CGFloat(pixels.pixelsHigh) / 2)
    return image
}

struct Backdrop: View {
    let glow: Color

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [rgb(0x04152B), rgb(0x073568), rgb(0x0A6FD6)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(
                colors: [glow.opacity(0.75), .clear], center: .init(x: 0.88, y: 0.04),
                startRadius: 0, endRadius: 780)
            RadialGradient(
                colors: [rgb(0x0A6FD6).opacity(0.5), .clear], center: .init(x: 0.06, y: 1),
                startRadius: 0, endRadius: 640)
        }
    }
}

struct AppWindow: View {
    let image: NSImage
    let radius: CGFloat
    let scale: CGFloat

    var body: some View {
        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .frame(width: image.size.width * scale, height: image.size.height * scale)
            .clipShape(.rect(cornerRadius: radius * scale))
            .overlay {
                RoundedRectangle(cornerRadius: radius * scale)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.5), radius: 42, y: 26)
    }
}

struct Caption: View {
    let title: String
    let subtitle: String
    var width: CGFloat = 540

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(title)
                .font(.system(size: 62, weight: .bold))
                .tracking(-1.6)
                .lineSpacing(2)
            Text(subtitle)
                .font(.system(size: 23, weight: .medium))
                .lineSpacing(7)
                .opacity(0.86)
        }
        .foregroundStyle(.white)
        .frame(width: width, alignment: .leading)
    }
}

struct MenuBarStrip: View {
    let icon: NSImage?

    var body: some View {
        HStack(spacing: 18) {
            Text("WellenBieger").font(.system(size: 13, weight: .semibold))
            Spacer()
            Image(systemName: "wifi").font(.system(size: 13, weight: .medium))
            Image(systemName: "battery.100").font(.system(size: 15, weight: .regular))
            if let icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: icon.size.width, height: icon.size.height)
                    // The status item is captured from the system's dark menu bar. Screen blending drops the black
                    // background and keeps the graph.
                    .blendMode(.screen)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(.white.opacity(0.12), in: .rect(cornerRadius: 5))
            }
            Text("18:42").font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(.white.opacity(0.92))
        .padding(.horizontal, 22)
        .frame(width: 1280, height: 34)
        .background(.black.opacity(0.16))
        .overlay(alignment: .bottom) {
            Rectangle().fill(.white.opacity(0.08)).frame(height: 1)
        }
    }
}

struct SceneLayer: Identifiable {
    let id = UUID()
    let capture: String
    let scale: CGFloat
    let x: CGFloat
    let y: CGFloat
    var radius: CGFloat = 12
    var order: Double = 0
    /// Keeps the layer's right edge at this distance from the canvas edge, for captures whose width differs by language.
    var right: CGFloat? = nil
}

struct StoreScene: View {
    let language: String
    let title: String
    let subtitle: String
    let layers: [SceneLayer]
    let captionY: CGFloat
    let captionWidth: CGFloat
    let glow: Color

    var body: some View {
        ZStack(alignment: .topLeading) {
            Backdrop(glow: glow)
            ForEach(layers) { layer in
                let image = capture(layer.capture, language)
                AppWindow(image: image, radius: layer.radius, scale: layer.scale)
                    .offset(
                        x: layer.right.map { 1280 - $0 - image.size.width * layer.scale } ?? layer.x,
                        y: layer.y)
                    .zIndex(layer.order)
            }
            Caption(title: title, subtitle: subtitle, width: captionWidth)
                .offset(x: 72, y: captionY)
            MenuBarStrip(icon: menuBarIcon(language))
                .zIndex(10)
        }
        .frame(width: 1280, height: 800)
        .clipped()
    }
}

struct Scene {
    let name: String
    let title: [String: String]
    let subtitle: [String: String]
    let layers: [SceneLayer]
    let captionY: CGFloat
    let captionWidth: CGFloat
    let glow: Color
}

let scenes = [
    Scene(
        name: "live-graph",
        title: [
            "de": "Dein Internet.\nImmer im Blick.",
            "en": "Your internet.\nAt a glance.",
        ],
        subtitle: [
            "de": "Download und Upload der letzten 20 Sekunden – direkt aus deinem Router.",
            "en": "Download and upload of the last 20 seconds, straight from your router.",
        ],
        layers: [SceneLayer(capture: "popover", scale: 1.7, x: 672, y: 170, radius: 14)],
        captionY: 224, captionWidth: 540, glow: rgb(0x2A78D6)),
    Scene(
        name: "menu",
        title: [
            "de": "Graph oder Zahlen.\nGanz wie du willst.",
            "en": "Graph or numbers.\nYour choice.",
        ],
        subtitle: [
            "de": "Das Menü ist immer griffbereit: Stil wechseln, Einstellungen öffnen, Feedback geben.",
            "en": "The menu is always at hand: switch the style, open settings, give feedback.",
        ],
        layers: [
            SceneLayer(capture: "menu", scale: 1.7, x: 0, y: 46, radius: 10, right: 32),
        ],
        captionY: 190, captionWidth: 520, glow: rgb(0x1D63C8)),
    Scene(
        name: "settings",
        title: [
            "de": "Deine Leitung.\nDeine Skala.",
            "en": "Your line.\nYour scale.",
        ],
        subtitle: [
            "de": "Trage die Bandbreite deines Anschlusses ein. Der Graph skaliert danach – ohne Raten.",
            "en": "Enter your connection's bandwidth. The graph scales to it – no guessing.",
        ],
        layers: [SceneLayer(capture: "settings", scale: 1, x: 756, y: 108)],
        captionY: 266, captionWidth: 560, glow: rgb(0x2A78D6)),
    Scene(
        name: "certificate",
        title: [
            "de": "Nur dein Router.\nSonst niemand.",
            "en": "Only your router.\nNo one else.",
        ],
        subtitle: [
            "de": "Ein selbst signiertes Zertifikat bestätigst du einmal. Danach spricht die App nur mit diesem Gerät.",
            "en": "You confirm a self-signed certificate once. After that the app talks only to this device.",
        ],
        layers: [SceneLayer(capture: "certificate", scale: 1, x: 756, y: 120)],
        captionY: 276, captionWidth: 560, glow: rgb(0x124C9E)),
]

@MainActor
func render(_ view: some View, to path: String) throws {
    let renderer = ImageRenderer(content: view.frame(width: 1280, height: 800))
    renderer.scale = 2
    renderer.isOpaque = true
    guard let rendered = renderer.cgImage else {
        fatalError("The renderer produced no image for \(path).")
    }
    // App Store Connect expects sRGB. The display's profile can change, for example with Night Shift, so the
    // renderer's own color space isn't reliable.
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let context = CGContext(
        data: nil, width: rendered.width, height: rendered.height, bitsPerComponent: 8, bytesPerRow: 0,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else {
        fatalError("No sRGB context for \(path).")
    }
    context.interpolationQuality = .high
    context.draw(rendered, in: CGRect(x: 0, y: 0, width: rendered.width, height: rendered.height))
    guard let image = context.makeImage() else {
        fatalError("No sRGB image for \(path).")
    }
    // JPEG has no transparency, which App Store Connect would reject.
    let bitmap = NSBitmapImageRep(cgImage: image)
    guard let data = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.92]) else {
        fatalError("The renderer produced no JPEG for \(path).")
    }
    try data.write(to: URL(fileURLWithPath: path))
}

try MainActor.assumeIsolated {
    for (language, locale) in [("de", "de-DE"), ("en", "en-US")] {
        let directory = "\(output)/\(locale)"
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        for (index, scene) in scenes.enumerated() {
            try render(
                StoreScene(
                    language: language, title: scene.title[language]!, subtitle: scene.subtitle[language]!,
                    layers: scene.layers, captionY: scene.captionY, captionWidth: scene.captionWidth,
                    glow: scene.glow),
                to: "\(directory)/\(index + 1)-\(scene.name).jpg")
        }
    }
}
