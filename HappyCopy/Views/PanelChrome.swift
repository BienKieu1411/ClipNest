//
//  PanelChrome.swift
//  The floating, centred history panel and the glass backdrop shared with the Settings window.
//

import AppKit

/// Borderless panel that takes keyboard focus without activating the app, so the previously
/// active app stays frontmost (important for pasting straight into it).
final class ClipPanel: NSPanel {
    var onResign: (() -> Void)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: 580),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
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

    /// Centres the panel on the screen that holds the mouse, slightly above the middle.
    func centerOnActiveScreen() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let x = area.midX - frame.width / 2
        let y = area.minY + area.height * 0.56 - frame.height / 2
        setFrameOrigin(NSPoint(x: x.rounded(), y: max(area.minY + 8, y).rounded()))
    }
}

enum PanelChrome {
    /// A container holding a glass backdrop (whose opacity the user controls) with `content` on top.
    /// Returns the container and the backdrop view.
    static func make(content: NSView, cornerRadius: CGFloat) -> (root: NSView, backdrop: NSView) {
        let root = NSView()
        root.wantsLayer = true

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
