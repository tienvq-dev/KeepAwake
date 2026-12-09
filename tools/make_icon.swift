import AppKit

// Vẽ icon KeepAwake: ly cà phê trắng + tia sét trên nền tím indigo.
// Chạy: swiftc make_icon.swift -o make_icon && ./make_icon <thư mục .iconset>
func c(_ r: Int, _ g: Int, _ b: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: a)
}

func render(_ px: Int) -> Data {
    let s = CGFloat(px)
    func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x * s, y: y * s) }
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let body = NSRect(x: s * 0.098, y: s * 0.098, width: s * 0.804, height: s * 0.804)
    let squircle = NSBezierPath(roundedRect: body, xRadius: s * 0.18, yRadius: s * 0.18)

    // bóng đổ của icon
    NSGraphicsContext.saveGraphicsState()
    let sh = NSShadow()
    sh.shadowColor = NSColor.black.withAlphaComponent(0.3)
    sh.shadowBlurRadius = s * 0.025
    sh.shadowOffset = NSSize(width: 0, height: -s * 0.012)
    sh.set()
    c(60, 40, 200).setFill(); squircle.fill()
    NSGraphicsContext.restoreGraphicsState()

    // nền tím indigo
    NSGradient(colors: [c(150, 118, 255), c(88, 62, 235), c(52, 36, 180)],
               atLocations: [0, 0.5, 1], colorSpace: .deviceRGB)!.draw(in: squircle, angle: -90)

    NSGraphicsContext.saveGraphicsState()
    squircle.addClip()
    // quầng sáng sau ly
    NSGradient(colors: [c(255, 255, 255, 0.28), c(255, 255, 255, 0)])!
        .draw(fromCenter: P(0.5, 0.52), radius: 0, toCenter: P(0.5, 0.52), radius: s * 0.38, options: [])

    // khói
    c(255, 255, 255, 0.92).setStroke()
    for (x, top) in [(0.405, 0.71), (0.485, 0.77), (0.565, 0.71)] as [(CGFloat, CGFloat)] {
        let steam = NSBezierPath()
        steam.move(to: P(x, 0.60))
        steam.curve(to: P(x, top), controlPoint1: P(x + 0.04, 0.60 + (top - 0.60) * 0.35),
                    controlPoint2: P(x - 0.04, 0.60 + (top - 0.60) * 0.70))
        steam.lineWidth = s * 0.024
        steam.lineCapStyle = .round
        steam.stroke()
    }

    // đổ bóng dưới ly
    NSGraphicsContext.saveGraphicsState()
    let cs = NSShadow()
    cs.shadowColor = NSColor.black.withAlphaComponent(0.28)
    cs.shadowBlurRadius = s * 0.025
    cs.shadowOffset = NSSize(width: 0, height: -s * 0.012)
    cs.set()

    // quai ly
    let handle = NSBezierPath()
    handle.appendArc(withCenter: P(0.655, 0.435), radius: s * 0.06, startAngle: -85, endAngle: 85)
    handle.lineWidth = s * 0.034
    handle.lineCapStyle = .round
    c(255, 255, 255).setStroke(); handle.stroke()

    // thân ly
    let cup = NSBezierPath()
    cup.move(to: P(0.31, 0.57))
    cup.line(to: P(0.65, 0.57))
    cup.line(to: P(0.65, 0.40))
    cup.curve(to: P(0.56, 0.285), controlPoint1: P(0.65, 0.32), controlPoint2: P(0.62, 0.285))
    cup.line(to: P(0.40, 0.285))
    cup.curve(to: P(0.31, 0.40), controlPoint1: P(0.34, 0.285), controlPoint2: P(0.31, 0.32))
    cup.close()
    c(255, 255, 255).setFill(); cup.fill()

    // đĩa lót
    let saucer = NSBezierPath(roundedRect: NSRect(x: s * 0.24, y: s * 0.245, width: s * 0.48, height: s * 0.04),
                              xRadius: s * 0.02, yRadius: s * 0.02)
    c(236, 232, 255).setFill(); saucer.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(colors: [c(255, 255, 255), c(228, 222, 255)])!.draw(in: cup, angle: -90)

    // tia sét trên ly
    let bolt = NSBezierPath()
    bolt.move(to: P(0.505, 0.535))
    bolt.line(to: P(0.425, 0.405))
    bolt.line(to: P(0.472, 0.405))
    bolt.line(to: P(0.452, 0.315))
    bolt.line(to: P(0.540, 0.455))
    bolt.line(to: P(0.490, 0.455))
    bolt.close()
    bolt.lineJoinStyle = .round
    NSGradient(colors: [c(255, 170, 40), c(255, 100, 60)])!.draw(in: bolt, angle: -90)

    NSGraphicsContext.restoreGraphicsState()   // hết clip

    // viền sáng mỏng
    let rim = NSBezierPath(roundedRect: body.insetBy(dx: s * 0.002, dy: s * 0.002), xRadius: s * 0.18, yRadius: s * 0.18)
    rim.lineWidth = s * 0.004
    NSColor.white.withAlphaComponent(0.25).setStroke(); rim.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! render(base).write(to: URL(fileURLWithPath: "\(out)/icon_\(base)x\(base).png"))
    try! render(base * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(base)x\(base)@2x.png"))
}
