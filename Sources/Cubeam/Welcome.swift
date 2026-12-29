import CubeamCore
import SwiftUI

/// The first thing a new person sees: what Cubeam does, what it never does, and one button. Shown until it is answered once.
struct WelcomeView: View {
    /// Set by `LanguageChoice` where the app has never been opened before.
    nonisolated static let due = "welcome.due"
    @Environment(AppModel.self) private var app
    @AppStorage(AccessNote.asked) private var hasAsked = false
    /// The question itself is forgotten as soon as the access is there.
    @State private var wasMissing = false
    @State private var showsBar = BarStore().wanted

    var body: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: 0) {
                LanguagePicker()
                Spacer(minLength: 16)
                Headline(text: tr("Diskni keraksiz\nfayllardan tozalaş"), size: min(46, geo.size.width * 0.041))
                VStack(alignment: .leading, spacing: 20) {
                    promise("magnifyingglass", tr("Keraksiz fayllar aniqlanadi"), tr("Vaqtinça va bir xil fayllar, ilova qoldiqlari"))
                    promise("trash", tr("Vaqtinça fayllar butunlay öçiriladi"), tr("Qolgan fayllar Savatga köçiriladi"))
                    promise("lock", tr("Fayllar mazmuni heç qayerga yuborilmaydi"), tr("AI ulansa, unga nom, hajm va sanalar boradi"))
                    // It is there from the first start and stays when the window is closed, so nobody should have to find that out alone.
                    HStack(spacing: 12) {
                        promise("menubar.rectangle", tr("Menyu qatoridagi panel"), tr("Mac holatini körsatadi, oyna yopilsa ham qoladi"), isOn: showsBar)
                        Toggle(tr("Menyu qatoridagi panel"), isOn: Binding(get: { showsBar }, set: { showsBar = $0; BarControl.set($0) })).labelsHidden().toggleStyle(.switch).tint(Palette.glaze)
                    }
                    access
                }
                .padding(.top, 28)
                ButtonRow {
                    Button(tr("Keyinroq")) { app.leaveWelcome() }.buttonStyle(CubeButtonStyle(isQuiet: true)).keyboardShortcut(.cancelAction)
                    Button(tr("Tekşiriş")) { app.leaveWelcome(looking: true) }.buttonStyle(CubeButtonStyle()).keyboardShortcut(.defaultAction)
                }
                .padding(.top, 32)
                Spacer(minLength: 16)
            }
            .frame(width: max(400, geo.size.width * 0.41), alignment: .leading)
            .padding(.leading, geo.size.width * 0.06)
            .padding(.top, 54)
            .padding(.bottom, 40)
            .frame(maxHeight: .infinity, alignment: .leading)
        }
        .foregroundStyle(CubeInk.strong)
        .environment(\.isByTheCube, true)
        // Whoever comes back from the settings sees the tick, where macOS allows that without a restart.
        .task(id: hasAsked) { if hasAsked { await app.waitForAccess() } }
        .onChange(of: app.asksForAccess, initial: true) { _, isMissing in if isMissing { wasMissing = true } }
    }

    /// Nobody is asked for what cannot be known or is already there.
    @ViewBuilder private var access: some View {
        if app.asksForAccess {
            HStack(spacing: 12) {
                promise("key", tr("Töliq disk ruxsati"), tr("Töliq tekşiriş uçun kerak"), isOn: false)
                Button(tr("Ruxsat beriş")) { AccessNote.openSettings() }.buttonStyle(CubeSideStyle())
            }
        } else if app.fullAccess, wasMissing {
            promise("key", tr("Töliq disk ruxsati"), tr("Berilgan"))
        }
    }

    private func promise(_ symbol: String, _ title: String, _ text: String = "", isOn: Bool = true) -> some View {
        HStack(spacing: 14) {
            SettingTile(symbol: symbol, isOn: isOn, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.ui(.lead, .semibold))
                if !text.isEmpty { Text(text).font(.ui(.body)).foregroundStyle(.soft) }
            }
            .lineLimit(1).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}

/// All three names at once, each in its own language: here nobody may be made to look for them.
private struct LanguagePicker: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Capsules(items: Language.allCases, chosen: app.language, title: \.name) { app.speak($0) }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(tr("Til"))
    }
}
