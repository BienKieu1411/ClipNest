//
//  MenuBarIcon.swift
//  Menu-bar glyph drawn in code to match the app icon: clipboard + sparkle. Template, so it adapts to light/dark.
//

import AppKit

enum MenuBarIcon {
    static func image(paused: Bool) -> NSImage {
        let img = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()

            // Board
            let board = NSBezierPath(roundedRect: NSRect(x: 2.5, y: 1.5, width: 11, height: 13.5), xRadius: 2.6, yRadius: 2.6)
            board.lineWidth = 1.5
            board.stroke()

            // Clip
            NSBezierPath(roundedRect: NSRect(x: 5.2, y: 13.2, width: 5.6, height: 3.4), xRadius: 1.3, yRadius: 1.3).fill()

            if paused {
                // two pause bars inside the board
                NSBezierPath(roundedRect: NSRect(x: 5.4, y: 5, width: 1.9, height: 6), xRadius: 0.6, yRadius: 0.6).fill()
                NSBezierPath(roundedRect: NSRect(x: 8.7, y: 5, width: 1.9, height: 6), xRadius: 0.6, yRadius: 0.6).fill()
            } else {
                for y in [10.0, 7.2, 4.4] {
                    let w: CGFloat = y == 4.4 ? 3.6 : 6.4
                    NSBezierPath(roundedRect: NSRect(x: 5, y: y - 0.7, width: w, height: 1.4), xRadius: 0.7, yRadius: 0.7).fill()
                }
            }

            // Sparkle (four-point star)
            let c = NSPoint(x: 16.2, y: 13.2), r: CGFloat = 3.2, k: CGFloat = 0.9
            let star = NSBezierPath()
            star.move(to: NSPoint(x: c.x, y: c.y + r))
            star.curve(to: NSPoint(x: c.x + r, y: c.y), controlPoint1: NSPoint(x: c.x + k * 0.2, y: c.y + k), controlPoint2: NSPoint(x: c.x + k, y: c.y + k * 0.2))
            star.curve(to: NSPoint(x: c.x, y: c.y - r), controlPoint1: NSPoint(x: c.x + k, y: c.y - k * 0.2), controlPoint2: NSPoint(x: c.x + k * 0.2, y: c.y - k))
            star.curve(to: NSPoint(x: c.x - r, y: c.y), controlPoint1: NSPoint(x: c.x - k * 0.2, y: c.y - k), controlPoint2: NSPoint(x: c.x - k, y: c.y - k * 0.2))
            star.curve(to: NSPoint(x: c.x, y: c.y + r), controlPoint1: NSPoint(x: c.x - k, y: c.y + k * 0.2), controlPoint2: NSPoint(x: c.x - k * 0.2, y: c.y + k))
            star.fill()
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = AppInfo.name
        return img
    }
}
