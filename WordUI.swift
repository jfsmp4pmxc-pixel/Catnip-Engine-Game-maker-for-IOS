// WordUI.swift — trình soạn thảo văn bản giàu định dạng (dự án "Văn bản (Word)"). Chưa build/kiểm chứng.

import UIKit
import PhotosUI

struct WordSnap {
    let text: NSAttributedString
    let sel: NSRange
}

enum WordColorTarget { case text, highlight }

final class WordOutlineViewController: UITableViewController {
    var items: [(title: String, level: Int, loc: Int)] = []
    var onPick: ((Int) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Mục lục"
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(close))
    }
    @objc private func close() { dismiss(animated: true) }
    override func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int { max(items.count, 1) }
    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = UITableViewCell(style: .default, reuseIdentifier: nil)
        if items.isEmpty {
            c.textLabel?.text = "Chưa có đề mục. Dùng “Kiểu” để đặt Đề mục 1, 2, 3."
            c.textLabel?.numberOfLines = 0
            c.textLabel?.textColor = .secondaryLabel
            c.selectionStyle = .none
        } else {
            let it = items[ip.row]
            c.textLabel?.text = it.title
            c.textLabel?.font = .systemFont(ofSize: it.level == 1 ? 17 : 15, weight: it.level == 1 ? .semibold : .regular)
            c.indentationLevel = it.level - 1
        }
        return c
    }
    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        guard !items.isEmpty else { return }
        let loc = items[ip.row].loc
        dismiss(animated: true) { [onPick] in onPick?(loc) }
    }
}

final class WordViewController: UIViewController, UITextViewDelegate, UIColorPickerViewControllerDelegate,
                                PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
    let project: String
    let textView = UITextView()
    let statusLabel = UILabel()
    private let formatBar = UIScrollView()
    private let holder = UIView()
    private var boldBtn: UIButton?
    private var italicBtn: UIButton?
    private var underBtn: UIButton?
    private var strikeBtn: UIButton?
    private let sizeLabel = UILabel()
    private var history: [WordSnap] = []
    private var hIndex = -1
    private var saveTimer: Timer?
    private var histTimer: Timer?
    private var colorTarget: WordColorTarget = .text
    private var savedSel = NSRange(location: 0, length: 0)
    var importReplace = true
    private var undoItem: UIBarButtonItem!
    private var redoItem: UIBarButtonItem!

    init(project: String) {
        self.project = project
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: dựng giao diện

    override func viewDidLoad() {
        super.viewDidLoad()
        title = project
        view.backgroundColor = UIColor.systemGray5
        buildNav()
        buildFormatBar()

        holder.backgroundColor = UIColor.systemGray5
        holder.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(holder)

        textView.delegate = self
        textView.backgroundColor = .white
        textView.tintColor = UIColor.systemBlue
        textView.allowsEditingTextAttributes = true
        textView.alwaysBounceVertical = true
        textView.keyboardDismissMode = .interactive
        textView.textContainerInset = UIEdgeInsets(top: 28, left: 30, bottom: 80, right: 30)
        textView.autocorrectionType = .default
        textView.translatesAutoresizingMaskIntoConstraints = false
        if #available(iOS 16.0, *) { textView.isFindInteractionEnabled = true }
        holder.addSubview(textView)

        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textColor = .secondaryLabel
        statusLabel.textAlignment = .center
        statusLabel.backgroundColor = UIColor.systemBackground
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)

        formatBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(formatBar)

        let g = view.safeAreaLayoutGuide
        let w = textView.widthAnchor.constraint(equalToConstant: 820)
        w.priority = .defaultHigh
        NSLayoutConstraint.activate([
            formatBar.topAnchor.constraint(equalTo: g.topAnchor),
            formatBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            formatBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            formatBar.heightAnchor.constraint(equalToConstant: 44),
            holder.topAnchor.constraint(equalTo: formatBar.bottomAnchor),
            holder.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            holder.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            holder.bottomAnchor.constraint(equalTo: statusLabel.topAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            statusLabel.heightAnchor.constraint(equalToConstant: 24),
            statusLabel.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            textView.topAnchor.constraint(equalTo: holder.topAnchor),
            textView.bottomAnchor.constraint(equalTo: holder.bottomAnchor),
            textView.centerXAnchor.constraint(equalTo: holder.centerXAnchor),
            textView.leadingAnchor.constraint(greaterThanOrEqualTo: holder.leadingAnchor),
            textView.trailingAnchor.constraint(lessThanOrEqualTo: holder.trailingAnchor),
            w
        ])

        let doc = WordStore.load(project)
        textView.attributedText = doc
        textView.typingAttributes = WordDefaults.attrs()
        if doc.length > 0 { textView.typingAttributes = doc.attributes(at: max(0, doc.length - 1), effectiveRange: nil) }
        pushSnap()
        updateStatus()
        NotificationCenter.default.addObserver(self, selector: #selector(appResign), name: UIApplication.willResignActiveNotification, object: nil)
    }

    @objc private func appResign() { flush() }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        flush()
    }

    private func buildNav() {
        undoItem = UIBarButtonItem(image: UIImage(systemName: "arrow.uturn.backward"), style: .plain, target: self, action: #selector(undoTapped))
        redoItem = UIBarButtonItem(image: UIImage(systemName: "arrow.uturn.forward"), style: .plain, target: self, action: #selector(redoTapped))
        let insert = UIBarButtonItem(image: UIImage(systemName: "plus.rectangle.on.rectangle"), menu: UIMenu(children: insertMenu()))
        let more = UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"), menu: UIMenu(children: [
            UIDeferredMenuElement.uncached { [weak self] done in done(self?.moreMenu() ?? []) }
        ]))
        navigationItem.rightBarButtonItems = [more, insert, redoItem, undoItem]
    }

    @objc private func undoTapped() { undo() }
    @objc private func redoTapped() { redo() }

    private func chip(_ symbol: String? = nil, title: String? = nil, bold: Bool = false, _ action: @escaping () -> Void) -> UIButton {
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

    private func menuChip(symbol: String? = nil, title: String? = nil, items: [UIMenuElement]) -> UIButton {
        let b = chip(symbol, title: title) {}
        b.menu = UIMenu(children: items)
        b.showsMenuAsPrimaryAction = true
        return b
    }

    private func buildFormatBar() {
        formatBar.backgroundColor = UIColor.systemBackground
        formatBar.showsHorizontalScrollIndicator = false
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
            stack.heightAnchor.constraint(equalTo: formatBar.frameLayoutGuide.heightAnchor)
        ])
        func sep() {
            let v = UIView()
            v.backgroundColor = .separator
            v.translatesAutoresizingMaskIntoConstraints = false
            v.widthAnchor.constraint(equalToConstant: 1).isActive = true
            v.heightAnchor.constraint(equalToConstant: 22).isActive = true
            stack.addArrangedSubview(v)
        }
        stack.addArrangedSubview(menuChip(title: "Kiểu ▾", items: WordStyle.allCases.map { s in
            UIAction(title: s.title) { [weak self] _ in self?.applyStyle(s) }
        }))
        stack.addArrangedSubview(menuChip(title: "Phông ▾", items: WordFonts.families.map { f in
            UIAction(title: f) { [weak self] _ in self?.setFamily(f) }
        }))
        sep()
        stack.addArrangedSubview(chip("minus") { [weak self] in self?.changeSize(-1) })
        sizeLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        sizeLabel.textAlignment = .center
        sizeLabel.widthAnchor.constraint(equalToConstant: 28).isActive = true
        stack.addArrangedSubview(sizeLabel)
        stack.addArrangedSubview(chip("plus") { [weak self] in self?.changeSize(1) })
        stack.addArrangedSubview(menuChip(title: "pt", items: [10, 11, 12, 14, 16, 18, 20, 24, 28, 32, 40, 48, 60, 72].map { n in
            UIAction(title: "\(n)") { [weak self] _ in self?.setSize(CGFloat(n)) }
        }))
        sep()
        let b = chip(title: "B", bold: true) { [weak self] in self?.toggleBold() }
        boldBtn = b; stack.addArrangedSubview(b)
        let i = chip("italic") { [weak self] in self?.toggleItalic() }
        italicBtn = i; stack.addArrangedSubview(i)
        let u = chip("underline") { [weak self] in self?.toggleUnderline() }
        underBtn = u; stack.addArrangedSubview(u)
        let s = chip("strikethrough") { [weak self] in self?.toggleStrike() }
        strikeBtn = s; stack.addArrangedSubview(s)
        stack.addArrangedSubview(chip("character") { [weak self] in self?.pickColor(.text) })
        stack.addArrangedSubview(chip("highlighter") { [weak self] in self?.pickColor(.highlight) })
        sep()
        stack.addArrangedSubview(menuChip(symbol: "text.alignleft", items: [
            UIAction(title: "Căn trái", image: UIImage(systemName: "text.alignleft")) { [weak self] _ in self?.setAlign(.left) },
            UIAction(title: "Căn giữa", image: UIImage(systemName: "text.aligncenter")) { [weak self] _ in self?.setAlign(.center) },
            UIAction(title: "Căn phải", image: UIImage(systemName: "text.alignright")) { [weak self] _ in self?.setAlign(.right) },
            UIAction(title: "Căn đều hai bên", image: UIImage(systemName: "text.justify")) { [weak self] _ in self?.setAlign(.justified) }
        ]))
        stack.addArrangedSubview(chip("list.bullet") { [weak self] in self?.toggleList(.bullet) })
        stack.addArrangedSubview(chip("list.number") { [weak self] in self?.toggleList(.number) })
        stack.addArrangedSubview(chip("checklist") { [weak self] in self?.toggleList(.check) })
        stack.addArrangedSubview(chip("decrease.indent") { [weak self] in self?.indent(-1) })
        stack.addArrangedSubview(chip("increase.indent") { [weak self] in self?.indent(1) })
        stack.addArrangedSubview(menuChip(symbol: "text.line.spacing", items: [
            UIMenu(title: "Giãn dòng", options: .displayInline, children: [1.0, 1.15, 1.5, 2.0].map { v in
                UIAction(title: String(format: "%.2f", v)) { [weak self] _ in self?.setLineSpacing(CGFloat(v)) }
            }),
            UIMenu(title: "Giãn đoạn (sau)", options: .displayInline, children: [0, 4, 8, 12, 18, 24].map { v in
                UIAction(title: "\(v) pt") { [weak self] _ in self?.setParagraphSpacing(CGFloat(v)) }
            })
        ]))
        sep()
        stack.addArrangedSubview(chip("link") { [weak self] in self?.insertLink() })
        stack.addArrangedSubview(chip("eraser") { [weak self] in self?.clearFormatting() })
    }

    // MARK: menu

    private func insertMenu() -> [UIMenuElement] {
        func act(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> UIAction {
            UIAction(title: t, image: UIImage(systemName: icon)) { _ in f() }
        }
        let chars = ["©", "®", "™", "°", "±", "×", "÷", "≠", "≤", "≥", "→", "←", "↑", "↓", "✓", "✗", "€", "£", "¥", "§", "¶", "…", "«", "»", "•", "★"]
        return [
            act("Ảnh từ thư viện…", "photo") { [weak self] in self?.pickImage() },
            act("Liên kết…", "link") { [weak self] in self?.insertLink() },
            act("Bảng…", "tablecells") { [weak self] in self?.insertTablePrompt() },
            act("Đường kẻ ngang", "minus") { [weak self] in self?.insertRule() },
            act("Ngày hôm nay", "calendar") { [weak self] in self?.insertDate(time: false) },
            act("Ngày và giờ", "clock") { [weak self] in self?.insertDate(time: true) },
            UIMenu(title: "Ký tự đặc biệt", image: UIImage(systemName: "textformat.abc"), children: chars.map { c in
                UIAction(title: c) { [weak self] _ in self?.insertText(c) }
            })
        ]
    }

    private func moreMenu() -> [UIMenuElement] {
        func act(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> UIAction {
            UIAction(title: t, image: UIImage(systemName: icon)) { _ in f() }
        }
        return [
            act("Mục lục (đề mục)", "list.bullet.indent") { [weak self] in self?.showOutline() },
            act("Tìm và thay thế…", "magnifyingglass") { [weak self] in self?.findReplace() },
            UIMenu(title: "Mẫu văn bản", image: UIImage(systemName: "doc.on.doc"), children: WordTemplate.allCases.map { t in
                UIAction(title: t.title, image: UIImage(systemName: t.symbol)) { [weak self] _ in self?.confirmTemplate(t) }
            }),
            UIMenu(title: "Nhập", image: UIImage(systemName: "square.and.arrow.down"), children: [
                act("Mở file thay tài liệu…", "doc.badge.arrow.up") { [weak self] in self?.importFile(replace: true) },
                act("Chèn file tại con trỏ…", "doc.badge.plus") { [weak self] in self?.importFile(replace: false) }
            ]),
            UIMenu(title: "Xuất", image: UIImage(systemName: "square.and.arrow.up"), children: [
                act("Word (.docx)", "doc.text") { [weak self] in self?.export(.docx) },
                act("PDF", "doc.richtext") { [weak self] in self?.export(.pdf) },
                act("HTML", "chevron.left.forwardslash.chevron.right") { [weak self] in self?.export(.html) },
                act("Markdown (.md)", "number") { [weak self] in self?.export(.markdown) },
                act("RTF", "doc.plaintext") { [weak self] in self?.export(.rtf) },
                act("Văn bản thuần (.txt)", "text.alignleft") { [weak self] in self?.export(.txt) }
            ]),
            act("In…", "printer") { [weak self] in self?.printDoc() },
            act("Thống kê", "textformat.123") { [weak self] in self?.showStats() }
        ]
    }

    // MARK: lịch sử hoàn tác

    func pushSnap() {
        let cur = textView.attributedText ?? NSAttributedString()
        if hIndex >= 0, history[hIndex].text.isEqual(to: cur) { return }
        if hIndex < history.count - 1 { history.removeSubrange((hIndex + 1)...) }
        history.append(WordSnap(text: NSAttributedString(attributedString: cur), sel: textView.selectedRange))
        if history.count > 100 { history.removeFirst() }
        hIndex = history.count - 1
    }

    func undo() {
        histTimer?.invalidate()
        pushSnap()
        guard hIndex > 0 else { return }
        hIndex -= 1
        restore(history[hIndex])
    }

    func redo() {
        guard hIndex < history.count - 1 else { return }
        hIndex += 1
        restore(history[hIndex])
    }

    private func restore(_ s: WordSnap) {
        textView.attributedText = s.text
        let loc = min(s.sel.location, s.text.length)
        textView.selectedRange = NSRange(location: loc, length: min(s.sel.length, s.text.length - loc))
        refreshTyping()
        scheduleSave()
        updateStatus()
    }

    private func refreshTyping() {
        let n = textView.textStorage
        let loc = textView.selectedRange.location
        if n.length > 0 {
            textView.typingAttributes = n.attributes(at: max(0, min(loc, n.length) - (loc > 0 ? 1 : 0)), effectiveRange: nil)
        } else {
            textView.typingAttributes = WordDefaults.attrs()
        }
    }

    /// Gọi sau mọi thay đổi do mã (không phải gõ phím).
    func didEdit() {
        scheduleSave()
        updateStatus()
        scheduleHistory()
    }

    private func scheduleHistory() {
        histTimer?.invalidate()
        histTimer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: false) { [weak self] _ in self?.pushSnap() }
    }

    private func scheduleSave() {
        saveTimer?.invalidate()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: false) { [weak self] _ in self?.flush() }
    }

    func flush() {
        saveTimer?.invalidate()
        WordStore.save(textView.attributedText ?? NSAttributedString(), project: project)
    }

    // MARK: delegate

    func textViewDidChange(_ tv: UITextView) {
        didEdit()
    }

    func textViewDidChangeSelection(_ tv: UITextView) {
        updateStatus()
        updateToolbarState()
    }

    func textView(_ tv: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        guard text == "\n", range.length == 0 else { return true }
        let ns = tv.textStorage.string as NSString
        let pr = ns.paragraphRange(for: NSRange(location: range.location, length: 0))
        var line = ns.substring(with: pr)
        if line.hasSuffix("\n") { line.removeLast() }
        let plen = WordList.prefixLength(line)
        guard plen > 0, range.location >= pr.location + plen else { return true }
        pushSnap()
        if (line as NSString).length == plen {
            // mục trống: kết thúc danh sách
            tv.textStorage.replaceCharacters(in: NSRange(location: pr.location, length: plen), with: "")
            tv.selectedRange = NSRange(location: pr.location, length: 0)
            modifyParagraph { ps in
                ps.headIndent = 0; ps.firstLineHeadIndent = 0; ps.tabStops = []
            }
            didEdit()
            return false
        }
        let prefix = WordList.nextPrefix(String(line.prefix(plen)))
        let ins = NSAttributedString(string: "\n" + prefix, attributes: tv.typingAttributes)
        tv.textStorage.replaceCharacters(in: range, with: ins)
        tv.selectedRange = NSRange(location: range.location + ins.length, length: 0)
        didEdit()
        return false
    }

    // MARK: trạng thái

    private func currentAttrs() -> [NSAttributedString.Key: Any] {
        let r = textView.selectedRange
        let st = textView.textStorage
        if r.length > 0, r.location < st.length { return st.attributes(at: r.location, effectiveRange: nil) }
        return textView.typingAttributes
    }

    private func currentFont() -> UIFont {
        (currentAttrs()[.font] as? UIFont) ?? WordFonts.font(family: WordFonts.defaultFamily, size: WordDefaults.size)
    }

    private func updateToolbarState() {
        let f = currentFont()
        let a = currentAttrs()
        func mark(_ b: UIButton?, _ on: Bool) { b?.tintColor = on ? UIColor.systemOrange : UIColor.systemBlue }
        mark(boldBtn, WordFonts.isBold(f))
        mark(italicBtn, WordFonts.isItalic(f))
        mark(underBtn, ((a[.underlineStyle] as? Int) ?? 0) != 0)
        mark(strikeBtn, ((a[.strikethroughStyle] as? Int) ?? 0) != 0)
        sizeLabel.text = "\(Int(f.pointSize.rounded()))"
    }

    func updateStatus() {
        let text = textView.textStorage.string
        func words(_ s: String) -> Int { s.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count }
        let w = words(text)
        let paras = text.split(separator: "\n", omittingEmptySubsequences: true).count
        let r = textView.selectedRange
        var s = "\(w) từ · \(text.count) ký tự · \(paras) đoạn · ~\(max(1, Int((Double(w) / 200).rounded(.up)))) phút đọc"
        if r.length > 0, NSMaxRange(r) <= (text as NSString).length {
            let sub = (text as NSString).substring(with: r)
            s = "Đã chọn: \(words(sub)) từ · \(sub.count) ký tự   |   " + s
        }
        statusLabel.text = s
        undoItem?.isEnabled = true
        updateToolbarState()
    }

    private func showStats() {
        let text = textView.textStorage.string
        let w = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
        let noSpace = text.filter { !$0.isWhitespace && !$0.isNewline }.count
        let sentences = text.split(whereSeparator: { ".!?".contains($0) }).count
        let paras = text.split(separator: "\n", omittingEmptySubsequences: true).count
        let msg = "Từ: \(w)\nKý tự (cả khoảng trắng): \(text.count)\nKý tự (không khoảng trắng): \(noSpace)\nCâu: \(sentences)\nĐoạn: \(paras)\nThời gian đọc: ~\(max(1, Int((Double(w) / 200).rounded(.up)))) phút\nTrang A4 (ước tính): ~\(max(1, Int((Double(w) / 450).rounded(.up))))"
        alert("Thống kê", msg)
    }

    func alert(_ title: String, _ msg: String? = nil) {
        let a = UIAlertController(title: title, message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Đóng", style: .default))
        present(a, animated: true)
    }

    func prompt(_ title: String, _ msg: String?, placeholders: [String], initial: [String] = [], ok: String = "OK", _ done: @escaping ([String]) -> Void) {
        let a = UIAlertController(title: title, message: msg, preferredStyle: .alert)
        for (i, p) in placeholders.enumerated() {
            a.addTextField { tf in
                tf.placeholder = p
                if i < initial.count { tf.text = initial[i] }
                tf.autocapitalizationType = .none
            }
        }
        a.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        a.addAction(UIAlertAction(title: ok, style: .default) { _ in done((a.textFields ?? []).map { $0.text ?? "" }) })
        present(a, animated: true)
    }

    // MARK: sửa thuộc tính chữ

    private func mutate(range r: NSRange, _ f: (inout [NSAttributedString.Key: Any]) -> Void) {
        let st = textView.textStorage
        st.beginEditing()
        var pos = r.location
        let end = min(NSMaxRange(r), st.length)
        while pos < end {
            var eff = NSRange()
            let attrs = st.attributes(at: pos, effectiveRange: &eff)
            let sub = NSIntersectionRange(eff, NSRange(location: r.location, length: end - r.location))
            if sub.length == 0 { break }
            var a = attrs
            f(&a)
            st.setAttributes(a, range: sub)
            pos = NSMaxRange(sub)
        }
        st.endEditing()
    }

    private func mutateRuns(_ f: (inout [NSAttributedString.Key: Any]) -> Void) {
        pushSnap()
        let r = textView.selectedRange
        if r.length == 0 {
            var t = textView.typingAttributes
            f(&t)
            textView.typingAttributes = t
        } else {
            mutate(range: r, f)
        }
        didEdit()
    }

    private func fontOf(_ a: [NSAttributedString.Key: Any]) -> UIFont {
        (a[.font] as? UIFont) ?? WordFonts.font(family: WordFonts.defaultFamily, size: WordDefaults.size)
    }

    func toggleBold() {
        let on = !WordFonts.isBold(currentFont())
        mutateRuns { a in a[.font] = WordFonts.withTrait(self.fontOf(a), .traitBold, on) }
    }

    func toggleItalic() {
        let on = !WordFonts.isItalic(currentFont())
        mutateRuns { a in a[.font] = WordFonts.withTrait(self.fontOf(a), .traitItalic, on) }
    }

    func toggleUnderline() {
        let on = ((currentAttrs()[.underlineStyle] as? Int) ?? 0) == 0
        mutateRuns { a in
            if on { a[.underlineStyle] = NSUnderlineStyle.single.rawValue } else { a[.underlineStyle] = nil }
        }
    }

    func toggleStrike() {
        let on = ((currentAttrs()[.strikethroughStyle] as? Int) ?? 0) == 0
        mutateRuns { a in
            if on { a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue } else { a[.strikethroughStyle] = nil }
        }
    }

    func setSize(_ s: CGFloat) {
        mutateRuns { a in
            let f = self.fontOf(a)
            a[.font] = f.withSize(s)
        }
    }

    func changeSize(_ d: CGFloat) {
        let cur = currentFont().pointSize
        setSize(max(6, min(200, cur + d)))
    }

    func setFamily(_ fam: String) {
        mutateRuns { a in
            let f = self.fontOf(a)
            a[.font] = WordFonts.font(family: fam, size: f.pointSize, bold: WordFonts.isBold(f), italic: WordFonts.isItalic(f))
        }
    }

    func clearFormatting() {
        pushSnap()
        let r = textView.selectedRange
        if r.length == 0 {
            textView.typingAttributes = WordDefaults.attrs()
        } else {
            mutate(range: r) { a in
                let hadAttachment = a[.attachment]
                a = WordDefaults.attrs()
                if let att = hadAttachment { a[.attachment] = att }
            }
        }
        didEdit()
    }

    // MARK: màu

    func pickColor(_ t: WordColorTarget) {
        colorTarget = t
        savedSel = textView.selectedRange
        let p = UIColorPickerViewController()
        p.delegate = self
        p.supportsAlpha = false
        if t == .text { p.selectedColor = (currentAttrs()[.foregroundColor] as? UIColor) ?? .black }
        else { p.selectedColor = (currentAttrs()[.backgroundColor] as? UIColor) ?? .yellow }
        pushSnap()
        present(p, animated: true)
    }

    func colorPickerViewController(_ vc: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool) {
        textView.selectedRange = savedSel
        let target = colorTarget
        let r = savedSel
        if r.length == 0 {
            var t = textView.typingAttributes
            if target == .text { t[.foregroundColor] = color } else { t[.backgroundColor] = color }
            textView.typingAttributes = t
        } else {
            mutate(range: r) { a in
                if target == .text { a[.foregroundColor] = color } else { a[.backgroundColor] = color }
            }
        }
        scheduleSave()
    }

    func colorPickerViewControllerDidFinish(_ vc: UIColorPickerViewController) {
        pushSnap()
        textView.becomeFirstResponder()
    }

    // MARK: đoạn

    func modifyParagraph(_ f: (NSMutableParagraphStyle) -> Void) {
        let st = textView.textStorage
        let ns = st.string as NSString
        let sel = textView.selectedRange
        let r = ns.paragraphRange(for: sel)
        st.beginEditing()
        var loc = r.location
        while loc < NSMaxRange(r) {
            let pr = ns.paragraphRange(for: NSRange(location: loc, length: 0))
            if pr.length == 0 { break }
            let cur = (st.attribute(.paragraphStyle, at: pr.location, effectiveRange: nil) as? NSParagraphStyle) ?? NSParagraphStyle.default
            let m = (cur.mutableCopy() as? NSMutableParagraphStyle) ?? NSMutableParagraphStyle()
            f(m)
            st.addAttribute(.paragraphStyle, value: m, range: pr)
            loc = NSMaxRange(pr)
        }
        st.endEditing()
        var t = textView.typingAttributes
        let curT = (t[.paragraphStyle] as? NSParagraphStyle) ?? NSParagraphStyle.default
        let mt = (curT.mutableCopy() as? NSMutableParagraphStyle) ?? NSMutableParagraphStyle()
        f(mt)
        t[.paragraphStyle] = mt
        textView.typingAttributes = t
    }

    func setAlign(_ a: NSTextAlignment) {
        pushSnap()
        modifyParagraph { $0.alignment = a }
        didEdit()
    }

    func indent(_ d: Int) {
        pushSnap()
        modifyParagraph { ps in
            ps.headIndent = max(0, ps.headIndent + CGFloat(d) * 24)
            ps.firstLineHeadIndent = max(0, ps.firstLineHeadIndent + CGFloat(d) * 24)
        }
        didEdit()
    }

    func setLineSpacing(_ v: CGFloat) {
        pushSnap()
        modifyParagraph { $0.lineHeightMultiple = v }
        didEdit()
    }

    func setParagraphSpacing(_ v: CGFloat) {
        pushSnap()
        modifyParagraph { $0.paragraphSpacing = v }
        didEdit()
    }

    func applyStyle(_ s: WordStyle) {
        pushSnap()
        let st = textView.textStorage
        let ns = st.string as NSString
        let r = ns.paragraphRange(for: textView.selectedRange)
        let grey = UIColor.darkGray
        let codeBg = UIColor(white: 0.93, alpha: 1)
        let change: (inout [NSAttributedString.Key: Any]) -> Void = { a in
            let old = (a[.font] as? UIFont) ?? WordFonts.font(family: WordFonts.defaultFamily, size: WordDefaults.size)
            let fam = s == .code ? "Menlo" : WordFonts.safeFamily(old.familyName)
            a[.font] = WordFonts.font(family: fam, size: s.size, bold: s.bold, italic: s.italic)
            a[.foregroundColor] = s == .quote ? grey : WordDefaults.ink
            a[.backgroundColor] = s == .code ? codeBg : nil
        }
        mutate(range: r, change)
        var t = textView.typingAttributes
        change(&t)
        textView.typingAttributes = t
        modifyParagraph { ps in
            switch s {
            case .title: ps.alignment = .center; ps.paragraphSpacingBefore = 0; ps.paragraphSpacing = 14
            case .h1: ps.alignment = .natural; ps.paragraphSpacingBefore = 10; ps.paragraphSpacing = 8
            case .h2: ps.alignment = .natural; ps.paragraphSpacingBefore = 8; ps.paragraphSpacing = 6
            case .h3: ps.alignment = .natural; ps.paragraphSpacingBefore = 6; ps.paragraphSpacing = 4
            case .quote: ps.alignment = .natural; ps.headIndent = 20; ps.firstLineHeadIndent = 20; ps.paragraphSpacing = 8
            case .code: ps.alignment = .left; ps.headIndent = 8; ps.firstLineHeadIndent = 8; ps.paragraphSpacing = 8
            case .normal: ps.alignment = .natural; ps.headIndent = 0; ps.firstLineHeadIndent = 0; ps.paragraphSpacingBefore = 0; ps.paragraphSpacing = 8
            }
        }
        didEdit()
    }

    // MARK: danh sách

    func toggleList(_ kind: WordList.Kind) {
        pushSnap()
        let st = textView.textStorage
        let ns = st.string as NSString
        let sel = textView.selectedRange
        var ranges: [NSRange] = []
        var loc = ns.paragraphRange(for: sel).location
        let end = NSMaxRange(ns.paragraphRange(for: sel))
        if ns.length == 0 {
            st.append(NSAttributedString(string: "", attributes: textView.typingAttributes))
        }
        repeat {
            let pr = ns.paragraphRange(for: NSRange(location: loc, length: 0))
            ranges.append(pr)
            loc = NSMaxRange(pr)
            if pr.length == 0 { break }
        } while loc < end
        var allHave = true
        for pr in ranges {
            let line = pr.length > 0 ? ns.substring(with: pr) : ""
            if !WordList.has(kind, line) { allHave = false }
        }
        st.beginEditing()
        var delta = 0
        var n = ranges.count
        for pr in ranges.reversed() {
            let line = pr.length > 0 ? ns.substring(with: pr) : ""
            let old = WordList.prefixLength(line)
            var newLen = pr.length
            var attrsSource = textView.typingAttributes
            if pr.length > 0 { attrsSource = st.attributes(at: pr.location, effectiveRange: nil) }
            var plain = attrsSource
            plain[.attachment] = nil
            st.beginEditing()
            if old > 0 {
                st.replaceCharacters(in: NSRange(location: pr.location, length: old), with: "")
                newLen -= old
                delta -= old
            }
            if !allHave {
                let prefix = WordList.prefix(kind, index: n)
                st.replaceCharacters(in: NSRange(location: pr.location, length: 0), with: NSAttributedString(string: prefix, attributes: plain))
                newLen += (prefix as NSString).length
                delta += (prefix as NSString).length
            }
            let ps: NSParagraphStyle
            if allHave { ps = WordDefaults.paragraph() } else { ps = WordDefaults.listParagraph() }
            if newLen > 0 { st.addAttribute(.paragraphStyle, value: ps, range: NSRange(location: pr.location, length: newLen)) }
            st.endEditing()
            n -= 1
        }
        st.endEditing()
        let first = ranges.first?.location ?? 0
        let newEnd = max(first, min(st.length, end + delta))
        textView.selectedRange = NSRange(location: min(first, st.length), length: sel.length == 0 ? 0 : max(0, newEnd - first))
        if sel.length == 0 { textView.selectedRange = NSRange(location: min(newEnd, st.length), length: 0) }
        refreshTyping()
        var t = textView.typingAttributes
        t[.paragraphStyle] = allHave ? WordDefaults.paragraph() : WordDefaults.listParagraph()
        textView.typingAttributes = t
        didEdit()
    }

    // MARK: chèn

    func insertText(_ s: String) {
        pushSnap()
        let r = textView.selectedRange
        let a = NSAttributedString(string: s, attributes: textView.typingAttributes)
        textView.textStorage.replaceCharacters(in: r, with: a)
        textView.selectedRange = NSRange(location: r.location + (s as NSString).length, length: 0)
        didEdit()
    }

    func insertDate(time: Bool) {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.dateFormat = time ? "dd/MM/yyyy HH:mm" : "dd/MM/yyyy"
        insertText(f.string(from: Date()))
    }

    func insertRule() {
        pushSnap()
        let r = textView.selectedRange
        var a: [NSAttributedString.Key: Any] = WordDefaults.attrs()
        a[.foregroundColor] = UIColor.lightGray
        a[.font] = WordFonts.font(family: WordFonts.defaultFamily, size: 10)
        a[.paragraphStyle] = WordDefaults.paragraph(align: .center, after: 6)
        let line = NSAttributedString(string: "\n" + String(repeating: "─", count: 34) + "\n", attributes: a)
        textView.textStorage.replaceCharacters(in: r, with: line)
        textView.selectedRange = NSRange(location: r.location + line.length, length: 0)
        refreshTyping()
        var t = textView.typingAttributes
        t[.foregroundColor] = WordDefaults.ink
        t[.font] = WordFonts.font(family: WordFonts.defaultFamily, size: WordDefaults.size)
        t[.paragraphStyle] = WordDefaults.paragraph()
        textView.typingAttributes = t
        didEdit()
    }

    func insertLink() {
        let r = textView.selectedRange
        let sel = r.length > 0 ? (textView.textStorage.string as NSString).substring(with: r) : ""
        prompt("Liên kết", "Nhập địa chỉ (https://…)", placeholders: ["Địa chỉ", "Chữ hiển thị"], initial: ["https://", sel], ok: "Chèn") { [weak self] v in
            guard let self = self, let url = URL(string: v[0].trimmingCharacters(in: .whitespaces)), !v[0].isEmpty else { return }
            self.pushSnap()
            let label = v.count > 1 && !v[1].isEmpty ? v[1] : v[0]
            var a = self.textView.typingAttributes
            a[.link] = url
            a[.foregroundColor] = UIColor.systemBlue
            a[.underlineStyle] = NSUnderlineStyle.single.rawValue
            let s = NSAttributedString(string: label, attributes: a)
            self.textView.textStorage.replaceCharacters(in: r, with: s)
            self.textView.selectedRange = NSRange(location: r.location + s.length, length: 0)
            var t = self.textView.typingAttributes
            t[.link] = nil; t[.underlineStyle] = nil; t[.foregroundColor] = WordDefaults.ink
            self.textView.typingAttributes = t
            self.didEdit()
        }
    }

    func insertTablePrompt() {
        prompt("Chèn bảng", "Bảng dạng cột tab; dùng phím Tab của bàn phím để chuyển ô.", placeholders: ["Số hàng", "Số cột"], initial: ["3", "3"], ok: "Chèn") { [weak self] v in
            guard let self = self, let rows = Int(v[0]), let cols = Int(v[1]), rows > 0, cols > 0, rows <= 50, cols <= 8 else { return }
            self.insertTable(rows: rows, cols: cols)
        }
    }

    private func insertTable(rows: Int, cols: Int) {
        pushSnap()
        let colW = max(60, min(160, (textView.bounds.width - 70) / CGFloat(cols)))
        let ps = WordDefaults.paragraph(after: 2)
        ps.tabStops = (0..<cols).map { NSTextTab(textAlignment: .left, location: CGFloat($0) * colW, options: [:]) }
        ps.defaultTabInterval = colW
        let out = NSMutableAttributedString()
        for r in 0..<rows {
            var a = WordDefaults.attrs()
            a[.paragraphStyle] = ps
            if r == 0 {
                a[.font] = WordFonts.font(family: WordFonts.defaultFamily, size: WordDefaults.size, bold: true)
                a[.backgroundColor] = UIColor(white: 0.92, alpha: 1)
            }
            let cells = (0..<cols).map { c in r == 0 ? "Cột \(c + 1)" : "" }
            out.append(NSAttributedString(string: cells.joined(separator: "\t") + "\n", attributes: a))
        }
        let r = textView.selectedRange
        textView.textStorage.replaceCharacters(in: r, with: out)
        textView.selectedRange = NSRange(location: r.location + out.length, length: 0)
        refreshTyping()
        didEdit()
    }

    func pickImage() {
        var cfg = PHPickerConfiguration()
        cfg.filter = .images
        cfg.selectionLimit = 1
        let p = PHPickerViewController(configuration: cfg)
        p.delegate = self
        savedSel = textView.selectedRange
        present(p, animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let item = results.first?.itemProvider, item.canLoadObject(ofClass: UIImage.self) else { return }
        item.loadObject(ofClass: UIImage.self) { [weak self] obj, _ in
            guard let img = obj as? UIImage else { return }
            DispatchQueue.main.async { self?.insertImage(img) }
        }
    }

    func insertImage(_ img: UIImage) {
        pushSnap()
        let maxW = max(120, min(560, textView.bounds.width - 80))
        let scale = min(1, maxW / max(img.size.width, 1))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        // thu nhỏ điểm ảnh để file không phình to
        let target = CGSize(width: min(img.size.width, maxW * 2), height: min(img.size.height, maxW * 2 * img.size.height / max(img.size.width, 1)))
        let r0 = UIGraphicsImageRenderer(size: target)
        let small = r0.image { _ in img.draw(in: CGRect(origin: .zero, size: target)) }
        let att = NSTextAttachment()
        att.image = small
        att.bounds = CGRect(origin: .zero, size: size)
        let s = NSMutableAttributedString(attachment: att)
        s.addAttributes(textView.typingAttributes, range: NSRange(location: 0, length: s.length))
        s.addAttribute(.attachment, value: att, range: NSRange(location: 0, length: s.length))
        s.append(NSAttributedString(string: "\n", attributes: textView.typingAttributes))
        let r = textView.selectedRange
        textView.textStorage.replaceCharacters(in: r, with: s)
        textView.selectedRange = NSRange(location: r.location + s.length, length: 0)
        didEdit()
    }

    // MARK: mục lục, tìm, mẫu

    func headings() -> [(title: String, level: Int, loc: Int)] {
        let st = textView.textStorage
        let ns = st.string as NSString
        var out: [(title: String, level: Int, loc: Int)] = []
        var loc = 0
        while loc < ns.length {
            let pr = ns.paragraphRange(for: NSRange(location: loc, length: 0))
            if pr.length == 0 { break }
            if let f = st.attribute(.font, at: pr.location, effectiveRange: nil) as? UIFont {
                var level = 0
                if f.pointSize >= 22 { level = 1 } else if f.pointSize >= 18 { level = 2 } else if f.pointSize >= 16, WordFonts.isBold(f) { level = 3 }
                var text = ns.substring(with: pr).trimmingCharacters(in: .whitespacesAndNewlines)
                if level > 0, !text.isEmpty, text.count < 140, WordFonts.isBold(f) {
                    if text.count > 60 { text = String(text.prefix(60)) + "…" }
                    out.append((title: text, level: min(level, 3), loc: pr.location))
                }
            }
            loc = NSMaxRange(pr)
        }
        return out
    }

    private func showOutline() {
        let vc = WordOutlineViewController(style: .insetGrouped)
        vc.items = headings()
        vc.onPick = { [weak self] loc in
            guard let self = self else { return }
            self.textView.becomeFirstResponder()
            self.textView.selectedRange = NSRange(location: loc, length: 0)
            self.textView.scrollRangeToVisible(NSRange(location: loc, length: 1))
        }
        present(UINavigationController(rootViewController: vc), animated: true)
    }

    private func findReplace() {
        if #available(iOS 16.0, *), let fi = textView.findInteraction {
            textView.becomeFirstResponder()
            fi.presentFindNavigator(showingReplace: true)
            return
        }
        prompt("Tìm và thay thế", "Không phân biệt hoa thường.", placeholders: ["Tìm", "Thay bằng"], ok: "Thay tất cả") { [weak self] v in
            guard let self = self, !v[0].isEmpty else { return }
            let st = self.textView.textStorage
            let ns = st.string as NSString
            var found: [NSRange] = []
            var from = 0
            while from < ns.length {
                let r = ns.range(of: v[0], options: [.caseInsensitive], range: NSRange(location: from, length: ns.length - from))
                if r.location == NSNotFound { break }
                found.append(r)
                from = NSMaxRange(r)
            }
            guard !found.isEmpty else { self.alert("Không tìm thấy", v[0]); return }
            self.pushSnap()
            for r in found.reversed() { st.replaceCharacters(in: r, with: v.count > 1 ? v[1] : "") }
            self.didEdit()
            self.alert("Đã thay \(found.count) chỗ")
        }
    }

    private func confirmTemplate(_ t: WordTemplate) {
        let a = UIAlertController(title: t.title, message: "Thay toàn bộ nội dung hiện tại bằng mẫu này? Có thể hoàn tác bằng nút ↶.", preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        a.addAction(UIAlertAction(title: "Thay bằng mẫu", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            self.pushSnap()
            self.textView.attributedText = t.build()
            self.textView.selectedRange = NSRange(location: 0, length: 0)
            self.refreshTyping()
            self.didEdit()
            self.pushSnap()
        })
        present(a, animated: true)
    }

    // MARK: nhập file (hoàn thiện ở WordIO)

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        handleImported(url)
    }
}

// MARK: - Danh sách

enum WordList {
    enum Kind { case bullet, number, check }

    private static let regex = try? NSRegularExpression(pattern: "^(?:•|\\d+\\.|☐|☑)\\t", options: [])

    static func prefixLength(_ line: String) -> Int {
        let ns = line as NSString
        guard let m = regex?.firstMatch(in: line, options: [], range: NSRange(location: 0, length: ns.length)) else { return 0 }
        return m.range.length
    }

    static func has(_ kind: Kind, _ line: String) -> Bool {
        guard line.hasPrefix("•\t") || line.hasPrefix("☐\t") || line.hasPrefix("☑\t") || prefixLength(line) > 0 else { return false }
        switch kind {
        case .bullet: return line.hasPrefix("•\t")
        case .check: return line.hasPrefix("☐\t") || line.hasPrefix("☑\t")
        case .number:
            return !(line.hasPrefix("•\t") || line.hasPrefix("☐\t") || line.hasPrefix("☑\t"))
        }
    }

    static func prefix(_ kind: Kind, index: Int) -> String {
        switch kind {
        case .bullet: return "•\t"
        case .check: return "☐\t"
        case .number: return "\(index).\t"
        }
    }

    static func nextPrefix(_ p: String) -> String {
        if p.hasPrefix("☑") { return "☐\t" }
        if p.hasPrefix("•") || p.hasPrefix("☐") { return p }
        let digits = p.prefix(while: { $0.isNumber })
        if let n = Int(digits) { return "\(n + 1).\t" }
        return p
    }
}
