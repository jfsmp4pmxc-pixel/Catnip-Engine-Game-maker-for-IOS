// EngineViewController.swift — màn hình soạn của dự án "Catnip Engine" (phần vỏ giao diện).
// Bố cục theo các game engine (Unity/Godot) nhưng chỉnh cho cảm ứng:
//  • iPhone: khung cảnh chiếm màn hình, bảng điều khiển là "bottom sheet" kéo được (thu gọn / vừa / lớn);
//  • iPad hoặc xoay ngang: bảng điều khiển nằm bên trái;
//  • Công cụ (cuộn/di chuyển/xoay/thu phóng) nổi ở mép trái, tiện ngón cái; chụm để thu phóng, hai ngón để cuộn;
//  • Chạm đối tượng trên cảnh → tự mở tab Thuộc tính; nút Chạy thử chỉ hiện khung game (runtime sẽ làm sau);
//  • Cảm ứng của toàn bộ giao diện bị chặn, điều khiển bằng con trỏ chuột ảo (EngineCursor.swift); Chạy thử thì cảm ứng trở lại bình thường.
// Chưa build/kiểm chứng.

import UIKit

final class EngineViewController: UIViewController {
    let project: String
    let doc: EngineDocument
    private let canvas: EngineCanvasView
    private let dock: EngineDockView

    private enum Detent { case collapsed, medium, large }
    private var detent: Detent = .medium
    private var dragStartHeight: CGFloat = 0
    private var isDraggingDock = false

    private let toolPalette = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private var toolButtons: [UIButton] = []
    private let viewPanel = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private let zoomButton = UIButton(type: .system)
    private let gridButton = UIButton(type: .system)
    private let snapButton = UIButton(type: .system)
    private let playBadge = UILabel()

    private var undoItem: UIButton!
    private var redoItem: UIButton!
    private var playItem: UIButton!
    private let moreItem = EngineMenuButton(type: .system)
    private var playing = false

    private var cursorOverlay: EngineCursorOverlay?
    private var cursorTimer: Timer?
    private var uiScale: CGFloat { CGFloat(min(max(SettingsStore.shared.settings.engineToolScale, 0.5), 1.3)) }

    init(project: String) {
        self.project = project
        let d = EngineDocument(project: project)
        self.doc = d
        self.canvas = EngineCanvasView(doc: d)
        self.dock = EngineDockView(doc: d)
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = project
        navigationItem.largeTitleDisplayMode = .never

        view.addSubview(canvas)
        view.addSubview(dock)
        setupFloatingControls()
        setupNavItems()

        canvas.onViewChanged = { [weak self] in self?.updateZoomLabel() }
        canvas.onTapSelect = { [weak self] node in
            guard let self = self, node != nil else { return }
            self.dock.select(.inspector)
            if self.detent == .collapsed { self.setDetent(.medium) }
        }
        dock.onGrab = { [weak self] st, ty, vy in self?.dockDrag(st, ty, vy) }
        dock.onHeaderTap = { [weak self] in if self?.detent == .collapsed { self?.setDetent(.medium) } }
        dock.assets.onOpenCode = { [weak self] in self?.openCodeEditor(nil) }
        dock.assets.onOpenFile = { [weak self] path in self?.openCodeEditor(path) }

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(docChanged), name: .engineDocChanged, object: doc)
        nc.addObserver(self, selector: #selector(applyTheme), name: .catnipSettingsChanged, object: nil)
        nc.addObserver(self, selector: #selector(saveNow), name: UIApplication.willResignActiveNotification, object: nil)
        applyTheme()
        docChanged()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        Appearance.style(navigationController)
        dock.assets.reload()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startCursor()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        doc.saveNow()
        stopCursor()
    }

    // MARK: Con trỏ chuột ảo

    private func startCursor() {
        guard let w = view.window else { return }
        guard SettingsStore.shared.settings.engineVirtualCursor else { stopCursor(); return }
        cursorOverlay = EngineCursorOverlay.install(in: w)
        cursorOverlay?.applyPointerSettings()
        cursorTimer?.invalidate()
        cursorTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.refreshCursorState() }
        refreshCursorState()
    }

    private func stopCursor() {
        cursorTimer?.invalidate(); cursorTimer = nil
        cursorOverlay?.uninstall(); cursorOverlay = nil
        EngineMenuPopup.current?.dismiss()
    }

    /// Chạy thử, hoặc có màn hình khác phủ lên (bảng chọn màu…): tắt lớp phủ để cảm ứng dùng bình thường, ẩn con trỏ.
    private func refreshCursorState() {
        guard let o = cursorOverlay else { return }
        let covered = presentedViewController != nil || navigationController?.topViewController !== self
        o.passthrough = playing || covered
    }

    @objc private func saveNow() { doc.saveNow() }

    // MARK: Điều khiển nổi

    private func floatButton(_ symbol: String) -> UIButton {
        let b = UIButton(type: .system)
        b.setImage(UIImage(systemName: symbol), for: .normal)
        b.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
        return b
    }

    private func setupFloatingControls() {
        for p in [toolPalette, viewPanel] {
            p.layer.cornerRadius = 14
            p.clipsToBounds = true
            view.addSubview(p)
        }
        for (i, tool) in EngineTool.allCases.enumerated() {
            let b = floatButton(tool.symbol)
            _ = i
            b.accessibilityLabel = tool.title
            b.addAction(UIAction { [weak self] _ in self?.selectTool(tool) }, for: .touchUpInside)
            toolPalette.contentView.addSubview(b)
            toolButtons.append(b)
        }
        zoomButton.titleLabel?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        zoomButton.addAction(UIAction { [weak self] _ in self?.canvas.resetView() }, for: .touchUpInside)
        gridButton.setImage(UIImage(systemName: "grid"), for: .normal)
        gridButton.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            self.canvas.showGrid.toggle(); self.updateToggleButtons()
        }, for: .touchUpInside)
        snapButton.setImage(UIImage(systemName: "magnet"), for: .normal)
        snapButton.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            self.canvas.snap.toggle(); self.updateToggleButtons()
        }, for: .touchUpInside)
        for b in [zoomButton, gridButton, snapButton] { viewPanel.contentView.addSubview(b) }

        playBadge.text = "  ▶ Chạy thử · xem trước khung game  "
        playBadge.font = .systemFont(ofSize: 12, weight: .semibold)
        playBadge.textColor = .white
        playBadge.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.85)
        playBadge.layer.cornerRadius = 12
        playBadge.clipsToBounds = true
        playBadge.textAlignment = .center
        playBadge.isHidden = true
        view.addSubview(playBadge)
        updateToggleButtons()
        selectTool(.move)
    }

    private func selectTool(_ t: EngineTool) {
        canvas.tool = t
        let th = Appearance.theme
        for (i, b) in toolButtons.enumerated() {
            let on = EngineTool(rawValue: i) == t
            b.tintColor = on ? th.accentColor : th.fgColor
            b.backgroundColor = on ? th.accentColor.withAlphaComponent(0.22) : .clear
            b.layer.cornerRadius = 10
        }
    }

    private func updateToggleButtons() {
        let th = Appearance.theme
        gridButton.tintColor = canvas.showGrid ? th.accentColor : th.mutedColor
        snapButton.tintColor = canvas.snap ? th.accentColor : th.mutedColor
        zoomButton.tintColor = th.fgColor
    }

    private func updateZoomLabel() { zoomButton.setTitle("\(Int((canvas.zoom * 100).rounded()))%", for: .normal) }

    // MARK: Thanh điều hướng

    private func navButton(_ symbol: String, _ action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setImage(UIImage(systemName: symbol), for: .normal)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.widthAnchor.constraint(equalToConstant: 38).isActive = true
        b.heightAnchor.constraint(equalToConstant: 38).isActive = true
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func setupNavItems() {
        navigationItem.hidesBackButton = true
        let back = navButton("chevron.left") { [weak self] in
            self?.doc.saveNow()
            self?.navigationController?.popViewController(animated: true)
        }
        navigationItem.leftBarButtonItem = UIBarButtonItem(customView: back)
        undoItem = navButton("arrow.uturn.backward") { [weak self] in self?.undoTapped() }
        redoItem = navButton("arrow.uturn.forward") { [weak self] in self?.redoTapped() }
        playItem = navButton("play.fill") { [weak self] in self?.playTapped() }
        moreItem.setImage(UIImage(systemName: "ellipsis.circle"), for: .normal)
        moreItem.translatesAutoresizingMaskIntoConstraints = false
        moreItem.widthAnchor.constraint(equalToConstant: 38).isActive = true
        moreItem.heightAnchor.constraint(equalToConstant: 38).isActive = true
        moreItem.setItems { [weak self] in self?.menuItems() ?? [] }
        navigationItem.rightBarButtonItems = [moreItem, playItem, redoItem, undoItem].map { UIBarButtonItem(customView: $0) }
    }

    private func menuItems() -> [EngineMenuItem] {
        [
            EngineMenuItem(title: "Hiện lưới", symbol: "grid", checked: canvas.showGrid) { [weak self] in
                self?.canvas.showGrid.toggle(); self?.updateToggleButtons()
            },
            EngineMenuItem(title: "Bắt dính lưới / góc", symbol: "magnet", checked: canvas.snap) { [weak self] in
                self?.canvas.snap.toggle(); self?.updateToggleButtons()
            },
            EngineMenuItem(title: "Đặt lại khung nhìn", symbol: "viewfinder") { [weak self] in self?.canvas.resetView() },
            EngineMenuItem(title: "Mở trình soạn code", symbol: "chevron.left.forwardslash.chevron.right") { [weak self] in self?.openCodeEditor(nil) },
            EngineMenuItem(title: "Lưu cảnh", symbol: "square.and.arrow.down") { [weak self] in
                self?.doc.saveNow(); self?.doc.log("Đã lưu cảnh vào scene.cnscene")
            }
        ]
    }

    @objc private func undoTapped() { doc.undo() }
    @objc private func redoTapped() { doc.redo() }

    @objc private func playTapped() {
        playing.toggle()
        canvas.playMode = playing
        canvas.tool = playing ? .hand : canvas.tool
        playItem.setImage(UIImage(systemName: playing ? "stop.fill" : "play.fill"), for: .normal)
        playItem.tintColor = playing ? .systemRed : nil
        refreshCursorState()
        toolPalette.isHidden = playing
        viewPanel.isHidden = playing
        playBadge.isHidden = !playing
        undoItem.isEnabled = !playing && doc.canUndo
        redoItem.isEnabled = !playing && doc.canRedo
        if playing {
            doc.log("▶ Chạy thử cảnh “\(doc.scene.name)” (\(Int(doc.scene.width))×\(Int(doc.scene.height))) — runtime chưa có, đang xem trước khung game")
            dock.select(.console)
            if detent == .large { setDetent(.medium) }
        } else {
            doc.log("■ Dừng")
            selectTool(.move)
        }
    }

    @objc private func docChanged() {
        undoItem.isEnabled = !playing && doc.canUndo
        redoItem.isEnabled = !playing && doc.canRedo
        navigationItem.title = "\(project) · \(doc.scene.name)"
    }

    private func openCodeEditor(_ path: String?) {
        doc.saveNow()
        let ed = EditorViewController(project: project)
        navigationController?.pushViewController(ed, animated: true)
        if let p = path { ed.loadViewIfNeeded(); ed.openFile(p) }
    }

    // MARK: Giao diện

    @objc private func applyTheme() {
        let t = Appearance.theme
        view.backgroundColor = t.bgColor
        overrideUserInterfaceStyle = t.isDark ? .dark : .light
        dock.applyTheme()
        canvas.setNeedsDisplay()
        updateToggleButtons()
        selectTool(canvas.tool)
        updateZoomLabel()
        if isViewLoaded, view.window != nil {
            startCursor()
            view.setNeedsLayout()
        }
    }

    // MARK: Bố cục

    private var isWide: Bool { view.bounds.width >= 700 }

    private func dockHeight(_ d: Detent) -> CGFloat {
        let usable = view.bounds.height - view.safeAreaInsets.top
        let base = EngineDockView.headerHeight + view.safeAreaInsets.bottom
        switch d {
        case .collapsed: return base
        case .medium: return max(min(usable * 0.42, 420), base + 180)
        case .large: return max(usable * 0.84, base + 240)
        }
    }

    private func layoutAll() {
        let b = view.bounds
        let top = view.safeAreaInsets.top
        if isWide {
            let dw = min(380, b.width * 0.38)
            // ngang/iPad: bảng điều khiển nằm bên TRÁI, khung cảnh bên phải
            let sl = max(view.safeAreaInsets.left, 0)
            dock.frame = CGRect(x: 0, y: top, width: dw + sl, height: b.height - top)
            canvas.frame = CGRect(x: dw + sl, y: top, width: b.width - dw - sl, height: b.height - top)
            dock.layer.cornerRadius = 0
            dock.showsGrabber = false
        } else {
            let h = dockHeight(detent)
            let canvasBottomDock = detent == .large ? dockHeight(.medium) : h
            canvas.frame = CGRect(x: 0, y: top, width: b.width, height: max(b.height - top - canvasBottomDock, 100))
            dock.frame = CGRect(x: 0, y: b.height - h, width: b.width, height: h)
            dock.layer.cornerRadius = 14
            dock.showsGrabber = true
        }
        layoutFloating()
    }

    private func layoutFloating() {
        let c = canvas.frame
        let k = uiScale
        let bs = 44 * k
        let right = SettingsStore.shared.settings.engineToolsRight
        let edgeL = c.minX + (c.minX > 1 ? 0 : max(view.safeAreaInsets.left, 0)) + 10
        let edgeR = c.maxX - max(view.safeAreaInsets.right, 0) - 10
        let tw = bs + 6
        toolPalette.layer.cornerRadius = 14 * k
        toolPalette.frame = CGRect(x: right ? edgeR - tw : edgeL, y: c.minY + 10, width: tw, height: CGFloat(toolButtons.count) * bs + 8)
        let sym = UIImage.SymbolConfiguration(pointSize: 18 * k, weight: .regular)
        for (i, b) in toolButtons.enumerated() {
            b.frame = CGRect(x: 3, y: 4 + CGFloat(i) * bs, width: bs, height: bs)
            b.setPreferredSymbolConfiguration(sym, forImageIn: .normal)
            b.layer.cornerRadius = 10 * k
        }
        let pw = 60 * k
        viewPanel.layer.cornerRadius = 14 * k
        viewPanel.frame = CGRect(x: right ? edgeL : edgeR - pw, y: c.minY + 10, width: pw, height: 128 * k)
        zoomButton.frame = CGRect(x: 2 * k, y: 4 * k, width: 56 * k, height: 36 * k)
        zoomButton.titleLabel?.font = .monospacedDigitSystemFont(ofSize: max(9, 12 * k), weight: .semibold)
        gridButton.frame = CGRect(x: 6 * k, y: 40 * k, width: 48 * k, height: 40 * k)
        snapButton.frame = CGRect(x: 6 * k, y: 80 * k, width: 48 * k, height: 40 * k)
        for b in [gridButton, snapButton] { b.setPreferredSymbolConfiguration(sym, forImageIn: .normal) }
        let w = min(290, c.width - 40)
        playBadge.frame = CGRect(x: c.midX - w / 2, y: c.minY + 12, width: w, height: 28)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if !isDraggingDock { layoutAll() }
        updateZoomLabel()
    }

    // MARK: Bảng kéo (bottom sheet)

    private func setDetent(_ d: Detent, animated: Bool = true) {
        detent = d
        let apply = { self.layoutAll() }
        if animated { UIView.animate(withDuration: 0.28, delay: 0, options: [.curveEaseOut, .beginFromCurrentState], animations: apply) }
        else { apply() }
    }

    private func dockDrag(_ state: UIGestureRecognizer.State, _ ty: CGFloat, _ vy: CGFloat) {
        guard !isWide else { return }
        switch state {
        case .began:
            isDraggingDock = true
            dragStartHeight = dock.frame.height
        case .changed:
            let minH = dockHeight(.collapsed), maxH = dockHeight(.large)
            let h = min(max(dragStartHeight - ty, minH), maxH)
            dock.frame = CGRect(x: 0, y: view.bounds.height - h, width: view.bounds.width, height: h)
        case .ended, .cancelled, .failed:
            isDraggingDock = false
            let v = vy
            let h = dock.frame.height
            let all: [Detent] = [.collapsed, .medium, .large]
            var target = all.min { abs(dockHeight($0) - h) < abs(dockHeight($1) - h) } ?? .medium
            if abs(v) > 700, let i = all.firstIndex(of: target) {
                target = all[min(max(i + (v < 0 ? 1 : -1), 0), 2)]
            }
            setDetent(target)
        default: break
        }
    }
}

/// Mở dự án đúng trình soạn theo loại: Catnip Engine có giao diện riêng, còn lại là trình soạn code.
func makeProjectViewController(_ project: String) -> UIViewController {
    switch ProjectStore.shared.kind(of: project) {
    case .catnip: return EngineViewController(project: project)
    case .sheet:  return SheetViewController(project: project)
    case .chart:  return ChartProjectViewController(project: project)
    case .word:   return WordViewController(project: project)
    default:      return EditorViewController(project: project)
    }
}
