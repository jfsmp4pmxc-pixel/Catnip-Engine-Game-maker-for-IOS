// EngineModel.swift — dữ liệu của trình soạn "Catnip Engine": cảnh (scene), đối tượng (node), hoàn tác/làm lại, lưu file.
// Cảnh lưu ở <dự án>/scene.cnscene (JSON). Chưa build/kiểm chứng.

import UIKit

extension Notification.Name {
    /// Cảnh hoặc vùng chọn đổi (object = EngineDocument).
    static let engineDocChanged = Notification.Name("catnip.engine.docChanged")
    /// Dòng mới cho console của engine (object = String).
    static let engineLog = Notification.Name("catnip.engine.log")
}

enum EngineNodeType: String, Codable, CaseIterable {
    case empty, sprite, shape, text, camera

    var title: String {
        switch self {
        case .empty: return "Rỗng"
        case .sprite: return "Sprite"
        case .shape: return "Hình khối"
        case .text: return "Chữ"
        case .camera: return "Camera"
        }
    }
    var symbol: String {
        switch self {
        case .empty: return "scope"
        case .sprite: return "photo"
        case .shape: return "square.fill"
        case .text: return "textformat"
        case .camera: return "video.fill"
        }
    }
}

struct EngineNode: Codable {
    var id: String = UUID().uuidString
    var name: String
    var type: EngineNodeType
    var x: Double = 0
    var y: Double = 0
    var rotation: Double = 0          // độ, chiều kim đồng hồ (trục y hướng xuống như LÖVE)
    var scaleX: Double = 1
    var scaleY: Double = 1
    var width: Double = 64
    var height: Double = 64
    var color: String = "#4f8cff"
    var visible: Bool = true
    var text: String = ""
    var components: [String] = []

    init(name: String, type: EngineNodeType) {
        self.name = name
        self.type = type
        switch type {
        case .camera: width = 360; height = 640; color = "#f5c542"
        case .text: width = 160; height = 40; color = "#ffffff"; text = "Xin chào"
        case .sprite: color = "#7ee787"
        case .empty: width = 24; height = 24
        case .shape: break
        }
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Đối tượng"
        type = try c.decodeIfPresent(EngineNodeType.self, forKey: .type) ?? .empty
        x = try c.decodeIfPresent(Double.self, forKey: .x) ?? 0
        y = try c.decodeIfPresent(Double.self, forKey: .y) ?? 0
        rotation = try c.decodeIfPresent(Double.self, forKey: .rotation) ?? 0
        scaleX = try c.decodeIfPresent(Double.self, forKey: .scaleX) ?? 1
        scaleY = try c.decodeIfPresent(Double.self, forKey: .scaleY) ?? 1
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? 64
        height = try c.decodeIfPresent(Double.self, forKey: .height) ?? 64
        color = try c.decodeIfPresent(String.self, forKey: .color) ?? "#4f8cff"
        visible = try c.decodeIfPresent(Bool.self, forKey: .visible) ?? true
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        components = try c.decodeIfPresent([String].self, forKey: .components) ?? []
    }

    private enum Keys: String, CodingKey {
        case id, name, type, x, y, rotation, scaleX, scaleY, width, height, color, visible, text, components
    }

    var uiColor: UIColor { UIColor(hex: color) ?? .systemBlue }
}

struct EngineScene: Codable {
    var name: String = "Cảnh chính"
    var width: Double = 360          // độ phân giải thiết kế (mặc định dọc, hợp điện thoại)
    var height: Double = 640
    var background: String = "#222b3a"
    var nodes: [EngineNode] = []

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Cảnh chính"
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? 360
        height = try c.decodeIfPresent(Double.self, forKey: .height) ?? 640
        background = try c.decodeIfPresent(String.self, forKey: .background) ?? "#222b3a"
        nodes = try c.decodeIfPresent([EngineNode].self, forKey: .nodes) ?? []
    }
    private enum Keys: String, CodingKey { case name, width, height, background, nodes }

    static func makeDefault() -> EngineScene {
        var s = EngineScene()
        var cam = EngineNode(name: "Main Camera", type: .camera)
        cam.width = s.width; cam.height = s.height
        var ground = EngineNode(name: "Ground", type: .shape)
        ground.y = 260; ground.width = 360; ground.height = 48; ground.color = "#8b949e"
        var player = EngineNode(name: "Player", type: .sprite)
        player.y = 196; player.width = 48; player.height = 64; player.components = ["Collider", "Script"]
        var title = EngineNode(name: "Tiêu đề", type: .text)
        title.y = -240; title.text = "Catnip Engine"
        s.nodes = [cam, ground, player, title]
        return s
    }
}

enum EngineSceneStore {
    static func url(_ project: String) -> URL {
        ProjectStore.shared.projectURL(project).appendingPathComponent("scene.cnscene")
    }
    static func load(_ project: String) -> EngineScene {
        if let data = try? Data(contentsOf: url(project)),
           let s = try? JSONDecoder().decode(EngineScene.self, from: data) { return s }
        return EngineScene.makeDefault()
    }
    static func save(_ scene: EngineScene, project: String) {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(scene) { try? data.write(to: url(project), options: .atomic) }
    }
}

/// Tài liệu đang soạn: cảnh + vùng chọn + hoàn tác. Mọi thay đổi phát `.engineDocChanged`.
final class EngineDocument {
    let project: String
    private(set) var scene: EngineScene
    var selectedID: String? { didSet { if oldValue != selectedID { notify() } } }
    private var undoStack: [EngineScene] = []
    private var redoStack: [EngineScene] = []
    private var saveWork: DispatchWorkItem?
    private(set) var dirty = false

    init(project: String) {
        self.project = project
        self.scene = EngineSceneStore.load(project)
        if !FileManager.default.fileExists(atPath: EngineSceneStore.url(project).path) { EngineSceneStore.save(scene, project: project) }
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var selected: EngineNode? { scene.nodes.first { $0.id == selectedID } }
    func index(of id: String) -> Int? { scene.nodes.firstIndex { $0.id == id } }

    func notify() { NotificationCenter.default.post(name: .engineDocChanged, object: self) }

    /// Gọi trước một chuỗi thay đổi (bắt đầu kéo, bắt đầu gõ) để có điểm hoàn tác.
    func beginChange() {
        undoStack.append(scene)
        if undoStack.count > 100 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    /// Sửa cảnh tại chỗ (không tạo điểm hoàn tác; gọi `beginChange()` trước nếu cần).
    func mutate(_ body: (inout EngineScene) -> Void) {
        body(&scene)
        dirty = true
        scheduleSave()
        notify()
    }

    func updateNode(_ id: String, _ body: (inout EngineNode) -> Void) {
        guard let i = index(of: id) else { return }
        mutate { body(&$0.nodes[i]) }
    }

    func add(_ type: EngineNodeType) {
        beginChange()
        var n = EngineNode(name: uniqueName(type.title), type: type)
        if type == .camera { n.width = scene.width; n.height = scene.height }
        scene.nodes.append(n)
        selectedID = n.id
        mutate { _ in }
        log("Thêm \(type.title): \(n.name)")
    }

    func duplicate(_ id: String) {
        guard let i = index(of: id) else { return }
        beginChange()
        var n = scene.nodes[i]
        n.id = UUID().uuidString
        n.name = uniqueName(n.name)
        n.x += 24; n.y += 24
        scene.nodes.insert(n, at: i + 1)
        selectedID = n.id
        mutate { _ in }
    }

    func delete(_ id: String) {
        guard let i = index(of: id) else { return }
        beginChange()
        let name = scene.nodes[i].name
        scene.nodes.remove(at: i)
        if selectedID == id { selectedID = nil }
        mutate { _ in }
        log("Xoá \(name)")
    }

    /// Đổi thứ tự vẽ (lên trên = vẽ sau cùng).
    func move(_ id: String, by delta: Int) {
        guard let i = index(of: id) else { return }
        let j = min(max(i + delta, 0), scene.nodes.count - 1)
        guard i != j else { return }
        beginChange()
        mutate { s in let n = s.nodes.remove(at: i); s.nodes.insert(n, at: j) }
    }

    func undo() {
        guard let prev = undoStack.popLast() else { return }
        redoStack.append(scene)
        scene = prev
        if let s = selectedID, index(of: s) == nil { selectedID = nil }
        dirty = true; scheduleSave(); notify()
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(scene)
        scene = next
        if let s = selectedID, index(of: s) == nil { selectedID = nil }
        dirty = true; scheduleSave(); notify()
    }

    private func uniqueName(_ base: String) -> String {
        let names = Set(scene.nodes.map { $0.name })
        if !names.contains(base) { return base }
        var k = 2
        while names.contains("\(base) \(k)") { k += 1 }
        return "\(base) \(k)"
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: w)
    }

    func saveNow() {
        saveWork?.cancel()
        guard dirty else { return }
        EngineSceneStore.save(scene, project: project)
        dirty = false
    }

    func log(_ s: String) { NotificationCenter.default.post(name: .engineLog, object: s) }
}

extension UIColor {
    /// "#rrggbb" của màu (bỏ alpha); dùng cho UIColorWell.
    var engineHex: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02x%02x%02x", Int(round(r * 255)), Int(round(g * 255)), Int(round(b * 255)))
    }
}
