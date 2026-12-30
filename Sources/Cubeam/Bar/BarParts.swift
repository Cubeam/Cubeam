import AppKit
import CubeamCore
import SwiftUI

enum BarFrame {
    static let corner: CGFloat = 20
}

/// Colours that lie upon the ground of the panel, which is that of the main window.
struct BarInk: ShapeStyle {
    let light: Color, dark: Color
    func resolve(in e: EnvironmentValues) -> Color { e.colorScheme == .dark ? dark : light }
    static let cell = BarInk(light: .white.opacity(0.5), dark: Color(hex: 0x96afeb, 0.13))
    static let lit = BarInk(light: .white.opacity(0.85), dark: Color(hex: 0x96afeb, 0.26))
    static let track = BarInk(light: Color(hex: 0x1c4fd6, 0.14), dark: Color(hex: 0x96afeb, 0.15))
    static let bar = BarInk(light: Color(hex: 0x2563eb), dark: Color(hex: 0x8db6ff))
    static let bad = BarInk(light: Color(hex: 0x9a4100), dark: Color(hex: 0xffb163))
    static let button = BarInk(light: Color(hex: 0x1c4fd6), dark: Color(hex: 0xf2f6ff))
    static let onButton = BarInk(light: .white, dark: Color(hex: 0x0c2260))
    /// Where the Mac stood still, in light and dark the same.
    static let freeze = Color(hex: 0xf58c14)
}
extension Color {
    init(hex: UInt32, _ opacity: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: opacity)
    }
}

struct ProgramIcon: View {
    let program: Program
    var size: CGFloat = 26
    var body: some View {
        let source = program.picture
        let plate = ProgramPlate(symbol: source.symbol, isSystem: program.isSystem, size: size)
        if source.bundles.isEmpty, source.ids.isEmpty { plate } else { AppPicture(source: source, size: size) { plate } }
    }
}
/// Stands for a program without a picture of its own.
struct ProgramPlate: View {
    let symbol: String, isSystem: Bool, size: CGFloat
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .medium)).foregroundStyle(.white)
            .frame(width: size * 0.84, height: size * 0.84)
            .background(Color(hex: isSystem ? 0x8a94a8 : 0x3d4657), in: RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A place the arrow keys can go to. Return does there what a press would do.
private struct Place: ViewModifier {
    let id: String, corner: CGFloat, gap: CGFloat, run: (@MainActor () -> Void)?
    @Environment(BarModel.self) private var model
    func body(content: Content) -> some View {
        content
            .overlay {
                if model.cursor == id { RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(CubeInk.mark, lineWidth: 2.5).padding(-gap).allowsHitTesting(false) }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("panel")) } action: { model.places[id] = run == nil ? nil : $0 }
            .onChange(of: run == nil) { _, isOff in if isOff { model.places[id] = nil } }
            .onDisappear { model.places[id] = nil }
            .onChange(of: model.pressed) { if model.cursor == id { run?() } }
            // By it `Spoken` finds the words of the place the arrow keys have come to.
            .accessibilityIdentifier(id)
            .id(id)
    }
}
extension View {
    func place(_ id: String, corner: CGFloat = 10, gap: CGFloat = 3, run: (@MainActor () -> Void)?) -> some View { modifier(Place(id: id, corner: corner, gap: gap, run: run)) }

    /// Like `onHover`, but it also hears the pointer when it was already there before the view was.
    func pointed(_ here: Binding<Bool>) -> some View { pointed { if here.wrappedValue != ($0 != nil) { here.wrappedValue = $0 != nil } } }
    /// Says where in the view the pointer is, and nil when it has left.
    func pointed(_ move: @escaping (CGPoint?) -> Void) -> some View {
        onContinuousHover { if case .active(let at) = $0 { move(at) } else { move(nil) } }
        #if DEBUG
            .modifier(PointedByHand(move: move))
        #endif
    }
}

/// The button of the panel, and the softer one beside it.
struct BarDeedStyle: ButtonStyle {
    var isSoft = false
    /// Three of them stand side by side in the small window.
    var isNarrow = false
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(fitting: 15.5, .semibold))
            .foregroundStyle(isSoft ? AnyShapeStyle(CubeInk.strong) : AnyShapeStyle(BarInk.onButton))
            .lineLimit(1).minimumScaleFactor(0.75)
            .padding(.horizontal, isNarrow && isSoft ? 18 : 24)
            .frame(minWidth: isSoft ? 0 : isNarrow ? 124 : 150).frame(height: 42)
            .background(isSoft ? AnyShapeStyle(hovering ? BarInk.lit : BarInk.cell) : AnyShapeStyle(BarInk.button), in: Capsule())
            .overlay { if !isSoft, hovering { Capsule().fill(.white.opacity(0.10)) } }
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
            .pointed($hovering)
            .contentShape(Capsule())
    }
}

/// A small button for windows outside the panel.
struct SmallButton: View {
    let title: String
    var isStrong = false
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.ui(.note, .medium))
                .foregroundStyle(isStrong ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .padding(.horizontal, 11)
                .frame(height: 28)
                .background(isStrong ? AnyShapeStyle(Palette.glaze.opacity(hovering ? 0.86 : 1)) : AnyShapeStyle(.primary.opacity(hovering ? 0.13 : 0.07)), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .pointed($hovering)
    }
}
