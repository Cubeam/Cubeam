import ChinniCore
import SwiftUI

/// Every page stands in the one room of the cube, and this is which one it is.
enum CubePage: Hashable {
    case update, welcome, home, part(CubePart), search, assistant, history
}

extension AppModel {
    var page: CubePage {
        if updates.isShown { return .update }
        if isWelcome { return .welcome }
        switch current {
        case .home: return .home
        case .search: return .search
        case .assistant: return .assistant
        case .history: return .history
        default: return CubePart(current).map(CubePage.part) ?? .home
        }
    }

    /// Where the cube of the Mac stands on this page.
    var stand: CubeFacts.Stand {
        switch page {
        case .welcome: return .aside
        case .search:
            guard [.intro, .scanning, .results].contains(self[.search].phase) else { return .middle }
            return search.isBlank ? .aside : .beside
        case .assistant:
            guard [.intro, .scanning, .results].contains(self[.assistant].phase) else { return .middle }
            // An answer in words stands beside the large cube, one with a list beside the small.
            return assistant.stage == .review || assistant.stage == .plan && assistant.hasList ? .beside : .aside
        default: return listed == nil ? .middle : .beside
        }
    }

    /// What the history shows in place of the cube.
    var days: DaysFacts? { page == .history && self[.history].phase == .results ? history.days : nil }
}

/// The upper edge of a page: the way back at the left, beside the three buttons of the window, and its own words at the right.
struct CubeBar<Words: View>: View {
    let page: CubePage
    var list: InsideModel.List? = nil
    @ViewBuilder let words: Words
    @Environment(AppModel.self) private var app
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                CubePath(steps: app.crumbs(page, list)).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    words
                    if FeedbackModel.address != nil { FeedbackButton() }
                }
                .fixedSize()
            }
            .padding(.leading, 78)
            .padding(.trailing, 14)
            .frame(height: 30)
            Spacer(minLength: 0)
        }
        .background { Button("") { app.goBack() }.keyboardShortcut("[", modifiers: .command).opacity(0).accessibilityHidden(true) }
    }
}

/// The figure of a page and the line under it, which keeps its place also when it has nothing to say.
struct CubeHeading<Line: View>: View {
    let text: String
    @ViewBuilder let line: Line
    var body: some View {
        VStack(spacing: 5) {
            CubeFigure(text)
            line.font(.ui(.body)).foregroundStyle(CubeInk.soft).lineLimit(1).minimumScaleFactor(0.8).frame(height: 20)
        }
    }
}

/// A sheet of milky glass in the room, for the few things that need an edge.
struct Pane: ViewModifier {
    var radius: CGFloat = 16
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.background(.white.opacity(scheme == .dark ? 0.08 : 0.42), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// Where a page of questions has its words, and where its list stands once there is an answer.
extension CubeLayout {
    /// Beside a large cube, as on the greeting.
    var words: (left: CGFloat, width: CGFloat) { (size.width * 0.06, max(380, size.width * 0.40)) }
    /// Beside a small one.
    var list: (left: CGFloat, right: CGFloat) { (InsideList.left(size.width), 26) }
    /// The middle of the small cube.
    var small: CGPoint { CGPoint(x: InsideBody.side.x, y: size.height * InsideBody.side.y) }
}

/// Rows go under at both ends instead of being cut off.
struct ListFade: View {
    /// How much of the lower end goes under: more where a button stands over it.
    var foot: CGFloat = 70
    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 8)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: foot)
        }
    }
}
