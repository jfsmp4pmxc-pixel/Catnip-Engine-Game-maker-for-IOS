// EngineCursor.swift — con trỏ chuột ảo cho trình soạn Catnip Engine.
// Lớp phủ (EngineCursorOverlay) nằm trên cùng cửa sổ, chặn toàn bộ cảm ứng của giao diện bên dưới và biến cử chỉ thành thao tác chuột:
//  • kéo 1 ngón = di chuyển con trỏ (tốc độ chỉnh ở Cài đặt → Catnip Engine);
//  • chạm 1 ngón = chuột trái; chạm 2 ngón = chuột phải;
//  • chạm đôi rồi kéo (chạm – nhả – chạm lại và kéo) = giữ chuột trái và kéo;
//  • kéo 2 ngón = cuộn, chụm 2 ngón = thu phóng (khung cảnh).
// Khi chạy thử (preview) hoặc có màn hình khác phủ lên, lớp phủ tắt và ẩn con trỏ, cảm ứng trở lại bình thường.
// Hình con trỏ lấy từ assets/pointer.png (đầu mũi tên ở góc trên-trái); thiếu file thì vẽ mũi tên mặc định.
// Menu hệ thống (UIMenu) không bấm được bằng con trỏ nên dùng EngineMenuButton/EngineMenuPopup tự vẽ. Chưa build/kiểm chứng.

import UIKit

// MARK: - Menu tự vẽ

struct EngineMenuItem {
    var title: String
    var symbol: String? = nil
    var checked = false
    var destructive = false
    var handler: () -> Void
}

/// Bảng menu nổi (thay UIMenu) — bấm được cả bằng cảm ứng lẫn con trỏ ảo.
final class EngineMenuPopup: UIView {
    static weak var current: EngineMenuPopup?
    private let items: [EngineMenuItem]
    private let card = UIView()
    private let scroll = UIScrollView()
    private let dim = UIButton(type: .custom)
    private static let rowH: CGFloat = 44

    static func show(from anchor: UIView?, at point: CGPoint? = nil, items: [EngineMenuItem], in explicit: UIWindow? = nil) {
        guard !items.isEmpty, let window = anchor?.window ?? explicit ?? EngineCursorOverlay.current?.window else { return }
        current?.dismiss()
        let p = EngineMenuPopup(items: items)
        p.frame = window.bounds
        p.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.addSubview(p)
        if let o = EngineCursorOverlay.current, o.window === window { window.bringSubviewToFront(o) }
        let rect = anchor.map { $0.convert($0.bounds, to: window) }
        p.place(anchorRect: rect, point: point, bounds: window.bounds, safe: window.safeAreaInsets)
        current = p
    }

    private init(items: [EngineMenuItem]) {
        self.items = items
        super.init(frame: .zero)
        let t = Appearance.theme
        dim.backgroundColor = UIColor.black.withAlphaComponent(0.12)
        dim.addAction(UIAction { [weak self] _ in self?.dismiss() }, for: .touchUpInside)
        addSubview(dim)

        card.backgroundColor = t.bg2Color
        card.layer.cornerRadius = 12
        card.layer.borderWidth = 0.5
        card.layer.borderColor = t.borderColor.cgColor
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.3; card.layer.shadowRadius = 12; card.layer.shadowOffset = CGSize(width: 0, height: 4)
        addSubview(card)
        scroll.layer.cornerRadius = 12
        scroll.clipsToBounds = true
        scroll.showsVerticalScrollIndicator = false
        card.addSubview(scroll)

        for (i, item) in items.enumerated() {
            var cfg = UIButton.Configuration.plain()
            cfg.title = item.title + (item.checked ? "  ✓" : "")
            if let s = item.symbol { cfg.image = UIImage(systemName: s) }
            cfg.imagePadding = 10
            cfg.baseForegroundColor = item.destructive ? .systemRed : t.fgColor
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14)
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { a in
                var a = a; a.font = UIFont.systemFont(ofSize: 16); return a
            }
            let b = UIButton(configuration: cfg)
            b.contentHorizontalAlignment = .leading
            b.frame = CGRect(x: 0, y: CGFloat(i) * Self.rowH, width: 10, height: Self.rowH)
            b.addAction(UIAction { [weak self] _ in self?.dismiss(); item.handler() }, for: .touchUpInside)
            scroll.addSubview(b)
            if i > 0 {
                let line = UIView(frame: CGRect(x: 0, y: CGFloat(i) * Self.rowH, width: 10, height: 0.5))
                line.backgroundColor = t.borderColor
                scroll.addSubview(line)
            }
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        dim.frame = bounds
    }

    private func place(anchorRect: CGRect?, point: CGPoint?, bounds b: CGRect, safe: UIEdgeInsets) {
        let w = min(260, b.width - 16)
        let fullH = CGFloat(items.count) * Self.rowH
        let h = min(fullH, b.height - safe.top - safe.bottom - 24)
        var x = (b.width - w) / 2, y = (b.height - h) / 2
        if let r = anchorRect {
            x = r.maxX - w
            y = r.maxY + 6
            if y + h > b.height - safe.bottom - 8 { y = max(r.minY - h - 6, safe.top + 8) }
        } else if let p = point {
            x = p.x; y = p.y
        }
        x = min(max(x, 8), b.width - w - 8)
        y = min(max(y, safe.top + 8), max(b.height - h - safe.bottom - 8, safe.top + 8))
        card.frame = CGRect(x: x, y: y, width: w, height: h)
        scroll.frame = card.bounds
        scroll.contentSize = CGSize(width: w, height: fullH)
        for v in scroll.subviews where v is UIButton || v.bounds.height < 1 { v.frame.size.width = w }
    }

    func dismiss() {
        removeFromSuperview()
        if EngineMenuPopup.current === self { EngineMenuPopup.current = nil }
    }
}

/// Nút mở EngineMenuPopup khi bấm (thay cho nút có UIMenu).
final class EngineMenuButton: UIButton {
    private var provider: () -> [EngineMenuItem] = { [] }
    private var wired = false

    func setItems(_ f: @escaping () -> [EngineMenuItem]) {
        provider = f
        if !wired {
            wired = true
            addAction(UIAction { [weak self] _ in self?.open() }, for: .touchUpInside)
        }
    }

    func open() { EngineMenuPopup.show(from: self, items: provider()) }
}

// MARK: - Đích nhận thao tác chuột

/// View tự xử lý thao tác chuột (khung cảnh, ô số, thanh kéo của bảng…). Toạ độ trong hệ của chính view đó.
protocol EngineCursorTarget: AnyObject {
    func cursorClick(at p: CGPoint, right: Bool) -> Bool
    func cursorDragBegan(at p: CGPoint) -> Bool
    func cursorDragMoved(to p: CGPoint, translation: CGPoint)
    func cursorDragEnded()
    func cursorScroll(by d: CGPoint, at p: CGPoint) -> Bool
    func cursorPinch(scale: CGFloat, at p: CGPoint) -> Bool
}

extension EngineCursorTarget {
    func cursorClick(at p: CGPoint, right: Bool) -> Bool { false }
    func cursorDragBegan(at p: CGPoint) -> Bool { false }
    func cursorDragMoved(to p: CGPoint, translation: CGPoint) {}
    func cursorDragEnded() {}
    func cursorScroll(by d: CGPoint, at p: CGPoint) -> Bool { false }
    func cursorPinch(scale: CGFloat, at p: CGPoint) -> Bool { false }
}

/// Bảng chọn màu mở từ UIColorWell (UIColorWell không có API mở bảng bằng code).
private final class EngineColorPicking: NSObject, UIColorPickerViewControllerDelegate {
    static var current: EngineColorPicking?
    weak var well: UIColorWell?
    func colorPickerViewController(_ vc: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool) {
        well?.selectedColor = color
        well?.sendActions(for: .valueChanged)
    }
    func colorPickerViewControllerDidFinish(_ vc: UIColorPickerViewController) { EngineColorPicking.current = nil }
}

// MARK: - Lớp phủ con trỏ

final class EngineCursorOverlay: UIView {
    static weak var current: EngineCursorOverlay?

    /// true = không chặn chạm (đang chạy thử, hoặc có màn hình khác phủ lên); con trỏ cũng ẩn.
    var passthrough = false { didSet { isHidden = passthrough } }
    /// bật khi dò view bên dưới (hitTest) để lớp phủ không tự trả về chính nó.
    private var probing = false

    private(set) var cursor = CGPoint.zero
    private let pointer = UIImageView()
    private var placed = false

    // trạng thái cử chỉ
    private var last: [ObjectIdentifier: CGPoint] = [:]
    private var seqStart: TimeInterval = 0
    private var maxTouches = 0
    private var travel: CGFloat = 0
    private var moved = false
    private var pending = CGPoint.zero
    private var armedDrag = false
    private var dragging = false
    private var lastTapEnd: TimeInterval = -10
    private var lastCentroid = CGPoint.zero
    private var lastDist: CGFloat = 0
    private var twoTravel: CGFloat = 0

    // trạng thái kéo
    private var dragStart = CGPoint.zero
    private weak var dragTarget: AnyObject?
    private weak var dragView: UIView?
    private weak var dragSlider: UISlider?
    private weak var dragScroll: UIScrollView?

    @discardableResult
    static func install(in window: UIWindow) -> EngineCursorOverlay {
        if let o = current, o.superview === window { window.bringSubviewToFront(o); return o }
        current?.removeFromSuperview()
        let o = EngineCursorOverlay(frame: window.bounds)
        o.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.addSubview(o)
        current = o
        return o
    }

    func uninstall() {
        removeFromSuperview()
        if EngineCursorOverlay.current === self { EngineCursorOverlay.current = nil }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        pointer.isUserInteractionEnabled = false
        pointer.contentMode = .scaleAspectFit
        pointer.layer.shadowColor = UIColor.black.cgColor
        pointer.layer.shadowOpacity = 0.45; pointer.layer.shadowRadius = 2; pointer.layer.shadowOffset = CGSize(width: 0, height: 1)
        addSubview(pointer)
        applyPointerSettings()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if probing || passthrough || isHidden { return nil }
        return bounds.contains(point) ? self : nil
    }

    private var pointerStamp = ""
    /// Nạp lại hình / kích thước con trỏ khi người dùng đổi trong Cài đặt.
    func applyPointerSettings() {
        let h = CGFloat(min(max(SettingsStore.shared.settings.engineCursorSize, 16), 96))
        let mtime = (try? FileManager.default.attributesOfItem(atPath: CatnipPaths.pointerFile.path)[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let stamp = "\(h)|\(mtime)"
        guard stamp != pointerStamp else { return }
        pointerStamp = stamp
        let img = Self.loadPointer()
        pointer.image = img
        let w = img.map { $0.size.height > 0 ? h * $0.size.width / $0.size.height : h } ?? h
        pointer.frame = CGRect(x: cursor.x, y: cursor.y, width: min(w, h * 2), height: h)
    }

    private static func loadPointer() -> UIImage? {
        if let i = UIImage(contentsOfFile: CatnipPaths.pointerFile.path) { return i }
        let candidates: [(String, String?)] = [("pointer", "assets"), ("pointer", "Assets"), ("pointer", nil)]
        for (name, dir) in candidates {
            if let p = Bundle.main.path(forResource: name, ofType: "png", inDirectory: dir), let i = UIImage(contentsOfFile: p) { return i }
        }
        // mũi tên mặc định (đầu nhọn ở góc trên-trái)
        let size = CGSize(width: 22, height: 32)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 2, y: 2)); p.addLine(to: CGPoint(x: 2, y: 25)); p.addLine(to: CGPoint(x: 8, y: 19))
            p.addLine(to: CGPoint(x: 12.5, y: 29)); p.addLine(to: CGPoint(x: 16, y: 27.5)); p.addLine(to: CGPoint(x: 11.5, y: 17.5))
            p.addLine(to: CGPoint(x: 19, y: 17)); p.close()
            UIColor.white.setFill(); p.fill()
            UIColor.black.setStroke(); p.lineWidth = 1.6; p.lineJoinStyle = .round; p.stroke()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if !placed, bounds.width > 10 { placed = true; cursor = CGPoint(x: bounds.midX, y: bounds.midY) }
        moveCursor(to: cursor)
    }

    private func moveCursor(to p: CGPoint) {
        cursor = CGPoint(x: min(max(p.x, 0), bounds.width), y: min(max(p.y, 0), bounds.height))
        pointer.frame.origin = cursor
    }

    private func ripple(right: Bool) {
        let v = UIView(frame: CGRect(x: cursor.x - 15, y: cursor.y - 15, width: 30, height: 30))
        v.isUserInteractionEnabled = false
        v.layer.cornerRadius = 15; v.layer.borderWidth = 2.5
        v.layer.borderColor = (right ? UIColor.systemOrange : UIColor.systemTeal).cgColor
        insertSubview(v, belowSubview: pointer)
        UIView.animate(withDuration: 0.35, animations: { v.transform = CGAffineTransform(scaleX: 1.9, y: 1.9); v.alpha = 0 }) { _ in v.removeFromSuperview() }
    }

    // MARK: Cảm ứng → thao tác chuột

    private var speed: CGFloat { CGFloat(min(max(SettingsStore.shared.settings.engineCursorSpeed, 0.3), 4)) }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        applyPointerSettings()
        let first = last.isEmpty
        for t in touches { last[ObjectIdentifier(t)] = t.location(in: self) }
        if first {
            seqStart = touches.first?.timestamp ?? 0
            maxTouches = last.count
            moved = false; travel = 0; pending = .zero; twoTravel = 0
            dragging = false
            armedDrag = last.count == 1 && (seqStart - lastTapEnd) < 0.35
        } else {
            maxTouches = max(maxTouches, last.count)
            if dragging { endDrag() }
            dragging = false; armedDrag = false
        }
        if last.count == 2 { refreshTwo() }
    }

    private func refreshTwo() {
        let pts = Array(last.values)
        guard pts.count == 2 else { return }
        lastCentroid = CGPoint(x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2)
        lastDist = hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        var step = CGPoint.zero
        for t in touches {
            let id = ObjectIdentifier(t)
            guard let prev = last[id] else { continue }
            let p = t.location(in: self)
            step = CGPoint(x: p.x - prev.x, y: p.y - prev.y)
            last[id] = p
        }
        if last.count == 1 {
            travel += hypot(step.x, step.y)
            if !moved {
                pending = CGPoint(x: pending.x + step.x, y: pending.y + step.y)
                guard travel > 6 else { return }
                moved = true
                step = pending; pending = .zero
            }
            if armedDrag && !dragging { dragging = true; beginDrag() }
            let before = cursor
            moveCursor(to: CGPoint(x: cursor.x + step.x * speed, y: cursor.y + step.y * speed))
            if dragging { dragMove(step: CGPoint(x: cursor.x - before.x, y: cursor.y - before.y)) }
        } else if last.count == 2 {
            let pts = Array(last.values)
            let c = CGPoint(x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2)
            let d = hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y)
            let dc = CGPoint(x: c.x - lastCentroid.x, y: c.y - lastCentroid.y)
            let dd = d - lastDist
            let prevDist = lastDist
            lastCentroid = c; lastDist = d
            twoTravel += hypot(dc.x, dc.y) + abs(dd)
            guard twoTravel > 8 else { return }
            moved = true
            if abs(dd) > hypot(dc.x, dc.y) * 1.5, prevDist > 10 { twoFingerPinch(d / prevDist) } else { twoFingerScroll(dc) }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }

    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
        let ts = touches.first?.timestamp ?? seqStart
        for t in touches { last.removeValue(forKey: ObjectIdentifier(t)) }
        guard last.isEmpty else { return }
        let dur = ts - seqStart
        if dragging {
            endDrag(); lastTapEnd = -10
        } else if !cancelled && !moved && dur < 0.45 {
            if maxTouches == 1 { click(right: false); lastTapEnd = ts }
            else if maxTouches == 2 { click(right: true); lastTapEnd = -10 }
            else { lastTapEnd = -10 }
        } else {
            lastTapEnd = -10
        }
        dragging = false; armedDrag = false; maxTouches = 0
    }

    // MARK: Tìm view dưới con trỏ

    private func viewUnderCursor() -> UIView? {
        probing = true
        defer { probing = false }
        return window?.hitTest(cursor, with: nil)
    }

    private func chain(from v: UIView?) -> [UIView] {
        var out: [UIView] = []
        var cur = v
        while let n = cur { out.append(n); cur = n.superview }
        return out
    }

    // MARK: Bấm

    private func click(right: Bool) {
        ripple(right: right)
        guard let w = window, let hit = viewUnderCursor() else { return }
        let views = chain(from: hit)
        let keepsKeyboard = views.contains { $0 is UITextField || $0 is UITextView || $0 is EngineNumberRow }
        if !keepsKeyboard { w.endEditing(true) }
        for n in views {
            let lp = n.convert(cursor, from: w)
            if let t = n as? EngineCursorTarget, t.cursorClick(at: lp, right: right) { return }
            if !right, generic(n, lp) { return }
        }
    }

    private func setSlider(_ s: UISlider, _ x: CGFloat) {
        guard s.bounds.width > 0 else { return }
        let f = Float(min(max(x / s.bounds.width, 0), 1))
        s.value = s.minimumValue + f * (s.maximumValue - s.minimumValue)
        s.sendActions(for: .valueChanged)
    }

    private func presentColorPicker(for well: UIColorWell) {
        var top = window?.rootViewController
        while let p = top?.presentedViewController { top = p }
        guard let host = top else { return }
        let picker = UIColorPickerViewController()
        picker.supportsAlpha = well.supportsAlpha
        if let c = well.selectedColor { picker.selectedColor = c }
        let d = EngineColorPicking()
        d.well = well
        EngineColorPicking.current = d
        picker.delegate = d
        host.present(picker, animated: true)
    }

    private func generic(_ n: UIView, _ lp: CGPoint) -> Bool {
        switch n {
        case let f as UITextField:
            if f.isEnabled { f.becomeFirstResponder() }
            return true
        case let tv as UITextView:
            guard tv.isEditable else { return false }
            tv.becomeFirstResponder()
            return true
        case let s as UISwitch:
            if s.isEnabled { s.setOn(!s.isOn, animated: true); s.sendActions(for: .valueChanged) }
            return true
        case let sg as UISegmentedControl:
            let k = sg.numberOfSegments
            guard sg.isEnabled, k > 0, sg.bounds.width > 0 else { return true }
            sg.selectedSegmentIndex = min(max(Int(lp.x / sg.bounds.width * CGFloat(k)), 0), k - 1)
            sg.sendActions(for: .valueChanged)
            return true
        case let sl as UISlider:
            setSlider(sl, lp.x)
            return true
        case let st as UIStepper:
            if lp.x < st.bounds.midX { st.value -= st.stepValue } else { st.value += st.stepValue }
            st.sendActions(for: .valueChanged)
            return true
        case let cw as UIColorWell:
            presentColorPicker(for: cw)
            return true
        case let c as UIControl:
            if c.isEnabled { c.sendActions(for: .touchUpInside) }
            return true
        case let cell as UITableViewCell:
            var s = cell.superview
            while let v = s, !(v is UITableView) { s = v.superview }
            guard let tv = s as? UITableView, let ip = tv.indexPath(for: cell) else { return false }
            tv.selectRow(at: ip, animated: false, scrollPosition: .none)
            tv.delegate?.tableView?(tv, didSelectRowAt: ip)
            return true
        default:
            return false
        }
    }

    // MARK: Kéo

    private func beginDrag() {
        dragTarget = nil; dragView = nil; dragSlider = nil; dragScroll = nil
        dragStart = cursor
        guard let w = window, let hit = viewUnderCursor() else { return }
        for n in chain(from: hit) {
            let lp = n.convert(cursor, from: w)
            if let t = n as? EngineCursorTarget, t.cursorDragBegan(at: lp) { dragTarget = t; dragView = n; return }
            if let sl = n as? UISlider { dragSlider = sl; setSlider(sl, lp.x); return }
            if let sv = n as? UIScrollView { dragScroll = sv; return }
        }
    }

    private func dragMove(step: CGPoint) {
        guard let w = window else { return }
        if let t = dragTarget as? EngineCursorTarget, let v = dragView {
            t.cursorDragMoved(to: v.convert(cursor, from: w), translation: CGPoint(x: cursor.x - dragStart.x, y: cursor.y - dragStart.y))
        } else if let sl = dragSlider {
            setSlider(sl, sl.convert(cursor, from: w).x)
        } else if let sv = dragScroll {
            scroll(sv, by: step)
        }
    }

    private func endDrag() {
        (dragTarget as? EngineCursorTarget)?.cursorDragEnded()
        dragTarget = nil; dragView = nil; dragSlider = nil; dragScroll = nil
    }

    private func scrollable(_ sv: UIScrollView) -> Bool {
        sv.contentSize.height > sv.bounds.height + 1 || sv.contentSize.width > sv.bounds.width + 1
    }

    /// Nội dung chạy theo ngón tay (offset giảm khi ngón đi xuống).
    private func scroll(_ sv: UIScrollView, by d: CGPoint) {
        let inset = sv.adjustedContentInset
        let minX = -inset.left, minY = -inset.top
        let maxX = max(sv.contentSize.width - sv.bounds.width + inset.right, minX)
        let maxY = max(sv.contentSize.height - sv.bounds.height + inset.bottom, minY)
        let o = sv.contentOffset
        sv.setContentOffset(CGPoint(x: min(max(o.x - d.x, minX), maxX), y: min(max(o.y - d.y, minY), maxY)), animated: false)
    }

    private func twoFingerScroll(_ d: CGPoint) {
        guard let w = window, let hit = viewUnderCursor() else { return }
        for n in chain(from: hit) {
            let lp = n.convert(cursor, from: w)
            if let t = n as? EngineCursorTarget, t.cursorScroll(by: d, at: lp) { return }
            if let sv = n as? UIScrollView, scrollable(sv) { scroll(sv, by: d); return }
        }
    }

    private func twoFingerPinch(_ scale: CGFloat) {
        guard let w = window, let hit = viewUnderCursor() else { return }
        for n in chain(from: hit) {
            if let t = n as? EngineCursorTarget, t.cursorPinch(scale: scale, at: n.convert(cursor, from: w)) { return }
        }
    }
}
