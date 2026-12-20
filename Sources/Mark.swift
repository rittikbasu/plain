import AppKit

// Keep the asymmetric loop legible at menu bar size. A template
// image lets macOS choose the foreground color, including in selected menus.
func plainMark(_ label: String) -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
        let ring = NSBezierPath()
        ring.windingRule = .evenOdd
        func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }
        ring.move(to: p(7.7, 0.9))
        ring.curve(to: p(17.3, 10.5), controlPoint1: p(12.1, 0.9), controlPoint2: p(17.3, 6.4))
        ring.curve(to: p(6.3, 17.1), controlPoint1: p(17.3, 15), controlPoint2: p(10.7, 17.1))
        ring.curve(to: p(0.7, 11.6), controlPoint1: p(2.4, 17.1), controlPoint2: p(0.7, 15.1))
        ring.curve(to: p(7.7, 0.9), controlPoint1: p(0.7, 7.2), controlPoint2: p(3.9, 0.9))
        ring.close()
        ring.move(to: p(9, 5.1))
        ring.curve(to: p(13.1, 9.4), controlPoint1: p(11, 5.1), controlPoint2: p(13.1, 7.4))
        ring.curve(to: p(7.3, 12.7), controlPoint1: p(13.1, 11.8), controlPoint2: p(9.8, 12.7))
        ring.curve(to: p(5.2, 10.3), controlPoint1: p(5.6, 12.7), controlPoint2: p(5.1, 12))
        ring.curve(to: p(9, 5.1), controlPoint1: p(5.4, 8.1), controlPoint2: p(7, 5.1))
        ring.close()
        NSColor.black.setFill()
        ring.fill()
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = label
    return image
}
