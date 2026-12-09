//
//  PanelChrome.swift
//  The floating history panel (anchored under the menu-bar icon) and the glass backdrop shared with the Settings window.
//

import AppKit

/// Borderless panel that takes keyboard focus without activating the app, so the previously
/// active app stays frontmost (important for pasting straight into it).
final class ClipPanel: NSPanel {
    var onResign: (() -> Void)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 360, height: 520),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        // The window shadow follows the rectangular frame and shows as a dark outline around the rounded glass.
        hasShadow = false
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Clicking elsewhere, switching app or pressing Esc closes the panel.
    override func resignKey() {
        super.resignKey()
        onResign?()
    }

    override func cancelOperation(_ sender: Any?) { onResign?() }

    /// Places the panel just below `anchor` (the menu-bar icon, in screen coordinates), kept on screen.
    /// Without an anchor it falls back to the top-right of the screen holding the mouse.
    func place(below anchor: NSRect?) {
        let probe = anchor.map { NSPoint(x: $0.midX, y: $0.midY) } ?? NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(probe, $0.frame, false) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let midX = anchor?.midX ?? (area.maxX - frame.width / 2 - 12)
        var x = midX - frame.width / 2
        x = min(max(x, area.minX + 8), area.maxX - frame.width - 8)
        let y = area.maxY - frame.height - 6
        setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
    }
}

enum PanelChrome {
    /// A container holding a glass backdrop (whose opacity the user controls) with `content` on top.
    /// Returns the container and the backdrop view.
    static func make(content: NSView, cornerRadius: CGFloat) -> (root: NSView, backdrop: NSView) {
        let root = NSView()
        root.wantsLayer = true
        if cornerRadius > 0 {
            root.layer?.cornerRadius = cornerRadius
            root.layer?.cornerCurve = .continuous
            root.layer?.masksToBounds = true
        }

        let backdrop = makeBackdrop(cornerRadius: cornerRadius)
        backdrop.frame = root.bounds
        backdrop.autoresizingMask = [.width, .height]
        root.addSubview(backdrop)

        content.frame = root.bounds
        content.autoresizingMask = [.width, .height]
        root.addSubview(content)
        return (root, backdrop)
    }

    private static func makeBackdrop(cornerRadius: CGFloat) -> NSView {
        if #available(macOS 26, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            return glass
        }
        let vfx = NSVisualEffectView()
        vfx.material = .hudWindow
        vfx.blendingMode = .behindWindow
        vfx.state = .active
        vfx.wantsLayer = true
        vfx.layer?.cornerRadius = cornerRadius
        vfx.layer?.cornerCurve = .continuous
        vfx.layer?.masksToBounds = cornerRadius > 0
        return vfx
    }
}
