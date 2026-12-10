// Disegna l'icona di Brim in PNG 1024×1024.
// Uso: swift tools/make-icon.swift uscita.png [anello|livelli|orlo]
import AppKit

let S: CGFloat = 1024
let variant = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "anello"
let img = NSImage(size: NSSize(width: S, height: S))
img.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { NSColor(srgbRed: r/255, green: g/255, blue: b/255, alpha: a).cgColor }
func grad(_ cs: [CGColor]) -> CGGradient { CGGradient(colorsSpace: nil, colors: cs as CFArray, locations: nil)! }

// ── fondo in stile Terminale: quadrato arrotondato quasi nero, bordo sottile, luce in alto
let inset: CGFloat = 100
let bg = CGRect(x: inset, y: inset, width: S - 2*inset, height: S - 2*inset)
let bgPath = CGPath(roundedRect: bg, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 26, color: rgb(0,0,0,0.4))
ctx.addPath(bgPath); ctx.setFillColor(rgb(20,20,22)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState(); ctx.addPath(bgPath); ctx.clip()
ctx.drawLinearGradient(grad([rgb(52,52,56), rgb(24,24,27), rgb(14,14,16)]),
                       start: CGPoint(x: 0, y: S-inset), end: CGPoint(x: 0, y: inset), options: [])
ctx.restoreGState()
ctx.addPath(CGPath(roundedRect: bg.insetBy(dx: 3, dy: 3), cornerWidth: 182, cornerHeight: 182, transform: nil))
ctx.setStrokeColor(rgb(255,255,255,0.10)); ctx.setLineWidth(6); ctx.strokePath()

// colore acceso in sfumatura (alla DBX), nei toni caldi di Claude
let hot = grad([rgb(255,176,92), rgb(244,108,64), rgb(214,64,110)])
func fillHot(_ p: CGPath, from a: CGPoint, to b: CGPoint) {
    ctx.saveGState(); ctx.addPath(p); ctx.clip()
    ctx.drawLinearGradient(hot, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()
}
func whiteBar(_ r: CGRect) {   // il "cursore" del Terminale
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 18, color: rgb(255,255,255,0.35))
    ctx.addPath(CGPath(roundedRect: r, cornerWidth: r.height/2, cornerHeight: r.height/2, transform: nil))
    ctx.setFillColor(rgb(245,245,247)); ctx.fillPath()
    ctx.restoreGState()
}
let cx = S/2

switch variant {
case "anello":   // indicatore circolare quasi pieno, con il cursore al centro
    let c = CGPoint(x: cx, y: S/2 + 10), r: CGFloat = 230, w: CGFloat = 78
    let track = CGMutablePath(); track.addArc(center: c, radius: r, startAngle: 0, endAngle: .pi*2, clockwise: false)
    ctx.addPath(track); ctx.setStrokeColor(rgb(255,255,255,0.08)); ctx.setLineWidth(w); ctx.strokePath()
    let arc = CGMutablePath()
    arc.addArc(center: c, radius: r, startAngle: .pi/2, endAngle: .pi/2 - .pi*2*0.82, clockwise: true)
    fillHot(arc.copy(strokingWithWidth: w, lineCap: .round, lineJoin: .round, miterLimit: 10),
            from: CGPoint(x: c.x - r, y: c.y + r), to: CGPoint(x: c.x + r, y: c.y - r))
    // ">_" piccolo al centro: il prompt del Terminale
    let chev = CGMutablePath()
    chev.move(to: CGPoint(x: cx - 78, y: c.y + 58)); chev.addLine(to: CGPoint(x: cx - 18, y: c.y + 8)); chev.addLine(to: CGPoint(x: cx - 78, y: c.y - 42))
    ctx.saveGState(); ctx.setShadow(offset: .zero, blur: 18, color: rgb(255,255,255,0.35))
    ctx.addPath(chev); ctx.setStrokeColor(rgb(245,245,247)); ctx.setLineWidth(30); ctx.setLineCap(.round); ctx.setLineJoin(.round); ctx.strokePath()
    ctx.restoreGState()
    whiteBar(CGRect(x: cx + 6, y: c.y - 58, width: 86, height: 28))

case "livelli":  // strati impilati (come i dischi di DBX), l'ultimo arriva all'orlo
    let w: CGFloat = 470, h: CGFloat = 92, gap: CGFloat = 30, cut: CGFloat = 60
    let x0 = cx - w/2
    for i in 0..<4 {
        let y = 262 + CGFloat(i) * (h + gap)
        let p = CGMutablePath()   // taglio in diagonale sul lato destro
        p.addRoundedRect(in: CGRect(x: x0, y: y, width: w - cut, height: h), cornerWidth: 26, cornerHeight: 26)
        p.move(to: CGPoint(x: x0 + w - cut - 30, y: y)); p.addLine(to: CGPoint(x: x0 + w - cut, y: y))
        p.addLine(to: CGPoint(x: x0 + w, y: y + h)); p.addLine(to: CGPoint(x: x0 + w - cut - 30, y: y + h)); p.closeSubpath()
        ctx.saveGState(); ctx.setAlpha(1 - CGFloat(3 - i) * 0.0); fillHot(p, from: CGPoint(x: x0, y: 262), to: CGPoint(x: x0 + w, y: 262 + 4*(h+gap))); ctx.restoreGState()
    }
    whiteBar(CGRect(x: x0, y: 262 + 4*(h+gap) - 4, width: w, height: 30))

default:         // "orlo": il bicchiere ridotto a forma geometrica, pieno fino al cursore bianco
    let topY: CGFloat = 700, botY: CGFloat = 270, topHalf: CGFloat = 230, botHalf: CGFloat = 165
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx - topHalf, y: topY))
    p.addLine(to: CGPoint(x: cx - botHalf, y: botY + 36))
    p.addQuadCurve(to: CGPoint(x: cx - botHalf + 36, y: botY), control: CGPoint(x: cx - botHalf + 3, y: botY))
    p.addLine(to: CGPoint(x: cx + botHalf - 36, y: botY))
    p.addQuadCurve(to: CGPoint(x: cx + botHalf, y: botY + 36), control: CGPoint(x: cx + botHalf - 3, y: botY))
    p.addLine(to: CGPoint(x: cx + topHalf, y: topY)); p.closeSubpath()
    fillHot(p, from: CGPoint(x: cx - topHalf, y: topY), to: CGPoint(x: cx + topHalf, y: botY))
    // taglio diagonale di luce (alla DBX)
    ctx.saveGState(); ctx.addPath(p); ctx.clip()
    let shard = CGMutablePath()
    shard.move(to: CGPoint(x: cx + 40, y: topY)); shard.addLine(to: CGPoint(x: cx + topHalf + 10, y: topY))
    shard.addLine(to: CGPoint(x: cx + topHalf + 10, y: 420)); shard.closeSubpath()
    ctx.addPath(shard); ctx.setFillColor(rgb(255,255,255,0.16)); ctx.fillPath()
    ctx.restoreGState()
    // pareti del bicchiere: linee bianche sottili che salgono appena sopra il liquido
    let rim = CGMutablePath()
    rim.move(to: CGPoint(x: cx - topHalf - 8, y: topY + 60)); rim.addLine(to: CGPoint(x: cx - botHalf - 6, y: botY + 30))
    rim.move(to: CGPoint(x: cx + topHalf + 8, y: topY + 60)); rim.addLine(to: CGPoint(x: cx + botHalf + 6, y: botY + 30))
    ctx.saveGState(); ctx.setShadow(offset: .zero, blur: 14, color: rgb(255,255,255,0.3))
    ctx.addPath(rim); ctx.setStrokeColor(rgb(245,245,247)); ctx.setLineWidth(22); ctx.setLineCap(.round); ctx.strokePath()
    ctx.restoreGState()
}

img.unlockFocus()
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
