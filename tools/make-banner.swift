// Intestazione del README: icona + "Brim" + proverbio, sfondo trasparente.
// Uso: swift tools/make-banner.swift docs/icon.png uscita.png chiaro|scuro
import AppKit
let a = CommandLine.arguments
let dark = a[3] == "scuro"
let W: CGFloat = 1640, H: CGFloat = 340
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ink = dark ? NSColor(srgbRed: 0.94, green: 0.96, blue: 0.99, alpha: 1) : NSColor(srgbRed: 0.12, green: 0.14, blue: 0.16, alpha: 1)
let soft = dark ? NSColor(srgbRed: 0.62, green: 0.66, blue: 0.71, alpha: 1) : NSColor(srgbRed: 0.35, green: 0.39, blue: 0.43, alpha: 1)
let accent = NSColor(srgbRed: 0.96, green: 0.45, blue: 0.27, alpha: 1)

// icona (il PNG ha già margine e ombra)
NSImage(contentsOfFile: a[1])!.draw(in: NSRect(x: -10, y: 0, width: H, height: H))

func rounded(_ size: CGFloat, _ w: NSFont.Weight) -> NSFont {
    let f = NSFont.systemFont(ofSize: size, weight: w)
    return NSFont(descriptor: f.fontDescriptor.withDesign(.rounded)!, size: size)!
}
let x: CGFloat = H + 10
let title = NSAttributedString(string: "Brim", attributes: [.font: rounded(150, .bold), .foregroundColor: ink, .kern: -2])
title.draw(at: NSPoint(x: x - 6, y: 150))
// trattino accento subito dopo il nome, come il cursore dell'icona
let bar = NSBezierPath(roundedRect: NSRect(x: x - 6 + title.size().width + 14, y: 178, width: 64, height: 18), xRadius: 9, yRadius: 9)
accent.setFill(); bar.fill()

let it = NSFontManager.shared.convert(NSFont.systemFont(ofSize: 38, weight: .regular), toHaveTrait: .italicFontMask)
let quote = NSMutableParagraphStyle(); quote.lineSpacing = 6
NSAttributedString(string: "«Addò c'è gusto nun c'è perdenza,\nma addò c'è uocchio nun c'è mancanza.»",
                   attributes: [.font: it, .foregroundColor: soft, .paragraphStyle: quote])
    .draw(in: NSRect(x: x, y: 40, width: W - x, height: 110))
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
