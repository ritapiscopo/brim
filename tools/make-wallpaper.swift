// Sfondo scrivania nei colori di Brim (per gli screenshot). Uso: swift tools/make-wallpaper.swift uscita.png 2560 1440
import AppKit
let a = CommandLine.arguments
let W = CGFloat(Double(a[2])!), H = CGFloat(Double(a[3])!)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ al: CGFloat = 1) -> CGColor { CGColor(srgbRed: r/255, green: g/255, blue: b/255, alpha: al) }
// fondo quasi nero, appena più chiaro in alto
ctx.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [c(34,30,36), c(14,13,16)] as CFArray, locations: nil)!,
                       start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: 0), options: [])
// bagliori caldi: arancio in alto a destra (dove sta Brim), rosa in basso a sinistra
func glow(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ col: CGColor) {
    ctx.drawRadialGradient(CGGradient(colorsSpace: nil, colors: [col, col.copy(alpha: 0)!] as CFArray, locations: nil)!,
                           startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
}
glow(W*0.82, H*0.95, W*0.62, c(244,108,64,0.55))
glow(W*0.10, H*0.05, W*0.55, c(214,64,110,0.45))
glow(W*0.45, H*0.55, W*0.35, c(255,176,92,0.10))
// grana leggerissima per evitare le bande nel gradiente
srand48(7)
for _ in 0..<Int(W*H/60) {
    ctx.setFillColor(c(255,255,255, CGFloat(drand48()*0.035)))
    ctx.fill(CGRect(x: CGFloat(drand48())*W, y: CGFloat(drand48())*H, width: 1, height: 1))
}
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1]))
