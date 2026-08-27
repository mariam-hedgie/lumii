import CoreGraphics
import CoreText
import Foundation

/// One of the five cuts Lumii ships.
///
/// Fraunces is a soft serif with real `SOFT` and `WONK` axes — warm without
/// being childish — and Nunito is a plain humanist sans that gets out of the
/// way. Both are SIL Open Font License; their licence text ships beside them in
/// `Lumii/DesignSystem/Fonts/`.
///
/// The files are **static instances**, cut from the upstream variable fonts by
/// `Tools/make-fonts.py`. That is not a simplification, it is the only thing
/// that works: SwiftUI resolves a face by name and has no way to set a
/// variation axis, so the axis values have to be baked in before the font
/// reaches the app. Two Fraunces cuts rather than one because that is what the
/// optical-size axis is for — a 40pt display line wants the delicate
/// high-contrast drawing, a 27pt title wants the sturdier one.
public enum LumiiFontFace: String, Sendable, CaseIterable, Hashable {
    /// Fraunces, `opsz 72 · wght 500 · SOFT 80 · WONK 1`. The one big line.
    case frauncesDisplay
    /// Fraunces, `opsz 24 · wght 600 · SOFT 80 · WONK 1`. Titles.
    case frauncesTitle
    /// Nunito 400. Reading text.
    case nunitoRegular
    /// Nunito 500. The smallest voice, which needs the extra weight to hold up.
    case nunitoMedium
    /// Nunito 600. Card titles, decisive lines, tracked-out labels.
    case nunitoSemibold

    /// The file, without its extension, in `Lumii/DesignSystem/Fonts/`.
    public var resourceName: String {
        switch self {
        case .frauncesDisplay: "LumiiFraunces-Display"
        case .frauncesTitle: "LumiiFraunces-Title"
        case .nunitoRegular: "LumiiNunito-Regular"
        case .nunitoMedium: "LumiiNunito-Medium"
        case .nunitoSemibold: "LumiiNunito-SemiBold"
        }
    }

    /// How Lumii names the face in its own writing: lowercase, like everything
    /// else it says.
    public var displayName: String {
        switch self {
        case .frauncesDisplay: "fraunces display"
        case .frauncesTitle: "fraunces title"
        case .nunitoRegular: "nunito"
        case .nunitoMedium: "nunito medium"
        case .nunitoSemibold: "nunito semibold"
        }
    }
}

/// Registers Lumii's faces with Core Text, and answers what they are actually
/// called once registered.
///
/// **Why registration at all.** The project sets `GENERATE_INFOPLIST_FILE = YES`
/// and has no `Info.plist` on disk, so there is nowhere to put a `UIAppFonts`
/// array, and hand-editing `project.pbxproj` to add one is forbidden — a
/// half-written pbxproj breaks the whole target. `CTFontManagerRegisterGraphicsFont`
/// needs neither: the files ride into the bundle as resources of a synchronized
/// folder, and this reads them at launch.
///
/// **Why it reads the name back instead of asserting it.** A hard-coded
/// PostScript name that disagrees with the file is the worst kind of typography
/// bug: nothing errors, nothing crashes, and every screen quietly renders in
/// San Francisco. So each file is asked what it calls itself, and that answer
/// is what the type scale uses.
///
/// **Why it can be empty.** *Deterministic fallback everywhere.* A missing or
/// corrupt font file must not take a screen down; `postScriptName(for:)`
/// returns `nil`, and `LumiiTypeStyle` falls back to the rounded system face.
public final class LumiiFontRegistry: Sendable {

    /// The registry the app uses. Registration happens once, on first touch.
    public static let shared = LumiiFontRegistry(bundle: .lumii)

    /// A registry with nothing in it, so the fallback path can be tested
    /// without deleting files from the bundle.
    public static let unavailable = LumiiFontRegistry(names: [:])

    private let names: [LumiiFontFace: String]

    private init(names: [LumiiFontFace: String]) {
        self.names = names
    }

    private init(bundle: Bundle) {
        var registered: [LumiiFontFace: String] = [:]
        for face in LumiiFontFace.allCases {
            if let name = Self.register(face, from: bundle) {
                registered[face] = name
            }
        }
        names = registered
    }

    /// What Core Text calls this face, or `nil` if it never registered.
    public func postScriptName(for face: LumiiFontFace) -> String? {
        names[face]
    }

    /// True when all five cuts are available. False means at least one screen
    /// is drawing in the fallback face.
    public var isFullyRegistered: Bool {
        names.count == LumiiFontFace.allCases.count
    }

    /// The faces that did not load, for a diagnostic that names them.
    public var missingFaces: [LumiiFontFace] {
        LumiiFontFace.allCases.filter { names[$0] == nil }
    }

    private static func register(_ face: LumiiFontFace, from bundle: Bundle) -> String? {
        guard let url = bundle.url(forResource: face.resourceName, withExtension: "ttf"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let provider = CGDataProvider(data: data as CFData),
              let cgFont = CGFont(provider),
              let postScriptName = cgFont.postScriptName as String?
        else { return nil }

        var error: Unmanaged<CFError>?
        if CTFontManagerRegisterGraphicsFont(cgFont, &error) {
            return postScriptName
        }

        // Registering a font that is already registered is a success from
        // Lumii's point of view — the face is there and usable. Every other
        // error means it is not, and the caller falls back.
        guard let failure = error?.takeRetainedValue() else { return nil }
        return CFErrorGetCode(failure) == CTFontManagerError.alreadyRegistered.rawValue
            ? postScriptName
            : nil
    }
}

private extension Bundle {
    /// The bundle the design system was compiled into.
    ///
    /// `Bundle.main` is the app for both the app itself and its host-run unit
    /// tests, but naming a type inside the framework is the answer that stays
    /// correct if Lumii is ever split into modules — which `Domain/` staying
    /// portable for Android makes likelier, not less likely.
    static var lumii: Bundle {
        Bundle(for: LumiiFontRegistry.self)
    }
}

#if canImport(UIKit)
import UIKit

public extension LumiiFontFace {

    /// This face as a `UIFont`, scaled for Dynamic Type.
    ///
    /// SwiftUI covers everything Lumii draws itself, but a `UINavigationBar`
    /// title is UIKit chrome and takes a `UIFont` or nothing. Without this the
    /// one word the nav bar shows — "closet", "search" — renders in San
    /// Francisco directly above a screen set in Fraunces, which reads as an
    /// unfinished decision rather than as chrome.
    ///
    /// Falls back the same way the SwiftUI path does: the rounded system face
    /// at the same scaled size, never nothing.
    func uiFont(
        size: CGFloat,
        relativeTo textStyle: UIFont.TextStyle,
        in registry: LumiiFontRegistry = .shared
    ) -> UIFont {
        let metrics = UIFontMetrics(forTextStyle: textStyle)
        if let name = registry.postScriptName(for: self), let font = UIFont(name: name, size: size) {
            return metrics.scaledFont(for: font)
        }
        let system = UIFont.systemFont(ofSize: size, weight: fallbackWeight)
        guard let rounded = system.fontDescriptor.withDesign(.rounded) else {
            return metrics.scaledFont(for: system)
        }
        return metrics.scaledFont(for: UIFont(descriptor: rounded, size: size))
    }

    /// The weight the fallback asks the system for, so a missing face does not
    /// also lose the weight.
    private var fallbackWeight: UIFont.Weight {
        switch self {
        case .frauncesDisplay: .regular
        case .frauncesTitle: .semibold
        case .nunitoRegular: .regular
        case .nunitoMedium: .medium
        case .nunitoSemibold: .semibold
        }
    }
}

/// The UIKit chrome Lumii cannot reach from SwiftUI.
///
/// Only the *font* is set here, deliberately. The title colour is left as the
/// system label colour so it keeps following light/dark and the person's
/// appearance choice; pinning a colour through `UIAppearance` would freeze one
/// theme's ink into every theme.
public enum LumiiChrome {

    /// Sets the navigation bar and bar-button faces. Call once, at launch.
    public static func applyNavigationBarAppearance(using registry: LumiiFontRegistry = .shared) {
        let standard = UINavigationBarAppearance()
        standard.configureWithDefaultBackground()

        // The nav bar keeps iOS's own sizes — 17pt inline, 34pt large — because
        // a nav bar that looks like a nav bar is worth more than a nav bar that
        // matches the type scale (Jakob's Law). What changes is the voice, not
        // the furniture: its one word is now said in Lumii's faces.
        standard.titleTextAttributes = [
            .font: LumiiFontFace.nunitoSemibold.uiFont(size: 17, relativeTo: .headline, in: registry)
        ]
        standard.largeTitleTextAttributes = [
            .font: LumiiFontFace.frauncesTitle.uiFont(size: 34, relativeTo: .largeTitle, in: registry)
        ]

        let button = UIBarButtonItemAppearance()
        button.normal.titleTextAttributes = [
            .font: LumiiFontFace.nunitoRegular.uiFont(size: 17, relativeTo: .body, in: registry)
        ]
        standard.buttonAppearance = button
        standard.doneButtonAppearance = button

        UINavigationBar.appearance().standardAppearance = standard
        UINavigationBar.appearance().compactAppearance = standard
        UINavigationBar.appearance().scrollEdgeAppearance = standard
    }
}
#endif
