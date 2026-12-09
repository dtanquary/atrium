import Testing
@testable import Atrium

// The Vermilion Cliffs (docs/weather/places-vermilion.md): `./test.sh WeatherPlaces` runs these.

/// Deep snow leaves the cliffs' dark faces bare: its line comes down to the place's `snowBare`, 0.385 less the 0.065
/// written here, where Fort Ord's goes on down past every brightness. Fort Ord's own snow lines stay as written.
@Test func weatherPlacesVermilionKeepsItsDarkRockBareUnderSnow() {
    #expect(WeatherPlace.vermilion.snowBare == 0.32)
    #expect(WeatherPlace.vermilion.changes.contains { $0 == ("- smoothstep(0.85, 1.0, u_snow);", "- 0.0650 * smoothstep(0.85, 1.0, u_snow);") })
    #expect(!WeatherPlace.fortOrd.changes.contains { $0.from.contains("u_snow") })
}
