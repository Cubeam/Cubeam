import CubeamCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(Updates.self) private var updates
    @Environment(Watch.self) private var watch
    @State private var advice: InstallWindow.Advice?
    @State private var asksToShare = false
    #if DEBUG
    @Environment(\.openSettings) private var openSettings
    #endif

    var body: some View {
        @Bindable var feedback = model.feedback
        CubeRoom()
        .background { IntroDoor().accessibilityHidden(true) }
        .ignoresSafeArea()
        .onPreferenceChange(CleanCommand.Key.self) { command in MainActor.assumeIsolated { model.cleaning = command } }
        .font(.ui(.body))
        .sheet(isPresented: $feedback.isShown) { FeedbackSheet().presentationBackground(.dialog) }
        .sheet(isPresented: Binding(get: { advice != nil }, set: { if !$0 { advice = nil } })) {
            if let advice { InstallNote(advice: advice) { self.advice = nil }.presentationBackground(.dialog) }
        }
        .sheet(isPresented: $asksToShare) { ShareSheet(.question) { asksToShare = false }.presentationBackground(.dialog) }
        .task { advice = InstallNote.due() }
        .task {
            // Somebody new looks round first, and is asked the next time.
            guard Sharing.isDue, !model.isNew else { return }
            try? await Task.sleep(for: .seconds(2))
            while !Task.isCancelled, updates.isShown || Intro.shared.isPlaying || model.feedback.isShown || advice != nil || model.working > 0 || !NSApp.isActive { try? await Task.sleep(for: .seconds(1)) }
            if !Task.isCancelled, Sharing.isDue { asksToShare = true }
        }
        .onChange(of: model.cubeStage) { model.leaveNote(); model.bringBar() }
        // The panel does not make this app step back, so it has to know of a tick at once.
        .task(id: model.pendingSize) {
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled { model.leaveNote() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in model.leaveNote() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refresh()
            watch.refresh()
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                if NSApp.isActive { model.lookAtRoom() }
            }
        }
        #if DEBUG
        .task {
            guard ProcessInfo.processInfo.environment["CUBEAM_SETTINGS"] != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            openSettings()
        }
        #endif
    }
}

/// Shows its own two letters, so it is found even by someone who cannot read the rest.
struct LanguageMenu: View {
    @Environment(AppModel.self) private var model
    @State private var hovering = false

    var body: some View {
        Menu {
            Picker(tr("Til"), selection: Binding(get: { model.language }, set: { model.speak($0) })) {
                ForEach(Language.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Text(model.language.rawValue.uppercased())
                .font(.ui(.small, .semibold))
                .foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(.primary.opacity(hovering ? 0.09 : 0.05), in: Capsule())
                .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering = $0 }
        .help(tr("Til"))
        .accessibilityLabel(tr("Til"))
        .accessibilityValue(model.language.name)
    }
}

/// For whoever gave the access and still sees the note.
struct AccessSteps: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            step("1.circle.fill", tr("Ruxsat berilgan bölsa, dasturni qayta işga tuşiriş lozim"))
            step("2.circle.fill", tr("Natija bölmasa, Cubeamʼni röyxatdan − bilan olib taşlab, + bilan qayta qöşing"))
            Button(tr("Sozlamani oçiş")) { AccessNote.openSettings() }.buttonStyle(QuietButtonStyle()).padding(.leading, 28)
        }
        .padding(18)
        .frame(width: 270, alignment: .leading)
    }
    private func step(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(.white, Palette.glaze).frame(width: 18)
            Text(text).font(.ui(.body)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct AccessNote: View {
    /// The person went to give the access. If it is still missing after that, macOS may hold a permission for an older signature,
    /// which the switch does not renew.
    static let asked = "access.asked"
    /// Cubeam works without the access too, so whoever cannot or will not give it is not reminded for ever. The disk map still offers it.
    static let hidden = "access.hidden"
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @State private var hovering = false
    @State private var isExplaining = false
    @AppStorage(Self.asked) private var hasAsked = false
    static func openSettings() {
        UserDefaults.standard.set(true, forKey: asked)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }
    var body: some View {
        Button {
            if hasAsked { isExplaining = true } else { Self.openSettings() }
        } label: {
            HStack(spacing: 10) {
                SettingTile(symbol: hasAsked ? "arrow.clockwise" : "key", isOn: false, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(hasAsked ? tr("Ruxsat aniqlanmadi") : tr("Töliq disk ruxsati yöq")).font(.ui(.note, .semibold))
                    Text(hasAsked ? tr("Hal qiliş yöli") : tr("Ruxsat beriş")).font(.ui(.note, .medium)).foregroundStyle(Palette.mark(scheme))
                }
                .lineLimit(1).minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            // In the smallest window the line above the button comes near, and in Russian it is long: the note stays below it.
            .padding(.horizontal, 10).padding(.vertical, 8)
            .padding(.trailing, 12)
            .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .help(hasAsked ? "" : tr("Tozalaş samarali bölişi uçun diskka töliq ruxsat kerak"))
        .popover(isPresented: $isExplaining, arrowEdge: .trailing) { AccessSteps() }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Button { UserDefaults.standard.set(true, forKey: Self.hidden) } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                    .frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(tr("Yopiş"))
            .accessibilityLabel(tr("Yopiş"))
        }
        // Whoever comes back from the settings sees it go, without a restart when macOS allows that.
        .task(id: hasAsked) { if hasAsked { await model.waitForAccess() } }
        .padding(.bottom, 8)
    }
}

/// Said once to somebody new, when the panel has come to the menu bar: what it is, and the switch that takes it away again.
struct BarNote: View {
    @Environment(AppModel.self) private var model
    @State private var isOn = BarStore().wanted
    @State private var hovering = false
    var body: some View {
        // The words have the whole width under the switch: two lines in each language, so the note is always as high.
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(tr("Menyu qatoridagi panel")).font(.ui(.note, .semibold)).lineLimit(1).minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                Toggle(tr("Menyu qatoridagi panel"), isOn: Binding(get: { isOn }, set: { isOn = $0; BarControl.set($0) })).labelsHidden().toggleStyle(.switch).controlSize(.mini).tint(Palette.glaze)
            }
            .frame(height: 16)
            .padding(.trailing, 18)
            Text(tr("Mac holatini körsatadi, oyna yopilsa ham qoladi")).font(.ui(.small)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(alignment: .topTrailing) {
            Button { model.closeBarNote() } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                    .frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(tr("Yopiş"))
            .accessibilityLabel(tr("Yopiş"))
        }
        // Once: whoever has had it on the screen does not find it there again at the next start.
        .onAppear { BarStore().isNews = false }
        .onReceive(DistributedNotificationCenter.default().publisher(for: BarControl.changed).receive(on: DispatchQueue.main)) { _ in isOn = BarStore().wanted }
        .padding(.bottom, 8)
    }
}
