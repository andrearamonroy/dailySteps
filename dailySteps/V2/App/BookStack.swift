//
//  BookStack.swift
//  dailySteps v2
//
//  Real page-curl navigation, like turning pages in a book.
//  Uses UIKit's UIPageViewController with the .pageCurl transition, wrapped for SwiftUI.
//
//  Use it instead of NavigationStack:
//      BookStack { FrontPageHome() }
//  Inside any page:
//      @Environment(\.book) private var book
//      book?.push { GoalView() }     // turns the page forward
//      book?.pop()                    // turns it back
//
//  With Reduce Motion on, pages switch without the curl.
//

import SwiftUI
import UIKit

/// The page-turning actions, available to every page through the environment.
struct BookNavigator {
    fileprivate let pushPage: (AnyView) -> Void
    fileprivate let popPage: () -> Void

    /// Turns to a new page showing `content`.
    func push<Content: View>(@ViewBuilder _ content: () -> Content) {
        pushPage(AnyView(content()))
    }

    /// Turns back one page.
    func pop() {
        popPage()
    }
}

private struct BookNavigatorKey: EnvironmentKey {
    static let defaultValue: BookNavigator? = nil
}

extension EnvironmentValues {
    var book: BookNavigator? {
        get { self[BookNavigatorKey.self] }
        set { self[BookNavigatorKey.self] = newValue }
    }
}

/// A stack of pages that turn with a page curl.
struct BookStack<Root: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let root: Root

    init(@ViewBuilder root: () -> Root) {
        self.root = root()
    }

    var body: some View {
        PageCurlController(root: AnyView(root), model: model, reduceMotion: reduceMotion)
            .background(Paper.Ink.paper.ignoresSafeArea())
    }
}

private struct PageCurlController: UIViewControllerRepresentable {
    let root: AnyView
    let model: AppModel
    let reduceMotion: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model, reduceMotion: reduceMotion)
    }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let controller = UIPageViewController(
            transitionStyle: .pageCurl,
            navigationOrientation: .horizontal,
            options: [.spineLocation: NSNumber(value: UIPageViewController.SpineLocation.min.rawValue)]
        )
        controller.isDoubleSided = false
        controller.view.backgroundColor = UIColor(Paper.Ink.paper)
        // Pages only turn from our buttons. Without this, taps near the screen edges
        // would be caught by the page controller's own curl gestures.
        controller.gestureRecognizers.forEach { $0.isEnabled = false }

        let coordinator = context.coordinator
        coordinator.pageController = controller
        let first = coordinator.makePage(root)
        coordinator.pages = [first]
        controller.setViewControllers([first], direction: .forward, animated: false)
        return controller
    }

    func updateUIViewController(_ controller: UIPageViewController, context: Context) {
        context.coordinator.model = model
        context.coordinator.reduceMotion = reduceMotion
    }

    @MainActor
    final class Coordinator {
        weak var pageController: UIPageViewController?
        var pages: [UIViewController] = []
        var model: AppModel
        var reduceMotion: Bool
        private var isTurning = false

        init(model: AppModel, reduceMotion: Bool) {
            self.model = model
            self.reduceMotion = reduceMotion
        }

        private var navigator: BookNavigator {
            BookNavigator(
                pushPage: { [weak self] view in self?.push(view) },
                popPage: { [weak self] in self?.pop() }
            )
        }

        /// Hosting controllers don't inherit SwiftUI's environment, so each page gets
        /// the app model and the page-turning actions passed in again.
        func makePage(_ content: AnyView) -> UIViewController {
            let page = UIHostingController(rootView: AnyView(
                content
                    .environment(model)
                    .environment(\.book, navigator)
            ))
            page.view.backgroundColor = UIColor(Paper.Ink.paper)
            return page
        }

        func push(_ content: AnyView) {
            guard !isTurning, let controller = pageController else { return }
            let page = makePage(content)
            pages.append(page)
            turn(controller, to: page, direction: .forward)
        }

        func pop() {
            guard !isTurning, pages.count > 1, let controller = pageController else { return }
            pages.removeLast()
            guard let previous = pages.last else { return }
            turn(controller, to: previous, direction: .reverse)
        }

        private func turn(_ controller: UIPageViewController, to page: UIViewController,
                          direction: UIPageViewController.NavigationDirection) {
            SoundService.shared.play(.rustle)
            let animated = !reduceMotion
            isTurning = animated
            controller.setViewControllers([page], direction: direction, animated: animated) { [weak self] _ in
                self?.isTurning = false
            }
        }
    }
}

/// A back link that turns the page back inside a BookStack,
/// or dismisses normally anywhere else (for example in previews).
struct BackLink: View {
    let title: String
    @Environment(\.book) private var book
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button {
            if let book { book.pop() } else { dismiss() }
        } label: {
            // A slim section tab in the paper's small-caps label style, like "PAGE A2".
            Text("\u{2039} \(title.uppercased())")
                .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                .tracking(1)
                .foregroundStyle(Paper.Ink.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .ticket(fill: Paper.Ink.card, cornerRadius: 5)
                .frame(minHeight: Paper.Space.tapTarget)   // still easy to tap
                .contentShape(Rectangle())
        }
        .buttonStyle(PressButtonStyle(sound: .rustle))
        .padding(.bottom, 10)                               // room before the masthead
        .accessibilityLabel("Back to \(title)")
    }
}
