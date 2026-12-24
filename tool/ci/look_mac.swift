// The hand of look_mac.sh (A408): presses the gold button in a window of
// the app whose pid it's given, as you would, on GitHub's Mac alone.
//
//   hand press <pid>
//
// It exits 1 when the app has no window, or its window no gold.
import Cocoa

guard CommandLine.arguments.count == 3, CommandLine.arguments[1] == "press",
  let pid = Int(CommandLine.arguments[2])
else {
  print("usage: hand press <pid>")
  exit(2)
}

// The app's window on the screen, its biggest.
let listed =
  CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
  as? [[String: Any]] ?? []
let windows = listed.compactMap { each -> (id: CGWindowID, bounds: CGRect)? in
  guard each[kCGWindowOwnerPID as String] as? Int == pid,
    let id = each[kCGWindowNumber as String] as? CGWindowID,
    let bounds = each[kCGWindowBounds as String] as? NSDictionary,
    let rect = CGRect(dictionaryRepresentation: bounds)
  else { return nil }
  return (id, rect)
}
guard let window = windows.max(by: { $0.bounds.width < $1.bounds.width }) else {
  print("no window of \(pid)")
  exit(1)
}

// Its picture, and the middle of its button: the widest row of the button's
// amber, #F7A400 (docs/features/brand.md), and the rows of it around that
// one, whatever else in the window is as gold.
let picture = NSTemporaryDirectory() + "look-mac-window.png"
let shot = Process()
shot.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
shot.arguments = ["-x", "-o", "-l", "\(window.id)", picture]
try shot.run()
shot.waitUntilExit()
guard let data = NSData(contentsOfFile: picture), let image = NSBitmapImageRep(data: data as Data)
else {
  print("no picture of the window")
  exit(1)
}
func gold(_ x: Int, _ y: Int) -> Bool {
  guard let ink = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
  let off = [ink.redComponent - 0.969, ink.greenComponent - 0.643, ink.blueComponent]
  return off.allSatisfy { abs($0) < 0.12 }
}
var widest = (from: 0, to: 0, y: 0)
for y in stride(from: 0, to: image.pixelsHigh, by: 2) {
  var from: Int?
  for x in 0...image.pixelsWide {
    if x < image.pixelsWide, gold(x, y) {
      from = from ?? x
    } else if let start = from {
      if x - start > widest.to - widest.from { widest = (start, x, y) }
      from = nil
    }
  }
}
guard widest.to - widest.from > 40 else {
  print("no gold button in the window")
  exit(1)
}
let side = widest.from + 6
var top = widest.y, foot = widest.y
while top > 0, gold(side, top - 1) { top -= 1 }
while foot < image.pixelsHigh - 1, gold(side, foot + 1) { foot += 1 }
let scale = CGFloat(image.pixelsWide) / window.bounds.width
let point = CGPoint(
  x: window.bounds.minX + CGFloat(widest.from + widest.to) / 2 / scale,
  y: window.bounds.minY + CGFloat(top + foot) / 2 / scale)

for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
  CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?
    .post(tap: .cghidEventTap)
  usleep(200_000)
}
print("pressed at \(point)")
