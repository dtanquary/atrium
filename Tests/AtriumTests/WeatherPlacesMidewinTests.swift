import Testing
@testable import Atrium

// Midewin prairie's own (docs/weather/places-midewin.md): `./test.sh WeatherPlaces` runs these.

/// Midewin's white flower heads are kept out of the seasons' regrade: its shader's test for grass has a limit on blue
/// over green, and a place that names none has the test as the source has it.
@Test func weatherPlacesMidewinKeepsItsFlowersFromTheSeasons() {
    let source = WeatherScene.groundShader, grass = "smoothstep(0.04, 0.12, albedo.g - albedo.b)"
    #expect(WeatherPlace.midewin.shader(source).contains(grass + " * (1.0 - smoothstep(0.4000, 0.6000, albedo.b / max(albedo.g, 0.01)))"))
    for place in WeatherPlace.all where place.grassBlue == nil { #expect(!place.shader(source).contains(grass + " * ")) }
}
