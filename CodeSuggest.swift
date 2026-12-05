// CodeSuggest.swift — gợi ý code kiểu VSCode: cửa sổ nổi cạnh con trỏ, danh sách từ khoá của ngôn ngữ + tên trong file,
// kéo góc dưới-phải để đổi kích thước (nhớ cỡ cho lần sau). Chưa build/kiểm chứng.

import UIKit

struct SuggestItem {
    enum Kind { case keyword, type, word }
    let text: String
    let kind: Kind
}

enum CodeSuggester {
    private static var cache: [Language: [SuggestItem]] = [:]

    /// Từ khoá/tên kiểu của ngôn ngữ, lấy từ chính các luật tô màu (chuỗi `a|b|c` trong regex).
    static func builtins(for lang: Language) -> [SuggestItem] {
        if let c = cache[lang] { return c }
        var out: [SuggestItem] = []
        var seen = Set<String>()
        for rule in SyntaxHighlighter.rules(for: lang) {
            let kind: SuggestItem.Kind
            switch rule.kind {
            case .keyword, .bool: kind = .keyword
            case .type: kind = .type
            default: continue
            }
            let pat = rule.regex.pattern
            guard pat.contains("|") else { continue }
            for tok in pat.split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "_") }) {
                let w = String(tok)
                guard w.count >= 2, w.first!.isLetter || w.first == "_", w != "A", w != "Z" else { continue }
                if w.allSatisfy({ $0.isNumber }) { continue }
                if seen.insert(w).inserted { out.append(SuggestItem(text: w, kind: kind)) }
            }
        }
        cache[lang] = out
        return out
    }

    /// Ứng viên cho `prefix`: từ khoá trước, rồi tên trong file; bỏ chính `prefix`; tối đa 60.
    static func items(prefix: String, language: Language, text: NSString, caret: Int) -> [SuggestItem] {
        let p = prefix.lowercased()
        var result: [SuggestItem] = []
        var seen = Set<String>([prefix])
        for it in builtins(for: language) where it.text.lowercased().hasPrefix(p) {
            if seen.insert(it.text).inserted { result.append(it) }
        }
        result.sort { $0.text.count != $1.text.count ? $0.text.count < $1.text.count : $0.text < $1.text }
        if text.length < 400_000, let re = try? NSRegularExpression(pattern: "[A-Za-z_][A-Za-z0-9_]{2,}") {
            var words: [String: Int] = [:]
            re.enumerateMatches(in: text as String, range: NSRange(location: 0, length: text.length)) { m, _, _ in
                guard let m = m, !(m.range.location <= caret && m.range.location + m.range.length >= caret) else { return }
                let w = text.substring(with: m.range)
                if w.lowercased().hasPrefix(p) { words[w, default: 0] += 1 }
            }
            let sorted = words.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            for (w, _) in sorted where seen.insert(w).inserted { result.append(SuggestItem(text: w, kind: .word)) }
        }
        return Array(result.prefix(60))
    }
}

/// Cửa sổ gợi ý: bảng + tay nắm đổi kích thước ở góc dưới-phải.
final class SuggestPopupView: UIView, UITableViewDataSource, UITableViewDelegate {
    private let table = UITableView(frame: .zero, style: .plain)
    private let grip = UIImageView(image: UIImage(systemName: "arrow.up.left.and.arrow.down.right"))
    private(set) var items: [SuggestItem] = []
    private(set) var selected = 0
    var onPick: ((SuggestItem) -> Void)?

    static var fontSize: CGFloat { CGFloat(SettingsStore.shared.settings.suggestFontSize) }
    static var rowHeight: CGFloat { fontSize + 14 }

    static let minSize = CGSize(width: 140, height: 60)
    static var savedSize: CGSize {
        get {
            let d = UserDefaults.standard
            let w = d.double(forKey: "suggestW"), h = d.double(forKey: "suggestH")
            return (w > 0 && h > 0) ? CGSize(width: w, height: h) : CGSize(width: 240, height: 180)
        }
        set { UserDefaults.standard.set(Double(newValue.width), forKey: "suggestW"); UserDefaults.standard.set(Double(newValue.height), forKey: "suggestH") }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 8
        layer.borderWidth = 1
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.35
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 3)
        table.dataSource = self
        table.delegate = self
        table.rowHeight = Self.rowHeight
        table.separatorStyle = .none
        table.layer.cornerRadius = 8
        table.clipsToBounds = true
        table.showsVerticalScrollIndicator = true
        addSubview(table)
        grip.contentMode = .center
        grip.transform = CGAffineTransform(rotationAngle: .pi / 2)
        grip.isUserInteractionEnabled = true
        grip.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(resize(_:))))
        addSubview(grip)
        applyTheme()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme() {
        let t = Appearance.theme
        backgroundColor = t.bg2Color
        table.backgroundColor = t.bg2Color
        layer.borderColor = t.borderColor.cgColor
        grip.tintColor = t.mutedColor
        grip.backgroundColor = t.bg3Color.withAlphaComponent(0.9)
        grip.layer.cornerRadius = 4
        table.rowHeight = Self.rowHeight      // cỡ chữ có thể vừa đổi trong Cài đặt
        table.reloadData()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        table.frame = bounds
        grip.frame = CGRect(x: bounds.width - 26, y: bounds.height - 26, width: 22, height: 22)
    }

    func setItems(_ new: [SuggestItem]) {
        items = new
        selected = 0
        table.reloadData()
        if !items.isEmpty { table.scrollToRow(at: IndexPath(row: 0, section: 0), at: .top, animated: false) }
    }

    @objc private func resize(_ g: UIPanGestureRecognizer) {
        guard let sup = superview else { return }
        let d = g.translation(in: sup)
        g.setTranslation(.zero, in: sup)
        var f = frame
        f.size.width = min(max(f.width + d.x, Self.minSize.width), sup.bounds.width - f.minX - 4)
        f.size.height = min(max(f.height + d.y, Self.minSize.height), 420)
        frame = f
        if g.state == .ended || g.state == .cancelled { Self.savedSize = f.size }
    }

    // MARK: Bảng
    func numberOfSections(in tableView: UITableView) -> Int { 1 }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { items.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "c") ?? UITableViewCell(style: .default, reuseIdentifier: "c")
        let it = items[indexPath.row]
        let t = Appearance.theme
        cell.backgroundColor = indexPath.row == selected ? t.hoverColor : .clear
        cell.selectionStyle = .none
        let sym: String
        switch it.kind { case .keyword: sym = "textformat.abc"; case .type: sym = "cube"; case .word: sym = "text.alignleft" }
        cell.imageView?.image = UIImage(systemName: sym)
        cell.imageView?.tintColor = it.kind == .keyword ? t.tokenColor(.keyword) : (it.kind == .type ? t.tokenColor(.type) : t.mutedColor)
        cell.textLabel?.text = it.text
        cell.textLabel?.font = UIFont.monospacedSystemFont(ofSize: Self.fontSize, weight: .regular)
        cell.textLabel?.textColor = t.fgColor
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        onPick?(items[indexPath.row])
    }
}
