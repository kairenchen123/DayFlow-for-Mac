import AppKit

func paint(_ size: Int, _ name: String) throws {
  let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  let ctx = NSGraphicsContext(bitmapImageRep: rep)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = ctx
  let scale = CGFloat(size) / 1024
  ctx.cgContext.scaleBy(x: scale, y: scale)
  let base = NSBezierPath(
    roundedRect: NSRect(x: 82, y: 82, width: 860, height: 860), xRadius: 198, yRadius: 198)
  ctx.saveGraphicsState()
  ctx.cgContext.setShadow(
    offset: CGSize(width: 0, height: -12), blur: 25,
    color: NSColor.black.withAlphaComponent(0.22).cgColor)
  NSColor.white.setFill()
  base.fill()
  ctx.restoreGraphicsState()
  base.addClip()
  NSGradient(starting: NSColor(calibratedWhite: 0.90, alpha: 1), ending: .white)!.draw(
    in: base, angle: 90)
  NSGradient(
    starting: NSColor(srgbRed: 0.98, green: 0.16, blue: 0.26, alpha: 1),
    ending: NSColor(srgbRed: 1, green: 0.47, blue: 0.34, alpha: 1))!.draw(
      in: NSRect(x: 80, y: 726, width: 866, height: 222), angle: 90)
  NSColor.white.setFill()
  for x in [300, 630] {
    NSBezierPath(roundedRect: NSRect(x: x, y: 792, width: 94, height: 36), xRadius: 18, yRadius: 18)
      .fill()
  }
  let navy = NSColor(srgbRed: 0.11, green: 0.15, blue: 0.23, alpha: 1)
  let outline = NSBezierPath(
    roundedRect: NSRect(x: 319, y: 227, width: 386, height: 407), xRadius: 89, yRadius: 89)
  outline.lineWidth = 66
  navy.setStroke()
  outline.stroke()
  let line = NSBezierPath()
  line.move(to: NSPoint(x: 322, y: 430))
  line.line(to: NSPoint(x: 700, y: 430))
  line.lineWidth = 60
  line.stroke()
  NSColor.white.setFill()
  NSBezierPath(ovalIn: NSRect(x: 580, y: 110, width: 240, height: 240)).fill()
  NSColor(srgbRed: 0.99, green: 0.23, blue: 0.28, alpha: 1).setFill()
  NSBezierPath(ovalIn: NSRect(x: 610, y: 140, width: 180, height: 180)).fill()
  NSGraphicsContext.restoreGraphicsState()
  let path = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(name + ".png")
  try rep.representation(using: .png, properties: [:])!.write(to: path)
}
for n in [16, 32, 128, 256, 512] {
  try paint(n, "icon_\(n)x\(n)")
  try paint(n * 2, "icon_\(n)x\(n)@2x")
}
func uint32(_ n: Int) -> Data {
  var x = UInt32(n).bigEndian
  return withUnsafeBytes(of: &x) { Data($0) }
}
var chunks = Data()
for (code, name) in [
  ("icp4", "16x16"), ("icp5", "32x32"), ("ic11", "16x16@2x"), ("ic12", "32x32@2x"),
  ("ic07", "128x128"), ("ic13", "128x128@2x"), ("ic08", "256x256"), ("ic14", "256x256@2x"),
  ("ic09", "512x512"), ("ic10", "512x512@2x"),
] {
  let bytes = try Data(
    contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/icon_" + name + ".png"))
  chunks.append(Data(code.utf8))
  chunks.append(uint32(bytes.count + 8))
  chunks.append(bytes)
}
try (Data("icns".utf8) + uint32(chunks.count + 8) + chunks).write(
  to: URL(fileURLWithPath: CommandLine.arguments[2]))
