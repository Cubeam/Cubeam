import AppKit
import CubeamCore
import SwiftUI

/// Said once at every start from the install window: what is missing there, and the way back to it.
struct InstallNote: View {
    let advice: InstallWindow.Advice
    let close: () -> Void

    @MainActor static func due() -> InstallWindow.Advice? {
        #if DEBUG
        // `CUBEAM_PLACE=window|installed` shows it in a copy that lies anywhere.
        switch ProcessInfo.processInfo.environment["CUBEAM_PLACE"] {
        case "window": return .move(window: URL(filePath: "/Volumes/Cubeam"))
        case "installed": return .open(installed: URL(filePath: "/Applications/Cubeam.app"))
        default: break
        }
        #endif
        guard let id = Bundle.main.bundleIdentifier else { return nil }
        let origin = InstallWindow.origin(of: Bundle.main.bundleURL)
        return InstallWindow.advice(id: id, version: Updates.current, origin: origin, isOnImage: InstallWindow.isOnImage(origin),
                                    applications: FileManager.default.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask]))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).display(.medium)
            Text(text).font(.ui(.body)).foregroundStyle(.soft).lineSpacing(2).padding(.top, 6).fixedSize(horizontal: false, vertical: true)
            SheetButtons {
                Button(tr("Keyinroq")) { close() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                Button(deed) { go() }.buttonStyle(GlazeButtonStyle()).keyboardShortcut(.defaultAction)
            }
            .padding(.top, 24)
        }
        .padding(28)
        .frame(width: 480, alignment: .leading)
        .interactiveDismissDisabled()
    }

    private var title: String {
        switch advice {
        case .move: tr("Cubeamʼni Applications papkasiga köçiriş kerak")
        case .open: tr("Cubeam örnatilgan")
        }
    }
    private var text: String {
        switch advice {
        case .move: tr("Dastur örnatiş oynasidan oçilgan. Cubeamʼni Applications papkasiga sudrang va öşa yerdan oçing.")
        case .open: tr("Dastur örnatiş oynasidan oçilgan. Applications papkasidagi Cubeamʼni oçing.")
        }
    }
    private var deed: String {
        switch advice {
        case .move: tr("Örnatiş oynasini oçiş")
        case .open: tr("Örnatilganini oçiş")
        }
    }

    /// This copy leaves, or macOS would bring it back instead of opening the installed one.
    private func go() {
        close()
        Task {
            // macOS refuses to quit an app while a sheet is open.
            try? await Task.sleep(for: .seconds(0.5))
            switch advice {
            case .move(let window): NSWorkspace.shared.open(window)
            case .open(let app):
                let how = NSWorkspace.OpenConfiguration()
                how.createsNewApplicationInstance = true
                guard (try? await NSWorkspace.shared.openApplication(at: app, configuration: how)) != nil else { NSWorkspace.shared.activateFileViewerSelecting([app]); break }
            }
            NSApp.terminate(nil)
        }
    }
}
