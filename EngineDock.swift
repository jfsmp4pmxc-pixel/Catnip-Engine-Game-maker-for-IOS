// EngineDock.swift — bảng điều khiển của Catnip Engine: Cảnh (hierarchy), Thuộc tính (inspector), Tài nguyên, Console.
// Trên iPhone bảng nằm dưới như "bottom sheet" kéo được; trên iPad/ngang nằm bên phải. Chưa build/kiểm chứng.

import UIKit

// MARK: - Ô nhập số (kéo ngang trên nhãn để chỉnh nhanh)

final class EngineNumberRow: UIView, UITextFieldDelegate {
    private let label = UILabel()
    private let field = UITextField()
    private let step: Double
    private var scrubStart: Double = 0
    private(set) var value: Double = 0
    var onBegin: (() -> Void)?
    var onChange: ((Double) -> Void)?

    init(title: String, value: Double, step: Double) {
        self.step = step
        super.init(frame: .zero)
        label.text = title
        label.font = .systemFont(ofSize: 15)
        label.isUserInteractionEnabled = true
        label.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(scrub(_:))))
        field.font = .monospacedDigitSystemFont(ofSize: 15, weight: .regular)
        field.textAlignment = .right
        field.keyboardType = .numbersAndPunctuation
        field.returnKeyType = .done
        field.borderStyle = .none
        field.layer.cornerRadius = 6
        field.delegate = self
        field.addTarget(self, action: #selector(began), for: .editingDidBegin)
        field.addTarget(self, action: #selector(edited), for: .editingChanged)
        addSubview(label); addSubview(field)
        setValue(value)
        applyTheme()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme() {
        let t = Appearance.theme
        label.textColor = t.mutedColor
        field.textColor = t.fgColor
        field.backgroundColor = t.bgColor
        field.keyboardAppearance = t.isDark ? .dark : .light
    }

    static func format(_ v: Double) -> String {
        var s = String(format: "%.2f", v)
        while s.contains("."), s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s == "-0" ? "0" : s
    }

    /// Đặt giá trị từ ngoài (không gọi onChange); không ghi đè khi người dùng đang gõ.
    func setValue(_ v: Double) {
        value = v
        if !field.isFirstResponder { field.text = Self.format(v) }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = CGRect(x: 0, y: 0, width: bounds.width * 0.5, height: bounds.height)
        field.frame = CGRect(x: bounds.width * 0.5, y: 4, width: bounds.width * 0.5, height: bounds.height - 8)
    }

    @objc private func began() { onBegin?() }
    @objc private func edited() {
        let txt = (field.text ?? "").replacingOccurrences(of: ",", with: ".")
        guard let v = Double(txt) else { return }
        value = v
        onChange?(v)
    }
    @objc private func scrub(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began: beginScrub()
        case .changed: scrub(dx: g.translation(in: self).x)
        default: break
        }
    }
    fileprivate func beginScrub() { scrubStart = value; onBegin?() }
    fileprivate func scrub(dx: CGFloat) {
        let steps = (dx / 6).rounded()
        let v = ((scrubStart + Double(steps) * step) * 100).rounded() / 100
        value = v
        field.text = Self.format(v)
        onChange?(v)
    }
    fileprivate func focusField() { field.becomeFirstResponder() }
    fileprivate var labelWidth: CGFloat { bounds.width * 0.5 }
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder(); return true }
    func textFieldDidEndEditing(_ textField: UITextField) { field.text = Self.format(value) }
}

// MARK: - Cảnh (hierarchy)

final class EngineHierarchyView: UIView, UITableViewDataSource, UITableViewDelegate {
    let doc: EngineDocument
    private let bar = UIView()
    private let countLabel = UILabel()
    private let addButton = EngineMenuButton(type: .system)
    private let table = UITableView(frame: .zero, style: .plain)

    init(doc: EngineDocument) {
        self.doc = doc
        super.init(frame: .zero)
        addSubview(bar); addSubview(table)
        bar.addSubview(countLabel); bar.addSubview(addButton)
        countLabel.font = .systemFont(ofSize: 13, weight: .medium)
        var cfg = UIButton.Configuration.tinted()
        cfg.title = "Thêm"
        cfg.image = UIImage(systemName: "plus")
        cfg.imagePadding = 4
        cfg.cornerStyle = .capsule
        cfg.buttonSize = .small
        addButton.configuration = cfg
        addButton.setItems { [weak self] in
            EngineNodeType.allCases.map { type in
                EngineMenuItem(title: type.title, symbol: type.symbol) { self?.doc.add(type) }
            }
        }
        table.dataSource = self; table.delegate = self
        table.rowHeight = 46
        table.register(UITableViewCell.self, forCellReuseIdentifier: "n")
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .engineDocChanged, object: doc)
        applyTheme()
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme() {
        let t = Appearance.theme
        backgroundColor = t.bg2Color
        table.backgroundColor = t.bg2Color
        table.separatorColor = t.borderColor.withAlphaComponent(0.5)
        countLabel.textColor = t.mutedColor
        addButton.tintColor = t.accentColor
        table.reloadData()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        bar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 44)
        countLabel.frame = CGRect(x: 16, y: 0, width: bounds.width - 120, height: 44)
        addButton.frame = CGRect(x: bounds.width - 100, y: 6, width: 88, height: 32)
        table.frame = CGRect(x: 0, y: 44, width: bounds.width, height: max(bounds.height - 44, 0))
    }

    @objc func refresh() {
        countLabel.text = "\(doc.scene.nodes.count) đối tượng · \(doc.scene.name)"
        table.reloadData()
    }

    private func node(at row: Int) -> EngineNode { doc.scene.nodes[doc.scene.nodes.count - 1 - row] }   // trên cùng = vẽ sau cùng

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { doc.scene.nodes.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "n", for: indexPath)
        let n = node(at: indexPath.row)
        let t = Appearance.theme
        var content = cell.defaultContentConfiguration()
        content.text = n.name
        content.textProperties.color = n.visible ? t.fgColor : t.mutedColor
        content.image = UIImage(systemName: n.type.symbol)
        content.imageProperties.tintColor = n.type == .camera ? UIColor(hex: "#f5c542") : t.accentColor
        content.secondaryText = n.components.isEmpty ? n.type.title : n.type.title + " · " + n.components.joined(separator: ", ")
        content.secondaryTextProperties.color = t.mutedColor
        content.secondaryTextProperties.font = .systemFont(ofSize: 11)
        cell.contentConfiguration = content
        let selected = n.id == doc.selectedID
        cell.backgroundColor = selected ? t.accentColor.withAlphaComponent(0.22) : t.bg2Color
        let id = n.id
        let eye = UIButton(type: .system, primaryAction: UIAction { [weak self] _ in
            self?.doc.beginChange()
            self?.doc.updateNode(id) { $0.visible.toggle() }
        })
        eye.setImage(UIImage(systemName: n.visible ? "eye" : "eye.slash"), for: .normal)
        eye.tintColor = n.visible ? t.mutedColor : t.mutedColor.withAlphaComponent(0.5)
        eye.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
        cell.accessoryView = eye
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        doc.selectedID = node(at: indexPath.row).id
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let id = node(at: indexPath.row).id
        let del = UIContextualAction(style: .destructive, title: "Xoá") { [weak self] _, _, done in self?.doc.delete(id); done(true) }
        let dup = UIContextualAction(style: .normal, title: "Nhân đôi") { [weak self] _, _, done in self?.doc.duplicate(id); done(true) }
        dup.backgroundColor = Appearance.theme.accentColor
        return UISwipeActionsConfiguration(actions: [del, dup])
    }

    func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration? {
        let id = node(at: indexPath.row).id
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            guard let self = self else { return nil }
            return UIMenu(children: self.rowMenuItems(id).map { item in
                UIAction(title: item.title, image: item.symbol.flatMap { UIImage(systemName: $0) },
                         attributes: item.destructive ? .destructive : []) { _ in item.handler() }
            })
        }
    }

    fileprivate func rowMenuItems(_ id: String) -> [EngineMenuItem] {
        [
            EngineMenuItem(title: "Nhân đôi", symbol: "plus.square.on.square") { [weak self] in self?.doc.duplicate(id) },
            EngineMenuItem(title: "Đưa lên trên", symbol: "square.2.layers.3d.top.filled") { [weak self] in self?.doc.move(id, by: 1) },
            EngineMenuItem(title: "Đưa xuống dưới", symbol: "square.2.layers.3d.bottom.filled") { [weak self] in self?.doc.move(id, by: -1) },
            EngineMenuItem(title: "Xoá", symbol: "trash", destructive: true) { [weak self] in self?.doc.delete(id) }
        ]
    }
}

// MARK: - Thuộc tính (inspector)

final class EngineInspectorView: UIView {
    let doc: EngineDocument
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private var builtFor: String??            // id đã dựng (nil = cảnh, .none = chưa dựng)
    private var numberRows: [String: EngineNumberRow] = [:]
    private var nameField: UITextField?
    private var textField: UITextField?
    private var visibleSwitch: UISwitch?
    private var colorWell: UIColorWell?
    private var lastColorUndo = Date.distantPast
    private var componentCount = -1

    init(doc: EngineDocument) {
        self.doc = doc
        super.init(frame: .zero)
        addSubview(scroll)
        scroll.addSubview(stack)
        scroll.keyboardDismissMode = .interactive
        stack.axis = .vertical
        stack.spacing = 2
        NotificationCenter.default.addObserver(self, selector: #selector(docChanged), name: .engineDocChanged, object: doc)
        rebuild()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme() { backgroundColor = Appearance.theme.bg2Color; builtFor = .none; rebuild() }

    override func layoutSubviews() {
        super.layoutSubviews()
        scroll.frame = bounds
        let w = bounds.width - 32
        let h = stack.systemLayoutSizeFitting(CGSize(width: w, height: UIView.layoutFittingCompressedSize.height),
                                              withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        stack.frame = CGRect(x: 16, y: 8, width: w, height: h)
        scroll.contentSize = CGSize(width: bounds.width, height: h + 40)
    }

    @objc private func docChanged() {
        let id = doc.selectedID
        let nodeComponents = doc.selected?.components.count ?? 0
        if builtFor != .some(id) || nodeComponents != componentCount { rebuild() } else { refreshValues() }
    }

    // MARK: Dựng

    private func header(_ text: String) -> UIView {
        let l = UILabel()
        l.text = text.uppercased()
        l.font = .systemFont(ofSize: 11, weight: .semibold)
        l.textColor = Appearance.theme.mutedColor
        let box = UIView()
        box.addSubview(l)
        l.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            l.leadingAnchor.constraint(equalTo: box.leadingAnchor), l.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -4),
            l.topAnchor.constraint(equalTo: box.topAnchor, constant: 14), box.heightAnchor.constraint(greaterThanOrEqualToConstant: 30)
        ])
        return box
    }

    private func fixed(_ v: UIView, _ h: CGFloat = 44) -> UIView {
        v.heightAnchor.constraint(equalToConstant: h).isActive = true
        return v
    }

    private func labeled(_ title: String, _ control: UIView, controlWidth: CGFloat? = nil) -> UIView {
        let row = UIView()
        let l = UILabel()
        l.text = title; l.font = .systemFont(ofSize: 15); l.textColor = Appearance.theme.mutedColor
        row.addSubview(l); row.addSubview(control)
        l.translatesAutoresizingMaskIntoConstraints = false
        control.translatesAutoresizingMaskIntoConstraints = false
        var cs = [
            l.leadingAnchor.constraint(equalTo: row.leadingAnchor), l.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            control.trailingAnchor.constraint(equalTo: row.trailingAnchor), control.centerYAnchor.constraint(equalTo: row.centerYAnchor)
        ]
        if let w = controlWidth { cs.append(control.widthAnchor.constraint(equalToConstant: w)) }
        else { cs.append(control.leadingAnchor.constraint(equalTo: row.centerXAnchor)) }
        NSLayoutConstraint.activate(cs)
        return fixed(row)
    }

    private func textRow(_ title: String, _ value: String, onBegin: @escaping () -> Void, onChange: @escaping (String) -> Void) -> (UIView, UITextField) {
        let t = Appearance.theme
        let f = UITextField()
        f.text = value; f.font = .systemFont(ofSize: 15); f.textAlignment = .right
        f.textColor = t.fgColor; f.backgroundColor = t.bgColor; f.layer.cornerRadius = 6
        f.returnKeyType = .done
        f.keyboardAppearance = t.isDark ? .dark : .light
        f.addAction(UIAction { _ in onBegin() }, for: .editingDidBegin)
        f.addAction(UIAction { a in onChange((a.sender as? UITextField)?.text ?? "") }, for: .editingChanged)
        f.addAction(UIAction { a in (a.sender as? UITextField)?.resignFirstResponder() }, for: .editingDidEndOnExit)
        f.heightAnchor.constraint(equalToConstant: 32).isActive = true
        return (labeled(title, f), f)
    }

    private func numberRow(_ key: String, _ title: String, _ value: Double, step: Double, apply: @escaping (inout EngineNode, Double) -> Void) -> UIView {
        let r = EngineNumberRow(title: title, value: value, step: step)
        r.onBegin = { [weak self] in self?.doc.beginChange() }
        r.onChange = { [weak self] v in
            guard let self = self, let id = self.doc.selectedID else { return }
            self.doc.updateNode(id) { apply(&$0, v) }
        }
        numberRows[key] = r
        return fixed(r, 40)
    }

    private func rebuild() {
        for v in stack.arrangedSubviews { stack.removeArrangedSubview(v); v.removeFromSuperview() }
        numberRows = [:]; nameField = nil; textField = nil; visibleSwitch = nil; colorWell = nil
        backgroundColor = Appearance.theme.bg2Color
        builtFor = .some(doc.selectedID)
        let t = Appearance.theme

        guard let n = doc.selected else { buildScene(); return }
        componentCount = n.components.count
        let id = n.id

        let (nameRow, nf) = textRow("Tên", n.name, onBegin: { [weak self] in self?.doc.beginChange() }) { [weak self] s in
            self?.doc.updateNode(id) { $0.name = s }
        }
        nameField = nf
        stack.addArrangedSubview(nameRow)
        let sw = UISwitch()
        sw.isOn = n.visible
        sw.addAction(UIAction { [weak self] a in
            self?.doc.beginChange()
            self?.doc.updateNode(id) { $0.visible = (a.sender as? UISwitch)?.isOn ?? true }
        }, for: .valueChanged)
        visibleSwitch = sw
        stack.addArrangedSubview(labeled("Hiển thị", sw, controlWidth: 51))

        stack.addArrangedSubview(header("Biến đổi"))
        stack.addArrangedSubview(numberRow("x", "Vị trí X", n.x, step: 1) { $0.x = $1 })
        stack.addArrangedSubview(numberRow("y", "Vị trí Y", n.y, step: 1) { $0.y = $1 })
        stack.addArrangedSubview(numberRow("rot", "Xoay (độ)", n.rotation, step: 1) { $0.rotation = $1 })
        stack.addArrangedSubview(numberRow("sx", "Tỉ lệ X", n.scaleX, step: 0.05) { $0.scaleX = $1 })
        stack.addArrangedSubview(numberRow("sy", "Tỉ lệ Y", n.scaleY, step: 0.05) { $0.scaleY = $1 })

        if n.type != .empty {
            stack.addArrangedSubview(header("Hình dạng"))
            stack.addArrangedSubview(numberRow("w", "Rộng", n.width, step: 1) { $0.width = max($1, 1) })
            stack.addArrangedSubview(numberRow("h", "Cao", n.height, step: 1) { $0.height = max($1, 1) })
            if n.type == .text {
                let (row, tf) = textRow("Nội dung", n.text, onBegin: { [weak self] in self?.doc.beginChange() }) { [weak self] s in
                    self?.doc.updateNode(id) { $0.text = s }
                }
                textField = tf
                stack.addArrangedSubview(row)
            }
            let well = UIColorWell()
            well.supportsAlpha = false
            well.selectedColor = n.uiColor
            well.addAction(UIAction { [weak self] a in
                guard let self = self, let c = (a.sender as? UIColorWell)?.selectedColor else { return }
                if Date().timeIntervalSince(self.lastColorUndo) > 1.0 { self.doc.beginChange() }
                self.lastColorUndo = Date()
                self.doc.updateNode(id) { $0.color = c.engineHex }
            }, for: .valueChanged)
            colorWell = well
            stack.addArrangedSubview(labeled("Màu", well, controlWidth: 44))
        }

        stack.addArrangedSubview(header("Thành phần"))
        for (i, c) in n.components.enumerated() {
            let row = UIView()
            let l = UILabel(); l.text = c; l.font = .systemFont(ofSize: 15); l.textColor = t.fgColor
            let del = UIButton(type: .system, primaryAction: UIAction { [weak self] _ in
                self?.doc.beginChange()
                self?.doc.updateNode(id) { if i < $0.components.count { $0.components.remove(at: i) } }
            })
            del.setImage(UIImage(systemName: "minus.circle.fill"), for: .normal)
            del.tintColor = .systemRed
            row.addSubview(l); row.addSubview(del)
            l.translatesAutoresizingMaskIntoConstraints = false; del.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                l.leadingAnchor.constraint(equalTo: row.leadingAnchor), l.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                del.trailingAnchor.constraint(equalTo: row.trailingAnchor), del.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                del.widthAnchor.constraint(equalToConstant: 44), del.heightAnchor.constraint(equalToConstant: 44)
            ])
            stack.addArrangedSubview(fixed(row, 40))
        }
        let available = ["Script", "Collider", "Rigidbody", "Animator", "Âm thanh"].filter { !n.components.contains($0) }
        var cfg = UIButton.Configuration.tinted()
        cfg.title = "Thêm thành phần"; cfg.image = UIImage(systemName: "plus.circle"); cfg.imagePadding = 6
        let add = EngineMenuButton(configuration: cfg)
        add.tintColor = t.accentColor
        add.setItems { [weak self] in
            available.map { name in
                EngineMenuItem(title: name) {
                    self?.doc.beginChange()
                    self?.doc.updateNode(id) { $0.components.append(name) }
                }
            }
        }
        stack.addArrangedSubview(fixed(add, 40))

        stack.addArrangedSubview(header("Hành động"))
        let actions = UIStackView()
        actions.axis = .horizontal; actions.spacing = 10; actions.distribution = .fillEqually
        var dcfg = UIButton.Configuration.tinted(); dcfg.title = "Nhân đôi"; dcfg.image = UIImage(systemName: "plus.square.on.square"); dcfg.imagePadding = 6
        let dup = UIButton(configuration: dcfg, primaryAction: UIAction { [weak self] _ in self?.doc.duplicate(id) })
        var xcfg = UIButton.Configuration.tinted(); xcfg.title = "Xoá"; xcfg.image = UIImage(systemName: "trash"); xcfg.imagePadding = 6
        let del = UIButton(configuration: xcfg, primaryAction: UIAction { [weak self] _ in self?.doc.delete(id) })
        del.tintColor = .systemRed
        actions.addArrangedSubview(dup); actions.addArrangedSubview(del)
        stack.addArrangedSubview(fixed(actions, 40))
        setNeedsLayout()
    }

    private func buildScene() {
        componentCount = -1
        let s = doc.scene
        let t = Appearance.theme
        let hint = UILabel()
        hint.numberOfLines = 0
        hint.font = .systemFont(ofSize: 13)
        hint.textColor = t.mutedColor
        hint.text = "Chưa chọn đối tượng. Chạm một đối tượng trên khung cảnh hoặc trong tab Cảnh để chỉnh thuộc tính."
        stack.addArrangedSubview(hint)
        stack.addArrangedSubview(header("Cảnh"))
        let (nameRow, nf) = textRow("Tên cảnh", s.name, onBegin: { [weak self] in self?.doc.beginChange() }) { [weak self] v in
            self?.doc.mutate { $0.name = v }
        }
        nameField = nf
        stack.addArrangedSubview(nameRow)
        stack.addArrangedSubview(header("Màn hình game"))
        let w = EngineNumberRow(title: "Rộng", value: s.width, step: 10)
        let h = EngineNumberRow(title: "Cao", value: s.height, step: 10)
        for (r, isW) in [(w, true), (h, false)] {
            r.onBegin = { [weak self] in self?.doc.beginChange() }
            r.onChange = { [weak self] v in self?.doc.mutate { if isW { $0.width = max(v, 16) } else { $0.height = max(v, 16) } } }
            stack.addArrangedSubview(fixed(r, 40))
        }
        numberRows["sw"] = w; numberRows["sh"] = h
        var pcfg = UIButton.Configuration.tinted(); pcfg.title = "Cỡ màn hình"; pcfg.image = UIImage(systemName: "iphone"); pcfg.imagePadding = 6
        let presets = EngineMenuButton(configuration: pcfg)
        let list: [(String, Double, Double)] = [("Điện thoại dọc 360×640", 360, 640), ("Điện thoại ngang 640×360", 640, 360),
                                               ("iPhone 390×844", 390, 844), ("Máy tính bảng 768×1024", 768, 1024), ("HD 1280×720", 1280, 720)]
        presets.setItems { [weak self] in
            list.map { item in
                EngineMenuItem(title: item.0) {
                    self?.doc.beginChange()
                    self?.doc.mutate { $0.width = item.1; $0.height = item.2 }
                }
            }
        }
        stack.addArrangedSubview(fixed(presets, 40))
        let well = UIColorWell()
        well.supportsAlpha = false
        well.selectedColor = UIColor(hex: s.background)
        well.addAction(UIAction { [weak self] a in
            guard let self = self, let c = (a.sender as? UIColorWell)?.selectedColor else { return }
            if Date().timeIntervalSince(self.lastColorUndo) > 1.0 { self.doc.beginChange() }
            self.lastColorUndo = Date()
            self.doc.mutate { $0.background = c.engineHex }
        }, for: .valueChanged)
        colorWell = well
        stack.addArrangedSubview(labeled("Màu nền", well, controlWidth: 44))
        setNeedsLayout()
    }

    private func refreshValues() {
        if let n = doc.selected {
            if let f = nameField, !f.isFirstResponder { f.text = n.name }
            if let f = textField, !f.isFirstResponder { f.text = n.text }
            visibleSwitch?.isOn = n.visible
            numberRows["x"]?.setValue(n.x); numberRows["y"]?.setValue(n.y); numberRows["rot"]?.setValue(n.rotation)
            numberRows["sx"]?.setValue(n.scaleX); numberRows["sy"]?.setValue(n.scaleY)
            numberRows["w"]?.setValue(n.width); numberRows["h"]?.setValue(n.height)
            if let w = colorWell, w.selectedColor?.engineHex != n.color { w.selectedColor = n.uiColor }
        } else {
            let s = doc.scene
            if let f = nameField, !f.isFirstResponder { f.text = s.name }
            numberRows["sw"]?.setValue(s.width); numberRows["sh"]?.setValue(s.height)
        }
    }
}

// MARK: - Tài nguyên

final class EngineAssetsView: UIView, UITableViewDataSource, UITableViewDelegate {
    private let project: String
    private let bar = UIView()
    private let codeButton = UIButton(type: .system)
    private let table = UITableView(frame: .zero, style: .plain)
    private var items: [(path: String, isDir: Bool)] = []
    var onOpenCode: (() -> Void)?
    var onOpenFile: ((String) -> Void)?

    init(project: String) {
        self.project = project
        super.init(frame: .zero)
        addSubview(bar); addSubview(table)
        bar.addSubview(codeButton)
        var cfg = UIButton.Configuration.tinted()
        cfg.title = "Trình soạn code"; cfg.image = UIImage(systemName: "chevron.left.forwardslash.chevron.right"); cfg.imagePadding = 6
        cfg.cornerStyle = .capsule; cfg.buttonSize = .small
        codeButton.configuration = cfg
        codeButton.addAction(UIAction { [weak self] _ in self?.onOpenCode?() }, for: .touchUpInside)
        table.dataSource = self; table.delegate = self; table.rowHeight = 44
        table.register(UITableViewCell.self, forCellReuseIdentifier: "a")
        applyTheme()
        reload()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme() {
        let t = Appearance.theme
        backgroundColor = t.bg2Color; table.backgroundColor = t.bg2Color
        table.separatorColor = t.borderColor.withAlphaComponent(0.5)
        codeButton.tintColor = t.accentColor
        table.reloadData()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        bar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 44)
        codeButton.frame = CGRect(x: 12, y: 6, width: min(190, bounds.width - 24), height: 32)
        table.frame = CGRect(x: 0, y: 44, width: bounds.width, height: max(bounds.height - 44, 0))
    }

    func reload() {
        let root = ProjectStore.shared.projectURL(project)
        var out: [(String, Bool)] = []
        let fm = FileManager.default
        func walk(_ rel: String, _ depth: Int) {
            let dir = rel.isEmpty ? root : root.appendingPathComponent(rel)
            let names = ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            for n in names where !n.hasPrefix(".") && out.count < 500 {
                let r = rel.isEmpty ? n : rel + "/" + n
                var isDir: ObjCBool = false
                fm.fileExists(atPath: root.appendingPathComponent(r).path, isDirectory: &isDir)
                out.append((r, isDir.boolValue))
                if isDir.boolValue && depth < 3 { walk(r, depth + 1) }
            }
        }
        walk("", 0)
        items = out.map { (path: $0.0, isDir: $0.1) }
        table.reloadData()
    }

    private func symbol(_ path: String, _ isDir: Bool) -> String {
        if isDir { return "folder.fill" }
        switch (path as NSString).pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "gif", "webp", "bmp": return "photo"
        case "mp3", "wav", "ogg", "m4a", "flac": return "waveform"
        case "mp4", "mov": return "film"
        case "cnscene": return "square.stack.3d.up.fill"
        case "ttf", "otf": return "textformat"
        default: return "doc.text"
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { items.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "a", for: indexPath)
        let it = items[indexPath.row]
        let t = Appearance.theme
        var c = cell.defaultContentConfiguration()
        c.text = (it.path as NSString).lastPathComponent
        let depth = it.path.split(separator: "/").count - 1
        c.directionalLayoutMargins.leading = 16 + CGFloat(depth) * 14
        c.textProperties.color = t.fgColor
        c.image = UIImage(systemName: symbol(it.path, it.isDir))
        c.imageProperties.tintColor = it.isDir ? t.accentColor : t.mutedColor
        if depth > 0 { c.secondaryText = (it.path as NSString).deletingLastPathComponent; c.secondaryTextProperties.color = t.mutedColor; c.secondaryTextProperties.font = .systemFont(ofSize: 11) }
        cell.contentConfiguration = c
        cell.backgroundColor = t.bg2Color
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let it = items[indexPath.row]
        if !it.isDir { onOpenFile?(it.path) }
    }
}

// MARK: - Console

final class EngineConsoleView: UIView {
    private let bar = UIView()
    private let clearButton = UIButton(type: .system)
    private let text = UITextView()

    init() {
        super.init(frame: .zero)
        addSubview(bar); addSubview(text)
        bar.addSubview(clearButton)
        clearButton.setTitle("Xoá", for: .normal)
        clearButton.setImage(UIImage(systemName: "trash"), for: .normal)
        clearButton.addAction(UIAction { [weak self] _ in self?.text.text = "" }, for: .touchUpInside)
        text.isEditable = false
        text.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        text.textContainerInset = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        NotificationCenter.default.addObserver(self, selector: #selector(onLog(_:)), name: .engineLog, object: nil)
        applyTheme()
        append("Catnip Engine sẵn sàng.")
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme() {
        let t = Appearance.theme
        backgroundColor = t.bg2Color
        text.backgroundColor = t.bgColor
        text.textColor = t.fgColor
        clearButton.tintColor = t.mutedColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        bar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 40)
        clearButton.frame = CGRect(x: bounds.width - 90, y: 4, width: 80, height: 32)
        text.frame = CGRect(x: 0, y: 40, width: bounds.width, height: max(bounds.height - 40, 0))
    }

    @objc private func onLog(_ n: Notification) { if let s = n.object as? String { append(s) } }

    func append(_ s: String) {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        text.text = (text.text ?? "") + "[\(f.string(from: Date()))] \(s)\n"
        text.scrollRangeToVisible(NSRange(location: max(text.text.count - 1, 0), length: 1))
    }
}

// MARK: - Dock (chứa 4 tab)

final class EngineDockView: UIView {
    enum Tab: Int { case hierarchy, inspector, assets, console }

    let hierarchy: EngineHierarchyView
    let inspector: EngineInspectorView
    let assets: EngineAssetsView
    let console = EngineConsoleView()
    let segment = UISegmentedControl(items: ["Cảnh", "Thuộc tính", "Tài nguyên", "Console"])
    private let grabber = UIView()
    private let header = UIView()
    private let border = UIView()
    var showsGrabber = true { didSet { setNeedsLayout() } }
    /// (trạng thái, dịch chuyển dọc, vận tốc dọc) khi kéo thanh tiêu đề của bảng.
    var onGrab: ((UIGestureRecognizer.State, CGFloat, CGFloat) -> Void)?
    var onHeaderTap: (() -> Void)?
    var tab: Tab { Tab(rawValue: segment.selectedSegmentIndex) ?? .hierarchy }
    static let headerHeight: CGFloat = 56

    init(doc: EngineDocument) {
        hierarchy = EngineHierarchyView(doc: doc)
        inspector = EngineInspectorView(doc: doc)
        assets = EngineAssetsView(project: doc.project)
        super.init(frame: .zero)
        layer.cornerRadius = 14
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25; layer.shadowRadius = 8; layer.shadowOffset = CGSize(width: 0, height: -2)
        addSubview(header)
        for v in [hierarchy, inspector, assets, console] as [UIView] { addSubview(v) }
        header.addSubview(grabber); header.addSubview(segment); header.addSubview(border)
        grabber.layer.cornerRadius = 2.5
        segment.selectedSegmentIndex = 0
        segment.addAction(UIAction { [weak self] _ in self?.showSelectedTab(); self?.onHeaderTap?() }, for: .valueChanged)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        header.addGestureRecognizer(pan)
        applyTheme()
        showSelectedTab()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme() {
        let t = Appearance.theme
        backgroundColor = t.bg2Color
        grabber.backgroundColor = t.mutedColor.withAlphaComponent(0.6)
        border.backgroundColor = t.borderColor
        segment.overrideUserInterfaceStyle = t.isDark ? .dark : .light
        hierarchy.applyTheme(); inspector.applyTheme(); assets.applyTheme(); console.applyTheme()
    }

    func select(_ tab: Tab) { segment.selectedSegmentIndex = tab.rawValue; showSelectedTab() }

    private func showSelectedTab() {
        hierarchy.isHidden = tab != .hierarchy
        inspector.isHidden = tab != .inspector
        assets.isHidden = tab != .assets
        console.isHidden = tab != .console
        if tab == .assets { assets.reload() }
    }

    @objc private func panned(_ g: UIPanGestureRecognizer) {
        onGrab?(g.state, g.translation(in: superview).y, g.velocity(in: superview).y)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let hh = Self.headerHeight
        header.frame = CGRect(x: 0, y: 0, width: bounds.width, height: hh)
        grabber.isHidden = !showsGrabber
        grabber.frame = CGRect(x: bounds.midX - 18, y: 6, width: 36, height: 5)
        let top: CGFloat = showsGrabber ? 16 : 10
        segment.frame = CGRect(x: 12, y: top, width: bounds.width - 24, height: 32)
        border.frame = CGRect(x: 0, y: hh - 0.5, width: bounds.width, height: 0.5)
        let body = CGRect(x: 0, y: hh, width: bounds.width, height: max(bounds.height - hh, 0))
        for v in [hierarchy, inspector, assets, console] as [UIView] { v.frame = body }
    }
}


// MARK: - Con trỏ chuột ảo

extension EngineNumberRow: EngineCursorTarget {
    func cursorClick(at p: CGPoint, right: Bool) -> Bool {
        guard !right else { return false }
        focusField()
        return true
    }
    func cursorDragBegan(at p: CGPoint) -> Bool {
        guard p.x < labelWidth else { return false }       // kéo trên nhãn = chỉnh nhanh; kéo ở ô số = cuộn bảng
        beginScrub()
        return true
    }
    func cursorDragMoved(to p: CGPoint, translation: CGPoint) { scrub(dx: translation.x) }
}

extension EngineHierarchyView: EngineCursorTarget {
    func cursorClick(at p: CGPoint, right: Bool) -> Bool {
        guard right else { return false }
        let tp = convert(p, to: table)
        guard let ip = table.indexPathForRow(at: tp) else { return false }
        let id = node(at: ip.row).id
        doc.selectedID = id
        EngineMenuPopup.show(from: nil, at: convert(p, to: window), items: rowMenuItems(id), in: window)
        return true
    }
}

extension EngineDockView: EngineCursorTarget {
    func cursorDragBegan(at p: CGPoint) -> Bool {
        guard showsGrabber, p.y < Self.headerHeight else { return false }
        onGrab?(.began, 0, 0)
        return true
    }
    func cursorDragMoved(to p: CGPoint, translation: CGPoint) { onGrab?(.changed, translation.y, 0) }
    func cursorDragEnded() { onGrab?(.ended, 0, 0) }
}
