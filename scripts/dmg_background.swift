// Rysuje tło okna instalacyjnego DMG.  Użycie: dmg_background <plik.png> <skala 1|2>
import AppKit

let out = CommandLine.arguments[1]
let scale = CGFloat(Double(CommandLine.arguments[2]) ?? 1)
let W: CGFloat = 600, H: CGFloat = 400
let iconY: CGFloat = 185            // środek ikon (od góry okna) — jak w dmg_settings.py

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * scale), pixelsHigh: Int(H * scale),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: W, height: H)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Tło: grafitowy gradient — podpisy ikon (czarne w trybie jasnym, białe w ciemnym) są czytelne w obu
NSGradient(starting: NSColor(calibratedRed: 0.60, green: 0.60, blue: 0.63, alpha: 1),
           ending: NSColor(calibratedRed: 0.50, green: 0.50, blue: 0.53, alpha: 1))!
    .draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -90)

func text(_ s: String, size: CGFloat, weight: NSFont.Weight, y: CGFloat, alpha: CGFloat = 1) {
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(calibratedWhite: 0, alpha: 0.25)
    shadow.shadowOffset = NSSize(width: 0, height: -1)
    shadow.shadowBlurRadius = 2
    let str = NSAttributedString(string: s, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: NSColor(calibratedWhite: 1, alpha: alpha),
        .shadow: shadow,
    ])
    let sz = str.size()
    str.draw(at: NSPoint(x: (W - sz.width) / 2, y: y))
}

text("Przeciągnij Pobieracz do folderu Aplikacje", size: 19, weight: .semibold, y: H - 62)

// Strzałka między ikonami
let ay = H - iconY
let arrow = NSBezierPath()
arrow.lineWidth = 7
arrow.lineCapStyle = .round
arrow.lineJoinStyle = .round
arrow.move(to: NSPoint(x: 240, y: ay))
arrow.line(to: NSPoint(x: 358, y: ay))
arrow.move(to: NSPoint(x: 336, y: ay + 22))
arrow.line(to: NSPoint(x: 360, y: ay))
arrow.line(to: NSPoint(x: 336, y: ay - 22))
NSColor(calibratedWhite: 1, alpha: 0.95).setStroke()
arrow.stroke()

text("Pierwsze otwarcie: jeśli macOS zablokuje aplikację, wejdź w", size: 12, weight: .regular, y: 78, alpha: 0.92)
text("Ustawienia systemowe → Prywatność i ochrona → „Otwórz mimo to”", size: 12, weight: .medium, y: 61, alpha: 0.92)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
