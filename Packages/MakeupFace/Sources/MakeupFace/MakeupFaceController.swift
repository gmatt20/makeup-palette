#if canImport(UIKit) && canImport(RealityKit)
import Combine
import Foundation
import MakeupCore
import RealityKit
import UIKit

public enum FacePreviewStatus: Equatable {
    case loading
    case ready
    case failed(String)
}

public enum FacePreviewError: LocalizedError {
    case asset(String)
    case notReady
    case busy

    public var errorDescription: String? {
        switch self {
        case .asset(let message): return message
        case .notReady: return "The face is not ready. Wait for loading or retry the failed load."
        case .busy: return "A makeup change is still being applied. Try again when it finishes."
        }
    }
}

/// Keep one controller above the app's folding/orientation layout.
@MainActor
public final class MakeupFaceController: ObservableObject {
    @Published public private(set) var look = MakeupLook()
    /// The light the face is drawn under. Not saved with the look.
    @Published public private(set) var light = LightGain.neutral
    @Published public var selectedTreatment: Treatment = .lipstick
    @Published public private(set) var status: FacePreviewStatus = .loading
    @Published public private(set) var isUpdating = false
    @Published public private(set) var showsOriginal = false
    @Published public private(set) var yaw: Float = 0
    @Published public private(set) var pitch: Float = 0
    @Published public private(set) var persistenceWarning: String?
    @Published public private(set) var commandError: String?

    public let supportedTreatments = Treatment.allCases
    let view: FaceRenderView
    /// Nil for ephemeral controllers (side-by-side previews) that never save or restore a look.
    private let store: LookStore?
    private let composer: MakeupTextureComposer?
    private let resources: URL?
    private let pivot = Entity()
    private var model: Entity?
    private var originalTexture: TextureResource?
    private var editedTexture: TextureResource?
    private var startedLoading = false

    /// Use a distinct URL when embedding multiple independent saved looks or running tests.
    /// Pass `persistsLook: false` for throwaway previews: nothing is restored or written to disk.
    public init(savedLookURL: URL? = nil, persistsLook: Bool = true) {
        if persistsLook {
            let url = savedLookURL ?? FileManager.default.urls(for: .applicationSupportDirectory,
                                                             in: .userDomainMask)[0]
                .appendingPathComponent("MakeupFace/latest-look.json")
            store = LookStore(url: url)
        } else {
            store = nil
        }
        // A stripped or mis-copied resource bundle must surface as a load failure, not a crash
        // and not a silently blank face (PRD section 7).
        // Folder is named "FaceAssets" (not "Resources"): a bundle subfolder
        // literally named "Resources" is a reserved bundle-layout name that
        // makes codesign reject the resource bundle on iOS.
        let bundled = Bundle.module.resourceURL?.appendingPathComponent("FaceAssets")
        resources = bundled
        // Shared per resource folder: the decoded atlas and mask coverage are identical for
        // every controller, so previews reuse them instead of decoding their own copies.
        composer = bundled.map(FaceAssetCache.composer(for:))
        view = FaceRenderView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(UIColor(red: 0.10, green: 0.085, blue: 0.10, alpha: 1))
        do { if let store { look = try store.load() } }
        catch {
            persistenceWarning = "The saved look could not be restored: \(error.localizedDescription) "
                + "The original face is shown. Your saved file remains untouched until you edit or reset."
        }
    }

    /// Reported through `status` instead of trapping, so the app shell can show a retry.
    private static let missingResources = FacePreviewError.asset(
        "The face resources are missing from the app bundle. Check that the package resources were copied.")

    /// Called automatically by MakeupFacePreview. A failed load may be retried explicitly.
    public func load() async {
        guard !startedLoading else { return }
        startedLoading = true
        status = .loading
        guard let resources, let composer else {
            status = .failed(Self.missingResources.localizedDescription)
            startedLoading = false
            return
        }
        do {
            let entity = try await FaceAssetCache.model(at: resources.appendingPathComponent("Face.usdz"))
            let originalTexture = try await FaceAssetCache.originalTexture(for: resources, composer: composer)
            let edited: TextureResource
            if look.treatments.isEmpty { edited = originalTexture }
            else {
                let image = try await composer.compose(look)
                edited = try TextureResource.generate(from: image, withName: nil,
                                                       options: .init(semantic: .color))
            }
            let bounds = entity.visualBounds(relativeTo: nil)
            let largest = max(bounds.extents.x, max(bounds.extents.y, bounds.extents.z))
            guard largest.isFinite, largest > 0 else {
                throw FacePreviewError.asset("The bundled model has no visible geometry.")
            }
            // Normalize once. The prepared USDZ is Y-up and faces +Z.
            let scale: Float = 2 / largest
            entity.scale *= SIMD3<Float>(repeating: scale)
            entity.position -= bounds.center * scale
            pivot.children.removeAll()
            pivot.addChild(entity)
            model = entity
            self.originalTexture = originalTexture
            editedTexture = edited
            applyTexture(showsOriginal ? originalTexture : edited)
            view.install(pivot: pivot, extents: bounds.extents * scale)
            applyOrientation()
            status = .ready
        } catch {
            status = .failed("Unable to load the face: \(error.localizedDescription)")
            startedLoading = false
        }
    }

    public func setMakeup(_ treatment: Treatment, color: MakeupColor, intensity: Double,
                          finish: Finish = .satin) async throws {
        let style = try MakeupStyle(color: color, intensity: intensity, finish: finish)
        var candidate = look
        candidate.set(treatment, style: style)
        try await commit(candidate)
    }

    public func clear(_ treatment: Treatment) async throws {
        var candidate = look
        candidate.clear(treatment)
        try await commit(candidate)
    }

    public func resetAll() async throws { try await commit(MakeupLook()) }

    /// Replaces the whole look in one composite. Prefer this over a series of `setMakeup` calls
    /// when several treatments change together: one texture is built instead of one per treatment.
    public func setLook(_ look: MakeupLook) async throws { try await commit(look) }

    /// Relights the face. Both the made-up and the bare ("original") textures are redrawn, so
    /// a before/after comparison stays under the same light.
    public func setLight(_ light: LightGain) async throws {
        guard light != self.light else { return }
        guard let composer, let resources else { throw Self.missingResources }
        guard status == .ready else { throw FacePreviewError.notReady }
        guard !isUpdating else { throw FacePreviewError.busy }
        isUpdating = true
        defer { isUpdating = false }
        do {
            let original: TextureResource
            if light == .neutral {
                original = try await FaceAssetCache.originalTexture(for: resources, composer: composer)
            } else {
                original = try TextureResource.generate(
                    from: try await composer.compose(MakeupLook(), light: light),
                    withName: nil, options: .init(semantic: .color))
            }
            let edited: TextureResource
            if look.treatments.isEmpty {
                edited = original
            } else {
                edited = try TextureResource.generate(
                    from: try await composer.compose(look, light: light),
                    withName: nil, options: .init(semantic: .color))
            }
            originalTexture = original
            editedTexture = edited
            self.light = light
            applyTexture(showsOriginal ? original : edited)
            commandError = nil
        } catch {
            commandError = error.localizedDescription
            throw error
        }
    }

    /// The portrait as currently rendered, for sharing. Nil until the face is ready and on screen.
    public func snapshot() async -> UIImage? {
        guard status == .ready, view.window != nil else { return nil }
        return await withCheckedContinuation { continuation in
            view.snapshot(saveToHDR: false) { continuation.resume(returning: $0) }
        }
    }

    /// Comparison never changes or saves makeup settings.
    public func setComparison(_ showOriginal: Bool) {
        showsOriginal = showOriginal
        if let texture = showOriginal ? originalTexture : editedTexture { applyTexture(texture) }
    }

    /// Radians relative to the front pose; invalid values are ignored.
    public func rotate(yaw: Float, pitch: Float) {
        guard yaw.isFinite, pitch.isFinite else { return }
        self.yaw = min(.pi / 3, max(-.pi / 3, yaw))
        self.pitch = min(.pi / 12, max(-.pi / 12, pitch))
        applyOrientation()
    }

    public func resetView() { rotate(yaw: 0, pitch: 0) }

    private func commit(_ candidate: MakeupLook) async throws {
        guard let composer else { throw Self.missingResources }
        guard status == .ready else { throw FacePreviewError.notReady }
        guard !isUpdating else { throw FacePreviewError.busy }
        isUpdating = true
        defer { isUpdating = false }
        do {
            let image = try await composer.compose(candidate, light: light)
            let texture = try TextureResource.generate(from: image, withName: nil,
                                                       options: .init(semantic: .color))
            // Save only after a complete texture exists. Failed commands keep the previous look visible.
            try store?.save(candidate)
            editedTexture = texture
            look = candidate
            if !showsOriginal { applyTexture(texture) }
            persistenceWarning = nil
            commandError = nil
        } catch {
            commandError = error.localizedDescription
            throw error
        }
    }

    private func applyOrientation() {
        pivot.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0])
            * simd_quatf(angle: pitch, axis: [1, 0, 0])
    }

    private func applyTexture(_ texture: TextureResource) {
        guard let model else { return }
        // UnlitMaterial.init(texture:) is the documented base-color entry point. Building the
        // color parameter by hand is not equivalent: MaterialColorParameter is an enum whose
        // texture case already takes a TextureResource.
        let material = UnlitMaterial(texture: texture)
        func apply(to entity: Entity) {
            if var component = entity.components[ModelComponent.self] {
                component.materials = component.materials.map { _ in material }
                entity.components.set(component)
            }
            for child in entity.children { apply(to: child) }
        }
        // Replace both diffuse and emissive source behavior consistently, including comparison.
        apply(to: model)
    }

}

/// Loads the heavy face assets once and shares them between controllers.
///
/// The portrait is ~558k triangles with a 2048² atlas. Side-by-side previews used to parse and
/// decode all of that per controller; now each controller gets a clone that shares the mesh,
/// plus the shared composer and bare-face texture.
@MainActor
enum FaceAssetCache {
    private static var models: [URL: Task<Entity, Error>] = [:]
    private static var composers: [URL: MakeupTextureComposer] = [:]
    private static var originals: [URL: TextureResource] = [:]

    static func composer(for resources: URL) -> MakeupTextureComposer {
        if let composer = composers[resources] { return composer }
        let composer = MakeupTextureComposer(resources: resources)
        composers[resources] = composer
        return composer
    }

    /// A fresh clone of the model at `url`. The unstructured task is not tied to any view's
    /// lifetime, so a layout change mid-load cannot cancel it for every waiting controller.
    static func model(at url: URL) async throws -> Entity {
        let load: Task<Entity, Error>
        if let existing = models[url] {
            load = existing
        } else {
            // Prefer the async initializer over a Combine publisher bridged through a
            // continuation: a cancelled continuation would never resume and block retry.
            load = Task { @MainActor in try await Entity(contentsOf: url) }
            models[url] = load
        }
        do {
            return try await load.value.clone(recursive: true)
        } catch {
            // Forget the failed load so a retry starts over.
            models[url] = nil
            throw error
        }
    }

    static func originalTexture(for resources: URL,
                                composer: MakeupTextureComposer) async throws -> TextureResource {
        if let texture = originals[resources] { return texture }
        let image = try await composer.compose(MakeupLook())
        let texture = try TextureResource.generate(from: image, withName: nil,
                                                   options: .init(semantic: .color))
        originals[resources] = texture
        return texture
    }
}

/// Resize changes camera framing without reloading the model or resetting the pivot.
@MainActor
final class FaceRenderView: ARView {
    private let faceCamera = PerspectiveCamera()
    private var modelExtents = SIMD3<Float>(repeating: 2)

    func install(pivot: Entity, extents: SIMD3<Float>) {
        scene.anchors.removeAll()
        let anchor = AnchorEntity(world: .zero)
        anchor.addChild(pivot)
        anchor.addChild(faceCamera)
        scene.addAnchor(anchor)
        modelExtents = extents
        faceCamera.camera.fieldOfViewInDegrees = 35
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }
        let aspect = Float(bounds.width / bounds.height)
        let halfHeight = max(modelExtents.y / 2, modelExtents.x / (2 * aspect))
        let distance = halfHeight / tan(Float.pi * 35 / 360) * 1.12 + modelExtents.z / 2
        faceCamera.look(at: .zero, from: [0, 0, distance], relativeTo: nil)
    }
}
#endif
