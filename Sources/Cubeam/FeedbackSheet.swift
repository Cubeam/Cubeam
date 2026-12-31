import AppKit
import CubeamCore
import SwiftUI

/// Where the feedback goes and what is written so far. The draft outlives the window, so closing it by mistake loses nothing.
@MainActor @Observable
final class FeedbackModel {
    /// `sent` holds the way to an answer.
    enum Stage: Equatable { case writing, sending, sent(URL?) }

    var isShown = false
    var kind = Feedback.Kind.bug
    var text = ""
    var hasFacts = true
    /// Off until the person adds it: it tells what was done on their Mac.
    var hasJournal = false
    /// Exactly what goes when it is added. nil while there is nothing to tell.
    private(set) var journal: JournalText?
    var showsJournal = false
    var pictures: [FeedbackPicture] = []
    var pictureTrouble: PictureTrouble?
    /// How much of the pictures has gone, 0 to 1. Nil while the words are on their way.
    private(set) var progress: Double?
    private(set) var facts: [String] = []
    private(set) var stage = Stage.writing
    private(set) var trouble: Feedback.Trouble?
    /// Cubeam's window as it was before this one came over it: macOS greys whatever lies under a sheet. Only here, and gone with the window unless its button is pressed.
    var before: CGImage?
    /// The picture made of it.
    var ownWindow: FeedbackPicture.ID?
    @ObservationIgnored private var isOpening = false
    @ObservationIgnored private var task: Task<Void, Never>?

    /// The bot's address in Info.plist. Empty until there is one, and then nothing about feedback is shown.
    static let address: URL? = {
        #if DEBUG
        if let test = ProcessInfo.processInfo.environment["CUBEAM_FEEDBACK_URL"] { return Feedback.address(test) }
        #endif
        return Feedback.address(Bundle.main.object(forInfoDictionaryKey: "CubeamFeedback") as? String)
    }()

    var draft: Feedback { Feedback(kind: kind, text: text, facts: hasFacts ? facts : []) }
    var isSent: Bool { if case .sent = stage { true } else { false } }
    /// The words have arrived and the pictures have not.
    var hasLeftPictures: Bool { isSent && !pictures.isEmpty }
    /// The same of the journal.
    var hasLeftJournal: Bool { isSent && hasJournal }
    var hasLeft: Bool { hasLeftPictures || hasLeftJournal }

    /// `withJournal`: they come from the page of the journal.
    func open(at section: Section, access: FullAccess, withJournal: Bool = false) {
        facts = Feedback.facts(version: Updates.current, section: section.title, access: access, flow: CubeSurface.flow.summary)
        // Those left over belong to a message that has gone.
        if isSent { pictures = [] }
        stage = .writing
        (trouble, pictureTrouble, progress) = (nil, nil, nil)
        (hasJournal, showsJournal) = (withJournal, false)
        let version = Updates.current
        Task {
            let text = await Task.detached(priority: .userInitiated) { Journal.here.map { JournalText($0.deeds(since: .now.addingTimeInterval(-Double(JournalText.days) * 86_400)), version: version, state: JournalStart.state()) } }.value
            journal = text.flatMap { $0.count > 0 ? $0 : nil }
            if journal == nil { hasJournal = false }
        }
        guard !isShown, !isOpening else { return }
        isOpening = true
        Task { show(await Self.pictureOfWindow()) }
        // The window never waits for a picture that may not be wanted.
        Task { try? await Task.sleep(for: .milliseconds(400)); show(nil) }
    }
    private func show(_ picture: CGImage?) {
        guard isOpening else { return }
        (isOpening, before, isShown) = (false, picture, true)
    }

    func send() {
        guard stage == .writing, draft.canGo, let address = Self.address else { return }
        let draft = draft
        stage = .sending
        (trouble, pictureTrouble) = (nil, nil)
        task = Task {
            do throws(Feedback.Trouble) {
                let reply = try await draft.send(to: address)
                await sendRest(after: reply, to: address)
                // The words have arrived, even if the window was closed meanwhile.
                text = ""
                if Task.isCancelled { (pictures, hasJournal) = ([], false) } else { stage = .sent(reply) }
            } catch {
                guard !Task.isCancelled else { return }
                trouble = error
                stage = .writing
            }
        }
    }
    private(set) var isSendingRest = false
    /// Whatever goes wrong here, the words are there already.
    private func sendRest(after reply: URL?, to address: URL) async {
        isSendingRest = true
        defer { isSendingRest = false }
        if let reply, hasJournal, let journal, !Task.isCancelled {
            do throws(Feedback.Trouble) { try await Feedback.send(journal, after: reply, to: address); hasJournal = false } catch {}
        }
        await sendPictures(after: reply, to: address)
    }
    private func sendPictures(after reply: URL?, to address: URL) async {
        guard let reply, !pictures.isEmpty, !Task.isCancelled else { return }
        progress = 0
        do throws(Feedback.Trouble) {
            try await Feedback.send(pictures, after: reply, to: address) { part in Task { @MainActor in if self.progress != nil { self.progress = part } } }
            pictures = []
        } catch {}
        progress = nil
    }
    func sendLeft() {
        guard case .sent(let reply) = stage, !isSendingRest, let address = Self.address else { return }
        task = Task { await sendRest(after: reply, to: address) }
    }
    #if DEBUG
    /// For pictures.
    func pretend(_ journal: JournalText, _ text: String, _ facts: [String]) { (self.journal, self.text, self.facts, hasJournal) = (journal, text, facts, true) }
    #endif
    func close() {
        task?.cancel()
        (isShown, before) = (false, nil)
    }
}

/// Beside the language, in the same dress: the sidebar has no room for one more row.
struct FeedbackButton: View {
    @Environment(AppModel.self) private var model
    @State private var hovering = false

    var body: some View {
        Button { model.showFeedback() } label: {
            Text(tr("Fikr"))
                .font(.ui(.small, .semibold))
                .foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(.primary.opacity(hovering ? 0.09 : 0.05), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { hovering = $0 }
        .help(tr("Fikr bildiriş"))
        .accessibilityLabel(tr("Fikr bildiriş")).accessibilityHint(Text(verbatim: ""))
    }
}

struct FeedbackSheet: View {
    @Environment(AppModel.self) private var app
    @State private var isOver = false

    var body: some View {
        let f = app.feedback
        VStack(alignment: .leading, spacing: 0) {
            Text(title(f)).display(.medium).accessibilityAddTraits(.isHeader)
            Text(under(f))
                .font(.ui(.body)).lineSpacing(3).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            if !f.isSent {
                Group {
                    KindPicker().padding(.top, 18)
                    MessageCard(isOver: isOver).padding(.top, 10)
                    PictureButtons().padding(.top, 10)
                }
                .disabled(f.stage == .sending)
                footnote(f).padding(.top, 10)
                // The page says what is kept besides the letters in the card. It is there to read before sending, and `Feedback.notice` tells the bot so.
                PrivacyLink().font(.ui(.note)).padding(.top, 4)
            }
            buttons(f).padding(.top, f.isSent ? 26 : 20)
        }
        .padding(28)
        .frame(width: 520, alignment: .leading)
        .overlay { PictureCatcher(isOpen: f.stage == .writing, isOver: $isOver) { f.add($0) }.accessibilityHidden(true) }
        .interactiveDismissDisabled()
        .animation(.easeOut(duration: 0.2), value: f.stage)
        // How it ended stands far above or below the button that was pressed.
        .onChange(of: f.stage) { if f.stage != .writing { Spoken.say(f.isSent ? Spoken.joined([title(f), under(f)]) : tr("Yuborilmoqda")) } }
        .onChange(of: trouble(f)) { if let trouble = trouble(f) { Spoken.say(trouble, waits: true) } }
        .animation(.easeOut(duration: 0.2), value: f.pictures)
    }

    private func title(_ f: FeedbackModel) -> String { f.isSent ? tr("Fikringiz qabul qilindi") : tr("Fikringizni yozing") }
    private func under(_ f: FeedbackModel) -> String {
        f.hasLeftPictures && f.hasLeftJournal ? tr("Matn yetib bordi, rasm va jurnal yuborilmadi.")
            : f.hasLeftJournal ? tr("Matn yetib bordi, jurnal yuborilmadi.")
            : f.hasLeftPictures ? tr("Matn yetib bordi, rasm yuborilmadi.")
            : f.isSent ? tr("Rahmat. Javob oliş uçun Telegramda davom eting. Şunda ismingiz körinadi.")
            : tr("Xabar Cubeam muallifiga yuboriladi")
    }
    private func trouble(_ f: FeedbackModel) -> String? {
        if f.draft.excess > 0 { tr("Matn \(f.draft.excess) belgiga uzun. Qisqartiriş kerak.") } else {
            switch f.trouble {
            case .offline: tr("Internetga ulanib bölmadi. Keyinroq qayta urinib köring.")
            case .refused: tr("Xabar yuborilmadi. Bir daqiqadan keyin qayta urinib köring.")
            case .blocked: tr("Bu tarmoqdan xabar qabul qilinmaydi.")
            case nil: switch f.pictureTrouble {
                case .unreadable: tr("Bu fayl rasm sifatida oçilmadi.")
                case .tooMany: tr("Köpi bilan 3 ta rasm qöşiladi.")
                case nil: nil
                }
            }
        }
    }
    private func footnote(_ f: FeedbackModel) -> some View {
        let trouble = trouble(f)
        return Text(trouble ?? (f.pictures.isEmpty ? tr("Ismingiz va fayl nomlari qöşilmaydi.") : tr("Rasmda şaxsiy fayl nomlari körinişi mumkin.")))
            .font(.ui(.note, trouble == nil ? .regular : .medium, digits: true))
            .foregroundStyle(trouble == nil ? AnyShapeStyle(.soft) : AnyShapeStyle(Warn()))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func buttons(_ f: FeedbackModel) -> some View {
        SheetButtons {
            if case .sent(let reply) = f.stage {
                if f.hasLeft {
                    Button(tr("Yopiş")) { f.close() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                    Button { f.sendLeft() } label: { SendLabel(word: f.hasLeftJournal ? tr("Qayta yuboriş") : tr("Rasmni qayta yuboriş"), isSending: f.isSendingRest, part: f.progress) }
                        .buttonStyle(GlazeButtonStyle()).keyboardShortcut(.defaultAction).allowsHitTesting(!f.isSendingRest)
                } else {
                    if let reply { Button(tr("Telegramda davom etiş")) { NSWorkspace.shared.open(reply); f.close() }.buttonStyle(QuietButtonStyle()) }
                    Button(tr("Tayyor")) { f.close() }.buttonStyle(GlazeButtonStyle()).keyboardShortcut(.defaultAction)
                }
            } else {
                Button(tr("Yopiş")) { f.close() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                // It stays lit while the message is on its way: a grey button would look as if nothing had happened, and somebody would press again. `send` lets only one go.
                Button { f.send() } label: { SendLabel(word: tr("Yuboriş"), isSending: f.stage == .sending, part: f.progress) }.buttonStyle(GlazeButtonStyle())
                    .keyboardShortcut(.return, modifiers: .command)
                    .allowsHitTesting(f.stage != .sending)
                    .disabled(!f.draft.canGo && f.stage != .sending)
            }
        }
    }
}

/// As wide as the longer of its two words, so that nothing beside it moves.
private struct SendLabel: View {
    let word: String
    let isSending: Bool
    /// The pictures take longer than the words, so for them the ring fills up.
    let part: Double?
    var body: some View {
        ZStack {
            Text(word).opacity(isSending ? 0 : 1).accessibilityHidden(true, isEnabled: isSending)
            HStack(spacing: 8) {
                if let part {
                    Circle().stroke(.white.opacity(0.3), lineWidth: 2.5)
                        .overlay { Circle().trim(from: 0, to: max(0.03, part)).stroke(.white, style: .init(lineWidth: 2.5, lineCap: .round)).rotationEffect(.degrees(-90)) }
                        .frame(width: 14, height: 14).padding(1)
                        .animation(.easeOut(duration: 0.25), value: part)
                        .accessibilityElement().accessibilityLabel(part.formatted(.percent.precision(.fractionLength(0))))
                } else { ProgressView().controlSize(.small).environment(\.colorScheme, .dark) }
                Text(tr("Yuborilmoqda"))
            }
            .opacity(isSending ? 1 : 0).accessibilityHidden(true, isEnabled: !isSending)
        }
    }
}

private struct KindPicker: View {
    @Environment(AppModel.self) private var app
    @Namespace private var marker

    var body: some View {
        let f = app.feedback
        HStack(spacing: 2) {
            ForEach(Feedback.Kind.allCases, id: \.self) { kind in
                let isOn = f.kind == kind
                Button { withAnimation(.spring(duration: 0.3, bounce: 0.12)) { f.kind = kind } } label: {
                    Text(kind.title.text)
                        .font(.ui(.body, .medium))
                        .foregroundStyle(isOn ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                        .padding(.horizontal, 13)
                        .frame(height: 30)
                        .background { if isOn { Capsule().fill(.primary.opacity(0.09)).matchedGeometryEffect(id: "kind", in: marker) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

/// The message itself, as it will arrive: the person writes inside it, and what Cubeam adds stands below in the same card.
private struct MessageCard: View {
    /// A picture is held over the window.
    let isOver: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var scheme
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var f = app.feedback
        VStack(alignment: .leading, spacing: 0) {
            Text(f.kind.title.text).font(.ui(.note, .semibold)).foregroundStyle(Palette.mark(scheme))
                .contentTransition(.opacity)
                .padding(.horizontal, 16).padding(.top, 14)
            // The hidden text gives the height, and the editor scrolls once it is full.
            Text(f.text.isEmpty ? " " : f.text + " ").font(.ui(.strong)).lineSpacing(4).hidden()
                .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
                .frame(maxHeight: 210)
                .fixedSize(horizontal: false, vertical: true)
                .overlay(alignment: .topLeading) {
                    TextEditor(text: $f.text)
                        .font(.ui(.strong)).lineSpacing(4)
                        .scrollContentBackground(.hidden)
                        // With a mouse macOS would keep a scroller standing here all the time.
                        .scrollIndicators(.never)
                        .focused($focused)
                        .tint(Palette.mark(scheme))
                        // The editor keeps five points on each side for itself.
                        .padding(.horizontal, -5)
                        .accessibilityLabel(tr("Xabar matni"))
                }
                .overlay(alignment: .topLeading) {
                    if f.text.isEmpty { Text(hint(f.kind)).font(.ui(.strong)).foregroundStyle(.faint).allowsHitTesting(false).accessibilityHidden(true) }
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 12)
            PictureRow()
            Divider().opacity(0.6).padding(.horizontal, 16)
            Button { f.hasFacts.toggle() } label: {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tr("Texnik maʼlumot qöşilsin")).font(.ui(.body))
                        // Exactly the lines that go.
                        Group { ForEach(f.facts, id: \.self) { Text($0).font(.ui(.note)).foregroundStyle(.soft) } }
                            .opacity(f.hasFacts ? 1 : 0.45)
                    }
                    Spacer(minLength: 12)
                    Tick(isOn: f.hasFacts)
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(f.hasFacts ? tr("Bu qatorlarsiz yuboriş") : tr("Bu qatorlarni qöşiş"))
            .tickBox(Spoken.joined([tr("Texnik maʼlumot qöşilsin")] + f.facts), isOn: f.hasFacts) { f.hasFacts.toggle() }
            if let journal = f.journal {
                Divider().opacity(0.6).padding(.horizontal, 16)
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tr("Işlar jurnali qöşilsin")).font(.ui(.body)).accessibilityHidden(true)
                        HStack(spacing: 6) {
                            Text(tr("Oxirgi 30 kun, \(journal.count) ta yozuv")).foregroundStyle(.soft)
                            Button(tr("Köriş")) { f.showsJournal = true }.buttonStyle(.words)
                        }
                        .font(.ui(.note, digits: true))
                    }
                    Spacer(minLength: 12)
                    Button { f.hasJournal.toggle() } label: { Tick(isOn: f.hasJournal).contentShape(Rectangle()) }.buttonStyle(.plain)
                        .tickBox(tr("Işlar jurnali qöşilsin"), isOn: f.hasJournal) { f.hasJournal.toggle() }
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
                .sheet(isPresented: $f.showsJournal) { JournalLetter(journal: journal) { f.showsJournal = false } }
            }
        }
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay { if isOver { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.mark(scheme), lineWidth: 2) } }
        .animation(.easeOut(duration: 0.15), value: [f.hasFacts, f.hasJournal])
        .onAppear { focused = true }
    }

    private func hint(_ kind: Feedback.Kind) -> String {
        switch kind {
        case .bug: tr("Masalan: tekşiriş yarmida töxtab qoldi")
        case .idea: tr("Masalan: har hafta avtomatik tekşirilsa, yaxşi bölardi")
        case .other: tr("Masalan: töliq disk ruxsati nima uçun kerak?")
        }
    }
}
