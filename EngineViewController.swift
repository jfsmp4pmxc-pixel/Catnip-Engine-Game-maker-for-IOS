// EngineViewController.swift — màn hình soạn của dự án "Catnip Engine" (phần vỏ giao diện).
// Bố cục theo các game engine (Unity/Godot) nhưng chỉnh cho cảm ứng:
//  • iPhone: khung cảnh chiếm màn hình, bảng điều khiển là "bottom sheet" kéo được (thu gọn / vừa / lớn);
//  • iPad hoặc xoay ngang: bảng điều khiển nằm bên phải;
//  • Công cụ (cuộn/di chuyển/xoay/thu phóng) nổi ở mép trái, tiện ngón cái; chụm để thu phóng, hai ngón để cuộn;
//  • Chạm đối tượng trên cảnh → tự mở tab Thuộc tính; nút Chạy thử chỉ hiện khung game (runtime sẽ làm sau).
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

    private var undoItem: UIBarButtonItem!
    private var redoItem: UIBarButtonItem!
    private var playItem: UIBarButtonItem!
    private var moreItem: UIBarButtonItem!
    private var playing = false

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
        dock.onGrabPan = { [weak self] g in self?.dockPanned(g) }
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

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        doc.saveNow()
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
            b.frame.origin = CGPoint(x: 2, y: 4 + CGFloat(i) * 44)
            b.accessibilityLabel = tool.title
            b.addAction(UIAction { [weak self] _ in self?.selectTool(tool) }, for: .touchUpInside)
            toolPalette.contentView.addSubview(b)
            toolButtons.append(b)
        }
        zoomButton.titleLabel?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        zoomButton.frame = CGRect(x: 2, y: 4, width: 56, height: 36)
        zoomButton.addAction(UIAction { [weak self] _ in self?.canvas.resetView() }, for: .touchUpInside)
        gridButton.setImage(UIImage(systemName: "grid"), for: .normal)
        gridButton.frame = CGRect(x: 6, y: 40, width: 48, height: 40)
        gridButton.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            self.canvas.showGrid.toggle(); self.updateToggleButtons(); self.rebuildMenu()
        }, for: .touchUpInside)
        snapButton.setImage(UIImage(systemName: "magnet"), for: .normal)
        snapButton.frame = CGRect(x: 6, y: 80, width: 48, height: 40)
        snapButton.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            self.canvas.snap.toggle(); self.updateToggleButtons(); self.rebuildMenu()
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

    private func setupNavItems() {
        undoItem = UIBarButtonItem(image: UIImage(systemName: "arrow.uturn.backward"), style: .plain, target: self, action: #selector(undoTapped))
        redoItem = UIBarButtonItem(image: UIImage(systemName: "arrow.uturn.forward"), style: .plain, target: self, action: #selector(redoTapped))
        playItem = UIBarButtonItem(image: UIImage(systemName: "play.fill"), style: .plain, target: self, action: #selector(playTapped))
        moreItem = UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"), menu: UIMenu())
        navigationItem.rightBarButtonItems = [moreItem, playItem, redoItem, undoItem]
        rebuildMenu()
    }

    private func rebuildMenu() {
        let grid = UIAction(title: "Hiện lưới", image: UIImage(systemName: "grid"), state: canvas.showGrid ? .on : .off) { [weak self] _ in
            guard let self = self else { return }
            self.canvas.showGrid.toggle(); self.updateToggleButtons(); self.rebuildMenu()
        }
        let snap = UIAction(title: "Bắt dính lưới / góc", image: UIImage(systemName: "magnet"), state: canvas.snap ? .on : .off) { [weak self] _ in
            guard let self = self else { return }
            self.canvas.snap.toggle(); self.updateToggleButtons(); self.rebuildMenu()
        }
        let reset = UIAction(title: "Đặt lại khung nhìn", image: UIImage(systemName: "viewfinder")) { [weak self] _ in self?.canvas.resetView() }
        let code = UIAction(title: "Mở trình soạn code", image: UIImage(systemName: "chevron.left.forwardslash.chevron.right")) { [weak self] _ in
            self?.openCodeEditor(nil)
        }
        let save = UIAction(title: "Lưu cảnh", image: UIImage(systemName: "square.and.arrow.down")) { [weak self] _ in
            self?.doc.saveNow(); self?.doc.log("Đã lưu cảnh vào scene.cnscene")
        }
        moreItem.menu = UIMenu(children: [
            UIMenu(options: .displayInline, children: [grid, snap, reset]),
            UIMenu(options: .displayInline, children: [code, save])
        ])
    }

    @objc private func undoTapped() { doc.undo() }
    @objc private func redoTapped() { doc.redo() }

    @objc private func playTapped() {
        playing.toggle()
        canvas.playMode = playing
        canvas.tool = playing ? .hand : canvas.tool
        playItem.image = UIImage(systemName: playing ? "stop.fill" : "play.fill")
        playItem.tintColor = playing ? .systemRed : nil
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
            canvas.frame = CGRect(x: 0, y: top, width: b.width - dw, height: b.height - top)
            dock.frame = CGRect(x: b.width - dw, y: top, width: dw, height: b.height - top)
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
        let left = max(view.safeAreaInsets.left, 0) + 10
        toolPalette.frame = CGRect(x: c.minX + left, y: c.minY + 10, width: 48, height: CGFloat(toolButtons.count) * 44 + 8)
        viewPanel.frame = CGRect(x: c.maxX - 60 - max(view.safeAreaInsets.right, 0) - 10, y: c.minY + 10, width: 60, height: 128)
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

    private func dockPanned(_ g: UIPanGestureRecognizer) {
        guard !isWide else { return }
        switch g.state {
        case .began:
            isDraggingDock = true
            dragStartHeight = dock.frame.height
        case .changed:
            let minH = dockHeight(.collapsed), maxH = dockHeight(.large)
            let h = min(max(dragStartHeight - g.translation(in: view).y, minH), maxH)
            dock.frame = CGRect(x: 0, y: view.bounds.height - h, width: view.bounds.width, height: h)
        case .ended, .cancelled, .failed:
            isDraggingDock = false
            let v = g.velocity(in: view).y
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
    ProjectStore.shared.kind(of: project) == .catnip ? EngineViewController(project: project) : EditorViewController(project: project)
}
