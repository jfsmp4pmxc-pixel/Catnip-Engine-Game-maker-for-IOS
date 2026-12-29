// SheetUI.swift — màn hình chính của dự án "Bảng, biểu đồ": thanh công thức, lưới, biểu đồ nổi, thanh định dạng, tab trang.
// Thao tác (sao chép, sắp xếp, chèn hàng…) nằm ở SheetActions.swift; hộp thoại ở SheetDialogs.swift; nhập/xuất ở SheetIO.swift. Chưa build/kiểm chứng.

import UIKit

struct SheetClip {
    var cells: [[SheetCell?]]
    var origin: CellRef
    var text: String
    var changeCount: Int
}

enum SheetColorTarget { case fill, text, chartBg }

final class SheetKeyBar: UIView {
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    var onInsert: ((String) -> Void)?
    var onFunctions: (() -> Void)?
    var onTab: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 42))
        autoresizingMask = .flexibleWidth
        backgroundColor = .secondarySystemBackground
        scroll.showsHorizontalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scroll)
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor), scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: topAnchor), scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -8),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 5),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -5),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor, constant: -10),
        ])
        showSymbols()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func chip(_ title: String, _ action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        var cfg = UIButton.Configuration.filled()
        cfg.title = title
        cfg.baseBackgroundColor = .tertiarySystemBackground
        cfg.baseForegroundColor = .label
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12)
        cfg.cornerStyle = .medium
        b.configuration = cfg
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func reset() {
        for v in stack.arrangedSubviews { stack.removeArrangedSubview(v); v.removeFromSuperview() }
    }

    func showSymbols() {
        reset()
        stack.addArrangedSubview(chip("ƒx") { [weak self] in self?.onFunctions?() })
        for s in ["=", "+", "-", "*", "/", "(", ")", ",", ":", "$", "\"", "%", "&", "<", ">", "^"] {
            stack.addArrangedSubview(chip(s) { [weak self] in self?.onInsert?(s) })
        }
        stack.addArrangedSubview(chip("→") { [weak self] in self?.onTab?() })
        scroll.setContentOffset(.zero, animated: false)
    }

    func showSuggestions(_ names: [String]) {
        reset()
        for n in names.prefix(14) { stack.addArrangedSubview(chip(n) { [weak self] in self?.onInsert?("\u{1}" + n) }) }
        scroll.setContentOffset(.zero, animated: false)
    }
}

final class SheetViewController: UIViewController, UIScrollViewDelegate, UITextFieldDelegate, UIGestureRecognizerDelegate,
                                 UIColorPickerViewControllerDelegate, UIContextMenuInteractionDelegate {
    enum Mode { case sheet, data }
    /// .sheet = dự án Bảng tính; .data = lưới dữ liệu nhúng trong dự án Biểu đồ (không vẽ biểu đồ nổi trên lưới).
    let mode: Mode
    let project: String
    let doc: SheetDocument
    let layout = SheetLayout()
    var active = CellRef(r: 0, c: 0)
    var sel = CellRange(CellRef(r: 0, c: 0))
    var isEditingCell = false
    var editOriginal = ""
    var suppressCommit = false
    var lastFind = ""
    var lastReplace = ""
    private var lastSheet = -1
    var selectedChartID: String?
    var clip: SheetClip?
    var extraRows = 0
    var extraCols = 0
    var cond: SheetCondEngine?
    var chartViews: [String: ChartView] = [:]
    var colorTarget: SheetColorTarget = .fill
    var colorChartID: String?

    let scroll = UIScrollView()
    let cells = SheetCanvas(mode: .cells)
    let heads = SheetCanvas(mode: .headers)
    let nameLabel = UILabel()
    let formulaField = UITextField()
    let hintLabel = UILabel()
    let statusLabel = UILabel()
    let formatBar = UIScrollView()
    let tabsBar = UIScrollView()
    let keyBar = SheetKeyBar()
    private let okButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    private var hintHeight: NSLayoutConstraint!
    private var undoItem: UIBarButtonItem!
    private var redoItem: UIBarButtonItem!
    private var noteObs: NSObjectProtocol?

    // kéo thả
    private enum PanMode { case none, resizeCol(Int), resizeRow(Int), extendBR, extendTL }
    private var panMode: PanMode = .none
    private var panAnchor = CellRef(r: 0, c: 0)
    private var panStartSize: CGFloat = 0
    private var panStartX: CGFloat = 0
    private var panStartY: CGFloat = 0
    private var chartPanMode = 0   // 1 = di chuyển, 2 = đổi cỡ
    private var chartStart = CGRect.zero

    init(project: String, doc: SheetDocument? = nil, mode: Mode = .sheet) {
        self.project = project
        self.doc = doc ?? SheetDocument(project: project)
        self.mode = mode
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    deinit { if let o = noteObs { NotificationCenter.default.removeObserver(o) } }

    // MARK: vòng đời

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = project
        buildNav()
        buildFormulaBar()
        buildGrid()
        buildBottomBars()
        noteObs = NotificationCenter.default.addObserver(forName: .sheetDocChanged, object: doc, queue: .main) { [weak self] _ in
            self?.docChanged()
        }
        NotificationCenter.default.addObserver(self, selector: #selector(appResign), name: UIApplication.willResignActiveNotification, object: nil)
        docChanged()
        selectCell(CellRef(r: 0, c: 0))
    }

    @objc private func appResign() { doc.flush() }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isEditingCell { commitEdit(move: false) }
        doc.flush()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutCanvases()
    }

    // MARK: dựng giao diện

    private func buildNav() {
        undoItem = UIBarButtonItem(image: UIImage(systemName: "arrow.uturn.backward"), style: .plain, target: self, action: #selector(undoTapped))
        redoItem = UIBarButtonItem(image: UIImage(systemName: "arrow.uturn.forward"), style: .plain, target: self, action: #selector(redoTapped))
        let chartItem = UIBarButtonItem(image: UIImage(systemName: "chart.bar.xaxis"), menu: UIMenu(children: [
            UIDeferredMenuElement.uncached { [weak self] done in done(self?.chartMenuItems() ?? []) }
        ]))
        let more = UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"), menu: UIMenu(children: [
            UIDeferredMenuElement.uncached { [weak self] done in done(self?.moreMenuItems() ?? []) }
        ]))
        switch mode {
        case .sheet: navigationItem.rightBarButtonItems = [more, redoItem, undoItem]
        case .data:  navigationItem.rightBarButtonItems = []
        }
        _ = chartItem
    }

    @objc private func undoTapped() { if isEditingCell { cancelEdit() }; doc.undo() }
    @objc private func redoTapped() { if isEditingCell { cancelEdit() }; doc.redo() }

    private func buildFormulaBar() {
        let bar = UIView()
        bar.backgroundColor = .secondarySystemBackground
        bar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bar)
        nameLabel.font = .monospacedSystemFont(ofSize: 13, weight: .semibold)
        nameLabel.textAlignment = .center
        nameLabel.textColor = .label
        nameLabel.backgroundColor = .tertiarySystemBackground
        nameLabel.layer.cornerRadius = 6
        nameLabel.clipsToBounds = true
        nameLabel.isUserInteractionEnabled = true
        nameLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(nameTapped)))
        let fx = UILabel()
        fx.text = "ƒx"
        fx.font = .italicSystemFont(ofSize: 15)
        fx.textColor = .secondaryLabel
        formulaField.font = .monospacedSystemFont(ofSize: 15, weight: .regular)
        formulaField.placeholder = "Nhập số, chữ hoặc công thức (=SUM(A1:A5))"
        formulaField.autocorrectionType = .no
        formulaField.autocapitalizationType = .none
        formulaField.spellCheckingType = .no
        formulaField.smartQuotesType = .no
        formulaField.smartDashesType = .no
        formulaField.returnKeyType = .done
        formulaField.clearButtonMode = .whileEditing
        formulaField.delegate = self
        formulaField.inputAccessoryView = keyBar
        formulaField.addTarget(self, action: #selector(fieldChanged), for: .editingChanged)
        keyBar.onInsert = { [weak self] s in self?.keyInsert(s) }
        keyBar.onFunctions = { [weak self] in self?.showFunctionPicker() }
        keyBar.onTab = { [weak self] in self?.commitEdit(move: false); self?.moveSelection(dr: 0, dc: 1) }
        for (b, icon, color) in [(okButton, "checkmark.circle.fill", UIColor.systemGreen), (cancelButton, "xmark.circle.fill", UIColor.systemRed)] {
            b.setImage(UIImage(systemName: icon), for: .normal)
            b.tintColor = color
            b.isHidden = true
        }
        okButton.addAction(UIAction { [weak self] _ in self?.commitEdit(move: true) }, for: .touchUpInside)
        cancelButton.addAction(UIAction { [weak self] _ in self?.cancelEdit() }, for: .touchUpInside)
        for v in [nameLabel, fx, formulaField, okButton, cancelButton] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; bar.addSubview(v) }
        hintLabel.font = .systemFont(ofSize: 12)
        hintLabel.textColor = .secondaryLabel
        hintLabel.backgroundColor = .secondarySystemBackground
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hintLabel)
        hintHeight = hintLabel.heightAnchor.constraint(equalToConstant: 0)
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: g.topAnchor), bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor), bar.heightAnchor.constraint(equalToConstant: 40),
            nameLabel.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 8), nameLabel.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            nameLabel.widthAnchor.constraint(equalToConstant: 76), nameLabel.heightAnchor.constraint(equalToConstant: 28),
            fx.leadingAnchor.constraint(equalTo: nameLabel.trailingAnchor, constant: 8), fx.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            formulaField.leadingAnchor.constraint(equalTo: fx.trailingAnchor, constant: 8), formulaField.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            formulaField.trailingAnchor.constraint(equalTo: cancelButton.leadingAnchor, constant: -4),
            cancelButton.trailingAnchor.constraint(equalTo: okButton.leadingAnchor, constant: -2), cancelButton.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            okButton.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -8), okButton.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            cancelButton.widthAnchor.constraint(equalToConstant: 30), okButton.widthAnchor.constraint(equalToConstant: 30),
            hintLabel.topAnchor.constraint(equalTo: bar.bottomAnchor), hintLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hintLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor), hintHeight,
        ])
    }

    private func buildGrid() {
        scroll.delegate = self
        scroll.showsHorizontalScrollIndicator = true
        scroll.showsVerticalScrollIndicator = true
        scroll.bounces = true
        scroll.alwaysBounceHorizontal = true
        scroll.alwaysBounceVertical = true
        scroll.backgroundColor = .systemBackground
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        cells.vc = self; heads.vc = self
        scroll.addSubview(cells)
        scroll.addSubview(heads)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.delegate = self
        cells.addGestureRecognizer(tap)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        pan.maximumNumberOfTouches = 1
        cells.addGestureRecognizer(pan)
        scroll.panGestureRecognizer.require(toFail: pan)
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        scroll.addGestureRecognizer(pinch)
        cells.addInteraction(UIContextMenuInteraction(delegate: self))
    }

    private func buildBottomBars() {
        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabel
        statusLabel.textAlignment = .right
        statusLabel.backgroundColor = .secondarySystemBackground
        formatBar.backgroundColor = .secondarySystemBackground
        formatBar.showsHorizontalScrollIndicator = false
        tabsBar.backgroundColor = .tertiarySystemBackground
        tabsBar.showsHorizontalScrollIndicator = false
        for v in [statusLabel, formatBar, tabsBar] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(v) }
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: hintLabel.bottomAnchor), scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor), scroll.bottomAnchor.constraint(equalTo: statusLabel.topAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 0), statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            statusLabel.heightAnchor.constraint(equalToConstant: 18), statusLabel.bottomAnchor.constraint(equalTo: formatBar.topAnchor),
            formatBar.leadingAnchor.constraint(equalTo: view.leadingAnchor), formatBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            formatBar.heightAnchor.constraint(equalToConstant: 40), formatBar.bottomAnchor.constraint(equalTo: tabsBar.topAnchor),
            tabsBar.leadingAnchor.constraint(equalTo: view.leadingAnchor), tabsBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabsBar.heightAnchor.constraint(equalToConstant: 38), tabsBar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])
        _ = g
        buildFormatBar()
    }

    // MARK: thanh định dạng

    private func fbutton(_ symbol: String? = nil, title: String? = nil, bold: Bool = false, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        var cfg = UIButton.Configuration.plain()
        if let s = symbol { cfg.image = UIImage(systemName: s) }
        if let t = title {
            var a = AttributedString(t)
            a.font = bold ? UIFont.boldSystemFont(ofSize: 16) : UIFont.systemFont(ofSize: 15)
            cfg.attributedTitle = a
        }
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 9, bottom: 6, trailing: 9)
        b.configuration = cfg
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func buildFormatBar() {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 0
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        formatBar.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: formatBar.contentLayoutGuide.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: formatBar.contentLayoutGuide.trailingAnchor, constant: -6),
            stack.topAnchor.constraint(equalTo: formatBar.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: formatBar.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: formatBar.frameLayoutGuide.heightAnchor),
        ])
        func sep() { let v = UIView(); v.backgroundColor = .separator; v.translatesAutoresizingMaskIntoConstraints = false; v.widthAnchor.constraint(equalToConstant: 1).isActive = true; v.heightAnchor.constraint(equalToConstant: 22).isActive = true; stack.addArrangedSubview(v) }
        stack.addArrangedSubview(fbutton(title: "B", bold: true) { [weak self] in self?.toggleFormat { $0.b } set: { $0.b = $1 } })
        let it = fbutton("italic") { [weak self] in self?.toggleFormat { $0.i } set: { $0.i = $1 } }
        stack.addArrangedSubview(it)
        stack.addArrangedSubview(fbutton("underline") { [weak self] in self?.toggleFormat { $0.u } set: { $0.u = $1 } })
        stack.addArrangedSubview(fbutton("strikethrough") { [weak self] in self?.toggleFormat { $0.s } set: { $0.s = $1 } })
        sep()
        stack.addArrangedSubview(fbutton("text.alignleft") { [weak self] in self?.applyFormat { $0.al = 1 } })
        stack.addArrangedSubview(fbutton("text.aligncenter") { [weak self] in self?.applyFormat { $0.al = 2 } })
        stack.addArrangedSubview(fbutton("text.alignright") { [weak self] in self?.applyFormat { $0.al = 3 } })
        stack.addArrangedSubview(fbutton("arrow.turn.down.left") { [weak self] in self?.toggleFormat { $0.wrap } set: { $0.wrap = $1 } })
        sep()
        stack.addArrangedSubview(fbutton("paintbucket") { [weak self] in self?.pickColor(.fill) })
        stack.addArrangedSubview(fbutton("character") { [weak self] in self?.pickColor(.text) })
        stack.addArrangedSubview(borderMenuButton())
        sep()
        stack.addArrangedSubview(numberFormatButton())
        stack.addArrangedSubview(fbutton(title: "−.0") { [weak self] in self?.changeDecimals(-1) })
        stack.addArrangedSubview(fbutton(title: "+.0") { [weak self] in self?.changeDecimals(1) })
        sep()
        stack.addArrangedSubview(fbutton("textformat.size.smaller") { [weak self] in self?.changeFontSize(-1) })
        stack.addArrangedSubview(fbutton("textformat.size.larger") { [weak self] in self?.changeFontSize(1) })
        stack.addArrangedSubview(fbutton("rectangle.split.2x1") { [weak self] in self?.toggleMerge() })
        stack.addArrangedSubview(fbutton("eraser") { [weak self] in self?.clearFormats() })
    }

    private func borderMenuButton() -> UIButton {
        let b = fbutton("squareshape.split.2x2") {}
        func item(_ t: String, _ v: Int) -> UIAction { UIAction(title: t) { [weak self] _ in self?.applyFormat { $0.bd = v == 0 ? nil : v } } }
        b.menu = UIMenu(children: [item("Viền tất cả", 1), item("Viền dưới", 2), item("Viền trên", 3), item("Viền trái", 4), item("Viền phải", 5), item("Không viền", 0)])
        b.showsMenuAsPrimaryAction = true
        return b
    }

    private func numberFormatButton() -> UIButton {
        let b = fbutton(title: "123") {}
        let kinds: [(String, String)] = [("general", "Chung"), ("number", "Số có dấu phẩy (1,234.50)"), ("fixed", "Số cố định"), ("percent", "Phần trăm"),
                                         ("usd", "Tiền USD ($)"), ("vnd", "Tiền VND (₫)"), ("eur", "Tiền EUR (€)"), ("date", "Ngày (dd/mm/yyyy)"),
                                         ("datetime", "Ngày giờ"), ("time", "Giờ"), ("sci", "Khoa học (1.2E+3)"), ("text", "Văn bản")]
        b.menu = UIMenu(children: kinds.map { k in UIAction(title: k.1) { [weak self] _ in self?.applyFormat { $0.nf = k.0 == "general" ? nil : k.0; $0.dec = nil } } })
        b.showsMenuAsPrimaryAction = true
        return b
    }

    // MARK: tab trang

    func rebuildTabs() {
        for v in tabsBar.subviews { v.removeFromSuperview() }
        var x: CGFloat = 6
        for (i, s) in doc.book.sheets.enumerated() {
            let b = UIButton(type: .system)
            var cfg = i == doc.activeIndex ? UIButton.Configuration.filled() : UIButton.Configuration.plain()
            cfg.title = s.name
            cfg.cornerStyle = .capsule
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 5, leading: 14, bottom: 5, trailing: 14)
            b.configuration = cfg
            b.addAction(UIAction { [weak self] _ in
                guard let self = self else { return }
                if self.isEditingCell { self.commitEdit(move: false) }
                self.doc.setActive(i)
            }, for: .touchUpInside)
            b.menu = tabMenu(i)
            b.showsMenuAsPrimaryAction = false
            let w = b.sizeThatFits(CGSize(width: 300, height: 30)).width
            b.frame = CGRect(x: x, y: 4, width: w, height: 30)
            tabsBar.addSubview(b)
            x += w + 4
        }
        let add = UIButton(type: .system)
        add.setImage(UIImage(systemName: "plus.circle.fill"), for: .normal)
        add.frame = CGRect(x: x + 2, y: 4, width: 34, height: 30)
        add.addAction(UIAction { [weak self] _ in self?.addSheet() }, for: .touchUpInside)
        tabsBar.addSubview(add)
        tabsBar.contentSize = CGSize(width: x + 48, height: 38)
    }

    // MARK: cập nhật khi dữ liệu đổi

    func docChanged() {
        if lastSheet != doc.activeIndex {
            lastSheet = doc.activeIndex
            extraRows = 0; extraCols = 0
            active = CellRef(r: 0, c: 0)
            sel = CellRange(active)
            selectedChartID = nil
            scroll.contentOffset = .zero
            if isEditingCell { isEditingCell = false; formulaField.resignFirstResponder() }
        }
        relayout()
        undoItem?.isEnabled = doc.canUndo
        redoItem?.isEnabled = doc.canRedo
        rebuildTabs()
        nameLabel.text = sel.a1
        if !isEditingCell { refreshFormulaField() }
        updateStatus()
    }

    func relayout() {
        let sh = doc.sheet
        layout.rebuild(sheet: sh, extraRows: extraRows, extraCols: extraCols)
        cond = sh.cond.isEmpty ? nil : SheetCondEngine(sheet: sh, calc: doc.calc, si: doc.activeIndex)
        scroll.contentSize = layout.contentSize
        layoutCanvases()
        layoutCharts()
        redrawGrid()
    }

    func redrawGrid() {
        cells.setNeedsDisplay()
        heads.setNeedsDisplay()
    }

    private func layoutCanvases() {
        let o = scroll.contentOffset
        let f = CGRect(origin: o, size: scroll.bounds.size)
        layout.ox = max(0, o.x); layout.oy = max(0, o.y)
        if cells.frame != f { cells.frame = f; heads.frame = f }
    }

    func scrollViewDidScroll(_ s: UIScrollView) {
        layoutCanvases()
        redrawGrid()
        if s.contentOffset.y + s.bounds.height > s.contentSize.height - 160 && layout.rows < SheetRef.maxRows {
            extraRows += 60
            relayout()
        }
        if s.contentOffset.x + s.bounds.width > s.contentSize.width - 160 && layout.cols < SheetRef.maxCols {
            extraCols += 8
            relayout()
        }
    }

    // MARK: biểu đồ nổi

    func layoutCharts() {
        if mode == .data {
            for (_, v) in chartViews { v.removeFromSuperview() }
            chartViews = [:]
            return
        }
        let sh = doc.sheet
        let ids = Set(sh.charts.map { $0.id })
        for (id, v) in chartViews where !ids.contains(id) { v.removeFromSuperview(); chartViews[id] = nil }
        let z = layout.zoom
        for spec in sh.charts {
            let v: ChartView
            if let e = chartViews[spec.id] { v = e } else {
                v = ChartView(frame: .zero)
                let pan = UIPanGestureRecognizer(target: self, action: #selector(chartPan(_:)))
                pan.delegate = self
                v.addGestureRecognizer(pan)
                v.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(chartTap(_:))))
                v.addInteraction(UIContextMenuInteraction(delegate: self))
                scroll.addSubview(v)
                chartViews[spec.id] = v
            }
            v.spec = spec
            v.data = ChartDataBuilder.build(spec, book: doc.book, calc: doc.calc, hostSheet: doc.activeIndex)
            if chartPanMode == 0 {
                v.frame = CGRect(x: layout.hw + CGFloat(spec.x) * z, y: layout.hh + CGFloat(spec.y) * z, width: CGFloat(spec.w) * z, height: CGFloat(spec.h) * z)
            }
            v.selected = spec.id == selectedChartID
            scroll.bringSubviewToFront(v)
        }
        scroll.bringSubviewToFront(heads)
    }

    private func chartID(of v: UIView?) -> String? {
        guard let v = v as? ChartView else { return nil }
        return v.spec.id
    }

    @objc private func chartTap(_ g: UITapGestureRecognizer) {
        guard let id = chartID(of: g.view) else { return }
        if isEditingCell { commitEdit(move: false) }
        selectedChartID = selectedChartID == id ? nil : id
        layoutCharts()
    }

    @objc private func chartPan(_ g: UIPanGestureRecognizer) {
        guard let v = g.view as? ChartView else { return }
        let id = v.spec.id
        switch g.state {
        case .began:
            scroll.isScrollEnabled = false
            doc.beginChange()
            chartStart = v.frame
            let p = g.location(in: v)
            chartPanMode = (p.x > v.bounds.width - 34 && p.y > v.bounds.height - 34) ? 2 : 1
            selectedChartID = id
            for (_, c) in chartViews { c.selected = c.spec.id == id }
        case .changed:
            let t = g.translation(in: scroll)
            var f = chartStart
            if chartPanMode == 2 {
                f.size.width = max(120, f.width + t.x); f.size.height = max(90, f.height + t.y)
            } else {
                f.origin.x += t.x; f.origin.y += t.y
            }
            v.frame = f
        case .ended, .cancelled, .failed:
            scroll.isScrollEnabled = true
            let z = layout.zoom
            let f = v.frame
            chartPanMode = 0
            doc.mutateSheet { sh in
                if let i = sh.charts.firstIndex(where: { $0.id == id }) {
                    sh.charts[i].x = Double(max(0, (f.minX - self.layout.hw) / z)); sh.charts[i].y = Double(max(0, (f.minY - self.layout.hh) / z))
                    sh.charts[i].w = Double(f.width / z); sh.charts[i].h = Double(f.height / z)
                }
            }
        default: break
        }
    }

    // MARK: chọn ô

    func selectCell(_ ref: CellRef, extend: Bool = false) {
        let r = min(max(ref.r, 0), layout.rows - 1), c = min(max(ref.c, 0), layout.cols - 1)
        if extend {
            sel = CellRange(active, CellRef(r: r, c: c))
        } else {
            active = CellRef(r: r, c: c)
            if let m = doc.sheet.merge(containing: r, c) { sel = m; active = CellRef(r: m.r0, c: m.c0) }
            else { sel = CellRange(active) }
        }
        selectedChartID = nil
        for (_, cv) in chartViews { cv.selected = false }
        selectionChanged()
        scrollToVisible(active)
    }

    func selectRange(_ g: CellRange) {
        sel = g
        active = CellRef(r: g.r0, c: g.c0)
        selectionChanged()
    }

    func selectionChanged() {
        nameLabel.text = sel.a1
        if !isEditingCell { refreshFormulaField() }
        updateStatus()
        redrawGrid()
    }

    func moveSelection(dr: Int, dc: Int) {
        var r = active.r + dr, c = active.c + dc
        // bỏ qua hàng/cột ẩn
        let sh = doc.sheet
        while r >= 0 && r < layout.rows && sh.hiddenRows.contains(r) { r += dr == 0 ? 1 : dr }
        while c >= 0 && c < layout.cols && sh.hiddenCols.contains(c) { c += dc == 0 ? 1 : dc }
        selectCell(CellRef(r: r, c: c))
    }

    func scrollToVisible(_ ref: CellRef) {
        guard ref.r < layout.rows, ref.c < layout.cols else { return }
        let rect = layout.cellRect(ref.r, ref.c)
        let vis = CGRect(x: layout.hw, y: layout.hh, width: scroll.bounds.width - layout.hw, height: scroll.bounds.height - layout.hh)
        var o = scroll.contentOffset
        if ref.c >= layout.freezeC {
            if rect.minX < vis.minX + layout.colX[layout.freezeC] { o.x -= (vis.minX + layout.colX[layout.freezeC] - rect.minX) }
            else if rect.maxX > vis.maxX { o.x += rect.maxX - vis.maxX }
        }
        if ref.r >= layout.freezeR {
            if rect.minY < vis.minY + layout.rowY[layout.freezeR] { o.y -= (vis.minY + layout.rowY[layout.freezeR] - rect.minY) }
            else if rect.maxY > vis.maxY { o.y += rect.maxY - vis.maxY }
        }
        o.x = max(0, o.x); o.y = max(0, o.y)
        if o != scroll.contentOffset { scroll.setContentOffset(o, animated: false) }
    }

    @objc private func nameTapped() { nameLabelTapped() }

    // MARK: thống kê vùng chọn

    func updateStatus() {
        var nums: [Double] = []
        var count = 0
        let calc = doc.calc, si = doc.activeIndex
        if sel.rows * sel.cols <= 20000 && !sel.isSingle {
            for r in sel.r0...min(sel.r1, layout.rows - 1) {
                for c in sel.c0...min(sel.c1, layout.cols - 1) {
                    let v = calc.value(si, r, c)
                    if v.isEmptyVal { continue }
                    count += 1
                    if case .num(let d) = v { nums.append(d) }
                }
            }
        }
        var parts: [String] = []
        if !sel.isSingle {
            parts.append("\(sel.rows)×\(sel.cols)")
            if count > 0 { parts.append("Đếm: \(count)") }
            if !nums.isEmpty {
                let sum = nums.reduce(0, +)
                parts.append("Tổng: " + SheetFormat.general((sum * 1e6).rounded() / 1e6))
                parts.append("TB: " + SheetFormat.general(((sum / Double(nums.count)) * 1e4).rounded() / 1e4))
                parts.append("Min: " + SheetFormat.general(nums.min() ?? 0))
                parts.append("Max: " + SheetFormat.general(nums.max() ?? 0))
            }
        }
        let z = Int((layout.zoom * 100).rounded())
        parts.append("\(z)%")
        if !doc.sheet.filterDesc.isEmpty { parts.insert("Lọc: " + doc.sheet.filterDesc, at: 0) }
        statusLabel.text = parts.joined(separator: "   ") + "  "
    }

    // MARK: thanh công thức / chỉnh sửa

    func refreshFormulaField() {
        formulaField.text = doc.sheet.raw(active.r, active.c)
        okButton.isHidden = true
        cancelButton.isHidden = true
        setHint(nil)
    }

    private func setHint(_ s: String?) {
        hintLabel.text = s.map { "  " + $0 }
        hintHeight.constant = (s == nil || s!.isEmpty) ? 0 : 20
    }

    func textFieldDidBeginEditing(_ tf: UITextField) {
        if !isEditingCell {
            isEditingCell = true
            editOriginal = doc.sheet.raw(active.r, active.c)
        }
        okButton.isHidden = false
        cancelButton.isHidden = false
        redrawGrid()
        fieldChanged()
    }

    func textFieldShouldReturn(_ tf: UITextField) -> Bool {
        commitEdit(move: true)
        return false
    }

    func textFieldDidEndEditing(_ tf: UITextField) {
        if isEditingCell && !suppressCommit { commitEdit(move: false) }
    }

    func beginEdit(initial: String? = nil) {
        isEditingCell = true
        editOriginal = doc.sheet.raw(active.r, active.c)
        if let s = initial { formulaField.text = s }
        formulaField.becomeFirstResponder()
    }

    func commitEdit(move: Bool) {
        guard isEditingCell else { return }
        isEditingCell = false
        let text = formulaField.text ?? ""
        formulaField.resignFirstResponder()
        okButton.isHidden = true; cancelButton.isHidden = true
        setHint(nil)
        if text != editOriginal {
            let ref = active
            doc.beginChange()
            doc.mutateSheet { $0.setRaw(ref.r, ref.c, text) }
        }
        if move { moveSelection(dr: 1, dc: 0) } else { refreshFormulaField(); redrawGrid() }
    }

    func cancelEdit() {
        guard isEditingCell else { return }
        isEditingCell = false
        formulaField.resignFirstResponder()
        refreshFormulaField()
        redrawGrid()
    }

    @objc private func fieldChanged() {
        let text = formulaField.text ?? ""
        // gợi ý hàm theo chữ đang gõ
        var suggestion: [String] = []
        if text.hasPrefix("="), let tail = trailingIdentifier(text), tail.count >= 1 {
            let up = tail.uppercased()
            suggestion = SheetFunctions.all.filter { $0.hasPrefix(up) && $0 != up }
        }
        if suggestion.isEmpty { keyBar.showSymbols() } else { keyBar.showSuggestions(suggestion) }
        setHint(currentSignature(text))
    }

    private func trailingIdentifier(_ t: String) -> String? {
        var out = ""
        for ch in t.reversed() {
            if ch.isLetter || ch == "_" || ch == "." || (ch.isNumber && !out.isEmpty) { out.insert(ch, at: out.startIndex) } else { break }
        }
        guard let f = out.first, f.isLetter else { return nil }
        return out
    }

    /// Tên hàm đang gõ dở (trong ngoặc chưa đóng) → hiện chữ ký.
    private func currentSignature(_ text: String) -> String? {
        guard text.hasPrefix("=") else { return nil }
        var inStr = false
        var stack: [String.Index] = []
        var i = text.startIndex
        while i < text.endIndex {
            let ch = text[i]
            if ch == "\"" { inStr.toggle() }
            else if !inStr {
                if ch == "(" { stack.append(i) } else if ch == ")" { _ = stack.popLast() }
            }
            i = text.index(after: i)
        }
        guard let open = stack.last else { return nil }
        let before = String(text[text.startIndex..<open])
        guard let name = trailingIdentifier(before) else { return nil }
        let up = name.uppercased()
        return SheetFunctions.signatures[up] ?? (SheetFunctions.all.contains(up) ? up + "(…)" : nil)
    }

    private func keyInsert(_ s: String) {
        if s.hasPrefix("\u{1}") {
            // thay chữ đang gõ bằng tên hàm
            let name = String(s.dropFirst())
            let text = formulaField.text ?? ""
            if let tail = trailingIdentifier(text) {
                for _ in 0..<tail.count { formulaField.deleteBackward() }
            }
            formulaField.insertText(name + "(")
            return
        }
        formulaField.insertText(s)
    }

    func showFunctionPicker() {
        if !isEditingCell {
            isEditingCell = true
            editOriginal = doc.sheet.raw(active.r, active.c)
        }
        if formulaField.text?.hasPrefix("=") != true { formulaField.text = "=" }
        suppressCommit = true
        formulaField.resignFirstResponder()
        let ac = UIAlertController(title: "Chèn hàm", message: nil, preferredStyle: .actionSheet)
        for g in SheetFunctions.groups {
            ac.addAction(UIAlertAction(title: g.title + " (\(g.names.count))", style: .default) { [weak self] _ in self?.showFunctionGroup(g.title, g.names) })
        }
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel) { [weak self] _ in self?.finishPicker(nil) })
        ac.popoverPresentationController?.sourceView = formulaField
        present(ac, animated: true)
    }

    private func finishPicker(_ name: String?) {
        suppressCommit = false
        guard let n = name else { cancelEdit(); return }
        formulaField.becomeFirstResponder()
        formulaField.insertText(n + "(")
    }

    private func showFunctionGroup(_ title: String, _ names: [String]) {
        let vc = SheetFunctionListViewController(title: title, names: names) { [weak self] n in
            self?.dismiss(animated: true) { self?.finishPicker(n) }
        }
        vc.onCancel = { [weak self] in self?.finishPicker(nil) }
        present(UINavigationController(rootViewController: vc), animated: true)
    }

    // MARK: cử chỉ lưới

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        if let p = g as? UIPanGestureRecognizer, p.view === cells {
            return panModeAt(p.location(in: cells)) != nil
        }
        if let p = g as? UIPanGestureRecognizer, let v = p.view as? ChartView {
            return v.spec.id == selectedChartID
        }
        return true
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { false }

    private func panModeAt(_ p: CGPoint) -> PanMode? {
        let L = layout
        if p.y < L.hh && p.x > L.hw {
            let c = L.colAt(p.x)
            let right = L.screenX(c) + (L.colX[c + 1] - L.colX[c])
            if abs(p.x - right) < 14 { return .resizeCol(c) }
            let left = L.screenX(c)
            if c > 0 && abs(p.x - left) < 14 && L.colX[c] - L.colX[c - 1] > 0 { return .resizeCol(c - 1) }
        }
        if p.x < L.hw && p.y > L.hh {
            let r = L.rowAt(p.y)
            let bottom = L.screenY(r) + (L.rowY[r + 1] - L.rowY[r])
            if abs(p.y - bottom) < 12 { return .resizeRow(r) }
        }
        if !isEditingCell {
            let sr = L.rangeRect(sel)
            if hypot(p.x - sr.maxX, p.y - sr.maxY) < 26 { return .extendBR }
            if hypot(p.x - sr.minX, p.y - sr.minY) < 26 && !sel.isSingle { return .extendTL }
        }
        return nil
    }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        let p = g.location(in: cells)
        switch g.state {
        case .began:
            let start = CGPoint(x: p.x - g.translation(in: cells).x, y: p.y - g.translation(in: cells).y)
            panMode = panModeAt(start) ?? .none
            scroll.isScrollEnabled = false
            doc.beginChange()
            switch panMode {
            case .resizeCol(let c): panStartSize = layout.colX[c + 1] - layout.colX[c]
            case .resizeRow(let r): panStartSize = layout.rowY[r + 1] - layout.rowY[r]
            case .extendBR: panAnchor = CellRef(r: sel.r0, c: sel.c0)
            case .extendTL: panAnchor = CellRef(r: sel.r1, c: sel.c1)
            case .none: break
            }
            panStartX = start.x; panStartY = start.y
        case .changed:
            switch panMode {
            case .resizeCol(let c):
                let w = max(24, Double((panStartSize + g.translation(in: cells).x) / layout.zoom))
                doc.mutateSheet { $0.colW[String(c)] = w }
            case .resizeRow(let r):
                let h = max(14, Double((panStartSize + g.translation(in: cells).y) / layout.zoom))
                doc.mutateSheet { $0.rowH[String(r)] = h }
            case .extendBR, .extendTL:
                let c = layout.colAt(min(max(p.x, layout.hw + 1), cells.bounds.width - 1))
                let r = layout.rowAt(min(max(p.y, layout.hh + 1), cells.bounds.height - 1))
                sel = CellRange(panAnchor, CellRef(r: r, c: c))
                nameLabel.text = sel.a1
                // tự cuộn khi chạm mép
                var o = scroll.contentOffset
                if p.x > cells.bounds.width - 30 { o.x += 12 } else if p.x < layout.hw + 30 && o.x > 0 { o.x = max(0, o.x - 12) }
                if p.y > cells.bounds.height - 30 { o.y += 12 } else if p.y < layout.hh + 30 && o.y > 0 { o.y = max(0, o.y - 12) }
                if o != scroll.contentOffset { scroll.setContentOffset(o, animated: false) }
                updateStatus()
                redrawGrid()
            case .none: break
            }
        case .ended, .cancelled, .failed:
            scroll.isScrollEnabled = true
            panMode = .none
            if !isEditingCell { refreshFormulaField() }
            redrawGrid()
        default: break
        }
    }

    @objc private func handleTap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: cells)
        let L = layout
        if p.x < L.hw && p.y < L.hh {
            if isEditingCell { commitEdit(move: false) }
            selectRange(CellRange(r0: 0, c0: 0, r1: max(0, (doc.sheet.usedRange?.r1 ?? 0)), c1: max(0, (doc.sheet.usedRange?.c1 ?? 0))))
            return
        }
        if p.y < L.hh {
            if isEditingCell { commitEdit(move: false) }
            let c = L.colAt(p.x)
            let lastRow = max(0, doc.sheet.usedRange?.r1 ?? 0)
            if sel.c0 == c && sel.c1 == c && sel.r0 == 0 && sel.r1 == lastRow { showColumnMenu(c, from: p); return }
            selectRange(CellRange(r0: 0, c0: c, r1: lastRow, c1: c))
            return
        }
        if p.x < L.hw {
            if isEditingCell { commitEdit(move: false) }
            let r = L.rowAt(p.y)
            let lastCol = max(0, doc.sheet.usedRange?.c1 ?? 0)
            if sel.r0 == r && sel.r1 == r && sel.c0 == 0 && sel.c1 == lastCol { showRowMenu(r, from: p); return }
            selectRange(CellRange(r0: r, c0: 0, r1: r, c1: lastCol))
            return
        }
        let ref = CellRef(r: L.rowAt(p.y), c: L.colAt(p.x))
        if isEditingCell {
            if pointModeActive() {
                formulaField.insertText(SheetRef.name(ref.r, ref.c))
                return
            }
            commitEdit(move: false)
        }
        if ref == active && sel.isSingle { beginEdit(); return }
        selectCell(ref)
    }

    private func pointModeActive() -> Bool {
        let t = formulaField.text ?? ""
        guard t.hasPrefix("=") else { return false }
        if t == "=" { return true }
        guard let last = t.last else { return false }
        return "=+-*/^&(,:;<>".contains(last)
    }

    @objc private func handlePinch(_ g: UIPinchGestureRecognizer) {
        if g.state == .changed {
            let z = min(2.5, max(0.4, layout.zoom * g.scale))
            g.scale = 1
            if abs(z - layout.zoom) > 0.002 {
                // giữ nguyên tâm
                let ratio = z / layout.zoom
                layout.zoom = z
                var o = scroll.contentOffset
                o.x *= ratio; o.y *= ratio
                relayout()
                scroll.setContentOffset(o, animated: false)
                updateStatus()
            }
        }
    }

    // MARK: menu ngữ cảnh (giữ lâu)

    func contextMenuInteraction(_ interaction: UIContextMenuInteraction, configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
        if let cv = interaction.view as? ChartView {
            let id = cv.spec.id
            return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
                UIMenu(children: self?.chartItemMenu(id) ?? [])
            }
        }
        guard interaction.view === cells else { return nil }
        let L = layout
        guard location.x > L.hw, location.y > L.hh else { return nil }
        let ref = CellRef(r: L.rowAt(location.y), c: L.colAt(location.x))
        if !sel.contains(ref.r, ref.c) { selectCell(ref) }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            UIMenu(children: self?.cellMenuItems() ?? [])
        }
    }

    // MARK: màu

    func pickColor(_ target: SheetColorTarget, chartID: String? = nil) {
        colorTarget = target
        colorChartID = chartID
        let p = UIColorPickerViewController()
        p.delegate = self
        p.supportsAlpha = false
        switch target {
        case .fill: p.selectedColor = UIColor(sheetHex: doc.sheet.format(active.r, active.c).bg) ?? .systemYellow
        case .text: p.selectedColor = UIColor(sheetHex: doc.sheet.format(active.r, active.c).tc) ?? .systemRed
        case .chartBg: p.selectedColor = .white
        }
        present(p, animated: true)
    }

    func colorPickerViewController(_ vc: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool) {
        guard !continuously else { return }
        let hex = color.sheetHex
        switch colorTarget {
        case .fill: applyFormat { $0.bg = hex }
        case .text: applyFormat { $0.tc = hex }
        case .chartBg:
            if let id = colorChartID {
                doc.beginChange()
                doc.mutateSheet { sh in if let i = sh.charts.firstIndex(where: { $0.id == id }) { sh.charts[i].bg = hex } }
            }
        }
    }
}

/// Danh sách hàm theo nhóm để chọn.
final class SheetFunctionListViewController: UITableViewController {
    private let names: [String]
    private let pick: (String) -> Void
    init(title: String, names: [String], pick: @escaping (String) -> Void) {
        self.names = names
        self.pick = pick
        super.init(style: .insetGrouped)
        self.title = title
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancel))
    }
    required init?(coder: NSCoder) { fatalError() }
    var onCancel: (() -> Void)?
    @objc private func cancel() { dismiss(animated: true) { [weak self] in self?.onCancel?() } }
    override func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int { names.count }
    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        let n = names[ip.row]
        c.textLabel?.text = n
        c.textLabel?.font = .monospacedSystemFont(ofSize: 16, weight: .semibold)
        c.detailTextLabel?.text = SheetFunctions.signatures[n] ?? n + "(…)"
        c.detailTextLabel?.textColor = .secondaryLabel
        return c
    }
    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) { pick(names[ip.row]) }
}
