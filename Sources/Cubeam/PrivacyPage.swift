import AppKit
import CubeamCore
import SwiftUI

/// The page on the site that tells in full what goes to the internet, how long it is kept and who sees it. A window says the main thing in a line or two and leads here.
/// It is written in `privacy/index.html` and `words.txt` of the branch gh-pages. Whatever changes in what is sent or kept changes there first.
enum PrivacyPage {
    static var url: URL { URL(string: "https://cubeam.app/\(Language.current == .uz ? "" : "\(Language.current.rawValue)/")privacy/")! }
}

struct PrivacyLink: View {
    var body: some View { Button(tr("Maxfiylik siyosati")) { NSWorkspace.shared.open(PrivacyPage.url) }.buttonStyle(.words).help(PrivacyPage.url.absoluteString) }
}
