import SpriteKit
import Testing
@testable import Atrium

/// The pools' centres as the shader gets them, two to a column of `u_pools`.
@MainActor private func centres(_ scene: SKScene) throws -> [SIMD2<Float>] {
    let uniforms = scene.children.compactMap { ($0 as? SKSpriteNode)?.shader?.uniformNamed("u_pools") }
    let m = try #require(uniforms.first).matrixFloat4x4Value
    return [m.columns.0, m.columns.1, m.columns.2, m.columns.3].flatMap { [$0.lowHalf, $0.highHalf] }.dropLast(1)
}

/// Each load rolls its own start and paths, so two never open on the same picture.
@MainActor @Test func flowingGradientStartsSomewhereNew() throws {
    let size = CGSize(width: 300, height: 200)
    #expect(try centres(FlowingGradient(size: size)) != centres(FlowingGradient(size: size)))
}

/// Every palette has the seven pools the shader and the Settings swatches take by index, under a name of its own.
@Test func flowingGradientPalettesAreWhole() {
    #expect(FlowingGradient.palettes.allSatisfy { $0.pools.count == 7 })
    #expect(Set(FlowingGradient.palettes.map(\.name)).count == FlowingGradient.palettes.count)
}

/// Flowing Gradient asks where the Mac is only while it follows the day: not when shown in a view with Follow the day
/// at nothing, and as soon as the slider is raised.
@MainActor @Test func flowingGradientAsksWhereYouAreOnlyFollowingTheDay() {
    defer { UserDefaults.standard.removeObject(forKey: "gradient.followDay") }
    UserDefaults.standard.set(0.0, forKey: "gradient.followDay")
    let view = SKView(frame: CGRect(x: 0, y: 0, width: 378, height: 246)), scene = FlowingGradient(size: view.frame.size)
    view.presentScene(scene)
    #expect(!scene.located)
    UserDefaults.standard.set(0.7, forKey: "gradient.followDay")
    #expect(scene.located)
}
