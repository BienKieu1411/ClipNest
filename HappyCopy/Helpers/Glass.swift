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
            // Tint is only a hint of colour; a strong tint turns glass into a flat coloured slab.
            let glass = Glass.regular.tint(tint?.opacity(0.14))
            self.glassEffect(interactive ? glass.interactive() : glass, in: shape)
        } else {
            self.background(shape.fill(tint?.opacity(0.10) ?? Color.clear))
                .background(.ultraThinMaterial, in: shape)
        }
    }

    /// Round glass icon button chrome (28 pt).
    func glassCircle(size: CGFloat = 28) -> some View {
        self.frame(width: size, height: size)
            .contentShape(Circle())
            .glassCard(cornerRadius: size / 2, interactive: true)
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


/// Capsule action button: glass with a light accent hint.
struct GlassActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .lineLimit(1)
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .glassCard(cornerRadius: 18, tint: .accentColor, interactive: true)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
