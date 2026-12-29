import SwiftUI
import MetalKit

// The live view and the offline frame checks use the same textures and pipeline.
final class OceanRenderer {
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let bays: [MTLTexture]
    fileprivate var device: MTLDevice { queue.device }

    init?(bays images: [CGImage]) {
        guard !images.isEmpty, let gpu = MTLCreateSystemDefaultDevice(),
              let queue = gpu.makeCommandQueue() else { return nil }
        self.queue = queue
        do {
            #if os(macOS)
            // The command-line preview does not require the Xcode Metal toolchain.
            let url = Bundle.main.url(forResource: "Water", withExtension: "metal")
                ?? URL(fileURLWithPath: "Tidefall/Water.metal")
            let source = try String(contentsOf: url, encoding: .utf8)
            let library = try gpu.makeLibrary(source: source, options: nil)
            #else
            guard let library = gpu.makeDefaultLibrary() else { return nil }
            #endif
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "tidalTriangle")
            descriptor.fragmentFunction = library.makeFunction(name: "tidalWater")
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline = try gpu.makeRenderPipelineState(descriptor: descriptor)
            let loader = MTKTextureLoader(device: gpu)
            bays = try images.map { image in
                try loader.newTexture(cgImage: image, options: [
                    .SRGB: false, .origin: MTKTextureLoader.Origin.topLeft.rawValue, .generateMipmaps: true
                ])
            }
        } catch {
            print("Unable to initialize the ocean renderer: \(error)")
            return nil
        }
    }

    fileprivate func encode(_ frame: OceanFrame, into texture: MTLTexture) -> MTLCommandBuffer? {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard bays.indices.contains(frame.zone), let command = queue.makeCommandBuffer(),
              let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentTexture(bays[frame.zone], index: 0)
        encoder.setFragmentTexture(bays[min(frame.zone + 1, bays.count - 1)], index: 1)
        withUnsafeBytes(of: (frame.optics, frame.movement, frame.viewport, frame.fork, frame.wake)) { bytes in
            encoder.setFragmentBytes(bytes.baseAddress!, length: bytes.count, index: 0)
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        return command
    }

    // Only offscreen tests synchronously read a frame back from the GPU.
    func snapshot(_ frame: OceanFrame, width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0 else { return nil }
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm,
            width: width, height: height, mipmapped: false)
        desc.usage = .renderTarget
        desc.storageMode = .private
        let stride = (width * 4 + 255) & ~255
        guard let texture = device.makeTexture(descriptor: desc),
              let buffer = device.makeBuffer(length: stride * height, options: .storageModeShared),
              let command = encode(frame, into: texture),
              let blit = command.makeBlitCommandEncoder() else { return nil }
        blit.copy(from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(),
                  sourceSize: MTLSize(width: width, height: height, depth: 1),
                  to: buffer, destinationOffset: 0, destinationBytesPerRow: stride,
                  destinationBytesPerImage: stride * height)
        blit.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(bytes: buffer.contents(), count: buffer.length) as CFData)
        else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: stride, space: space,
                       bitmapInfo: [.byteOrder32Little, CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue)],
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

@MainActor
struct OceanLayer {
    let frame: OceanFrame
    let renderer: OceanRenderer

    // SwiftUI retains the coordinator. MTKView only holds a weak delegate.
    final class Coordinator: NSObject, MTKViewDelegate {
        var layer: OceanLayer
        init(_ layer: OceanLayer) { self.layer = layer }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard view.window != nil, !view.bounds.isEmpty else { return }
            #if os(macOS)
            let native = view.convertToBacking(view.bounds).size
            #else
            let native = CGSize(width: view.bounds.width * view.contentScaleFactor,
                                height: view.bounds.height * view.contentScaleFactor)
            #endif
            let scale = min(1, 2200 / max(native.width, native.height))
            let size = CGSize(width: max(1, (native.width * scale).rounded()),
                              height: max(1, (native.height * scale).rounded()))
            if view.drawableSize != size { view.drawableSize = size }
            guard let drawable = view.currentDrawable,
                  let command = layer.renderer.encode(layer.frame, into: drawable.texture) else { return }
            command.present(drawable)
            command.commit()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    private func makeView(_ coordinator: Coordinator) -> MTKView {
        let view = MTKView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), device: renderer.device)
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        view.autoResizeDrawable = false
        view.colorPixelFormat = .bgra8Unorm
        #if os(macOS)
        view.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        #else
        view.isUserInteractionEnabled = false
        #endif
        view.delegate = coordinator
        return view
    }
}

#if os(macOS)
extension OceanLayer: NSViewRepresentable {
    func makeNSView(context: Context) -> MTKView { makeView(context.coordinator) }
    func updateNSView(_ view: MTKView, context: Context) {
        context.coordinator.layer = self
        view.needsDisplay = true
    }
}
#else
extension OceanLayer: UIViewRepresentable {
    func makeUIView(context: Context) -> MTKView { makeView(context.coordinator) }
    func updateUIView(_ view: MTKView, context: Context) {
        context.coordinator.layer = self
        view.setNeedsDisplay()
    }
}
#endif
