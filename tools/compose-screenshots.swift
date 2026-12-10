// Uso: swift tools/compose-screenshots.swift screenshot-tendina.png screenshot-leggenda.png sfondo.png cartella-uscita
// (le coordinate dei ritagli valgono per quegli screenshot a 2560×1440)
// Ritaglia widget e tendina dallo screenshot e li ricompone sullo sfondo di Brim.
import AppKit
let a = CommandLine.arguments
let shot = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: a[1])))!.cgImage!
let legendShot = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: a[2])))!.cgImage!
let wall = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: a[3])))!.cgImage!
let outDir = a[4]

func canvas(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> CGImage {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)   // coordinate dall'alto come negli screenshot
    draw(ctx); return ctx.makeImage()!
}
// disegna un'immagine con coordinate dall'alto
func put(_ ctx: CGContext, _ img: CGImage, _ r: CGRect) {
    ctx.saveGState(); ctx.translateBy(x: r.minX, y: r.maxY); ctx.scaleBy(x: 1, y: -1)
    ctx.draw(img, in: CGRect(origin: .zero, size: r.size)); ctx.restoreGState()
}
// ritaglio da src, mascherato con angoli arrotondati, con ombra, in posizione dst
func paste(_ ctx: CGContext, _ src: CGImage, _ from: CGRect, to p: CGPoint, radius: CGFloat) {
    let piece = src.cropping(to: from)!
    let r = CGRect(origin: p, size: from.size)
    let path = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 30, color: CGColor(gray: 0, alpha: 0.45))
    ctx.addPath(path); ctx.setFillColor(CGColor(gray: 0.1, alpha: 1)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState(); ctx.addPath(path); ctx.clip(); put(ctx, piece, r); ctx.restoreGState()
}
func save(_ img: CGImage, _ name: String) {
    let rep = NSBitmapImageRep(cgImage: img)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
}
let small = CGRect(x: 1604, y: 199, width: 165, height: 165)
let medium = CGRect(x: 1148, y: 732, width: 345, height: 165)
let large = CGRect(x: 329, y: 732, width: 345, height: 345)
let menu = CGRect(x: 2162, y: 31, width: 323, height: 546)
let R: CGFloat = 22

// 1) immagine principale: barra dei menu + tendina a destra, i tre widget a sinistra
let X0 = 1200, W = 1360, H = 640   // margine destro della tendina = margine sinistro dei widget
save(canvas(W, H) { ctx in
    put(ctx, wall.cropping(to: CGRect(x: X0, y: 0, width: W, height: H))!, CGRect(x: 0, y: 0, width: W, height: H))
    put(ctx, shot.cropping(to: CGRect(x: X0, y: 0, width: W - 16, height: 31))!, CGRect(x: 0, y: 0, width: W - 16, height: 31))  // senza il pallino a destra
    let gx: CGFloat = CGFloat(X0 + W) - menu.maxX, gy: CGFloat = 150
    paste(ctx, shot, large, to: CGPoint(x: gx, y: gy), radius: R)
    paste(ctx, shot, small, to: CGPoint(x: gx + 345 + 36, y: gy), radius: R)
    paste(ctx, shot, medium, to: CGPoint(x: gx + 345 + 36, y: gy + 180), radius: R)
    paste(ctx, shot, menu, to: CGPoint(x: menu.minX - CGFloat(X0), y: menu.minY), radius: 12)
}, "desktop.png")

// 2) singoli elementi su un ritaglio di sfondo, per la galleria
func single(_ src: CGImage, _ r: CGRect, _ name: String, radius: CGFloat = R, pad: CGFloat = 50, wallAt: CGPoint) {
    let w = Int(r.width + 2*pad), h = Int(r.height + 2*pad)
    save(canvas(w, h) { ctx in
        put(ctx, wall.cropping(to: CGRect(x: Int(wallAt.x), y: Int(wallAt.y), width: w, height: h))!, CGRect(x: 0, y: 0, width: w, height: h))
        paste(ctx, src, r, to: CGPoint(x: pad, y: pad), radius: radius)
    }, name)
}
single(shot, small, "quadrato.png", wallAt: CGPoint(x: 1500, y: 150))
single(shot, medium, "medio.png", wallAt: CGPoint(x: 1100, y: 650))
single(shot, large, "grande.png", wallAt: CGPoint(x: 300, y: 680))
single(legendShot, CGRect(x: 1029, y: 591, width: 337, height: 333), "legenda.png", radius: 20, wallAt: CGPoint(x: 1700, y: 120))

// 3) galleria dei formati con didascalie, su un unico sfondo
func caption(_ ctx: CGContext, _ text: String, bold: String, centerX: CGFloat, top: CGFloat) {
    let str = NSMutableAttributedString(string: bold, attributes: [.font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: NSColor(white: 1, alpha: 0.95)])
    str.append(NSAttributedString(string: " · " + text, attributes: [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor(white: 1, alpha: 0.72)]))
    let sz = str.size()
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    str.draw(at: NSPoint(x: centerX - sz.width/2, y: top))
    NSGraphicsContext.restoreGraphicsState()
}
let legendR = CGRect(x: 1029, y: 591, width: 337, height: 333)
let GW = 860, GH = 760, gap: CGFloat = 44, padTop: CGFloat = 56
save(canvas(GW, GH) { ctx in
    put(ctx, wall.cropping(to: CGRect(x: 1500, y: 300, width: GW, height: GH))!, CGRect(x: 0, y: 0, width: GW, height: GH))
    let row1 = 165 + gap + 345, x1 = (CGFloat(GW) - row1) / 2
    paste(ctx, shot, small, to: CGPoint(x: x1, y: padTop), radius: R)
    paste(ctx, shot, medium, to: CGPoint(x: x1 + 165 + gap, y: padTop), radius: R)
    caption(ctx, "i due limiti", bold: "Quadrato", centerX: x1 + 82, top: padTop + 165 + 12)
    caption(ctx, "limiti + 2 conversazioni", bold: "Medio", centerX: x1 + 165 + gap + 172, top: padTop + 165 + 12)
    let y2 = padTop + 165 + 70, row2 = 345 + gap + 337, x2 = (CGFloat(GW) - row2) / 2
    paste(ctx, shot, large, to: CGPoint(x: x2, y: y2), radius: R)
    paste(ctx, legendShot, legendR, to: CGPoint(x: x2 + 345 + gap, y: y2 + 6), radius: 20)
    caption(ctx, "tutto + 3 conversazioni", bold: "Grande", centerX: x2 + 172, top: y2 + 345 + 12)
    caption(ctx, "la leggenda, a richiesta", bold: "ⓘ", centerX: x2 + 345 + gap + 168, top: y2 + 345 + 12)
}, "formati.png")
