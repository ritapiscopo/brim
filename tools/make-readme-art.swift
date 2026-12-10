// Piccole immagini del README: barretta arancione dei titoli e bollini di stato come nell'app.
// Uso: swift tools/make-readme-art.swift docs/ui
import AppKit
let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
func png(_ w: Int, _ h: Int, _ name: String, _ draw: () -> Void) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw(); NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}
let orange = NSColor(srgbRed: 0.96, green: 0.45, blue: 0.27, alpha: 1)

let warm = NSGradient(starting: NSColor(srgbRed: 1, green: 0.69, blue: 0.36, alpha: 1),
                      ending: NSColor(srgbRed: 0.84, green: 0.25, blue: 0.43, alpha: 1))!

// ">" dei titoli: il prompt del Terminale, spesso, con la sfumatura dell'icona
png(56, 70, "prompt2") {   // senza margini sopra e sotto: in riga si allinea al testo
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 8, y: 62)); p.addLine(to: CGPoint(x: 46, y: 35)); p.addLine(to: CGPoint(x: 8, y: 8))
    warm.draw(in: NSBezierPath(cgPath: p.copy(strokingWithWidth: 15, lineCap: .round, lineJoin: .round, miterLimit: 10)), angle: -60)
}

// lampadina dei suggerimenti: alta quanto il testo, così non tocca il bordo del riquadro
png(40, 40, "lampadina") {
    let cfg = NSImage.SymbolConfiguration(pointSize: 30, weight: .regular).applying(.init(paletteColors: [NSColor(srgbRed: 1, green: 0.69, blue: 0.36, alpha: 1)]))
    let img = NSImage(systemSymbolName: "lightbulb.fill", accessibilityDescription: nil)!.withSymbolConfiguration(cfg)!
    let s = img.size; img.draw(in: NSRect(x: (40 - s.width)/2, y: (40 - s.height)/2, width: s.width, height: s.height))
}


// bollini di stato (stessi simboli e colori dell'app, versione scura)
let states: [(String, String, NSColor)] = [
    ("lavoro", "hourglass", NSColor(srgbRed: 100/255, green: 210/255, blue: 1, alpha: 1)),
    ("attesa", "bell.fill", NSColor(srgbRed: 1, green: 179/255, blue: 64/255, alpha: 1)),
    ("finito", "checkmark.circle", NSColor(white: 0.85, alpha: 1)),
]
for (name, sym, tint) in states {
    png(64, 64, name) {
        NSColor(white: 0.13, alpha: 1).setFill(); NSBezierPath(ovalIn: NSRect(x: 0, y: 0, width: 64, height: 64)).fill()
        tint.withAlphaComponent(0.22).setFill(); NSBezierPath(ovalIn: NSRect(x: 0, y: 0, width: 64, height: 64)).fill()
        let cfg = NSImage.SymbolConfiguration(pointSize: 30, weight: .semibold).applying(.init(paletteColors: [tint]))
        let img = NSImage(systemSymbolName: sym, accessibilityDescription: nil)!.withSymbolConfiguration(cfg)!
        let s = img.size; img.draw(in: NSRect(x: (64 - s.width)/2, y: (64 - s.height)/2, width: s.width, height: s.height))
    }
}
_ = orange

// spaziatore trasparente: dà aria sopra e sotto il testo nei riquadri
png(4, 16, "spazio") { }
