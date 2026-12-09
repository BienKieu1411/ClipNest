//
//  Glass.swift
//  Liquid Glass on macOS 26+, with a material fallback on older systems.
//

import SwiftUI

extension View {
    /// A glass card. `tint` colours the glass; `interactive` adds the press/hover response.
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 8, tint: Color? = nil, interactive: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26, *) {
            let glass = Glass.regular
            self.glassEffect(interactive ? glass.tint(tint).interactive() : glass.tint(tint), in: shape)
        } else {
            self.background(shape.fill(tint?.opacity(0.18) ?? Color.clear))
                .background(.ultraThinMaterial, in: shape)
        }
    }

    /// Small borderless icon buttons: glass on macOS 26+, plain before.
    @ViewBuilder
    func glassIconButton() -> some View {
        if #available(macOS 26, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.plain)
        }
    }
}

/// Groups nearby glass shapes so they blend; a plain container before macOS 26.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}
