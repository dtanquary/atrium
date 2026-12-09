import Testing
@testable import Atrium

// The Olympic coast's own (docs/weather/places-olympic.md): `./test.sh WeatherPlaces` runs these.

/// Snow is kept off the Olympic coast's sea: its shader's snow cover is cut by the water its map marks, and a place
/// without open water has the line as the source has it.
@Test func weatherPlacesOlympicKeepsSnowOffItsSea() {
    let source = WeatherScene.groundShader, cover = "smoothstep(thr - 0.05, thr + 0.05, lum) * min(u_snow * 3.0, 1.0)"
    #expect(WeatherPlace.olympic.shader(source).contains(cover + " * (1.0 - aux.b);"))
    for place in WeatherPlace.all where !place.openWater { #expect(place.shader(source).contains(cover + ";")) }
}
