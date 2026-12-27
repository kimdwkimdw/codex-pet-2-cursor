// Render the Finder icon using the very same waving Elsa as the app.
import AppKit

let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
                              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                              colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: canvas)!
let ctx = NSGraphicsContext.current!.cgContext
let tile = NSBezierPath(roundedRect: CGRect(x: 94, y: 94, width: 836, height: 836),
                        xRadius: 191, yRadius: 191)
let night = NSColor(srgbRed: 0.15, green: 0.16, blue: 0.46, alpha: 1)
let dusk = NSColor(srgbRed: 0.59, green: 0.55, blue: 0.98, alpha: 1)
NSGradient(starting: dusk, ending: night)!.draw(in: tile, angle: 90)
NSColor.white.withAlphaComponent(0.22).setStroke()
tile.lineWidth = 5
tile.stroke()
let sheet = CGImageSourceCreateWithURL(URL(fileURLWithPath: "Assets/elsa.webp") as CFURL, nil)!
let wave = CGImageSourceCreateImageAtIndex(sheet, 0, nil)!.cropping(to:
    CGRect(x: 192 * 2, y: 208 * 3, width: 192, height: 208))!
ctx.interpolationQuality = .none
ctx.setShadow(offset: CGSize(width: 0, height: -9), blur: 18, color: night.cgColor)
ctx.draw(wave, in: CGRect(x: 176, y: 148, width: 672, height: 728))

let star = NSColor(srgbRed: 1, green: 0.84, blue: 0.53, alpha: 1)
star.setFill()
for (x, y, size) in [(270, 729, 16), (199, 668, 8), (809, 631, 12)] {
    NSRect(x: x - size / 2, y: y - size * 3, width: size, height: size * 6).fill()
    NSRect(x: x - size * 2, y: y - size / 2, width: size * 4, height: size).fill()
    NSRect(x: x - size, y: y - size, width: size * 2, height: size * 2).fill()
}
let arrow = NSBezierPath()
arrow.move(to: CGPoint(x: 627, y: 452))
for (x, y) in [(657, 203), (716, 268), (775, 162), (837, 196), (778, 302), (865, 318)] {
    arrow.line(to: CGPoint(x: x, y: y))
}
arrow.close()
arrow.lineJoinStyle = .round
arrow.lineWidth = 44
NSColor.white.setStroke()
arrow.stroke()
arrow.lineWidth = 12
night.setStroke()
night.setFill()
arrow.fill()
arrow.stroke()
let url = URL(fileURLWithPath: ".build/Icon.png")
try canvas.representation(using: .png, properties: [:])!.write(to: url)
