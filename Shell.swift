//
//  Catnip Engine: game maker for IOS
//
//  Copyright (C) 2026 jfsmp4pmxc-pixel <ihhjnkk@gmail.com>
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program. If not, see <https://www.gnu.org/licenses/>.
//   


// Cửa sổ shell của Catnip (bật/tắt trong Cài đặt). Thư mục gốc "/" của shell chính là Documents của app,
// cùng nơi lưu các dự án, nên file tạo ở đây cũng hiện trong trình soạn thảo và trong app Tệp.
//
// Hiện là shell dựng sẵn với các lệnh cơ bản (ls, cd, cat, cp, mv, rm, grep...), chưa phải Linux đầy đủ.
// `ShellBackend` là điểm để sau này nối lõi giả lập (iSH) vào mà không phải sửa giao diện.

import UIKit

// MARK: - Backend

protocol ShellBackend: AnyObject {
    var prompt: String { get }
    /// Chạy một dòng lệnh, trả về chữ cần hiện. `clear` = true thì xoá màn hình trước.
    func run(_ line: String) -> (output: String, clear: Bool)
    /// Gợi ý hoàn thành khi bấm Tab: (dòng mới, danh sách phương án) hoặc nil.
    func complete(_ line: String) -> (String, [String])?
}

extension ShellBackend {
    func complete(_ line: String) -> (String, [String])? { nil }
}

private enum ShellError: LocalizedError {
    case outside, notFound(String), usage(String), msg(String), exists(String), notDir(String), isDir(String)
    var errorDescription: String? {
        switch self {
        case .outside:          return "không được ra ngoài thư mục Documents"
        case .notFound(let p):  return "\(p): không tìm thấy"
        case .usage(let u):     return "cách dùng: \(u)"
        case .msg(let m):       return m
        case .exists(let p):    return "\(p): đã tồn tại"
        case .notDir(let p):    return "\(p): không phải thư mục"
        case .isDir(let p):     return "\(p): là thư mục (dùng -r)"
        }
    }
}

/// Shell cơ bản chạy trực tiếp trên Documents.
final class BuiltinShell: ShellBackend {

    private let fm = FileManager.default
    private let root: URL
    private let rootPath: String
    private var cwd: URL

    init(root: URL = CatnipPaths.projects) {
        self.root = root.standardizedFileURL
        self.rootPath = root.standardizedFileURL.resolvingSymlinksInPath().path
        self.cwd = root.standardizedFileURL
    }

    var prompt: String { "catnip:" + display(cwd) + "$ " }

    // MARK: Đường dẫn

    private func display(_ url: URL) -> String {
        let p = url.standardizedFileURL.resolvingSymlinksInPath().path
        if p == rootPath { return "/" }
        return p.hasPrefix(rootPath + "/") ? String(p.dropFirst(rootPath.count)) : "/"
    }

    private func resolve(_ input: String) throws -> URL {
        var path = input
        if path == "~" { path = "/" } else if path.hasPrefix("~/") { path = "/" + String(path.dropFirst(2)) }
        var url = path.hasPrefix("/") ? root : cwd
        for comp in path.split(separator: "/") {
            switch comp {
            case ".": continue
            case "..": url = url.deletingLastPathComponent()
            default:   url.appendPathComponent(String(comp))
            }
        }
        let real = url.standardizedFileURL.resolvingSymlinksInPath().path
        guard real == rootPath || real.hasPrefix(rootPath + "/") else { throw ShellError.outside }
        return url.standardizedFileURL
    }

    private func isDir(_ u: URL) -> Bool {
        var d: ObjCBool = false
        return fm.fileExists(atPath: u.path, isDirectory: &d) && d.boolValue
    }

    // MARK: Phân tích dòng lệnh (hỗ trợ "…" và '…')

    private func tokenize(_ line: String) -> [String] {
        var out: [String] = [], cur = "", quote: Character? = nil, has = false
        for ch in line {
            if let q = quote {
                if ch == q { quote = nil } else { cur.append(ch) }
            } else if ch == "\"" || ch == "'" {
                quote = ch; has = true
            } else if ch == " " || ch == "\t" {
                if !cur.isEmpty || has { out.append(cur); cur = ""; has = false }
            } else { cur.append(ch) }
        }
        if !cur.isEmpty || has { out.append(cur) }
        return out
    }

    // MARK: Hoàn thành bằng Tab (tên file / thư mục)

    func complete(_ line: String) -> (String, [String])? {
        guard let spaceIdx = line.lastIndex(of: " ") else { return nil }        // chỉ hoàn thành đối số, không hoàn thành tên lệnh
        let head = String(line[...spaceIdx])
        let token = String(line[line.index(after: spaceIdx)...])
        let slash = token.lastIndex(of: "/")
        let dirPart = slash.map { String(token[...$0]) } ?? ""
        let prefix = slash.map { String(token[token.index(after: $0)...]) } ?? token
        guard let dir = try? resolve(dirPart.isEmpty ? "." : dirPart),
              let names = try? fm.contentsOfDirectory(atPath: dir.path) else { return nil }
        let matches = names.filter { $0.hasPrefix(prefix) && (prefix.hasPrefix(".") || !$0.hasPrefix(".")) }.sorted()
        guard !matches.isEmpty else { return nil }
        func decorated(_ n: String) -> String { isDir(dir.appendingPathComponent(n)) ? n + "/" : n }
        if matches.count == 1 { return (head + dirPart + decorated(matches[0]), matches.map(decorated)) }
        var common = matches[0]
        for m in matches.dropFirst() { while !m.hasPrefix(common) { common.removeLast() } }
        return (head + dirPart + common, matches.map(decorated))
    }

    // MARK: Chạy lệnh

    func run(_ line: String) -> (output: String, clear: Bool) {
        var args = tokenize(line)
        guard !args.isEmpty else { return ("", false) }
        let cmd = args.removeFirst()
        if cmd == "clear" { return ("", true) }

        // Chuyển hướng: "lệnh … > file" hoặc ">> file"
        var redirect: (path: String, append: Bool)?
        if let i = args.firstIndex(where: { $0 == ">" || $0 == ">>" }) {
            guard i + 1 < args.count else { return ("lỗi: thiếu tên file sau \(args[i])\n", false) }
            redirect = (args[i + 1], args[i] == ">>")
            args.removeSubrange(i...(i + 1))
        }

        do {
            let result = try execute(cmd, args)
            if let r = redirect {
                let url = try resolve(r.path)
                var data = Data(result.utf8)
                if r.append, let old = try? Data(contentsOf: url) { data = old + data }
                try data.write(to: url, options: .atomic)
                return ("", false)
            }
            return (result, false)
        } catch {
            return ("\(cmd): \(error.localizedDescription)\n", false)
        }
    }

    private func flags(_ args: [String]) -> (flags: Set<Character>, rest: [String]) {
        var f = Set<Character>(), rest: [String] = []
        for a in args {
            if a.count > 1, a.hasPrefix("-"), !a.hasPrefix("--") { f.formUnion(a.dropFirst()) } else { rest.append(a) }
        }
        return (f, rest)
    }

    private func execute(_ cmd: String, _ raw: [String]) throws -> String {
        let (f, a) = flags(raw)
        switch cmd {
        case "help":
            return """
            Lệnh có sẵn (thư mục gốc "/" là Documents):
              pwd  cd  ls [-l] [-a]  tree  cat  head [-n N]  tail [-n N]  wc
              mkdir [-p]  touch  rm [-r]  cp [-r]  mv  echo  grep [-i] [-n]  find
              clear  help
            Chuyển hướng: echo xin chào > file.txt   (>> để nối thêm)

            """
        case "pwd":
            return display(cwd) + "\n"
        case "echo":
            return raw.joined(separator: " ") + "\n"
        case "cd":
            let u = try resolve(a.first ?? "/")
            guard fm.fileExists(atPath: u.path) else { throw ShellError.notFound(a.first ?? "/") }
            guard isDir(u) else { throw ShellError.notDir(a[0]) }
            cwd = u
            return ""
        case "ls":
            return try ls(a.isEmpty ? ["."] : a, long: f.contains("l"), all: f.contains("a"))
        case "tree":
            let u = try resolve(a.first ?? ".")
            guard isDir(u) else { throw ShellError.notDir(a.first ?? ".") }
            return tree(u, prefix: "", depth: 0)
        case "cat":
            guard !a.isEmpty else { throw ShellError.usage("cat file...") }
            return try a.map { try readText($0) }.joined()
        case "head", "tail":
            var n = 10
            var files = raw
            if let i = files.firstIndex(of: "-n"), i + 1 < files.count, let v = Int(files[i + 1]) {
                n = max(0, v); files.removeSubrange(i...(i + 1))
            }
            guard let file = files.first(where: { !$0.hasPrefix("-") }) else { throw ShellError.usage("\(cmd) [-n N] file") }
            var lines = try readText(file).components(separatedBy: "\n")
            if lines.last == "" { lines.removeLast() }
            let part = cmd == "head" ? Array(lines.prefix(n)) : Array(lines.suffix(n))
            return part.isEmpty ? "" : part.joined(separator: "\n") + "\n"
        case "wc":
            guard let file = a.first else { throw ShellError.usage("wc file") }
            let t = try readText(file)
            let lines = t.reduce(0) { $0 + ($1 == "\n" ? 1 : 0) }
            let words = t.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }).count
            return "\(lines) \(words) \(t.utf8.count) \(file)\n"
        case "mkdir":
            guard !a.isEmpty else { throw ShellError.usage("mkdir [-p] thư_mục...") }
            for p in a {
                let u = try resolve(p)
                if fm.fileExists(atPath: u.path) { if f.contains("p") { continue }; throw ShellError.exists(p) }
                try fm.createDirectory(at: u, withIntermediateDirectories: f.contains("p"))
            }
            return ""
        case "touch":
            guard !a.isEmpty else { throw ShellError.usage("touch file...") }
            for p in a {
                let u = try resolve(p)
                if fm.fileExists(atPath: u.path) { try fm.setAttributes([.modificationDate: Date()], ofItemAtPath: u.path) }
                else { try Data().write(to: u) }
            }
            return ""
        case "rm":
            guard !a.isEmpty else { throw ShellError.usage("rm [-r] đường_dẫn...") }
            for p in a {
                let u = try resolve(p)
                if u.path == root.path { throw ShellError.outside }
                guard fm.fileExists(atPath: u.path) else { throw ShellError.notFound(p) }
                if isDir(u), !(f.contains("r") || f.contains("R")) { throw ShellError.isDir(p) }
                try fm.removeItem(at: u)
            }
            if !isDir(cwd) { cwd = root }
            return ""
        case "cp", "mv":
            guard a.count == 2 else { throw ShellError.usage("\(cmd) nguồn đích") }
            let src = try resolve(a[0]); var dst = try resolve(a[1])
            guard fm.fileExists(atPath: src.path) else { throw ShellError.notFound(a[0]) }
            if isDir(dst) { dst.appendPathComponent(src.lastPathComponent) }
            guard !fm.fileExists(atPath: dst.path) else { throw ShellError.exists(a[1]) }
            if isDir(src), cmd == "cp", !(f.contains("r") || f.contains("R")) { throw ShellError.isDir(a[0]) }
            if dst.path.hasPrefix(src.path + "/") { throw ShellError.msg("không thể đưa thư mục vào chính nó") }
            if cmd == "cp" { try fm.copyItem(at: src, to: dst) } else { try fm.moveItem(at: src, to: dst) }
            if !isDir(cwd) { cwd = root }
            return ""
        case "grep":
            guard a.count >= 2 else { throw ShellError.usage("grep [-i] [-n] mẫu file...") }
            let pattern = f.contains("i") ? a[0].lowercased() : a[0]
            let files = Array(a.dropFirst())
            var out = ""
            for file in files {
                let lines = try readText(file).components(separatedBy: "\n")
                for (i, l) in lines.enumerated() where (f.contains("i") ? l.lowercased() : l).contains(pattern) {
                    out += (files.count > 1 ? file + ":" : "") + (f.contains("n") ? "\(i + 1):" : "") + l + "\n"
                }
            }
            return out
        case "find":
            let base = try resolve(a.first ?? ".")
            let needle = a.count > 1 ? a[1].lowercased() : ""
            guard let en = fm.enumerator(at: base, includingPropertiesForKeys: nil) else { return "" }
            var out: [String] = []
            for case let u as URL in en where needle.isEmpty || u.lastPathComponent.lowercased().contains(needle) {
                out.append(display(u))
                if out.count >= 500 { out.append("… (rút gọn ở 500 kết quả)"); break }
            }
            return out.isEmpty ? "" : out.sorted().joined(separator: "\n") + "\n"
        default:
            throw ShellError.msg("không có lệnh này. Gõ help để xem danh sách")
        }
    }

    private func readText(_ path: String) throws -> String {
        let u = try resolve(path)
        guard fm.fileExists(atPath: u.path) else { throw ShellError.notFound(path) }
        guard !isDir(u) else { throw ShellError.isDir(path) }
        guard let data = try? Data(contentsOf: u) else { throw ShellError.notFound(path) }
        if data.count > 2_000_000 { throw ShellError.msg("file quá lớn (>2 MB)") }
        guard let s = String(data: data, encoding: .utf8) else { throw ShellError.msg("\(path): không phải văn bản UTF-8") }
        return s
    }

    private func ls(_ paths: [String], long: Bool, all: Bool) throws -> String {
        var out = ""
        for p in paths {
            let u = try resolve(p)
            guard fm.fileExists(atPath: u.path) else { throw ShellError.notFound(p) }
            var items: [URL]
            if isDir(u) {
                items = (try? fm.contentsOfDirectory(at: u, includingPropertiesForKeys: nil,
                                                     options: all ? [] : [.skipsHiddenFiles])) ?? []
            } else { items = [u] }
            items.sort { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
            if paths.count > 1 { out += p + ":\n" }
            for it in items {
                let d = isDir(it)
                let name = it.lastPathComponent + (d ? "/" : "")
                if long {
                    let size = ((try? fm.attributesOfItem(atPath: it.path))?[.size] as? NSNumber)?.intValue ?? 0
                    out += String(format: "%@ %10ld  %@\n", d ? "d" : "-", d ? 0 : size, name)
                } else { out += name + "\n" }
            }
        }
        return out
    }

    private func tree(_ dir: URL, prefix: String, depth: Int) -> String {
        guard depth < 6,
              var items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        else { return "" }
        items.sort { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
        var out = ""
        for (i, it) in items.enumerated() {
            let last = i == items.count - 1
            let d = isDir(it)
            out += prefix + (last ? "└── " : "├── ") + it.lastPathComponent + (d ? "/" : "") + "\n"
            if d { out += tree(it, prefix: prefix + (last ? "    " : "│   "), depth: depth + 1) }
        }
        return out
    }
}

// MARK: - Phiên shell dùng chung (giữ nội dung khi đóng/mở lại cửa sổ)

final class ShellSession {
    static let shared = ShellSession()
    var backend: ShellBackend = BuiltinShell()
    private(set) var transcript = "Catnip shell · thư mục gốc \"/\" là Documents. Gõ help để xem lệnh.\n"
    private(set) var history: [String] = []

    /// Ctrl-C: bỏ dòng đang gõ (hiện ^C).
    func interrupt(partial: String) { transcript += backend.prompt + partial + "^C\n" }

    /// Ghi một dòng ghi chú (danh sách gợi ý Tab) sau dòng đang gõ.
    func note(_ text: String, prompt line: String) { transcript += backend.prompt + line + "\n" + text + "\n" }

    func submit(_ line: String) {
        transcript += backend.prompt + line + "\n"
        if !line.trimmingCharacters(in: .whitespaces).isEmpty, history.last != line { history.append(line) }
        let r = backend.run(line)
        if r.clear { transcript = "" }
        transcript += r.output
        if transcript.count > 200_000 { transcript = String(transcript.suffix(150_000)) }
    }
}

// MARK: - Kiểu iSH

/// Bảng màu và thanh phím giống app iSH: nền đen, chữ trắng, thanh phím esc/ctrl/tab/mũi tên trên bàn phím.
enum IshStyle {
    static let bg = UIColor.black
    static let fg = UIColor(white: 0.92, alpha: 1)
    static let prompt = UIColor(red: 0.37, green: 0.84, blue: 0.37, alpha: 1)
    static let key = UIColor(white: 0.22, alpha: 1)

    static func styleNav(_ nav: UINavigationController?) {
        guard let nav = nav else { return }
        nav.overrideUserInterfaceStyle = .dark
        let ap = UINavigationBarAppearance()
        ap.configureWithOpaqueBackground()
        ap.backgroundColor = bg
        ap.shadowColor = .clear
        ap.titleTextAttributes = [.foregroundColor: fg]
        nav.navigationBar.standardAppearance = ap
        nav.navigationBar.scrollEdgeAppearance = ap
        nav.navigationBar.compactAppearance = ap
        nav.navigationBar.tintColor = fg
    }
}

/// Thanh phím phía trên bàn phím (esc, ctrl, tab, mũi tên, ký tự hay dùng).
final class IshKeyBar: UIView {
    var onKey: ((String) -> Void)?
    var onCtrlChanged: ((Bool) -> Void)?
    private var ctrlButton: UIButton?
    private(set) var ctrlOn = false { didSet { ctrlButton?.backgroundColor = ctrlOn ? .systemBlue : IshStyle.key; onCtrlChanged?(ctrlOn) } }

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 46))
        autoresizingMask = [.flexibleWidth]
        backgroundColor = UIColor(white: 0.09, alpha: 1)
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scroll)
        let stack = UIStackView()
        stack.axis = .horizontal; stack.spacing = 6; stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor), scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor), scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -6),
            stack.centerYAnchor.constraint(equalTo: scroll.frameLayoutGuide.centerYAnchor)
        ])
        let keys: [(String, String)] = [("esc", "esc"), ("ctrl", "ctrl"), ("tab", "tab"),
                                        ("↑", "up"), ("↓", "down"), ("←", "left"), ("→", "right"),
                                        ("|", "|"), ("~", "~"), ("/", "/"), ("-", "-"), (".", "."), (">", ">"), ("$", "$"), ("&", "&")]
        for (title, code) in keys {
            let b = UIButton(type: .custom)
            b.setTitle(title, for: .normal)
            b.setTitleColor(.white, for: .normal)
            b.titleLabel?.font = .monospacedSystemFont(ofSize: 16, weight: .medium)
            b.backgroundColor = IshStyle.key
            b.layer.cornerRadius = 7
            b.translatesAutoresizingMaskIntoConstraints = false
            b.widthAnchor.constraint(greaterThanOrEqualToConstant: title.count > 1 && code == title ? 48 : 38).isActive = true
            b.heightAnchor.constraint(equalToConstant: 34).isActive = true
            b.addAction(UIAction { [weak self] _ in
                guard let self = self else { return }
                if code == "ctrl" { self.ctrlOn.toggle() } else { self.onKey?(code) }
            }, for: .touchUpInside)
            if code == "ctrl" { ctrlButton = b }
            stack.addArrangedSubview(b)
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Dùng 1 lần: trả true và tắt ctrl nếu đang bật.
    func consumeCtrl() -> Bool {
        guard ctrlOn else { return false }
        ctrlOn = false
        return true
    }
}

// MARK: - Giao diện

/// Catnip Shell kiểu iSH: một khung terminal đen, dấu nhắc và chữ gõ nằm ngay trong dòng, thanh phím phía trên bàn phím.
final class ShellViewController: UIViewController, UITextViewDelegate {

    private let session = ShellSession.shared
    private let term = UITextView()
    private let keyBar = IshKeyBar()
    private var inputStart = 0                  // vị trí (UTF-16) bắt đầu phần đang gõ
    private var historyIndex: Int?
    private var draft = ""

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Catnip Shell"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done, target: self, action: #selector(doneTapped))

        term.translatesAutoresizingMaskIntoConstraints = false
        term.delegate = self
        term.backgroundColor = IshStyle.bg
        term.textColor = IshStyle.fg
        term.tintColor = IshStyle.fg
        term.keyboardAppearance = .dark
        term.autocapitalizationType = .none
        term.autocorrectionType = .no
        term.spellCheckingType = .no
        term.smartDashesType = .no
        term.smartQuotesType = .no
        term.smartInsertDeleteType = .no
        term.returnKeyType = .default
        term.alwaysBounceVertical = true
        term.keyboardDismissMode = .interactive
        term.textContainerInset = UIEdgeInsets(top: 8, left: 6, bottom: 8, right: 6)
        term.inputAccessoryView = keyBar
        view.addSubview(term)
        view.backgroundColor = IshStyle.bg

        NSLayoutConstraint.activate([
            term.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            term.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            term.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            term.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        ])

        keyBar.onKey = { [weak self] code in self?.keyPressed(code) }
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: .catnipSettingsChanged, object: nil)
        applyTheme()
        rebuild()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        term.becomeFirstResponder()
    }

    @objc private func applyTheme() {
        IshStyle.styleNav(navigationController)
        term.font = Appearance.codeFont(Appearance.terminalFontSize)
        rebuild(keepInput: true)
    }

    // MARK: Hiển thị

    private var attrs: [NSAttributedString.Key: Any] {
        [.font: Appearance.codeFont(Appearance.terminalFontSize), .foregroundColor: IshStyle.fg]
    }

    private var currentInput: String {
        let ns = term.text as NSString
        return inputStart <= ns.length ? ns.substring(from: inputStart) : ""
    }

    /// Dựng lại toàn bộ chữ: lịch sử + dấu nhắc (+ dòng đang gõ nếu keepInput).
    private func rebuild(keepInput: Bool = false) {
        let typed = keepInput ? currentInput : ""
        let s = NSMutableAttributedString(string: session.transcript, attributes: attrs)
        let promptText = session.backend.prompt
        var pa = attrs; pa[.foregroundColor] = IshStyle.prompt
        s.append(NSAttributedString(string: promptText, attributes: pa))
        inputStart = s.length
        s.append(NSAttributedString(string: typed, attributes: attrs))
        term.attributedText = s
        term.typingAttributes = attrs
        scrollToEnd()
    }

    private func scrollToEnd() {
        let end = (term.text as NSString).length
        term.selectedRange = NSRange(location: end, length: 0)
        if end > 0 { term.scrollRangeToVisible(NSRange(location: end - 1, length: 1)) }
    }

    private func setInput(_ text: String) {
        let ns = term.text as NSString
        term.textStorage.replaceCharacters(in: NSRange(location: inputStart, length: ns.length - inputStart),
                                           with: NSAttributedString(string: text, attributes: attrs))
        scrollToEnd()
    }

    // MARK: Gõ

    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        // Ctrl + chữ từ bàn phím chữ
        if text.count == 1, keyBar.consumeCtrl() {
            ctrlCombo(text.lowercased())
            return false
        }
        if text.contains("\n") {
            let ns = term.text as NSString
            let before = range.location >= inputStart ? ns.substring(with: NSRange(location: inputStart, length: range.location - inputStart)) : currentInput
            let after = range.location >= inputStart ? ns.substring(from: min(range.location + range.length, ns.length)) : ""
            let parts = text.components(separatedBy: "\n")
            submit(before + parts[0] + after)
            return false
        }
        if range.location < inputStart {
            // không cho sửa phần lịch sử: chuyển xuống cuối dòng đang gõ
            if !text.isEmpty { setInput(currentInput + text) }
            return false
        }
        return true
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        // gõ vào giữa lịch sử thì caret nhảy về cuối khi bắt đầu gõ; ở đây chỉ chặn chọn đè lên dấu nhắc khi caret rỗng ở vùng cũ không cần làm gì
    }

    private func submit(_ line: String) {
        historyIndex = nil
        session.submit(line)
        rebuild()
    }

    // MARK: Phím trên thanh

    private func keyPressed(_ code: String) {
        switch code {
        case "esc": setInput("")
        case "tab": complete()
        case "up": stepHistory(-1)
        case "down": stepHistory(1)
        case "left":
            let r = term.selectedRange
            if r.location > inputStart { term.selectedRange = NSRange(location: r.location - 1, length: 0) }
        case "right":
            let end = (term.text as NSString).length
            let r = term.selectedRange
            if r.location < end { term.selectedRange = NSRange(location: r.location + 1, length: 0) }
        default:
            if term.selectedRange.location < inputStart { setInput(currentInput + code) }
            else { term.insertText(code) }
        }
    }

    private func ctrlCombo(_ ch: String) {
        switch ch {
        case "c":
            let partial = currentInput
            session.interrupt(partial: partial)
            rebuild()
        case "l": submit("clear")
        case "u": setInput("")
        case "a": term.selectedRange = NSRange(location: inputStart, length: 0)
        case "e": scrollToEnd()
        case "w":
            var s = currentInput
            while s.last == " " { s.removeLast() }
            while let c = s.last, c != " " { s.removeLast() }
            setInput(s)
        case "d": if currentInput.isEmpty { doneTapped() }
        default: break
        }
    }

    private func stepHistory(_ delta: Int) {
        let h = session.history
        guard !h.isEmpty else { return }
        if historyIndex == nil { draft = currentInput }
        var i = historyIndex ?? h.count
        i = min(max(i + delta, 0), h.count)
        historyIndex = i
        setInput(i == h.count ? draft : h[i])
    }

    private func complete() {
        let line = currentInput
        guard let (newLine, options) = session.backend.complete(line) else { return }
        if newLine != line { setInput(newLine) }
        else if options.count > 1 {
            session.note(options.joined(separator: "  "), prompt: line)
            rebuild(keepInput: false)
            setInput(line)
        }
    }

    @objc private func doneTapped() {
        term.resignFirstResponder()
        dismiss(animated: true)
    }
}

/// Loại shell người dùng chọn ở Cài đặt → Công cụ.
enum ShellChoice: String {
    case catnip, ish, custom

    /// "auto" → iSH nếu bản build có nhúng, không thì Catnip Shell. Không có iSH thì luôn là Catnip Shell.
    static var current: ShellChoice {
        guard IshAvailability.isEmbedded else { return .catnip }
        let st = SettingsStore.shared.settings
        if st.shellKind == "custom", !st.customShell.trimmingCharacters(in: .whitespaces).isEmpty { return .custom }
        return ShellChoice(rawValue: st.shellKind) ?? .ish
    }

    var displayName: String {
        switch self {
        case .catnip: return "Catnip Shell"
        case .ish:    return "iSH (Linux)"
        case .custom: return "Tuỳ chỉnh"
        }
    }

    /// Lệnh khởi động cho iSH (nil = shell đăng nhập mặc định).
    static var customCommand: [String]? {
        guard current == .custom else { return nil }
        let line = SettingsStore.shared.settings.customShell.trimmingCharacters(in: .whitespacesAndNewlines)
        return ["/bin/sh", "-c", "exec " + line]
    }
}

enum IshAvailability {
    /// Bản build này có nhúng iSH (Linux thật) hay không.
    static var isEmbedded: Bool {
        #if CATNIP_HAS_ISH
        return true
        #else
        return false
        #endif
    }
}

extension UIViewController {
    /// Mở màn hình cài lại bộ công cụ Linux (chỉ có khi build nhúng iSH).
    func presentIshSetup() {
        #if CATNIP_HAS_ISH
        let vc = IshSetupViewController()
        vc.modalPresentationStyle = .fullScreen
        vc.onFinish = { [weak vc] in vc?.dismiss(animated: true) }
        present(vc, animated: true)
        #endif
    }

    /// Mở cửa sổ shell: iSH (Linux thật) nếu bản build có nhúng, không thì shell dựng sẵn ở trên.
    func presentShell() {
        var vc: UIViewController = ShellViewController()      // Catnip Shell (dựng sẵn)
        #if CATNIP_HAS_ISH
        if ShellChoice.current != .catnip { vc = IshShellViewController() }
        #endif
        topPresenter.present(CatnipNavigationController(rootViewController: vc), animated: true)
    }
}
