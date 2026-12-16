import SwiftUI
import UIKit
import SceneKit

// MARK: - Interaction

/// How much camera control a 3D avatar preview accepts.
enum AvatarInteraction {
    /// Purely presentational, like a profile thumbnail.
    case none
    /// Only horizontal drags rotate, so vertical drags still scroll a parent ScrollView.
    case horizontal
    /// Full orbit: horizontal drag rotates, vertical drag tilts, pinch zooms.
    case full
}

// MARK: - Live view

/// A real-time, rotatable 3D avatar built from a public `AvatarConfiguration`.
///
/// Roblox does not expose its avatar meshes or textures to anonymous clients,
/// so the model is assembled locally from the parts the public API does give
/// us: body colors, scale values, equipped asset types, and catalog artwork
/// sampled for accent colors.
struct Avatar3DView: UIViewRepresentable {
    var configuration: AvatarConfiguration
    var interaction: AvatarInteraction = .none
    var autoRotate: Bool = false
    var showsFloor: Bool = false

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero, options: nil)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.allowsCameraControl = false
        context.coordinator.attach(
            view: view,
            configuration: configuration,
            interaction: interaction,
            autoRotate: autoRotate,
            showsFloor: showsFloor
        )
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.apply(
            configuration: configuration,
            interaction: interaction,
            autoRotate: autoRotate,
            showsFloor: showsFloor
        )
    }

    static func dismantleUIView(_ view: SCNView, coordinator: Coordinator) {
        coordinator.stop()
    }

    // MARK: Coordinator

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private weak var view: SCNView?
        private var assembly: AvatarRig.Assembly?
        private let spinNode = SCNNode()
        private var configuration: AvatarConfiguration?
        private var interaction: AvatarInteraction = .none
        private var autoRotate = false
        private var showsFloor = false

        private var yaw: Float = 0.36
        private var pitch: Float = 0.10
        private var zoom: CGFloat = 1
        private var pinchStart: CGFloat = 1
        private var baseDistance: CGFloat = 10
        private var idleWork: DispatchWorkItem?
        private var pan: UIPanGestureRecognizer?
        private var pinch: UIPinchGestureRecognizer?

        func attach(
            view: SCNView,
            configuration: AvatarConfiguration,
            interaction: AvatarInteraction,
            autoRotate: Bool,
            showsFloor: Bool
        ) {
            self.view = view
            self.interaction = interaction
            self.autoRotate = autoRotate
            self.showsFloor = showsFloor

            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            pan.delegate = self
            pan.maximumNumberOfTouches = 1
            view.addGestureRecognizer(pan)
            self.pan = pan

            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
            pinch.delegate = self
            view.addGestureRecognizer(pinch)
            self.pinch = pinch

            rebuild(configuration: configuration)
            updateGestureState()
        }

        func apply(
            configuration: AvatarConfiguration,
            interaction: AvatarInteraction,
            autoRotate: Bool,
            showsFloor: Bool
        ) {
            let needsRebuild = self.configuration != configuration || self.showsFloor != showsFloor
            self.interaction = interaction
            self.autoRotate = autoRotate
            self.showsFloor = showsFloor
            if needsRebuild {
                rebuild(configuration: configuration)
            }
            updateGestureState()
            if let view {
                view.preferredFramesPerSecond = (autoRotate || interaction != .none) ? 60 : 20
                view.isPlaying = true
            }
        }

        func stop() {
            idleWork?.cancel()
            idleWork = nil
            spinNode.removeAllActions()
            view?.isPlaying = false
        }

        private func rebuild(configuration: AvatarConfiguration) {
            guard let view else { return }
            idleWork?.cancel()
            spinNode.removeAllActions()
            for child in spinNode.childNodes {
                child.removeFromParentNode()
            }

            let assembly = AvatarRig.make(
                configuration: configuration,
                background: nil,
                showsFloor: showsFloor
            )
            view.scene = assembly.scene
            assembly.scene.rootNode.addChildNode(spinNode)
            spinNode.addChildNode(assembly.rig)
            view.pointOfView = assembly.camera
            // Keep drawing even when the avatar is still, or SceneKit leaves a blank view.
            view.preferredFramesPerSecond = (autoRotate || interaction != .none) ? 60 : 20
            view.isPlaying = true

            self.assembly = assembly
            self.configuration = configuration
            self.baseDistance = assembly.height * 2.15

            assembly.rig.eulerAngles = SCNVector3(x: 0, y: yaw, z: 0)
            placeCamera()
            sampleColors(for: configuration)
            if autoRotate {
                startSpin()
            }
        }

        private func updateGestureState() {
            pan?.isEnabled = interaction != .none
            pinch?.isEnabled = interaction != .none
            view?.isUserInteractionEnabled = interaction != .none
        }

        // MARK: Camera

        private func placeCamera() {
            guard let assembly else { return }
            let distance = baseDistance * zoom
            let center = SCNVector3(x: 0, y: Float(assembly.height * 0.52), z: 0)
            let elevation = sin(pitch) * Float(distance)
            let depth = cos(pitch) * Float(distance)
            assembly.camera.position = SCNVector3(x: 0, y: center.y + elevation, z: depth)
            assembly.camera.look(
                at: center,
                up: SCNVector3(x: 0, y: 1, z: 0),
                localFront: SCNVector3(x: 0, y: 0, z: -1)
            )
        }

        // MARK: Spin

        private func startSpin() {
            guard autoRotate else { return }
            spinNode.removeAction(forKey: "spin")
            spinNode.runAction(
                .repeatForever(.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 30)),
                forKey: "spin"
            )
            view?.isPlaying = true
        }

        private func suspendSpin() {
            idleWork?.cancel()
            idleWork = nil
            spinNode.removeAction(forKey: "spin")
        }

        private func scheduleSpin() {
            idleWork?.cancel()
            guard autoRotate else { return }
            let work = DispatchWorkItem { [weak self] in self?.startSpin() }
            idleWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
        }

        // MARK: Colors

        private func sampleColors(for configuration: AvatarConfiguration) {
            guard let tints = assembly?.tints else { return }
            for asset in configuration.assets
            where asset.thumbnailURL != nil && tints[asset.id] != nil {
                AvatarColorStore.shared.color(for: asset) { [weak self] assetID, color in
                    self?.paint(color, for: assetID)
                }
            }
        }

        private func paint(_ color: UIColor, for assetID: Int) {
            guard let targets = assembly?.tints[assetID] else { return }
            for target in targets {
                target.material.diffuse.contents = AvatarRig.blend(
                    base: target.base,
                    overlay: color,
                    amount: target.amount
                )
            }
        }

        // MARK: Gestures

        @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let view, interaction != .none else { return }
            switch gesture.state {
            case .began:
                suspendSpin()
            case .changed:
                let delta = gesture.translation(in: view)
                yaw += Float(delta.x) * 0.011
                if let rig = assembly?.rig {
                    rig.eulerAngles.y = yaw
                }
                if interaction == .full {
                    pitch = min(max(pitch + Float(delta.y) * 0.004, -0.22), 0.72)
                    placeCamera()
                }
                gesture.setTranslation(.zero, in: view)
            case .ended, .cancelled, .failed:
                scheduleSpin()
            default:
                break
            }
        }

        @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            guard interaction != .none else { return }
            switch gesture.state {
            case .began:
                pinchStart = zoom
                suspendSpin()
            case .changed:
                zoom = min(max(pinchStart / gesture.scale, 0.55), 1.5)
                placeCamera()
            case .ended, .cancelled, .failed:
                scheduleSpin()
            default:
                break
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard interaction != .none else { return false }
            guard interaction == .horizontal,
                  let pan = gestureRecognizer as? UIPanGestureRecognizer,
                  let view else {
                return true
            }
            let velocity = pan.velocity(in: view)
            return abs(velocity.x) > abs(velocity.y) * 1.4
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }
    }
}

// MARK: - Official render

/// Avatar tab portrait: interactive 3D like the Roblox mobile avatar editor.
/// Flat thumbnail renders are only used when there is no configuration to build from.
struct RobloxAvatarPortrait: View {
    var imageURL: URL?
    var configuration: AvatarConfiguration
    var height: CGFloat = 340
    var interaction: AvatarInteraction = .horizontal

    private var hasRenderableBody: Bool {
        configuration != .standard || !configuration.assets.isEmpty
    }

    var body: some View {
        Group {
            if hasRenderableBody {
                AvatarStage(
                    configuration: configuration,
                    height: height,
                    interaction: interaction
                )
            } else if let imageURL {
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0xF5F7FA), Color(hex: 0xE6EAF0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    RemoteImage(
                        url: imageURL,
                        contentMode: .fit,
                        placeholderIcon: .person,
                        showsPlaceholderBackground: false
                    )
                    .padding(.horizontal, 36)
                    .padding(.vertical, 10)
                    .accessibilityLabel("Avatar")
                }
                .frame(height: height)
                .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
            } else {
                AvatarStage(
                    configuration: configuration,
                    height: height,
                    interaction: interaction
                )
            }
        }
    }
}

// MARK: - Stage

/// The avatar the way the mobile app shows it: a character standing in frame
/// that you turn with a sideways drag. Flat renders are only a last resort
/// when there is no body data to build from.
struct AvatarStage: View {
    var configuration: AvatarConfiguration
    var height: CGFloat = 340
    var interaction: AvatarInteraction = .horizontal

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    RobloxColor.forHex(configuration.bodyColors.torso).opacity(0.55),
                    RobloxColor.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(.white.opacity(0.06))
                .frame(width: 250, height: 250)
                .offset(x: 100, y: -80)

            Avatar3DView(
                configuration: configuration,
                interaction: interaction,
                autoRotate: false,
                showsFloor: true
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .accessibilityElement()
            .accessibilityLabel("Avatar")
            .accessibilityValue(interaction == .none ? "3D avatar" : "Drag sideways to turn, pinch to zoom")

            if interaction != .none {
                VStack {
                    Spacer()
                    Text("Drag to turn")
                        .font(RobloxFont.medium(9.5))
                        .foregroundStyle(.white.opacity(0.5))
                        .padding(.bottom, 11)
                }
                .allowsHitTesting(false)
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
    }
}

// MARK: - Rig

enum AvatarRig {
    /// A material that should be recolored when an asset's artwork is sampled.
    ///
    /// `base` and `amount` describe how the sampled color is blended into the
    /// material's starting color. Accessory pieces use `amount: 1`.
    struct Tint {
        let material: SCNMaterial
        let base: UIColor
        let amount: CGFloat
    }

    struct Assembly {
        let scene: SCNScene
        let rig: SCNNode
        let camera: SCNNode
        let height: CGFloat
        let tints: [Int: [Tint]]
    }

    // MARK: Blending

    static func blend(base: UIColor, overlay: UIColor, amount: CGFloat) -> UIColor {
        var baseRed: CGFloat = 0
        var baseGreen: CGFloat = 0
        var baseBlue: CGFloat = 0
        var overRed: CGFloat = 0
        var overGreen: CGFloat = 0
        var overBlue: CGFloat = 0

        guard base.getRed(&baseRed, green: &baseGreen, blue: &baseBlue, alpha: nil),
              overlay.getRed(&overRed, green: &overGreen, blue: &overBlue, alpha: nil) else {
            return overlay
        }

        let ratio = min(max(amount, 0), 1)
        return UIColor(
            red: baseRed + (overRed - baseRed) * ratio,
            green: baseGreen + (overGreen - baseGreen) * ratio,
            blue: baseBlue + (overBlue - baseBlue) * ratio,
            alpha: 1
        )
    }

    // MARK: Assembly

    static func make(
        configuration: AvatarConfiguration,
        background: UIColor?,
        showsFloor: Bool
    ) -> Assembly {
        let scene = SCNScene()
        scene.background.contents = background ?? UIColor.clear

        let dims = Dimensions(configuration: configuration)
        let rig = SCNNode()
        rig.name = "avatar"
        scene.rootNode.addChildNode(rig)

        var tints: [Int: [Tint]] = [:]

        let headColor = color(from: configuration.bodyColors.head)
        let torsoColor = color(from: configuration.bodyColors.torso)
        let leftArmColor = color(from: configuration.bodyColors.leftArm)
        let rightArmColor = color(from: configuration.bodyColors.rightArm)
        let leftLegColor = color(from: configuration.bodyColors.leftLeg)
        let rightLegColor = color(from: configuration.bodyColors.rightLeg)

        // Torso
        let torsoMaterial = material(torsoColor)
        let torso = part(
            width: dims.torsoW,
            height: dims.torsoH,
            depth: dims.torsoD,
            materials: [torsoMaterial],
            chamfer: dims.torsoH * 0.04,
            name: "torso"
        )
        torso.position = vector(0, dims.torsoBottom + dims.torsoH / 2, 0)
        rig.addChildNode(torso)

        // Head
        let headMaterial = material(headColor)
        let head = part(
            width: dims.headW,
            height: dims.headH,
            depth: dims.headD,
            materials: [headMaterial],
            chamfer: dims.headH * 0.10,
            name: "head"
        )
        head.position = vector(0, dims.headCenter, 0)
        rig.addChildNode(head)

        let face = makeFace(width: dims.headW, height: dims.headH)
        face.position = vector(0, dims.headH * 0.02, dims.headD / 2 + 0.006)
        head.addChildNode(face)

        // Neck
        let neck = part(
            width: dims.headW * 0.34,
            height: dims.neckH,
            depth: dims.headD * 0.34,
            materials: [material(headColor)],
            chamfer: dims.neckH * 0.3,
            name: "neck"
        )
        neck.position = vector(0, dims.torsoTop + dims.neckH / 2, 0)
        rig.addChildNode(neck)

        // Arms
        let leftArmMaterial = material(leftArmColor)
        let leftArm = part(
            width: dims.armW,
            height: dims.armH,
            depth: dims.armD,
            materials: [leftArmMaterial],
            chamfer: dims.armW * 0.10,
            name: "left-arm"
        )
        leftArm.position = vector(dims.torsoW / 2 + dims.armW / 2 + 0.01, dims.armCenter, 0)
        rig.addChildNode(leftArm)

        let rightArmMaterial = material(rightArmColor)
        let rightArm = part(
            width: dims.armW,
            height: dims.armH,
            depth: dims.armD,
            materials: [rightArmMaterial],
            chamfer: dims.armW * 0.10,
            name: "right-arm"
        )
        rightArm.position = vector(-(dims.torsoW / 2 + dims.armW / 2 + 0.01), dims.armCenter, 0)
        rig.addChildNode(rightArm)

        // Legs
        let leftLegMaterial = material(leftLegColor)
        let leftLeg = part(
            width: dims.legW,
            height: dims.legH,
            depth: dims.legD,
            materials: [leftLegMaterial],
            chamfer: dims.legW * 0.10,
            name: "left-leg"
        )
        leftLeg.position = vector(dims.legW / 2 + 0.015, dims.legH / 2, 0)
        rig.addChildNode(leftLeg)

        let rightLegMaterial = material(rightLegColor)
        let rightLeg = part(
            width: dims.legW,
            height: dims.legH,
            depth: dims.legD,
            materials: [rightLegMaterial],
            chamfer: dims.legW * 0.10,
            name: "right-leg"
        )
        rightLeg.position = vector(-(dims.legW / 2 + 0.015), dims.legH / 2, 0)
        rig.addChildNode(rightLeg)

        // R15 joints
        if configuration.playerAvatarType.uppercased() == "R15" {
            let joints: [(CGFloat, CGFloat, CGFloat, UIColor)] = [
                (dims.torsoW / 2 - 0.02, dims.torsoTop - dims.armW * 0.35, dims.armW * 0.34, leftArmColor),
                (-(dims.torsoW / 2 - 0.02), dims.torsoTop - dims.armW * 0.35, dims.armW * 0.34, rightArmColor),
                (dims.legW * 0.5, dims.torsoBottom + dims.legW * 0.22, dims.legW * 0.28, leftLegColor),
                (-(dims.legW * 0.5), dims.torsoBottom + dims.legW * 0.22, dims.legW * 0.28, rightLegColor)
            ]
            for (x, y, radius, jointColor) in joints {
                let sphere = SCNSphere(radius: radius)
                sphere.segmentCount = 18
                sphere.materials = [material(jointColor)]
                let node = SCNNode(geometry: sphere)
                node.position = vector(x, y, 0)
                rig.addChildNode(node)
            }
        }

        // Clothing
        if let shirt = configuration.assets.first(where: { $0.assetTypeID == 11 || $0.assetTypeID == 2 }) {
            let accent = fallbackAccent(for: shirt, base: UIColor(hex: 0x2F4B6E))
            let torsoAmount: CGFloat = shirt.assetTypeID == 2 ? 0.6 : 0.88
            addTint(&tints, asset: shirt, material: torsoMaterial, base: torsoColor, amount: torsoAmount)
            addTint(&tints, asset: shirt, material: leftArmMaterial, base: leftArmColor, amount: 0.5)
            addTint(&tints, asset: shirt, material: rightArmMaterial, base: rightArmColor, amount: 0.5)
            paint(tints[shirt.id], with: accent)
        }

        if let pants = configuration.assets.first(where: { $0.assetTypeID == 12 }) {
            let accent = fallbackAccent(for: pants, base: UIColor(hex: 0x30343C))
            addTint(&tints, asset: pants, material: leftLegMaterial, base: leftLegColor, amount: 0.9)
            addTint(&tints, asset: pants, material: rightLegMaterial, base: rightLegColor, amount: 0.9)
            paint(tints[pants.id], with: accent)
        }

        // Hats
        let hats = configuration.assets.filter { $0.assetTypeID == 8 }
        for (index, hat) in hats.prefix(2).enumerated() {
            let accent = fallbackAccent(for: hat, base: UIColor(hex: 0x24242C))
            let node = makeHat(width: dims.headW, height: dims.headH, color: accent)
            node.position = vector(
                0,
                dims.headBottom + dims.headH + CGFloat(index) * dims.headH * 0.18,
                0
            )
            rig.addChildNode(node)
            register(node, asset: hat, tints: &tints)
        }

        // Hair
        if let hair = configuration.assets.first(where: { $0.assetTypeID == 41 }) {
            let accent = fallbackAccent(for: hair, base: UIColor(hex: 0x3B2A20))
            let node = makeHair(
                headWidth: dims.headW,
                headHeight: dims.headH,
                headDepth: dims.headD,
                color: accent
            )
            node.position = vector(0, dims.headCenter, 0)
            rig.addChildNode(node)
            register(node, asset: hair, tints: &tints)
        }

        // Face accessories (glasses and similar)
        if let faceAccessory = configuration.assets.first(where: { $0.assetTypeID == 42 }) {
            let accent = fallbackAccent(for: faceAccessory, base: UIColor(hex: 0x1E1E24))
            let node = makeGlasses(
                headWidth: dims.headW,
                headHeight: dims.headH,
                headDepth: dims.headD,
                color: accent
            )
            node.position = vector(0, dims.headCenter + dims.headH * 0.14, 0)
            rig.addChildNode(node)
            register(node, asset: faceAccessory, tints: &tints)
        }

        // Neck accessories
        if let necklace = configuration.assets.first(where: { $0.assetTypeID == 43 }) {
            let accent = fallbackAccent(for: necklace, base: UIColor(hex: 0xC9A227))
            let torus = SCNTorus(ringRadius: dims.torsoW * 0.22, pipeRadius: 0.04)
            torus.ringSegmentCount = 36
            torus.pipeSegmentCount = 10
            torus.materials = [material(accent)]
            let node = SCNNode(geometry: torus)
            node.position = vector(0, dims.torsoTop - 0.02, 0)
            rig.addChildNode(node)
            register(node, asset: necklace, tints: &tints)
        }

        // Shoulder accessories
        if let shoulders = configuration.assets.first(where: { $0.assetTypeID == 44 }) {
            let accent = fallbackAccent(for: shoulders, base: UIColor(hex: 0x3E4A63))
            for side in [-1.0, 1.0] {
                let pad = part(
                    width: dims.armW * 0.9,
                    height: dims.armW * 0.34,
                    depth: dims.armD * 0.9,
                    materials: [material(accent)],
                    chamfer: 0.03,
                    name: "shoulder"
                )
                pad.position = vector(
                    CGFloat(side) * (dims.torsoW / 2 + dims.armW * 0.35),
                    dims.torsoTop - 0.03,
                    0
                )
                rig.addChildNode(pad)
                register(pad, asset: shoulders, tints: &tints)
            }
        }

        // Front accessories
        if let front = configuration.assets.first(where: { $0.assetTypeID == 45 }) {
            let accent = fallbackAccent(for: front, base: UIColor(hex: 0x6B4A2F))
            let node = part(
                width: dims.torsoW * 0.55,
                height: dims.torsoH * 0.42,
                depth: 0.06,
                materials: [material(accent)],
                chamfer: 0.02,
                name: "front-accessory"
            )
            node.position = vector(
                0,
                dims.torsoBottom + dims.torsoH * 0.62,
                dims.torsoD / 2 + 0.035
            )
            rig.addChildNode(node)
            register(node, asset: front, tints: &tints)
        }

        // Back accessories
        if let back = configuration.assets.first(where: { $0.assetTypeID == 46 }) {
            let accent = fallbackAccent(for: back, base: UIColor(hex: 0x4B5563))
            let node = part(
                width: dims.torsoW * 0.62,
                height: dims.torsoH * 0.7,
                depth: 0.12,
                materials: [material(accent)],
                chamfer: 0.03,
                name: "back-accessory"
            )
            node.position = vector(
                0,
                dims.torsoBottom + dims.torsoH * 0.55,
                -(dims.torsoD / 2 + 0.06)
            )
            rig.addChildNode(node)
            register(node, asset: back, tints: &tints)
        }

        // Waist accessories
        if let waist = configuration.assets.first(where: { $0.assetTypeID == 47 }) {
            let accent = fallbackAccent(for: waist, base: UIColor(hex: 0x2B2B31))
            let node = part(
                width: dims.torsoW * 0.86,
                height: 0.10,
                depth: dims.torsoD * 0.96,
                materials: [material(accent)],
                chamfer: 0.02,
                name: "waist-accessory"
            )
            node.position = vector(0, dims.torsoBottom + 0.05, 0)
            rig.addChildNode(node)
            register(node, asset: waist, tints: &tints)
        }

        // Apply any artwork colors that were cached from earlier previews.
        for (assetID, targets) in tints {
            guard let cached = AvatarColorStore.shared.cachedColor(for: assetID) else { continue }
            for target in targets {
                target.material.diffuse.contents = blend(
                    base: target.base,
                    overlay: cached,
                    amount: target.amount
                )
            }
        }

        // Lights
        let center = vector(0, dims.totalHeight * 0.52, 0)
        addLight(
            to: scene,
            type: .ambient,
            color: UIColor(white: 1, alpha: 1),
            intensity: 340,
            position: nil,
            target: nil
        )
        addLight(
            to: scene,
            type: .directional,
            color: UIColor(hex: 0xFFF4E6),
            intensity: 820,
            position: vector(6, dims.totalHeight * 1.25, 7),
            target: center
        )
        addLight(
            to: scene,
            type: .omni,
            color: UIColor(hex: 0xDCE8FF),
            intensity: 240,
            position: vector(-5, dims.totalHeight * 0.9, 4),
            target: center
        )
        addLight(
            to: scene,
            type: .directional,
            color: UIColor(hex: 0xE8F0FF),
            intensity: 320,
            position: vector(-4, dims.totalHeight * 0.95, -8),
            target: center
        )

        // Floor shadow
        if showsFloor {
            let plane = SCNPlane(width: dims.torsoW * 3.6, height: dims.torsoW * 2.4)
            let shadowMaterial = SCNMaterial()
            shadowMaterial.diffuse.contents = shadowTexture
            shadowMaterial.lightingModel = .constant
            shadowMaterial.isDoubleSided = true
            shadowMaterial.writesToDepthBuffer = false
            shadowMaterial.blendMode = .alpha
            plane.materials = [shadowMaterial]
            let node = SCNNode(geometry: plane)
            node.eulerAngles.x = -Float.pi / 2
            node.position = vector(0, 0.004, 0)
            scene.rootNode.addChildNode(node)
        }

        // Camera
        let cameraNode = SCNNode()
        let camera = SCNCamera()
        camera.fieldOfView = 30
        camera.projectionDirection = .vertical
        camera.zNear = 0.1
        camera.zFar = 120
        cameraNode.camera = camera
        scene.rootNode.addChildNode(cameraNode)

        let distance = dims.totalHeight * 2.15
        let pitch: Float = 0.10
        cameraNode.position = SCNVector3(
            x: 0,
            y: center.y + sin(pitch) * Float(distance),
            z: cos(pitch) * Float(distance)
        )
        cameraNode.look(
            at: center,
            up: SCNVector3(x: 0, y: 1, z: 0),
            localFront: SCNVector3(x: 0, y: 0, z: -1)
        )

        return Assembly(
            scene: scene,
            rig: rig,
            camera: cameraNode,
            height: dims.totalHeight,
            tints: tints
        )
    }

    // MARK: Dimensions

    struct Dimensions {
        let torsoW: CGFloat
        let torsoH: CGFloat
        let torsoD: CGFloat
        let headW: CGFloat
        let headH: CGFloat
        let headD: CGFloat
        let armW: CGFloat
        let armH: CGFloat
        let armD: CGFloat
        let legW: CGFloat
        let legH: CGFloat
        let legD: CGFloat
        let neckH: CGFloat = 0.10

        var torsoBottom: CGFloat { legH }
        var torsoTop: CGFloat { legH + torsoH }
        var headBottom: CGFloat { torsoTop + neckH }
        var headCenter: CGFloat { headBottom + headH / 2 }
        var totalHeight: CGFloat { headBottom + headH }
        var armCenter: CGFloat { torsoTop - armH / 2 - 0.03 }

        init(configuration: AvatarConfiguration) {
            let scales = configuration.scales
            let height = AvatarRig.clamp(CGFloat(scales.height), 0.7, 1.3)
            let width = AvatarRig.clamp(CGFloat(scales.width), 0.7, 1.3)
            let head = AvatarRig.clamp(CGFloat(scales.head), 0.7, 1.3)
            let depth = AvatarRig.clamp(CGFloat(scales.depth), 0.7, 1.3)
            let proportion = AvatarRig.clamp(CGFloat(scales.proportion), 0, 1)
            let body = AvatarRig.clamp(CGFloat(scales.bodyType), 0, 1)

            legW = 0.90 * width
            legD = 0.92 * depth
            legH = 1.90 * height * (1 + 0.16 * proportion)

            torsoW = 2.00 * width * (1 - 0.12 * body)
            torsoH = 2.00 * height * (1 - 0.10 * proportion)
            torsoD = 1.05 * depth * (1 - 0.06 * body)

            armW = 0.64 * width * (1 - 0.16 * body)
            armD = 0.76 * depth
            armH = 1.90 * height * (1 + 0.04 * proportion)

            headW = 1.28 * head * (0.96 + 0.04 * width)
            headH = 1.18 * head
            headD = 1.14 * head * depth
        }
    }

    // MARK: Pieces

    private static func makeFace(width: CGFloat, height: CGFloat) -> SCNNode {
        let plane = SCNPlane(width: width * 0.76, height: height * 0.60)
        let faceMaterial = SCNMaterial()
        faceMaterial.diffuse.contents = AvatarFaceTexture.image
        faceMaterial.lightingModel = .constant
        faceMaterial.isDoubleSided = false
        faceMaterial.writesToDepthBuffer = false
        plane.materials = [faceMaterial]
        return SCNNode(geometry: plane)
    }

    private static func makeHat(width: CGFloat, height: CGFloat, color: UIColor) -> SCNNode {
        let container = SCNNode()
        let crownHeight = height * 0.34

        let crown = SCNCylinder(radius: width * 0.40, height: crownHeight)
        crown.radialSegmentCount = 28
        crown.materials = [material(color)]
        let crownNode = SCNNode(geometry: crown)
        crownNode.position = vector(0, crownHeight / 2, 0)
        container.addChildNode(crownNode)

        let brim = SCNCylinder(radius: width * 0.60, height: 0.045)
        brim.radialSegmentCount = 36
        brim.materials = [material(color)]
        let brimNode = SCNNode(geometry: brim)
        brimNode.position = vector(0, 0.02, 0.02)
        container.addChildNode(brimNode)

        return container
    }

    private static func makeHair(
        headWidth: CGFloat,
        headHeight: CGFloat,
        headDepth: CGFloat,
        color: UIColor
    ) -> SCNNode {
        let container = SCNNode()

        let shell = part(
            width: headWidth * 1.05,
            height: headHeight * 0.62,
            depth: headDepth * 1.03,
            materials: [material(color)],
            chamfer: headHeight * 0.10,
            name: "hair-shell"
        )
        shell.position = vector(0, headHeight * 0.22, -0.01)
        container.addChildNode(shell)

        let fringe = part(
            width: headWidth * 0.94,
            height: headHeight * 0.18,
            depth: 0.07,
            materials: [material(color)],
            chamfer: 0.02,
            name: "hair-fringe"
        )
        fringe.position = vector(0, headHeight * 0.34, headDepth / 2 - 0.02)
        container.addChildNode(fringe)

        return container
    }

    private static func makeGlasses(
        headWidth: CGFloat,
        headHeight: CGFloat,
        headDepth: CGFloat,
        color: UIColor
    ) -> SCNNode {
        let container = SCNNode()
        let lensWidth = headWidth * 0.30
        let lensHeight = headHeight * 0.13

        for side in [-1.0, 1.0] {
            let lens = part(
                width: lensWidth,
                height: lensHeight,
                depth: 0.035,
                materials: [material(color)],
                chamfer: 0.012,
                name: "lens"
            )
            lens.position = vector(CGFloat(side) * headWidth * 0.20, 0, headDepth / 2 + 0.02)
            container.addChildNode(lens)
        }

        let bridge = part(
            width: headWidth * 0.16,
            height: 0.03,
            depth: 0.03,
            materials: [material(color)],
            chamfer: 0.008,
            name: "bridge"
        )
        bridge.position = vector(0, 0, headDepth / 2 + 0.02)
        container.addChildNode(bridge)

        return container
    }

    // MARK: Helpers

    private static func part(
        width: CGFloat,
        height: CGFloat,
        depth: CGFloat,
        materials: [SCNMaterial],
        chamfer: CGFloat,
        name: String
    ) -> SCNNode {
        let radius = min(max(chamfer, 0), min(width, min(height, depth)) * 0.45)
        let geometry = SCNBox(width: width, height: height, length: depth, chamferRadius: radius)
        geometry.materials = materials
        let node = SCNNode(geometry: geometry)
        node.name = name
        return node
    }

    private static func material(_ color: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .lambert
        material.diffuse.contents = color
        material.locksAmbientWithDiffuse = true
        material.isDoubleSided = false
        return material
    }

    private static func addLight(
        to scene: SCNScene,
        type: SCNLight.LightType,
        color: UIColor,
        intensity: CGFloat,
        position: SCNVector3?,
        target: SCNVector3?
    ) {
        let light = SCNLight()
        light.type = type
        light.color = color
        light.intensity = intensity

        let node = SCNNode()
        node.light = light
        if let position {
            node.position = position
        }
        scene.rootNode.addChildNode(node)
        if let target {
            node.look(at: target)
        }
    }

    private static func addTint(
        _ tints: inout [Int: [Tint]],
        asset: AvatarAsset,
        material: SCNMaterial,
        base: UIColor,
        amount: CGFloat
    ) {
        tints[asset.id, default: []].append(Tint(material: material, base: base, amount: amount))
    }

    private static func register(
        _ node: SCNNode,
        asset: AvatarAsset,
        tints: inout [Int: [Tint]]
    ) {
        for material in materials(in: node) {
            tints[asset.id, default: []].append(Tint(material: material, base: .white, amount: 1))
        }
    }

    private static func materials(in node: SCNNode) -> [SCNMaterial] {
        var result: [SCNMaterial] = []
        if let geometry = node.geometry {
            result.append(contentsOf: geometry.materials)
        }
        node.enumerateChildNodes { child, _ in
            if let geometry = child.geometry {
                result.append(contentsOf: geometry.materials)
            }
        }
        return result
    }

    private static func paint(_ targets: [Tint]?, with color: UIColor) {
        guard let targets else { return }
        for target in targets {
            target.material.diffuse.contents = blend(
                base: target.base,
                overlay: color,
                amount: target.amount
            )
        }
    }

    private static func color(from hex: String) -> UIColor {
        UIColor(bloxHex: hex) ?? UIColor(white: 0.6, alpha: 1)
    }

    private static func fallbackAccent(for asset: AvatarAsset, base: UIColor) -> UIColor {
        // Deterministic hue per asset id so pieces stay visually distinct even
        // when the catalog artwork cannot be sampled.
        let hue = CGFloat(abs(asset.id * 37 % 360)) / 360
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        if base.getHue(nil, saturation: &saturation, brightness: &brightness, alpha: &alpha) {
            return UIColor(hue: hue, saturation: max(saturation, 0.25), brightness: brightness, alpha: 1)
        }
        return base
    }

    private static func vector(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> SCNVector3 {
        SCNVector3(x: Float(x), y: Float(y), z: Float(z))
    }

    private static func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        min(max(value, lower), upper)
    }

    // MARK: Textures

    private static let shadowTexture: UIImage = {
        let size = CGSize(width: 256, height: 256)
        return UIGraphicsImageRenderer(size: size).image { context in
            let cg = context.cgContext
            let colors = [
                UIColor.black.withAlphaComponent(0.30).cgColor,
                UIColor.black.withAlphaComponent(0.0).cgColor
            ] as CFArray
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 1]
            ) else { return }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            cg.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 4,
                endCenter: center,
                endRadius: size.width / 2,
                options: []
            )
        }
    }()
}

// MARK: - Face texture

enum AvatarFaceTexture {
    static let image: UIImage = makeImage()

    private static func makeImage() -> UIImage {
        let size = CGSize(width: 220, height: 170)
        return UIGraphicsImageRenderer(size: size).image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor.black.withAlphaComponent(0.78).cgColor)

            let eyeWidth = size.width * 0.13
            let eyeHeight = size.height * 0.15
            cg.fillEllipse(in: CGRect(
                x: size.width * 0.27,
                y: size.height * 0.30,
                width: eyeWidth,
                height: eyeHeight
            ))
            cg.fillEllipse(in: CGRect(
                x: size.width * 0.60,
                y: size.height * 0.30,
                width: eyeWidth,
                height: eyeHeight
            ))

            cg.setStrokeColor(UIColor.black.withAlphaComponent(0.70).cgColor)
            cg.setLineWidth(size.width * 0.035)
            cg.setLineCap(.round)

            let smile = UIBezierPath()
            smile.move(to: CGPoint(x: size.width * 0.34, y: size.height * 0.62))
            smile.addQuadCurve(
                to: CGPoint(x: size.width * 0.66, y: size.height * 0.62),
                controlPoint: CGPoint(x: size.width * 0.50, y: size.height * 0.82)
            )
            cg.addPath(smile.cgPath)
            cg.strokePath()
        }
    }
}

// MARK: - Colors

/// Samples catalog artwork so equipped items tint the 3D preview with their
/// real dominant color instead of an arbitrary placeholder.
final class AvatarColorStore {
    static let shared = AvatarColorStore()

    private let cache = NSCache<NSNumber, UIColor>()
    private let session: URLSession
    private let lock = NSLock()
    private var pending: [Int: [(Int, UIColor) -> Void]] = [:]

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 12
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        session = URLSession(configuration: configuration)
    }

    func cachedColor(for assetID: Int) -> UIColor? {
        cache.object(forKey: NSNumber(value: assetID))
    }

    func color(for asset: AvatarAsset, completion: @escaping (Int, UIColor) -> Void) {
        if let cached = cachedColor(for: asset.id) {
            completion(asset.id, cached)
            return
        }
        guard let url = asset.thumbnailURL else { return }

        lock.lock()
        if pending[asset.id] != nil {
            pending[asset.id]?.append(completion)
            lock.unlock()
            return
        }
        pending[asset.id] = [completion]
        lock.unlock()

        session.dataTask(with: url) { [weak self] data, _, _ in
            guard let self else { return }

            guard let data,
                  let image = UIImage(data: data),
                  let color = Self.averageColor(of: image) else {
                self.lock.lock()
                self.pending.removeValue(forKey: asset.id)
                self.lock.unlock()
                return
            }

            self.cache.setObject(color, forKey: NSNumber(value: asset.id))

            self.lock.lock()
            let handlers = self.pending.removeValue(forKey: asset.id) ?? []
            self.lock.unlock()

            DispatchQueue.main.async {
                for handler in handlers {
                    handler(asset.id, color)
                }
            }
        }.resume()
    }

    private static func averageColor(of image: UIImage) -> UIColor? {
        guard let cgImage = image.cgImage else { return nil }

        let width = 16
        let height = 16
        let byteCount = width * height * 4
        let pixels = UnsafeMutablePointer<UInt8>.allocate(capacity: byteCount)
        pixels.initialize(repeating: 0, count: byteCount)
        defer { pixels.deallocate() }

        guard let context = CGContext(
            data: pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var count: CGFloat = 0

        for index in stride(from: 0, to: byteCount, by: 4) {
            let alpha = CGFloat(pixels[index + 3]) / 255
            guard alpha > 0.6 else { continue }
            red += (CGFloat(pixels[index]) / 255) / alpha
            green += (CGFloat(pixels[index + 1]) / 255) / alpha
            blue += (CGFloat(pixels[index + 2]) / 255) / alpha
            count += 1
        }

        guard count > 0 else { return nil }
        return UIColor(
            red: min(red / count, 1),
            green: min(green / count, 1),
            blue: min(blue / count, 1),
            alpha: 1
        )
    }
}

// MARK: - Hex color

extension UIColor {
    convenience init?(bloxHex: String) {
        let cleaned = bloxHex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            return nil
        }
        self.init(hex: value)
    }
}
