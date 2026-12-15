// Loc.swift — đa ngôn ngữ (Tiếng Việt / English) cho giao diện app.
// Chuỗi trong mã nguồn viết bằng tiếng Việt. Khi chọn English, lớp dịch này đổi chữ ở LÚC HIỂN THỊ:
// swizzle các điểm đặt chữ của UIKit (UILabel, UIButton, UIAlertController, tiêu đề, menu…) rồi tra từ điển
// `locEN` (LocEN*.swift): khớp nguyên chuỗi, hoặc mẫu có chỗ trống {} (dành cho chuỗi nội suy \(…)).
// Chuỗi không có trong từ điển giữ nguyên tiếng Việt. Tài liệu (Hướng dẫn) vẫn là tiếng Việt.
// Thêm câu mới: thêm cặp ("tiếng Việt", "English") vào LocEN*.swift (dùng {} thay cho \(…), cùng thứ tự). Chưa build/kiểm chứng.

import UIKit
import ObjectiveC

enum Loc {
    static var lang = "vi"                 // "vi" | "en"
    static var isEN: Bool { lang == "en" }
    static var locale: Locale { Locale(identifier: isEN ? "en_US" : "vi_VN") }

    private static var exact: [String: String] = [:]
    private static var patterns: [(re: NSRegularExpression, template: String, weight: Int, lead: String)] = []
    private static var cache: [String: String] = [:]
    private static var built = false

    /// Gọi một lần khi mở app và mỗi khi đổi ngôn ngữ.
    static func refresh() {
        lang = SettingsStore.shared.settings.language == "en" ? "en" : "vi"
        cache.removeAll()
        if isEN { buildIfNeeded() }
    }

    private static func buildIfNeeded() {
        guard !built else { return }
        built = true
        for (vi, en) in locEN {
            if vi.contains("{}") {
                let parts = vi.components(separatedBy: "{}")
                var pattern = "^"
                for (i, p) in parts.enumerated() {
                    pattern += NSRegularExpression.escapedPattern(for: p)
                    if i < parts.count - 1 { pattern += "(.*?)" }
                }
                pattern += "$"
                if let re = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) {
                    patterns.append((re, en, parts.joined().count, parts[0]))
                }
            } else {
                exact[vi] = en
            }
        }
        patterns.sort { $0.weight > $1.weight }      // mẫu cụ thể (nhiều chữ cố định) thử trước
    }

    static func tr(_ s: String) -> String {
        guard isEN, !s.isEmpty else { return s }
        if let c = cache[s] { return c }
        let r = translate(s, depth: 0)
        if cache.count > 6000 { cache.removeAll() }
        cache[s] = r
        return r
    }

    static func tr(_ s: String?) -> String? { s.map { tr($0) } }

    private static func translate(_ s: String, depth: Int) -> String {
        if let e = exact[s] { return e }
        let ns = s as NSString
        for p in patterns {
            if !p.lead.isEmpty && !s.hasPrefix(p.lead) { continue }
            guard let m = p.re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { continue }
            let pieces = p.template.components(separatedBy: "{}")
            var out = ""
            for (i, piece) in pieces.enumerated() {
                out += piece
                if i < pieces.count - 1, i + 1 < m.numberOfRanges {
                    let cap = ns.substring(with: m.range(at: i + 1))
                    out += depth < 3 ? translate(cap, depth: depth + 1) : cap
                }
            }
            return out
        }
        if s.contains("\n") {                    // nhiều dòng: dịch từng dòng
            return s.components(separatedBy: "\n").map { translate($0, depth: depth) }.joined(separator: "\n")
        }
        return s
    }

    static var displayName: String { isEN ? "English" : "Tiếng Việt" }

    /// Hộp chọn ngôn ngữ (Cài đặt).
    static func presentPicker(from vc: UIViewController?) {
        guard let vc = vc else { return }
        let ac = UIAlertController(title: "Ngôn ngữ / Language", message: nil, preferredStyle: .actionSheet)
        for (code, name) in [("vi", "Tiếng Việt"), ("en", "English")] {
            let current = (code == "en") == isEN
            ac.addAction(UIAlertAction(title: (current ? "✓ " : "") + name, style: .default) { _ in
                SettingsStore.shared.update { $0.language = code }
                SettingsStore.shared.saveNow()
                refresh()
                NotificationCenter.default.post(name: .catnipSettingsChanged, object: nil)
                let done = UIAlertController(title: code == "en" ? "Language changed" : "Đã đổi ngôn ngữ",
                                             message: code == "en" ? "Some screens switch language when you open them again. Guides stay in Vietnamese."
                                                                   : "Một số màn hình sẽ đổi ngôn ngữ khi mở lại.", preferredStyle: .alert)
                done.addAction(UIAlertAction(title: "OK", style: .default))
                vc.present(done, animated: true)
            })
        }
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        ac.popoverPresentationController?.sourceView = vc.view
        ac.popoverPresentationController?.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 1, height: 1)
        vc.present(ac, animated: true)
    }

    // MARK: Swizzle

    private static var installed = false

    static func install() {
        refresh()
        guard !installed else { return }
        installed = true
        swizzle(UILabel.self, #selector(setter: UILabel.text), #selector(UILabel.loc_setText(_:)))
        swizzle(UILabel.self, #selector(setter: UILabel.attributedText), #selector(UILabel.loc_setAttributed(_:)))
        swizzle(UIButton.self, #selector(UIButton.setTitle(_:for:)), #selector(UIButton.loc_setTitle(_:for:)))
        swizzle(UIView.self, #selector(UIView.didMoveToWindow), #selector(UIView.loc_didMoveToWindow))
        swizzle(UITextField.self, #selector(setter: UITextField.placeholder), #selector(UITextField.loc_setPlaceholder(_:)))
        swizzle(UISearchBar.self, #selector(setter: UISearchBar.placeholder), #selector(UISearchBar.loc_setPlaceholder(_:)))
        swizzle(UIViewController.self, #selector(setter: UIViewController.title), #selector(UIViewController.loc_setTitle(_:)))
        swizzle(UIAlertController.self, #selector(setter: UIAlertController.title), #selector(UIAlertController.loc_setAlertTitle(_:)))
        swizzle(UIAlertController.self, #selector(setter: UIAlertController.message), #selector(UIAlertController.loc_setMessage(_:)))
        swizzle(UIAlertController.self, #selector(UIAlertController.addAction(_:)), #selector(UIAlertController.loc_addAction(_:)))
        swizzle(UINavigationItem.self, #selector(setter: UINavigationItem.title), #selector(UINavigationItem.loc_setTitle(_:)))
        swizzle(UINavigationItem.self, #selector(setter: UINavigationItem.leftBarButtonItem), #selector(UINavigationItem.loc_setLeft(_:)))
        swizzle(UINavigationItem.self, #selector(setter: UINavigationItem.rightBarButtonItem), #selector(UINavigationItem.loc_setRight(_:)))
        swizzle(UINavigationItem.self, #selector(setter: UINavigationItem.rightBarButtonItems), #selector(UINavigationItem.loc_setRights(_:)))
        swizzle(UINavigationItem.self, #selector(setter: UINavigationItem.leftBarButtonItems), #selector(UINavigationItem.loc_setLefts(_:)))
        swizzle(UIBarButtonItem.self, #selector(setter: UIBarButtonItem.title), #selector(UIBarButtonItem.loc_setTitle(_:)))
        swizzle(UISegmentedControl.self, #selector(UISegmentedControl.setTitle(_:forSegmentAt:)), #selector(UISegmentedControl.loc_setTitle(_:forSegmentAt:)))
        swizzle(UISegmentedControl.self, #selector(UISegmentedControl.insertSegment(withTitle:at:animated:)), #selector(UISegmentedControl.loc_insert(withTitle:at:animated:)))
        swizzle(UIAction.self, NSSelectorFromString("actionWithTitle:image:identifier:handler:"), #selector(UIAction.loc_action(title:image:identifier:handler:)), classMethod: true)
        swizzle(UIMenu.self, NSSelectorFromString("menuWithTitle:children:"), #selector(UIMenu.loc_menu(title:children:)), classMethod: true)
        swizzle(UIMenu.self, NSSelectorFromString("menuWithTitle:image:identifier:options:children:"),
                #selector(UIMenu.loc_menu(title:image:identifier:options:children:)), classMethod: true)
        swizzle(UIContextualAction.self, NSSelectorFromString("contextualActionWithStyle:title:handler:"),
                #selector(UIContextualAction.loc_contextual(style:title:handler:)), classMethod: true)
    }

    private static func swizzle(_ cls: AnyClass, _ orig: Selector, _ new: Selector, classMethod: Bool = false) {
        let target: AnyClass = classMethod ? (object_getClass(cls) ?? cls) : cls
        guard let origM = class_getInstanceMethod(target, orig), let newM = class_getInstanceMethod(target, new) else { return }
        let added = class_addMethod(target, orig, method_getImplementation(newM), method_getTypeEncoding(newM))
        if added {
            class_replaceMethod(target, new, method_getImplementation(origM), method_getTypeEncoding(origM))
        } else {
            method_exchangeImplementations(origM, newM)
        }
    }
}

/// Dịch một chuỗi hiển thị từ mã (dùng khi tự dựng chữ ngoài UIKit, ví dụ vẽ bằng Core Graphics).
func L(_ vi: String) -> String { Loc.tr(vi) }

// MARK: - Các điểm đặt chữ

extension UILabel {
    @objc func loc_setText(_ t: String?) { loc_setText(Loc.tr(t)) }
    @objc func loc_setAttributed(_ a: NSAttributedString?) {
        guard Loc.isEN, let a = a, a.length > 0 else { loc_setAttributed(a); return }
        let t = Loc.tr(a.string)
        if t == a.string { loc_setAttributed(a); return }
        let m = NSMutableAttributedString(attributedString: a)
        m.replaceCharacters(in: NSRange(location: 0, length: a.length), with: t)      // giữ thuộc tính của ký tự đầu
        loc_setAttributed(m)
    }
}

extension UIButton {
    @objc func loc_setTitle(_ t: String?, for state: UIControl.State) { loc_setTitle(Loc.tr(t), for: state) }
}

extension UIView {
    /// Nút dùng UIButton.Configuration (struct Swift, không swizzle được setter): dịch khi lên màn hình.
    @objc func loc_didMoveToWindow() {
        loc_didMoveToWindow()
        guard Loc.isEN, window != nil, let b = self as? UIButton, var c = b.configuration else { return }
        var changed = false
        if let t = c.title, Loc.tr(t) != t { c.title = Loc.tr(t); changed = true }
        if let t = c.subtitle, Loc.tr(t) != t { c.subtitle = Loc.tr(t); changed = true }
        if changed { b.configuration = c }
    }
}

extension UITextField {
    @objc func loc_setPlaceholder(_ t: String?) { loc_setPlaceholder(Loc.tr(t)) }
}
extension UISearchBar {
    @objc func loc_setPlaceholder(_ t: String?) { loc_setPlaceholder(Loc.tr(t)) }
}
extension UIViewController {
    @objc func loc_setTitle(_ t: String?) { loc_setTitle(Loc.tr(t)) }
}
extension UIAlertController {
    @objc func loc_setAlertTitle(_ t: String?) { loc_setAlertTitle(Loc.tr(t)) }
    @objc func loc_setMessage(_ t: String?) { loc_setMessage(Loc.tr(t)) }
    @objc func loc_addAction(_ a: UIAlertAction) {
        if Loc.isEN, let t = a.title, Loc.tr(t) != t { a.setValue(Loc.tr(t), forKey: "title") }
        loc_addAction(a)
    }
}
extension UINavigationItem {
    @objc func loc_setTitle(_ t: String?) { loc_setTitle(Loc.tr(t)) }
    private func fix(_ i: UIBarButtonItem?) -> UIBarButtonItem? {
        if Loc.isEN, let i = i, let t = i.title, Loc.tr(t) != t { i.title = Loc.tr(t) }
        return i
    }
    @objc func loc_setLeft(_ i: UIBarButtonItem?) { loc_setLeft(fix(i)) }
    @objc func loc_setRight(_ i: UIBarButtonItem?) { loc_setRight(fix(i)) }
    @objc func loc_setRights(_ items: [UIBarButtonItem]?) { loc_setRights(items?.map { fix($0)! }) }
    @objc func loc_setLefts(_ items: [UIBarButtonItem]?) { loc_setLefts(items?.map { fix($0)! }) }
}
extension UIBarButtonItem {
    @objc func loc_setTitle(_ t: String?) { loc_setTitle(Loc.tr(t)) }
}
extension UISegmentedControl {
    @objc func loc_setTitle(_ t: String?, forSegmentAt i: Int) { loc_setTitle(Loc.tr(t), forSegmentAt: i) }
    @objc func loc_insert(withTitle t: String?, at i: Int, animated: Bool) { loc_insert(withTitle: Loc.tr(t), at: i, animated: animated) }
}
extension UIAction {
    @objc class func loc_action(title: String, image: UIImage?, identifier: UIAction.Identifier?, handler: @escaping UIActionHandler) -> UIAction {
        loc_action(title: Loc.tr(title), image: image, identifier: identifier, handler: handler)
    }
}
extension UIMenu {
    @objc class func loc_menu(title: String, children: [UIMenuElement]) -> UIMenu { loc_menu(title: Loc.tr(title), children: children) }
    @objc class func loc_menu(title: String, image: UIImage?, identifier: UIMenu.Identifier?, options: UIMenu.Options, children: [UIMenuElement]) -> UIMenu {
        loc_menu(title: Loc.tr(title), image: image, identifier: identifier, options: options, children: children)
    }
}
extension UIContextualAction {
    @objc class func loc_contextual(style: UIContextualAction.Style, title: String?, handler: @escaping UIContextualAction.Handler) -> UIContextualAction {
        loc_contextual(style: style, title: Loc.tr(title), handler: handler)
    }
}
