import XCTest
@testable import Lumii

/// Lumii's interface language is lowercase, everywhere, always.
///
/// This is a confirmed decision in `docs/product-decisions.md`, and it drifted
/// once already: the app shipped ALL-CAPS eyebrow labels, Title Case buttons,
/// and sentence-case screen titles side by side, and the UI tests were edited to
/// match whichever the code happened to say. So the rule now has a test.
///
/// The scope is text **Lumii writes**. Three things are deliberately outside it:
///
/// - words the person wrote themselves, which are preserved verbatim;
/// - values the system formats, such as dates;
/// - accessibility *identifiers*, which are test hooks rather than copy.
final class CopyStyleTests: XCTestCase {

    private func assertLowercase(
        _ value: String,
        _ what: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(
            value, value.lowercased(),
            "\(what) is \u{201C}\(value)\u{201D}; lumii's interface language is lowercase",
            file: file, line: line
        )
    }

    func testEveryDestinationNamesItselfInLowercase() {
        for destination in LumiiDestination.allCases {
            assertLowercase(destination.title, "\(destination.rawValue).title")
            assertLowercase(destination.subtitle, "\(destination.rawValue).subtitle")
        }
    }

    func testGarmentVocabularyReadsBackInLowercase() {
        for category in ClosetCategory.allCases {
            assertLowercase(category.displayName, "ClosetCategory.\(category.rawValue)")
        }
        for role in GarmentRole.allCases {
            assertLowercase(role.displayName, "GarmentRole.\(role.rawValue)")
        }
        for availability in Availability.allCases {
            assertLowercase(availability.displayName, "Availability.\(availability.rawValue)")
        }
    }

    func testWardrobeMemoryVocabularyIsLowercase() {
        for season in ConfirmedSeason.allCases {
            assertLowercase(season.displayName, "ConfirmedSeason.\(season.rawValue)")
        }
        for rating in FeedbackRating.allCases {
            assertLowercase(rating.displayName, "FeedbackRating.\(rating)")
        }
        for experience in TemperatureExperience.allCases {
            assertLowercase(experience.displayName, "TemperatureExperience.\(experience.rawValue)")
        }
        for browsing in ClosetBrowsing.allCases {
            assertLowercase(browsing.displayName, "ClosetBrowsing.\(browsing.rawValue)")
            assertLowercase(browsing.otherName, "ClosetBrowsing.\(browsing.rawValue).otherName")
        }
        for sort in ClosetSort.allCases {
            assertLowercase(sort.displayName, "ClosetSort.\(sort.rawValue)")
        }
    }

    func testInterfacePersonalisationNamesAreLowercase() {
        for appearance in LumiiAppearance.allCases {
            assertLowercase(appearance.displayName, "LumiiAppearance.\(appearance.rawValue)")
        }
        for accent in LumiiAccent.allCases {
            assertLowercase(accent.displayName, "LumiiAccent.\(accent.rawValue)")
            assertLowercase(accent.accessibilityDescription, "LumiiAccent.\(accent.rawValue).accessibilityDescription")
        }
    }

    func testTheProductNameIsAlwaysTheLowercaseWordmark() {
        for destination in LumiiDestination.allCases {
            XCTAssertFalse(
                destination.subtitle.contains("Lumii"),
                "the wordmark is lowercase \u{201C}lumii\u{201D} in user-facing text"
            )
        }
    }
}
