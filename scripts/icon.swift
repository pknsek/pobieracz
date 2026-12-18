import AppKit
let size: CGFloat = 1024
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
let path = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGradient(starting: NSColor(red: 1.0, green: 0.36, blue: 0.27, alpha: 1),
           ending: NSColor(red: 0.84, green: 0.11, blue: 0.22, alpha: 1))!.draw(in: path, angle: -90)
if let sym = NSImage(systemSymbolName: "arrow.down", accessibilityDescription: nil)?
    .withSymbolConfiguration(.init(pointSize: 460, weight: .bold)) {
    let white = NSImage(size: sym.size, flipped: false) { r in
        sym.draw(in: r)
        NSColor.white.set()
        r.fill(using: .sourceAtop)
        return true
    }
    let s = white.size
    white.draw(in: NSRect(x: (size - s.width) / 2, y: (size - s.height) / 2, width: s.width, height: s.height))
}
img.unlockFocus()
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
