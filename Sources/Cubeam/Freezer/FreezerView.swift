import CubeamCore
import SwiftUI

/// An old project that could go into the freezer.
struct ProjectRow: View {
    let item: OldProject
    @Environment(AppModel.self) private var app
    @State private var hovering = false

    var body: some View {
        let on = app.freezer.selection.contains(item.id)
        HStack(spacing: 13) {
            Tick(isOn: on, enabled: item.blocked == nil)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.ui(.body, .medium)).lineLimit(1).truncationMode(.middle)
                Text(item.blocked?.text ?? [item.kind, item.place].compactMap { $0 }.joined(separator: " · "))
                    .font(.ui(.note)).foregroundStyle(.soft).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 12)
            RevealButton(url: item.url).accessibilityHidden(true)
            if let ago = Format.ago(item.lastUsed) { Text(ago).font(.ui(.note)).foregroundStyle(.soft).lineLimit(1).fixedSize().frame(minWidth: 84, alignment: .trailing) }
            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.size(item.size)).font(.ui(.body, .medium, digits: true))
                if item.blocked == nil { Text(tr("siqilganda \(Format.size(item.frozenSize))")).font(.ui(.small, digits: true)).foregroundStyle(.soft) }
            }
            .lineLimit(1).fixedSize()
            .frame(minWidth: 130, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .frame(height: 56)
        .contentShape(Rectangle())
        .modifier(RowBackground(hovering: hovering, id: item.id))
        .onHover { hovering = $0 }
        .onTapGesture { app.freezer.toggle(item) }
        .oneRow(item.id) { Button(tr("Finderʼda körsatiş")) { RevealButton.show(item.url) } }
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { app.freezer.toggle(item) }
    }
}

/// Says what will happen to the originals before anything happens to them.
struct FreezeSheet: View {
    let items: [OldProject]
    let confirm: () -> Void
    let cancel: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("\(items.count) ta loyiha muzlatiladi")).display(.medium)
            VStack(alignment: .leading, spacing: 11) {
                stage("archivebox", tr("Loyiha git tarixi va saqlanmagan işlari bilan bitta faylga siqiladi"))
                stage("checkmark.seal", tr("Nusxa asli bilan baytma-bayt soliştiriladi"))
                stage("trash", tr("Mos kelsa, asli Savatga köçiriladi. Farq aniqlansa, asli saqlanadi"))
            }
            .padding(.top, 16)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(items) { p in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.name).font(.ui(.body, .medium)).lineLimit(1).truncationMode(.middle)
                                Text(p.place).font(.ui(.small)).foregroundStyle(.soft).lineLimit(1).truncationMode(.middle)
                            }
                            Spacer()
                            if p.age == .recent { Text(tr("Yaqinda işlatilgan")).font(.ui(.small)).foregroundStyle(Warn()) }
                            Text("\(Format.size(p.size)) → ~\(Format.size(p.frozenSize))").font(.ui(.note, digits: true)).foregroundStyle(.soft).lineLimit(1).fixedSize()
                        }
                        .padding(.horizontal, 14).frame(height: 48)
                    }
                }
                .padding(.vertical, 6)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(220, CGFloat(items.count) * 48 + 12))
            .background(.primary.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.vertical, 18)
            SheetButtons {
                Button(tr("Bekor qiliş"), action: cancel).buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                Button(tr("Muzlatiş"), action: confirm).buttonStyle(GlazeButtonStyle()).keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 540)
    }
    private func stage(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(Palette.mark(scheme)).frame(width: 20)
            Text(text).font(.ui(.body)).foregroundStyle(.soft).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
        }
    }
}
