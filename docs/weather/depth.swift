// How far away each point of a photograph is, for bake.py beside it (docs/weather/places.md, Adding a place): Apple's
// Core ML build of Depth Anything V2 Small (Hugging Face apple/coreml-depth-anything-v2-small, Apache 2.0). Neither
// the model (99 MB) nor this tool's binary is kept in the repo: build it into a folder of its own, with the model
// beside it in `model/DepthAnythingV2SmallF16.mlpackage`, which is compiled to .mlmodelc there the first time.
//
//   swiftc -O docs/weather/depth.swift -o <tools>/depth
//   <tools>/depth <image> <out.f32> [<image> <out.f32> …]
//
// Each image is squeezed to the model's input (518 × 392, nothing cropped) and its depth written as raw little-endian
// float32, row by row from the top, at the size printed for it ("<out> <width> <height>"). The values are INVERSE
// depth, and relative: larger is nearer, the sky about 0, with no fixed scale or zero from one picture to the next.
import CoreImage
import CoreML
import Foundation

let args = Array(CommandLine.arguments.dropFirst())
guard args.count >= 2, args.count % 2 == 0 else { fatalError("usage: depth <image> <out.f32> [<image> <out.f32> …]") }
let folder = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("model")
let compiled = folder.appendingPathComponent("DepthAnythingV2SmallF16.mlmodelc")
if !FileManager.default.fileExists(atPath: compiled.path) {
    let made = try MLModel.compileModel(at: folder.appendingPathComponent("DepthAnythingV2SmallF16.mlpackage"))
    try FileManager.default.moveItem(at: made, to: compiled)
}
let model = try MLModel(contentsOf: compiled)
let input = model.modelDescription.inputDescriptionsByName.first!, constraint = input.value.imageConstraint!
let output = model.modelDescription.outputDescriptionsByName.first!.key
for pair in stride(from: 0, to: args.count, by: 2) {
    // 2 is Vision's scaleFill: the whole picture squeezed to the input, nothing cropped.
    let image = try MLFeatureValue(imageAt: URL(fileURLWithPath: args[pair]), constraint: constraint, options: [.cropAndScale: 2])
    let result = try model.prediction(from: MLDictionaryFeatureProvider(dictionary: [input.key: image]))
    guard let buffer = result.featureValue(for: output)?.imageBufferValue else { fatalError("no depth image in the output") }
    // Whatever half- or full-float format it comes in, Core Image renders it to one float a pixel.
    let (w, h) = (CVPixelBufferGetWidth(buffer), CVPixelBufferGetHeight(buffer))
    var values = [Float](repeating: 0, count: w * h)
    CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()])
        .render(CIImage(cvPixelBuffer: buffer, options: [.colorSpace: NSNull()]), toBitmap: &values, rowBytes: w * 4,
                bounds: CGRect(x: 0, y: 0, width: w, height: h), format: .Rf, colorSpace: nil)
    try values.withUnsafeBufferPointer { Data(buffer: $0) }.write(to: URL(fileURLWithPath: args[pair + 1]))
    print(args[pair + 1], w, h)
}
