// EngineCanvas.swift — khung nhìn cảnh (viewport) của Catnip Engine: lưới, trục, đối tượng, gizmo, cử chỉ cảm ứng.
//  • 1 ngón: chọn / kéo đối tượng (theo công cụ), kéo nền để cuộn; 2 ngón: cuộn + chụm để thu phóng.
//  • Chạm đôi vào nền: đưa cảnh về giữa khung. Chưa build/kiểm chứng.

import UIKit

enum EngineTool: Int, CaseIterable {
    case hand, move, rotate, scale
    var symbol: String {
        switch self {
        case .hand: return "hand.raised.fill"
        case .move: return "arrow.up.and.down.and.arrow.left.and.right"
        case .rotate: return "arrow.triangle.2.circlepath"
        case .scale: return "arrow.up.left.and.arrow.down.right"
        }
    }
    var title: String {
        switch self {
        case .hand: return "Cuộn khung nhìn"
        case .move: return "Di chuyển"
        case .rotate: return "Xoay"
        case .scale: return "Thu phóng"
        }
    }
}

final class EngineCanvasView: UIView, UIGestureRecognizerDelegate {
    let doc: EngineDocument
    var tool: EngineTool = .move { didSet { setNeedsDisplay() } }
    var snap = true { didSet { setNeedsDisplay() } }
    var showGrid = true { didSet { setNeedsDisplay() } }
    var playMode = false { didSet { fitIfNeeded(force: true); setNeedsDisplay() } }
    var onViewChanged: (() -> Void)?
    /// Người dùng chạm chọn một đối tượng trên khung nhìn (nil = chạm nền).
    var onTapSelect: ((EngineNode?) -> Void)?

    private(set) var zoom: CGFloat = 1
    private var origin: CGPoint = .zero          // vị trí màn hình của gốc toạ độ cảnh (0,0)
    private var didInitialFit = false
    private let gridStep: Double = 32

    // trạng thái kéo
    private enum Drag { case none, pan, move, rotate, scale }
    private var drag: Drag = .none
    private var dragID: String?
    private var startNode: EngineNode?
    private var startTouchWorld: CGPoint = .zero
    private var startTouchScreen: CGPoint = .zero
    private var pinchStartZoom: CGFloat = 1
    private var panStartOrigin: CGPoint = .zero
    fileprivate var lastCursorClick: TimeInterval = 0

    init(doc: EngineDocument) {
        self.doc = doc
        super.init(frame: .zero)
        contentMode = .redraw
        clipsToBounds = true
        isMultipleTouchEnabled = true

        let one = UIPanGestureRecognizer(target: self, action: #selector(onePan(_:)))
        one.minimumNumberOfTouches = 1; one.maximumNumberOfTouches = 1
        let two = UIPanGestureRecognizer(target: self, action: #selector(twoPan(_:)))
        two.minimumNumberOfTouches = 2; two.maximumNumberOfTouches = 2
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        let dbl = UITapGestureRecognizer(target: self, action: #selector(doubleTapped(_:)))
        dbl.numberOfTapsRequired = 2
        tap.require(toFail: dbl)
        for g in [one, two, pinch, tap, dbl] as [UIGestureRecognizer] { g.delegate = self; addGestureRecognizer(g) }

        NotificationCenter.default.addObserver(self, selector: #selector(docChanged), name: .engineDocChanged, object: doc)
    }
    required init?(coder: NSCoder) { fatalError() }

    @objc private func docChanged() { setNeedsDisplay() }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        (g is UIPinchGestureRecognizer && other is UIPanGestureRecognizer) || (g is UIPanGestureRecognizer && other is UIPinchGestureRecognizer)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if !didInitialFit, bounds.width > 10 { didInitialFit = true; resetView() }
        else if playMode { fitIfNeeded(force: true) }
    }

    // MARK: Khung nhìn

    /// Đưa khung màn hình game vào giữa, vừa với vùng hiển thị.
    func resetView() {
        let s = doc.scene
        let margin: CGFloat = playMode ? 12 : 48
        let availW = max(bounds.width - margin * 2, 50), availH = max(bounds.height - margin * 2, 50)
        zoom = min(availW / CGFloat(s.width), availH / CGFloat(s.height), 2)
        zoom = max(zoom, 0.1)
        origin = CGPoint(x: bounds.midX, y: bounds.midY)
        setNeedsDisplay()
        onViewChanged?()
    }

    private func fitIfNeeded(force: Bool) { if force, bounds.width > 10 { resetView() } }

    private func toScreen(_ p: CGPoint) -> CGPoint { CGPoint(x: origin.x + p.x * zoom, y: origin.y + p.y * zoom) }
    private func toWorld(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - origin.x) / zoom, y: (p.y - origin.y) / zoom) }

    func zoomBy(_ factor: CGFloat, around p: CGPoint? = nil) {
        let c = p ?? CGPoint(x: bounds.midX, y: bounds.midY)
        let w = toWorld(c)
        zoom = min(max(zoom * factor, 0.1), 8)
        origin = CGPoint(x: c.x - w.x * zoom, y: c.y - w.y * zoom)
        setNeedsDisplay()
        onViewChanged?()
    }

    // MARK: Vẽ

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let t = Appearance.theme
        let s = doc.scene

        (playMode ? UIColor.black : t.bgColor).setFill()
        ctx.fill(bounds)

        // khung màn hình game
        let frameRect = CGRect(x: origin.x - CGFloat(s.width) / 2 * zoom, y: origin.y - CGFloat(s.height) / 2 * zoom,
                               width: CGFloat(s.width) * zoom, height: CGFloat(s.height) * zoom)
        (UIColor(hex: s.background) ?? t.bg2Color).setFill()
        ctx.fill(frameRect)

        if showGrid && !playMode { drawGrid(ctx, t) }

        ctx.saveGState()
        if playMode { ctx.clip(to: frameRect) }
        for n in s.nodes where n.visible { drawNode(ctx, n, t) }
        ctx.restoreGState()

        if !playMode {
            t.accentColor.withAlphaComponent(0.55).setStroke()
            ctx.setLineWidth(1)
            ctx.setLineDash(phase: 0, lengths: [6, 4])
            ctx.stroke(frameRect)
            ctx.setLineDash(phase: 0, lengths: [])
            drawAxes(ctx)
            if let sel = doc.selected, sel.visible { drawSelection(ctx, sel, t) }
        }
    }

    private func drawGrid(_ ctx: CGContext, _ t: Theme) {
        var step = CGFloat(gridStep) * zoom
        var mult = 1
        while step < 14 { step *= 2; mult *= 2 }
        let major = step * 4
        let minX = bounds.minX, maxX = bounds.maxX, minY = bounds.minY, maxY = bounds.maxY
        func lines(_ st: CGFloat, _ color: UIColor, _ w: CGFloat) {
            color.setStroke(); ctx.setLineWidth(w)
            var x = origin.x.truncatingRemainder(dividingBy: st); if x < 0 { x += st }
            while x <= maxX { ctx.move(to: CGPoint(x: x, y: minY)); ctx.addLine(to: CGPoint(x: x, y: maxY)); x += st }
            var y = origin.y.truncatingRemainder(dividingBy: st); if y < 0 { y += st }
            while y <= maxY { ctx.move(to: CGPoint(x: minX, y: y)); ctx.addLine(to: CGPoint(x: maxX, y: y)); y += st }
            ctx.strokePath()
        }
        lines(step, t.borderColor.withAlphaComponent(0.25), 0.5)
        lines(major, t.borderColor.withAlphaComponent(0.55), 0.8)
        _ = mult
    }

    private func drawAxes(_ ctx: CGContext) {
        ctx.setLineWidth(1.5)
        UIColor.systemRed.withAlphaComponent(0.8).setStroke()
        ctx.move(to: CGPoint(x: bounds.minX, y: origin.y)); ctx.addLine(to: CGPoint(x: bounds.maxX, y: origin.y)); ctx.strokePath()
        UIColor.systemGreen.withAlphaComponent(0.8).setStroke()
        ctx.move(to: CGPoint(x: origin.x, y: bounds.minY)); ctx.addLine(to: CGPoint(x: origin.x, y: bounds.maxY)); ctx.strokePath()
    }

    private func nodeSize(_ n: EngineNode) -> CGSize {
        CGSize(width: CGFloat(abs(n.width * n.scaleX)) * zoom, height: CGFloat(abs(n.height * n.scaleY)) * zoom)
    }

    private func drawNode(_ ctx: CGContext, _ n: EngineNode, _ t: Theme) {
        let c = toScreen(CGPoint(x: n.x, y: n.y))
        let size = nodeSize(n)
        ctx.saveGState()
        ctx.translateBy(x: c.x, y: c.y)
        ctx.rotate(by: CGFloat(n.rotation) * .pi / 180)
        let r = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
        switch n.type {
        case .shape:
            n.uiColor.setFill()
            UIBezierPath(roundedRect: r, cornerRadius: min(6 * zoom, size.height / 2)).fill()
        case .sprite:
            n.uiColor.withAlphaComponent(0.25).setFill()
            let p = UIBezierPath(roundedRect: r, cornerRadius: 4 * zoom)
            p.fill()
            n.uiColor.setStroke(); p.lineWidth = 1.5; p.stroke()
            if let img = UIImage(systemName: "photo")?.withTintColor(n.uiColor, renderingMode: .alwaysOriginal) {
                let k = min(size.width, size.height) * 0.5
                img.draw(in: CGRect(x: -k / 2, y: -k / 2, width: k, height: k))
            }
        case .text:
            let font = UIFont.systemFont(ofSize: max(8, min(size.height * 0.7, 64)), weight: .semibold)
            let str = NSAttributedString(string: n.text.isEmpty ? "Chữ" : n.text,
                                         attributes: [.font: font, .foregroundColor: n.uiColor])
            let sz = str.size()
            str.draw(at: CGPoint(x: -sz.width / 2, y: -sz.height / 2))
        case .camera:
            n.uiColor.setStroke()
            let p = UIBezierPath(rect: r); p.lineWidth = 1.5; p.setLineDash([8, 5], count: 2, phase: 0); p.stroke()
            if let img = UIImage(systemName: "video.fill")?.withTintColor(n.uiColor, renderingMode: .alwaysOriginal) {
                img.draw(in: CGRect(x: r.minX + 6, y: r.minY + 6, width: 22, height: 16))
            }
        case .empty:
            t.mutedColor.setStroke()
            let k = max(10, min(size.width, 40))
            ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: -k / 2, y: 0)); ctx.addLine(to: CGPoint(x: k / 2, y: 0))
            ctx.move(to: CGPoint(x: 0, y: -k / 2)); ctx.addLine(to: CGPoint(x: 0, y: k / 2))
            ctx.strokePath()
        }
        ctx.restoreGState()
        if !playMode && zoom > 0.35 && n.type != .text {
            let label = NSAttributedString(string: n.name, attributes: [.font: UIFont.systemFont(ofSize: 10, weight: .medium),
                                                                         .foregroundColor: t.mutedColor])
            let sz = label.size()
            label.draw(at: CGPoint(x: c.x - sz.width / 2, y: c.y + max(size.height, size.width) / 2 + 3))
        }
    }

    private func handleRadius() -> CGFloat { 14 }

    /// Điểm tay nắm của công cụ xoay/thu phóng (màn hình), tính theo node.
    private func handlePoint(_ n: EngineNode) -> CGPoint {
        let c = toScreen(CGPoint(x: n.x, y: n.y))
        let size = nodeSize(n)
        let rad = CGFloat(n.rotation) * .pi / 180
        switch tool {
        case .rotate:
            let d = max(size.height / 2 + 36, 56)
            return CGPoint(x: c.x + sin(rad) * d, y: c.y - cos(rad) * d)     // phía trên đối tượng (theo hướng xoay)
        default:
            let hw = size.width / 2, hh = size.height / 2
            return CGPoint(x: c.x + hw * cos(rad) - hh * sin(rad), y: c.y + hw * sin(rad) + hh * cos(rad))   // góc dưới-phải
        }
    }

    private func drawSelection(_ ctx: CGContext, _ n: EngineNode, _ t: Theme) {
        let c = toScreen(CGPoint(x: n.x, y: n.y))
        let size = nodeSize(n)
        ctx.saveGState()
        ctx.translateBy(x: c.x, y: c.y)
        ctx.rotate(by: CGFloat(n.rotation) * .pi / 180)
        let r = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
        t.accentColor.setStroke()
        let p = UIBezierPath(rect: r.insetBy(dx: -2, dy: -2)); p.lineWidth = 1.5; p.stroke()
        ctx.restoreGState()

        switch tool {
        case .move:
            // mũi tên X (đỏ) và Y (xanh lá), đầu to để chạm dễ
            ctx.setLineWidth(2.5)
            UIColor.systemRed.setStroke(); UIColor.systemRed.setFill()
            ctx.move(to: c); ctx.addLine(to: CGPoint(x: c.x + 52, y: c.y)); ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: c.x + 52 - 6, y: c.y - 6, width: 12, height: 12))
            UIColor.systemGreen.setStroke(); UIColor.systemGreen.setFill()
            ctx.move(to: c); ctx.addLine(to: CGPoint(x: c.x, y: c.y + 52)); ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: c.x - 6, y: c.y + 52 - 6, width: 12, height: 12))
        case .rotate, .scale:
            let h = handlePoint(n)
            t.accentColor.setStroke(); ctx.setLineWidth(1)
            ctx.move(to: c); ctx.addLine(to: h); ctx.strokePath()
            t.accentColor.setFill()
            ctx.fillEllipse(in: CGRect(x: h.x - 8, y: h.y - 8, width: 16, height: 16))
            UIColor.white.setFill()
            ctx.fillEllipse(in: CGRect(x: h.x - 3, y: h.y - 3, width: 6, height: 6))
        case .hand: break
        }
    }

    // MARK: Chọn

    private func hitTest(world p: CGPoint) -> EngineNode? {
        for n in doc.scene.nodes.reversed() where n.visible {
            let dx = p.x - CGFloat(n.x), dy = p.y - CGFloat(n.y)
            let rad = -CGFloat(n.rotation) * .pi / 180
            let lx = dx * cos(rad) - dy * sin(rad), ly = dx * sin(rad) + dy * cos(rad)
            var hw = CGFloat(abs(n.width * n.scaleX)) / 2, hh = CGFloat(abs(n.height * n.scaleY)) / 2
            let minHalf = 14 / zoom                       // vùng chạm tối thiểu ~28pt
            hw = max(hw, minHalf); hh = max(hh, minHalf)
            if n.type == .camera {                         // camera: chỉ chạm gần viền/biểu tượng để không che đối tượng khác
                let nearEdge = abs(abs(lx) - hw) < 12 / zoom || abs(abs(ly) - hh) < 12 / zoom
                if nearEdge && abs(lx) <= hw + 12 / zoom && abs(ly) <= hh + 12 / zoom { return n }
                continue
            }
            if abs(lx) <= hw && abs(ly) <= hh { return n }
        }
        return nil
    }

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        guard !playMode else { return }
        let hit = hitTest(world: toWorld(g.location(in: self)))
        doc.selectedID = hit?.id
        onTapSelect?(hit)
    }

    @objc private func doubleTapped(_ g: UITapGestureRecognizer) {
        guard !playMode else { return }
        if hitTest(world: toWorld(g.location(in: self))) == nil { resetView() }
    }

    // MARK: Kéo

    @objc private func onePan(_ g: UIPanGestureRecognizer) {
        let p = g.location(in: self)
        switch g.state {
        case .began: beginPan(at: p)
        case .changed: updatePan(translation: g.translation(in: self), at: p)
        case .ended, .cancelled, .failed: endPan()
        default: break
        }
    }

    private func beginPan(at p: CGPoint) {
        do {
            startTouchScreen = p
            startTouchWorld = toWorld(p)
            panStartOrigin = origin
            drag = .pan
            dragID = nil
            if !playMode && tool != .hand {
                // tay nắm của đối tượng đang chọn có ưu tiên (xoay/thu phóng)
                if let sel = doc.selected, tool == .rotate || tool == .scale {
                    let h = handlePoint(sel)
                    if hypot(h.x - p.x, h.y - p.y) < 30 {
                        doc.beginChange()
                        drag = tool == .rotate ? .rotate : .scale
                        dragID = sel.id; startNode = sel
                        return
                    }
                }
                var target = doc.selected.flatMap { sel -> EngineNode? in
                    // chạm vào thân đối tượng đang chọn (hoặc gần mũi tên) → kéo nó dù có đối tượng khác chồng lên
                    let c = toScreen(CGPoint(x: sel.x, y: sel.y))
                    if hypot(c.x - p.x, c.y - p.y) < 60 { return sel }
                    return hitTest(world: startTouchWorld)?.id == sel.id ? sel : nil
                }
                if target == nil { target = hitTest(world: startTouchWorld) }
                if let n = target {
                    doc.selectedID = n.id
                    doc.beginChange()
                    dragID = n.id; startNode = n
                    drag = tool == .move ? .move : (tool == .rotate ? .rotate : .scale)
                }
            }
        }
    }

    private func updatePan(translation tr: CGPoint, at p: CGPoint) {
        do {
            switch drag {
            case .pan:
                origin = CGPoint(x: panStartOrigin.x + tr.x, y: panStartOrigin.y + tr.y)
                setNeedsDisplay()
            case .move:
                guard let id = dragID, let sn = startNode else { return }
                var nx = sn.x + Double(tr.x / zoom), ny = sn.y + Double(tr.y / zoom)
                if snap { nx = (nx / gridStep).rounded() * gridStep; ny = (ny / gridStep).rounded() * gridStep }
                doc.updateNode(id) { $0.x = nx; $0.y = ny }
            case .rotate:
                guard let id = dragID, let sn = startNode else { return }
                let c = toScreen(CGPoint(x: sn.x, y: sn.y))
                let a0 = atan2(startTouchScreen.y - c.y, startTouchScreen.x - c.x)
                let a1 = atan2(p.y - c.y, p.x - c.x)
                var deg = sn.rotation + Double((a1 - a0) * 180 / .pi)
                if snap { deg = (deg / 15).rounded() * 15 }
                doc.updateNode(id) { $0.rotation = deg.truncatingRemainder(dividingBy: 360) }
            case .scale:
                guard let id = dragID, let sn = startNode else { return }
                let c = toScreen(CGPoint(x: sn.x, y: sn.y))
                let d0 = max(hypot(startTouchScreen.x - c.x, startTouchScreen.y - c.y), 10)
                let d1 = hypot(p.x - c.x, p.y - c.y)
                var k = Double(d1 / d0)
                if snap { k = (k * 10).rounded() / 10 }
                k = max(k, 0.05)
                doc.updateNode(id) { $0.scaleX = sn.scaleX * k; $0.scaleY = sn.scaleY * k }
            case .none: break
            }
        }
    }

    private func endPan() {
        if drag == .pan { onViewChanged?() }
        drag = .none; dragID = nil; startNode = nil
    }

    @objc private func twoPan(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began: panStartOrigin = origin
        case .changed:
            let tr = g.translation(in: self)
            origin = CGPoint(x: panStartOrigin.x + tr.x, y: panStartOrigin.y + tr.y)
            setNeedsDisplay()
        case .ended, .cancelled: onViewChanged?()
        default: break
        }
    }

    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
        switch g.state {
        case .began: pinchStartZoom = zoom
        case .changed:
            let target = min(max(pinchStartZoom * g.scale, 0.1), 8)
            zoomBy(target / zoom, around: g.location(in: self))
        default: break
        }
    }
}

// MARK: - Con trỏ chuột ảo

extension EngineCanvasView: EngineCursorTarget {
    func cursorClick(at p: CGPoint, right: Bool) -> Bool {
        guard !playMode else { return false }
        let hit = hitTest(world: toWorld(p))
        let now = Date().timeIntervalSinceReferenceDate
        if right {
            doc.selectedID = hit?.id
            let win = window
            let at = convert(p, to: win)
            var items: [EngineMenuItem] = []
            if let n = hit {
                let id = n.id
                items = [
                    EngineMenuItem(title: "Nhân đôi", symbol: "plus.square.on.square") { [weak self] in self?.doc.duplicate(id) },
                    EngineMenuItem(title: "Đưa lên trên", symbol: "square.2.layers.3d.top.filled") { [weak self] in self?.doc.move(id, by: 1) },
                    EngineMenuItem(title: "Đưa xuống dưới", symbol: "square.2.layers.3d.bottom.filled") { [weak self] in self?.doc.move(id, by: -1) },
                    EngineMenuItem(title: "Xoá", symbol: "trash", destructive: true) { [weak self] in self?.doc.delete(id) }
                ]
            } else {
                let w = toWorld(p)
                items = EngineNodeType.allCases.map { type in
                    EngineMenuItem(title: "Thêm " + type.title, symbol: type.symbol) { [weak self] in
                        guard let self = self else { return }
                        self.doc.add(type)
                        if let id = self.doc.selectedID {
                            var x = Double(w.x), y = Double(w.y)
                            if self.snap { x = (x / self.gridStep).rounded() * self.gridStep; y = (y / self.gridStep).rounded() * self.gridStep }
                            self.doc.updateNode(id) { $0.x = x; $0.y = y }
                        }
                    }
                }
            }
            EngineMenuPopup.show(from: nil, at: at, items: items, in: win)
            return true
        }
        doc.selectedID = hit?.id
        if hit == nil, now - lastCursorClick < 0.4 { resetView() }       // bấm đúp nền = vừa khung
        lastCursorClick = hit == nil ? now : 0
        onTapSelect?(hit)
        return true
    }

    func cursorDragBegan(at p: CGPoint) -> Bool {
        guard !playMode else { return false }
        beginPan(at: p)
        return true
    }

    func cursorDragMoved(to p: CGPoint, translation: CGPoint) { updatePan(translation: translation, at: p) }
    func cursorDragEnded() { endPan() }

    func cursorScroll(by d: CGPoint, at p: CGPoint) -> Bool {
        guard !playMode else { return false }
        origin = CGPoint(x: origin.x + d.x, y: origin.y + d.y)
        setNeedsDisplay()
        onViewChanged?()
        return true
    }

    func cursorPinch(scale: CGFloat, at p: CGPoint) -> Bool {
        guard !playMode else { return false }
        zoomBy(min(max(scale, 0.8), 1.25), around: p)
        return true
    }
}
