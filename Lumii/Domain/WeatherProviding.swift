import Foundation

/// One reading of the outside, at one moment of the day.
public struct WeatherMoment: Sendable, Equatable, Codable, Hashable {
    /// Minutes past midnight, local. Deliberately not a `Date`: a day plan is
    /// about "six in the evening", not about an instant on a timeline, and
    /// keeping it as minutes means nothing here depends on a time zone or a
    /// clock Lumii would have to be right about.
    public let minuteOfDay: Int
    public let temperature: DayTemperature
    /// Whether it is raining then. Optional, because "lumii does not know"
    /// has to survive all the way to the screen.
    public let isRaining: Bool?

    public init(minuteOfDay: Int, temperature: DayTemperature, isRaining: Bool? = nil) {
        self.minuteOfDay = max(0, min(24 * 60, minuteOfDay))
        self.temperature = temperature
        self.isRaining = isRaining
    }

    /// "6pm", for a sentence. The only formatting the domain does, and it is
    /// the person's own clock rather than a system-localised timestamp.
    public var clockPhrase: String {
        let hour = minuteOfDay / 60
        let display = hour % 12 == 0 ? 12 : hour % 12
        return "\(display)\(hour < 12 || hour == 24 ? "am" : "pm")"
    }
}

/// A day's weather, or the honest absence of one.
public struct WeatherDay: Sendable, Equatable, Codable, Hashable {
    /// In time order. Empty is a valid day: it means nothing is known.
    public let moments: [WeatherMoment]

    public init(moments: [WeatherMoment]) {
        self.moments = moments.sorted { $0.minuteOfDay < $1.minuteOfDay }
    }

    public static let unknown = WeatherDay(moments: [])
    public var isKnown: Bool { !moments.isEmpty }
}

/// Where a day's weather comes from.
///
/// **Live weather is parked.** WeatherKit needs a paid Apple Developer
/// entitlement, and `product-decisions.md` says a paid dependency is an
/// explicit decision from Mariam rather than something that quietly becomes
/// infrastructure. So the only implementation that ships is a fixture, and this
/// protocol is the seam a real provider would drop into later without any
/// reasoning above it changing.
///
/// It is also why the return type is `WeatherDay` rather than `WeatherDay?`:
/// there is a real, first-class "nothing is known" value, so nothing downstream
/// gets to treat an absent forecast as a mild inconvenience it can default past.
public protocol WeatherProviding: Sendable {
    /// The day's readings. Never throws and never blocks on a network, because
    /// there is no network — an unavailable provider returns `.unknown`.
    func day() -> WeatherDay
}

/// The provider Lumii ships with.
///
/// Deterministic by construction: it holds the moments it was given and returns
/// them. That makes every piece of weather reasoning testable without a
/// forecast, a location, or a clock, which is the point — the reasoning is what
/// is being built here, and it has to be right before it is ever pointed at a
/// real forecast.
public struct FixtureWeatherProvider: WeatherProviding {
    private let fixture: WeatherDay

    public init(_ fixture: WeatherDay) {
        self.fixture = fixture
    }

    public init(moments: [WeatherMoment]) {
        self.init(WeatherDay(moments: moments))
    }

    /// A provider that knows nothing, for exercising the fallback.
    public static let knowsNothing = FixtureWeatherProvider(.unknown)

    /// A mild day that turns cold in the evening — the case day-long reasoning
    /// exists for, and the one a single "it is 18 degrees" reading gets wrong.
    public static let mildTurningCold = FixtureWeatherProvider(moments: [
        WeatherMoment(minuteOfDay: 8 * 60, temperature: .cool),
        WeatherMoment(minuteOfDay: 13 * 60, temperature: .mild),
        WeatherMoment(minuteOfDay: 18 * 60, temperature: .cold)
    ])

    /// A day that does not change, so a transition line would be noise.
    public static let steadyMild = FixtureWeatherProvider(moments: [
        WeatherMoment(minuteOfDay: 8 * 60, temperature: .mild),
        WeatherMoment(minuteOfDay: 13 * 60, temperature: .mild),
        WeatherMoment(minuteOfDay: 18 * 60, temperature: .mild)
    ])

    /// A dry morning with rain later — a day where what to bring matters more
    /// than what to wear.
    public static let rainLater = FixtureWeatherProvider(moments: [
        WeatherMoment(minuteOfDay: 8 * 60, temperature: .mild, isRaining: false),
        WeatherMoment(minuteOfDay: 17 * 60, temperature: .cool, isRaining: true)
    ])

    public func day() -> WeatherDay { fixture }
}

// MARK: - Reasoning about the whole day

/// What a person needs to know about the day before they get dressed for it.
public struct DayWeatherReading: Sendable, Equatable, Hashable {
    /// The coldest the day gets, which is what the outfit has to survive.
    /// Nil when nothing is known.
    public let coldest: DayTemperature?
    /// The change worth a sentence, if there is one.
    public let transition: String?
    /// One thing to take, if there is one.
    public let whatToBring: String?
    /// True when there was nothing to read.
    public var isUnknown: Bool { coldest == nil }
}

/// Reads a whole day rather than a moment.
///
/// The failure this exists to avoid is dressing for 8am. A day that is mild at
/// lunchtime and cold at six is a day somebody walks home from in the wrong
/// coat, and a single current temperature cannot tell them that. So the unit of
/// reasoning is the day, and the outputs are the two things that actually
/// change a decision: **what the day comes down to**, and **what to take**.
///
/// It says nothing when there is nothing to say. A steady day produces no
/// transition line, because a warning on every day is a warning nobody reads.
public enum DayWeatherReasoner {

    public static func read(_ provider: any WeatherProviding) -> DayWeatherReading {
        read(provider.day())
    }

    public static func read(_ day: WeatherDay) -> DayWeatherReading {
        guard day.isKnown else {
            return DayWeatherReading(coldest: nil, transition: nil, whatToBring: nil)
        }

        let coldest = day.moments.map(\.temperature).min { rank($0) < rank($1) }
        return DayWeatherReading(
            coldest: coldest,
            transition: transition(in: day),
            whatToBring: whatToBring(in: day)
        )
    }

    /// The moment the day changes enough to matter, phrased as a sentence.
    ///
    /// One step on the scale is weather; two is a different day. The threshold
    /// is two, so "mild then cool" stays quiet and "mild then cold" does not.
    ///
    /// The drop is measured against the **warmest point so far**, not against
    /// the first reading. A real day often starts cool, warms up, and then
    /// turns — cool at eight, mild at one, cold at six — and against the first
    /// reading that day looks like a one-step change and says nothing, which is
    /// exactly the evening somebody walks home from underdressed.
    private static func transition(in day: WeatherDay) -> String? {
        guard let coldest = drop(in: day) else { return nil }
        return "it turns \(coldest.temperature.rawValue) around \(coldest.clockPhrase)."
    }

    /// The one thing to take. One, not a packing list — Hick's Law applies to
    /// a person already late. Rain wins over cold: a layer is a comfort, being
    /// caught out in the wet is the thing that ruins the day.
    private static func whatToBring(in day: WeatherDay) -> String? {
        if let rain = day.moments.first(where: { $0.isRaining == true }) {
            return "take something for the rain; it starts around \(rain.clockPhrase)."
        }
        guard let coldest = drop(in: day) else { return nil }
        return "take a layer for later; it is \(coldest.temperature.rawValue) by \(coldest.clockPhrase)."
    }

    /// The first later moment that is two or more steps below the warmest point
    /// before it, which is the one worth naming.
    private static func drop(in day: WeatherDay) -> WeatherMoment? {
        var warmestSoFar: Int?
        for moment in day.moments {
            if let peak = warmestSoFar, peak - rank(moment.temperature) >= 2 {
                return moment
            }
            warmestSoFar = max(warmestSoFar ?? rank(moment.temperature), rank(moment.temperature))
        }
        return nil
    }

    private static func rank(_ temperature: DayTemperature) -> Int {
        switch temperature {
        case .cold: 0
        case .cool: 1
        case .mild: 2
        case .warm: 3
        case .hot: 4
        }
    }
}

public extension DayPlan {
    /// A plan with the day's weather folded in.
    ///
    /// The outfit has to survive the *coldest* part of the day, not its
    /// average and not its start, so that is what the pre-mortem is given.
    /// An unknown day leaves `weather` nil, which the pre-mortem answers with
    /// an honest unknown rather than a pass.
    func withWeather(from provider: any WeatherProviding) -> DayPlan {
        var updated = self
        updated.weather = DayWeatherReasoner.read(provider).coldest
        return updated
    }
}
