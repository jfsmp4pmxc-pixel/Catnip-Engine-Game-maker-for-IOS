// EditorTabs.swift — thanh tab của trình soạn code: mở nhiều file, chuyển nhanh, đóng, nhớ vị trí con trỏ/cuộn từng file.

import UIKit

/// Thanh tab nằm ngang trên cùng vùng soạn thảo.
final class EditorTabBar: UIView {
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let line = UIView()
    var onSelect: ((String) -> Void)?
    var onClose: ((String) -> Void)?
    var onCloseOthers: ((String) -> Void)?
    var onCloseAll: (() -> Void)?
    private var paths: [String] = []
    private var buttons: [String: UIButton] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsHorizontalScrollIndicator = false
        scroll.alwaysBounceHorizontal = true
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.spacing = 1
        addSubview(scroll)
        scroll.addSubview(stack)
        line.translatesAutoresizingMaskIntoConstraints = false
        addSubview(line)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor), scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor), scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            line.leadingAnchor.constraint(equalTo: leadingAnchor), line.trailingAnchor.constraint(equalTo: trailingAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor), line.heightAnchor.constraint(equalToConstant: 0.5)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Dựng lại các tab. `dirty` = file đang sửa dở (hiện chấm).
    func reload(paths: [String], current: String?, dirty: String?, theme t: Theme) {
        let offset = scroll.contentOffset
        let same = paths == self.paths
        self.paths = paths
        backgroundColor = t.bg2Color
        line.backgroundColor = t.borderColor
        stack.arrangedSubviews.forEach { stack.removeArrangedSubview($0); $0.removeFromSuperview() }
        buttons = [:]
        for p in paths {
            let active = p == current
            let name = (p as NSString).lastPathComponent
            var cfg = UIButton.Configuration.plain()
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 6)
            cfg.attributedTitle = AttributedString(name + (p == dirty ? " ●" : ""), attributes: AttributeContainer([
                .font: UIFont.systemFont(ofSize: 13, weight: active ? .semibold : .regular),
                .foregroundColor: active ? t.fgColor : t.mutedColor]))
            let b = UIButton(configuration: cfg)
            b.backgroundColor = active ? t.bgColor : t.bg2Color
            b.addAction(UIAction { [weak self] _ in self?.onSelect?(p) }, for: .touchUpInside)
            b.menu = UIMenu(children: [
                UIAction(title: "Đóng tab", image: UIImage(systemName: "xmark")) { [weak self] _ in self?.onClose?(p) },
                UIAction(title: "Đóng các tab khác", image: UIImage(systemName: "xmark.square")) { [weak self] _ in self?.onCloseOthers?(p) },
                UIAction(title: "Đóng tất cả", image: UIImage(systemName: "xmark.circle"), attributes: .destructive) { [weak self] _ in self?.onCloseAll?() }
            ])
            let x = UIButton(type: .system)
            x.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .bold)), for: .normal)
            x.tintColor = t.mutedColor
            x.addAction(UIAction { [weak self] _ in self?.onClose?(p) }, for: .touchUpInside)
            x.translatesAutoresizingMaskIntoConstraints = false
            x.widthAnchor.constraint(equalToConstant: 28).isActive = true
            let inner = UIStackView(arrangedSubviews: [b, x])
            inner.axis = .horizontal
            inner.alignment = .fill
            inner.translatesAutoresizingMaskIntoConstraints = false
            let cell = UIView()
            cell.backgroundColor = active ? t.bgColor : t.bg2Color
            cell.addSubview(inner)
            NSLayoutConstraint.activate([inner.topAnchor.constraint(equalTo: cell.topAnchor), inner.bottomAnchor.constraint(equalTo: cell.bottomAnchor),
                                         inner.leadingAnchor.constraint(equalTo: cell.leadingAnchor), inner.trailingAnchor.constraint(equalTo: cell.trailingAnchor)])
            if active {
                let bar = UIView()
                bar.backgroundColor = t.accentColor
                bar.translatesAutoresizingMaskIntoConstraints = false
                cell.addSubview(bar)
                NSLayoutConstraint.activate([bar.topAnchor.constraint(equalTo: cell.topAnchor), bar.leadingAnchor.constraint(equalTo: cell.leadingAnchor),
                                             bar.trailingAnchor.constraint(equalTo: cell.trailingAnchor), bar.heightAnchor.constraint(equalToConstant: 2)])
            }
            stack.addArrangedSubview(cell)
            buttons[p] = b
        }
        layoutIfNeeded()
        if same { scroll.contentOffset = offset }
        else if let c = current, let b = buttons[c], let cell = b.superview {
            scroll.scrollRectToVisible(cell.frame.insetBy(dx: -24, dy: 0), animated: false)
        }
    }
}

// MARK: - Logic tab của Editor
extension EditorViewController {

    private var tabsKey: String { "tabs.\(project)" }

    /// Gọi khi một file vừa được mở: thêm vào thanh tab nếu chưa có.
    func noteTabOpened(_ path: String) {
        if !openTabs.contains(path) {
            // tab mới nằm ngay sau tab đang dùng cho dễ tìm
            openTabs.append(path)
        }
        saveTabs()
        refreshTabs()
    }

    func saveTabState(of path: String?) {
        guard let p = path, canEdit else { return }
        tabStates[p] = (textView.selectedRange, textView.contentOffset)
    }

    func restoreTabState(of path: String) {
        guard let st = tabStates[path] else { return }
        let len = (textView.text as NSString).length
        let loc = min(st.0.location, len)
        textView.selectedRange = NSRange(location: loc, length: min(st.0.length, len - loc))
        textView.layoutIfNeeded()
        textView.setContentOffset(st.1, animated: false)
    }

    func refreshTabs() {
        // bỏ tab của file không còn
        let alive = openTabs.filter { store.fileExists(project: project, path: $0) }
        if alive != openTabs { openTabs = alive; saveTabs() }
        let show = !openTabs.isEmpty
        tabBarHeight.constant = show ? 34 : 0
        tabBar.isHidden = !show
        tabBar.reload(paths: openTabs, current: currentPath, dirty: isDirty ? currentPath : nil, theme: Appearance.theme)
    }

    func saveTabs() {
        UserDefaults.standard.set(openTabs, forKey: tabsKey)
    }

    func restoreTabs() {
        let saved = (UserDefaults.standard.stringArray(forKey: tabsKey) ?? []).filter { store.fileExists(project: project, path: $0) }
        openTabs = saved
    }

    func closeTab(_ path: String) {
        guard let i = openTabs.firstIndex(of: path) else { return }
        if path == currentPath { flushSave() }
        openTabs.remove(at: i)
        tabStates[path] = nil
        saveTabs()
        if path == currentPath {
            if openTabs.isEmpty { showNoFile() }
            else { openFile(openTabs[min(i, openTabs.count - 1)]) }
        } else { refreshTabs() }
    }

    func closeOtherTabs(keeping path: String) {
        let keep = [path]
        if currentPath != path { flushSave() }
        openTabs = keep
        tabStates = tabStates.filter { $0.key == path }
        saveTabs()
        if currentPath != path { openFile(path) } else { refreshTabs() }
    }

    func closeAllTabs() {
        flushSave()
        openTabs = []
        tabStates = [:]
        saveTabs()
        showNoFile()
    }

    /// Đổi tên/di chuyển file hoặc thư mục: cập nhật các tab liên quan.
    func remapTabs(from old: String, to new: String) {
        func map(_ p: String) -> String {
            if p == old { return new }
            if p.hasPrefix(old + "/") { return new + String(p.dropFirst(old.count)) }
            return p
        }
        openTabs = openTabs.map(map)
        var ns: [String: (NSRange, CGPoint)] = [:]
        for (k, v) in tabStates { ns[map(k)] = v }
        tabStates = ns
        saveTabs()
    }

    func setupTabBar() {
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabBar)
        tabBarHeight = tabBar.heightAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            tabBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tabBarHeight
        ])
        tabBar.onSelect = { [weak self] p in
            guard let self = self, p != self.currentPath else { return }
            self.openFile(p)
        }
        tabBar.onClose = { [weak self] p in self?.closeTab(p) }
        tabBar.onCloseOthers = { [weak self] p in self?.closeOtherTabs(keeping: p) }
        tabBar.onCloseAll = { [weak self] in self?.closeAllTabs() }
    }
}
