//
// Catnip Engine: game maker for IOS
//
// Copyright (C) 2026 jfsmp4pmxc-pixel <ihhjnkk@gmail.com>
//
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this program. If not, see <https://www.gnu.org/licenses/>.
//

import UIKit

/// Một mức thụt lề (phím Tab trên thanh phụ và tự thụt khi xuống dòng), theo cài đặt: n dấu cách hoặc ký tự Tab.
private var indentUnit: String {
    let s = SettingsStore.shared.settings
    return s.useTabs ? "\t" : String(repeating: " ", count: s.tabWidth)
}

final class EditorViewController: UIViewController {

    // MARK: State
    let project: String
    let kind: ProjectKind
    let store = ProjectStore.shared
    var importFolder: String?
    var isGameRunning = false
    var currentPath: String?
    var canEdit = true
    var isDirty = false
    var language: Language = .plaintext
    /// Cú pháp TextMate đã nhập (tự chọn theo đuôi file hoặc chọn tay); nil = dùng bộ tô màu có sẵn.
    var customGrammar: TMGrammar?
    var grammarChosenByUser = false
    var expanded = Set<String>()
    var entries: [FileEntry] = []
    var spellIssues: [VietnameseSpell.Issue] = []
    // Thanh tab (EditorTabs.swift)
    var openTabs: [String] = []
    var tabStates: [String: (NSRange, CGPoint)] = [:]
    let tabBar = EditorTabBar()
    var tabBarHeight: NSLayoutConstraint!

    // Đồng bộ với thay đổi từ bên ngoài (ứng dụng Tệp, shell…)
    var baselineText: String?          // nội dung file đang mở ở lần đọc/ghi gần nhất
    var baselineDate: Date?            // ngày sửa file ở thời điểm đó
    var lastSignature = 0
    var watchTimer: Timer?
    var conflictShowing = false
    var projectGoneShowing = false

    // MARK: Views
    let textView = UITextView()
    /// Cuộn ngang kiểu khối mã Markdown: textView (cuộn dọc) nằm trong một UIScrollView cuộn ngang.
    private let hScroll = SimulScrollView()
    var suggestPopup: SuggestPopupView?
    var suggestTyping = false
    var suggestDoc: String?                 // mô tả mục đầu danh sách gợi ý (hiện ở thanh trạng thái)
    var fileSymbols: [CodeSymbol] = []      // hàm/class/biến đã quét của file đang mở
    var symbolWork: DispatchWorkItem?
    private var tvWidthFill: NSLayoutConstraint!
    private var tvWidthFixed: NSLayoutConstraint!
    let mediaHost = UIView()
    var viewer: MediaViewerController?
    let statusBar = UIView()
    let statusLabel = UILabel()
    let titleLabel = UILabel()
    let gutter = LineNumberGutter()
    var gutterWidth: NSLayoutConstraint!
    var langItem: UIBarButtonItem!
    var saveItem: UIBarButtonItem!
    var previewItem: UIBarButtonItem!
    var runItem: UIBarButtonItem!
    var uiPreviewItem: UIBarButtonItem!
    var helpItem: UIBarButtonItem!

    let sidebar = UIView()
    let sidebarHeader = UIView()
    let sidebarTitle = UILabel()
    let backdrop = UIView()
    let fileTable = UITableView(frame: .zero, style: .plain)
    var sidebarLeading: NSLayoutConstraint!
    var isSidebarOpen = false
    let sidebarWidth: CGFloat = 280

    // MARK: Timers
    var highlightWork: DispatchWorkItem?
    var saveWork: DispatchWorkItem?
    var flashWork: DispatchWorkItem?
    var flashText: String?

    // MARK: Init
    init(project: String) {
        self.project = project
        self.kind = ProjectStore.shared.kind(of: project)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit { NotificationCenter.default.removeObserver(self) }

    // MARK: Orientation
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { OrientationPolicy.mask }
    override var shouldAutorotate: Bool { true }

    // MARK: Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        #if CATNIP_HAS_ISH
        // iSH chạy ngầm và shell tự vào thư mục của dự án này.
        IshRuntime.shared.openProject(project)
        #endif
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.leftItemsSupplementBackButton = true
        navigationItem.titleView = titleLabel
        titleLabel.numberOfLines = 2
        titleLabel.textAlignment = .center
        titleLabel.lineBreakMode = .byTruncatingMiddle
        buildNavItems()
        buildStatusBar()
        setupTabBar()
        buildEditor()
        buildSidebar()
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme),
                                               name: .catnipSettingsChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(flushNotification),
                                               name: .catnipFlushNow, object: nil)
        SettingsStore.shared.update { $0.lastProject = self.project }
        loadExpanded()
        reloadTree()
        restoreTabs()
        openInitialFile()
        applyTheme()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.navigationBar.prefersLargeTitles = false
        applyTheme()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        flushSave()
        stopWatchingExternalChanges()
        if isMovingFromParent {
            // Người dùng chủ động quay về danh sách → lần sau mở app sẽ vào danh sách.
            SettingsStore.shared.update { $0.lastProject = nil }
            #if CATNIP_HAS_ISH
            IshRuntime.shared.leaveProject()   // shell quay về /root
            #endif
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startWatchingExternalChanges()
    }

    // MARK: Build
    private func buildNavItems() {
        let sidebarBtn = UIBarButtonItem(image: UIImage(systemName: "sidebar.left"),
                                         style: .plain, target: self, action: #selector(toggleSidebar))
        navigationItem.leftBarButtonItem = sidebarBtn

        saveItem = UIBarButtonItem(image: UIImage(systemName: "square.and.arrow.down"),
                                   style: .plain, target: self, action: #selector(saveTapped))
        previewItem = UIBarButtonItem(image: UIImage(systemName: "eye"),
                                      style: .plain, target: self, action: #selector(previewTapped))
        runItem = UIBarButtonItem(image: UIImage(systemName: "play.fill"),
                                  style: .plain, target: self, action: #selector(runTapped))
        uiPreviewItem = UIBarButtonItem(title: "Preview", style: .plain, target: self, action: #selector(uiPreviewTapped))
        helpItem = UIBarButtonItem(image: UIImage(systemName: "questionmark.circle"),
                                   style: .plain, target: self, action: #selector(helpTapped))
        // Menu "⋯": Log, Shell, Build, Cài đặt, Ngôn ngữ tô màu (gom lại cho thanh nút đỡ chật trên iPhone).
        langItem = UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"), menu: nil)
        rebuildLanguageMenu()
    }

    /// Các nút bên phải: [Xem Markdown] [Chạy] Lưu ⋯ (Xem chỉ khi đang mở file Markdown, Chạy chỉ ở dự án LÖVE).
    func updateNavItems() {
        guard langItem != nil else { return }
        var items: [UIBarButtonItem] = [langItem, saveItem]
        if kind.canRun { items.append(runItem) }
        if kind.canPreview { items.append(uiPreviewItem) }
        if language == .markdown { items.append(previewItem) }
        items.append(helpItem)
        navigationItem.rightBarButtonItems = items
    }

    private func buildStatusBar() {
        statusBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusBar)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        statusBar.addSubview(statusLabel)
        NSLayoutConstraint.activate([
            statusBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            statusBar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            statusBar.heightAnchor.constraint(equalToConstant: 26),
            statusLabel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            statusLabel.centerYAnchor.constraint(equalTo: statusBar.centerYAnchor)
        ])
    }

    private func buildEditor() {
        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.autocorrectionType = .no
        textView.autocapitalizationType = .none
        textView.smartQuotesType = .no
        textView.smartDashesType = .no
        textView.smartInsertDeleteType = .no
        textView.spellCheckingType = .no
        textView.alwaysBounceVertical = true
        textView.keyboardDismissMode = .interactive
        // Lề trái 0 + lineFragmentPadding 4: code nằm sát cột số dòng (khoảng ~10pt thay vì ~21pt).
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 0, bottom: 12, right: 8)
        textView.textContainer.lineFragmentPadding = 4
        textView.delegate = self
        textView.inputAccessoryView = makeAccessoryBar()
        hScroll.translatesAutoresizingMaskIntoConstraints = false
        hScroll.showsVerticalScrollIndicator = false
        hScroll.alwaysBounceVertical = false
        hScroll.isDirectionalLockEnabled = true
        hScroll.addSubview(textView)
        view.addSubview(hScroll)

        gutter.translatesAutoresizingMaskIntoConstraints = false
        gutter.textView = textView
        view.addSubview(gutter)
        mediaHost.translatesAutoresizingMaskIntoConstraints = false
        mediaHost.isHidden = true
        view.addSubview(mediaHost)
        gutterWidth = gutter.widthAnchor.constraint(equalToConstant: 40)
        tvWidthFill = textView.widthAnchor.constraint(equalTo: hScroll.frameLayoutGuide.widthAnchor)
        tvWidthFixed = textView.widthAnchor.constraint(equalToConstant: 1000)
        tvWidthFixed.isActive = false
        tvWidthFill.isActive = true

        NSLayoutConstraint.activate([
            gutter.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            gutter.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            gutter.bottomAnchor.constraint(equalTo: statusBar.topAnchor),
            gutterWidth,

            mediaHost.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            mediaHost.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            mediaHost.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            mediaHost.bottomAnchor.constraint(equalTo: statusBar.topAnchor),

            hScroll.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            hScroll.leadingAnchor.constraint(equalTo: gutter.trailingAnchor),
            hScroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            hScroll.bottomAnchor.constraint(equalTo: statusBar.topAnchor),

            textView.topAnchor.constraint(equalTo: hScroll.contentLayoutGuide.topAnchor),
            textView.bottomAnchor.constraint(equalTo: hScroll.contentLayoutGuide.bottomAnchor),
            textView.leadingAnchor.constraint(equalTo: hScroll.contentLayoutGuide.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: hScroll.contentLayoutGuide.trailingAnchor),
            textView.heightAnchor.constraint(equalTo: hScroll.frameLayoutGuide.heightAnchor)
        ])
    }

    // MARK: Theme
    @objc func applyTheme() {
        let t = Appearance.theme
        reloadTree()   // tuỳ chọn "Hiện file/thư mục ẩn" có thể vừa đổi
        // Danh sách cú pháp đã nhập có thể vừa đổi (nhập/xoá trong Cài đặt).
        if grammarChosenByUser, let g = customGrammar {
            customGrammar = GrammarStore.shared.grammars.first { $0.grammar.scopeName == g.scopeName }?.grammar
        } else if let p = currentPath, canEdit {
            customGrammar = GrammarStore.shared.grammar(forFile: p)
        }
        rebuildLanguageMenu()   // menu ⋯ có mục Shell phụ thuộc cài đặt
        Appearance.style(navigationController)
        view.backgroundColor = t.bg2Color
        statusBar.backgroundColor = t.bg2Color
        textView.backgroundColor = t.bgColor
        textView.tintColor = t.accentColor
        textView.keyboardAppearance = t.isDark ? .dark : .light
        sidebar.backgroundColor = t.bg2Color
        sidebarHeader.backgroundColor = t.bg2Color
        sidebarTitle.textColor = t.mutedColor
        fileTable.backgroundColor = t.bg2Color
        fileTable.separatorColor = t.borderColor
        applyEditorOptions()
        rehighlightNow()
        updateTitle()
        updateStatus()
        fileTable.reloadData()
    }

    // MARK: Opening files
    private func openInitialFile() {
        let s = SettingsStore.shared.settings
        if let last = s.lastFile, store.read(project: project, path: last) != nil {
            openFile(last)
            return
        }
        let files = allFilePaths()
        if files.contains("main.lua") { openFile("main.lua") }
        else if let first = files.first { openFile(first) }
        else { showNoFile() }
    }

    func allFilePaths() -> [String] {
        store.allFiles(project: project)
    }

    func openFile(_ path: String) {
        flushSave()
        saveTabState(of: currentPath)
        currentPath = path
        hideViewer()
        if store.isTextFile(project: project, path: path), let text = store.read(project: project, path: path) {
            canEdit = true
            language = Language.detect(path)
            customGrammar = GrammarStore.shared.grammar(forFile: path)
            grammarChosenByUser = false
            textView.isEditable = true
            textView.text = text
            baselineText = text
            baselineDate = store.modificationDate(project: project, path: path)
        } else {
            baselineText = nil
            baselineDate = nil
            canEdit = false
            language = .plaintext
            customGrammar = nil
            textView.isEditable = false
            textView.text = ""
            showViewer(path: path, kind: MediaKind.detect(path))
        }
        isDirty = false
        textView.selectedRange = NSRange(location: 0, length: 0)
        textView.setContentOffset(.zero, animated: false)
        textView.undoManager?.removeAllActions()
        if canEdit { restoreTabState(of: path) }
        noteTabOpened(path)
        scheduleSymbolScan(immediately: true)
        SettingsStore.shared.update { $0.lastFile = path }
        rebuildLanguageMenu()
        refreshGutter()
        rehighlightNow()
        updateTitle()
        updateStatus()
        fileTable.reloadData()
    }

    /// Hiện trình xem (ảnh/video/âm thanh/hex) đè lên vùng soạn thảo.
    func showViewer(path: String, kind: MediaKind) {
        hideViewer()
        textView.resignFirstResponder()
        let url = ProjectStore.shared.projectURL(project).appendingPathComponent(path)
        let vc = MediaViewerController(url: url, kind: kind)
        addChild(vc)
        vc.view.translatesAutoresizingMaskIntoConstraints = false
        mediaHost.addSubview(vc.view)
        NSLayoutConstraint.activate([
            vc.view.topAnchor.constraint(equalTo: mediaHost.topAnchor), vc.view.bottomAnchor.constraint(equalTo: mediaHost.bottomAnchor),
            vc.view.leadingAnchor.constraint(equalTo: mediaHost.leadingAnchor), vc.view.trailingAnchor.constraint(equalTo: mediaHost.trailingAnchor),
        ])
        vc.didMove(toParent: self)
        viewer = vc
        mediaHost.backgroundColor = Appearance.theme.bgColor
        mediaHost.isHidden = false
    }

    func hideViewer() {
        guard let vc = viewer else { mediaHost.isHidden = true; return }
        vc.stop()
        vc.willMove(toParent: nil)
        vc.view.removeFromSuperview()
        vc.removeFromParent()
        viewer = nil
        mediaHost.isHidden = true
    }

    /// Mở file hiện tại bằng hex editor (kể cả file văn bản).
    func openInHex() {
        guard let p = currentPath else { return }
        flushSave()
        canEdit = false
        showViewer(path: p, kind: .hex)
        updateStatus()
    }

    func showNoFile() {
        hideViewer()
        currentPath = nil
        baselineText = nil
        baselineDate = nil
        canEdit = false
        isDirty = false
        language = .plaintext
        customGrammar = nil
        textView.isEditable = false
        textView.text = ""
        SettingsStore.shared.update { $0.lastFile = nil }
        refreshTabs()
        rebuildLanguageMenu()
        refreshGutter()
        updateTitle()
        updateStatus()
        fileTable.reloadData()
    }

    // MARK: Saving
    func scheduleSave() {
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.flushSave() }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: w)
    }

    @discardableResult
    func flushSave() -> Bool {
        saveWork?.cancel()
        guard isDirty, canEdit, let path = currentPath else { return true }
        // File vừa bị sửa ở nơi khác (Tệp, shell…): không ghi đè mà hỏi người dùng.
        if hasExternalConflict(path) {
            promptConflict(path)
            return false
        }
        do {
            let text = textView.text ?? ""
            try store.write(project: project, path: path, content: text)
            baselineText = text
            baselineDate = store.modificationDate(project: project, path: path)
            lastSignature = store.signature(project: project)
            isDirty = false
            updateTitle()
            return true
        } catch {
            flash("⚠️ Lỗi lưu: \(error.localizedDescription)")
            return false
        }
    }

    @objc private func flushNotification() { flushSave() }

    /// Mở trình xem Markdown cho file đang mở (dùng nội dung đang gõ, chưa cần lưu).
    @objc func previewTapped() {
        guard let path = currentPath else { return }
        textView.resignFirstResponder()
        flushSave()
        let vc = MarkdownPreviewViewController(project: project, path: path, text: textView.text ?? "")
        vc.onOpenFile = { [weak self] rel in self?.openFile(rel) }
        let nav = CatnipNavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true)
    }

    /// Dự án UI: mở Preview tương tác (trình thông dịch SwiftUI trong app).
    @objc func uiPreviewTapped() {
        textView.resignFirstResponder()
        flushSave()
        let vc = UIPreviewViewController(project: project)
        let nav = CatnipNavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true)
    }

    @objc private func saveTapped() {
        guard currentPath != nil, canEdit else { return }
        isDirty = true // ép ghi lại dù nội dung không đổi
        if flushSave() { flash("✓ Đã lưu \(currentPath ?? "")") }
    }

    @objc func logTapped() {
        textView.resignFirstResponder()
        let nav = CatnipNavigationController(rootViewController: LogViewController())
        present(nav, animated: true)
    }

    #if CATNIP_HAS_ISH
    /// Chạy dự án C++ bằng g++ trong iSH: gõ lệnh biên dịch + chạy vào shell rồi mở terminal (có stdin tương tác).
    private func runCppWithGpp() {
        textView.resignFirstResponder()
        let cmd = "clear; if ! command -v g++ >/dev/null 2>&1; then echo 'Chưa có g++. Chạy: apk add g++'; "
            + "else g++ -std=c++17 -O1 $(find . -name '*.cpp' -not -path './.*') -o /tmp/catnip_app && /tmp/catnip_app; "
            + "echo \"[Thoát mã $?]\"; fi"
        IshRuntime.shared.runCommand(cmd, in: project)
        let vc = IshShellViewController()
        topPresenter.present(CatnipNavigationController(rootViewController: vc), animated: true)
    }
    #endif

    /// Chạy main.py bằng CPython nhúng (native) nếu bản build có, không thì bằng python3 trong iSH. Đồ hoạ pygame: bước sau.
    private func runPython() {
        guard !PythonEngine.shared.running, flushSave() else { return }
        if PythonEngine.isAvailable {
            textView.resignFirstResponder()
            let vc: UIViewController
            #if CATNIP_HAS_ISH
            vc = NativeTerminalViewController(project: project, mode: .python)     // giao diện terminal giống iSH
            #else
            vc = CppConsoleViewController(project: project, mode: .python)
            #endif
            topPresenter.present(CatnipNavigationController(rootViewController: vc), animated: true)
            return
        }
        #if CATNIP_HAS_ISH
        textView.resignFirstResponder()
        let cmd = "clear; if ! command -v python3 >/dev/null 2>&1; then echo 'Chưa có python3. Chạy: apk add python3'; "
            + "else python3 main.py; echo \"[Thoát mã $?]\"; fi"
        IshRuntime.shared.runCommand(cmd, in: project)
        topPresenter.present(CatnipNavigationController(rootViewController: IshShellViewController()), animated: true)
        #else
        flash("⚠️ Bản build này chưa nhúng iSH để chạy Python")
        #endif
    }

    /// Chạy dự án TwooLang: biên dịch ra arm64 rồi chạy ngay trong app, hiện trong terminal.
    /// Không có main.2o thì hỏi biên dịch và chạy file .2o nào (lấy trong cả dự án, kể cả thư mục con).
    private func runTwoo() {
        guard !TwooEngine.shared.running, flushSave() else { return }
        textView.resignFirstResponder()
        let root = store.projectURL(project)
        if FileManager.default.fileExists(atPath: root.appendingPathComponent("main.2o").path) {
            TwooEngine.shared.chosenEntry = nil
            presentTwooTerminal()
            return
        }
        var found: [String] = []
        if let en = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
            for case let u as URL in en where u.pathExtension.lowercased() == "2o" {
                found.append(String(u.path.dropFirst(root.path.count + 1)))
            }
        }
        found.sort()
        guard !found.isEmpty else { flash("⚠️ Dự án chưa có file .2o nào để chạy"); return }
        if found.count == 1 {
            TwooEngine.shared.chosenEntry = root.appendingPathComponent(found[0])
            presentTwooTerminal()
            return
        }
        let sheet = UIAlertController(title: "Chạy file .2o nào?",
                                      message: "Dự án không có main.2o. Chọn file để biên dịch và chạy.", preferredStyle: .actionSheet)
        for rel in found.prefix(40) {
            sheet.addAction(UIAlertAction(title: rel, style: .default) { [weak self] _ in
                TwooEngine.shared.chosenEntry = root.appendingPathComponent(rel)
                self?.presentTwooTerminal()
            })
        }
        sheet.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        sheet.popoverPresentationController?.sourceView = view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        topPresenter.present(sheet, animated: true)
    }

    private func presentTwooTerminal() {
        let vc: UIViewController
        #if CATNIP_HAS_ISH
        vc = NativeTerminalViewController(project: project, mode: .twoo)
        #else
        vc = CppConsoleViewController(project: project, mode: .twoo)
        #endif
        topPresenter.present(CatnipNavigationController(rootViewController: vc), animated: true)
    }

    /// Chạy dự án C++ bằng Clang++ (JIT) và mở console tương tác.
    private func runCpp() {
        guard !CppEngine.shared.running, flushSave() else { return }
        #if CATNIP_HAS_ISH
        if SettingsStore.shared.settings.cppEngine == "gpp" {
            runCppWithGpp()
            return
        }
        #endif
        guard ClangToolchain.isInstalled else {
            textView.resignFirstResponder()
            let setup = ClangSetupViewController()
            setup.modalPresentationStyle = .fullScreen
            setup.onFinish = { [weak setup] in setup?.dismiss(animated: true) }
            topPresenter.present(setup, animated: true)
            return
        }
        textView.resignFirstResponder()
        let vc: UIViewController
        #if CATNIP_HAS_ISH
        if CppEngine.usesGUI(project: store.projectURL(project)) { vc = CppConsoleViewController(project: project) }   // GUI cần lớp điều khiển ảo
        else { vc = NativeTerminalViewController(project: project, mode: .cpp) }
        #else
        vc = CppConsoleViewController(project: project)
        #endif
        topPresenter.present(CatnipNavigationController(rootViewController: vc), animated: true)
    }

    /// Chạy dự án bằng lõi LÖVE. Chặn tại đây tới khi game thoát, rồi quay lại editor.
    /// Trong lúc chạy có cửa sổ nổi với nút Log / Thoát; log của game được lưu vào GameLog.
    @objc private func runTapped() {
        if kind == .cpp { runCpp(); return }
        if kind == .python { runPython(); return }
        if kind == .twoObj { runTwoo(); return }
        guard !isGameRunning, flushSave() else { return }
        #if CATNIP_HAS_LOVE
        guard store.read(project: project, path: "main.lua") != nil else {
            flash("⚠️ Dự án cần có file main.lua để chạy")
            return
        }
        textView.resignFirstResponder()
        let path = store.projectURL(project).path
        let window = view.window
        isGameRunning = true
        flash("▶︎ Đang chạy…")
        OrientationPolicy.gameRunning = true
        GameLog.shared.clear()
        CatnipLove.logHandler = { GameLog.shared.append($0) }
        CatnipLove.startLogCapture()
        GameRunOverlay.show { CatnipLove.requestQuit() }
        // Chạy ở lượt sau để giao diện kịp cập nhật trước khi LÖVE chiếm vòng lặp.
        DispatchQueue.main.async { [weak self] in
            let code = CatnipLove.runGame(atPath: path)
            CatnipLove.stopLogCapture()
            CatnipLove.logHandler = nil
            GameRunOverlay.hide()
            OrientationPolicy.gameRunning = false
            window?.makeKeyAndVisible()
            OrientationPolicy.refresh()
            self?.isGameRunning = false
            self?.flash(code == 0 ? "■ Game đã thoát" : "■ Game thoát với mã \(code)")
        }
        #else
        flash("⚠️ Bản build này chưa nhúng lõi LÖVE")
        #endif
    }

    @objc func helpTapped() {
        textView.resignFirstResponder()
        presentDocs()
    }

    @objc func settingsTapped() {
        textView.resignFirstResponder()
        present(CatnipNavigationController(rootViewController: SettingsViewController()), animated: true)
    }

    // MARK: Số dòng + xuống dòng (theo settings)
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if SettingsStore.shared.settings.scrollHorizontal {
            if !hScroll.isScrollEnabled { hScroll.isScrollEnabled = true }   // phòng khi cờ bị tắt nhầm
            updateScrollExtent()
        } else { applyWrapWidth() }
        gutter.setNeedsDisplay()
    }

    private func applyWrapWidth() {
        let w = textView.bounds.width - textView.textContainerInset.left - textView.textContainerInset.right
        if w > 0, abs(textView.textContainer.size.width - w) > 0.5 {
            textView.textContainer.size = CGSize(width: w, height: CGFloat.greatestFiniteMagnitude)
        }
    }

    func applyEditorOptions() {
        let st = SettingsStore.shared.settings
        let t = Appearance.theme
        let tc = textView.textContainer
        if st.scrollHorizontal {
            tc.widthTracksTextView = false
            tc.lineBreakMode = .byClipping
            hScroll.isScrollEnabled = true
            hScroll.showsHorizontalScrollIndicator = true
            hScroll.alwaysBounceHorizontal = true
            updateScrollExtent()
        } else {
            tvWidthFixed.isActive = false
            tvWidthFill.isActive = true
            hScroll.isScrollEnabled = false
            hScroll.showsHorizontalScrollIndicator = false
            hScroll.setContentOffset(.zero, animated: false)
            tc.widthTracksTextView = true
            tc.lineBreakMode = .byCharWrapping
            applyWrapWidth()
        }
        textView.showsHorizontalScrollIndicator = false

        gutter.isHidden = !st.showLineNumbers
        gutter.font = Appearance.codeFont(max(Appearance.fontSize - 2, 2))
        gutter.textColor = t.mutedColor
        gutter.lineColor = t.borderColor
        gutter.backgroundColor = t.bg2Color
        refreshGutter()
    }

    /// Cập nhật bảng vị trí đầu dòng, bề rộng cột số dòng theo số chữ số của dòng cuối, rồi vẽ lại.
    func refreshGutter() {
        // Luôn dựng lại bảng đầu dòng (thanh trạng thái cũng dùng, kể cả khi ẩn số dòng).
        gutter.rebuildLineStarts()
        guard SettingsStore.shared.settings.showLineNumbers else {
            if gutterWidth.constant != 0 { gutterWidth.constant = 0 }
            return
        }
        let lines = gutter.lineStarts.count
        let digits = max(2, String(lines).count)
        let digitWidth = ("0" as NSString).size(withAttributes: [.font: gutter.font]).width
        let w = ceil(CGFloat(digits) * digitWidth) + 12
        if abs(gutterWidth.constant - w) > 0.5 { gutterWidth.constant = w }
        gutter.setNeedsDisplay()
    }

    // MARK: Highlighting
    func scheduleHighlight() {
        highlightWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.rehighlightNow() }
        highlightWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: w)
    }

    func rehighlightNow() {
        highlightWork?.cancel()
        // Đang gõ dở (Telex/VNI, bàn phím CJK…): chờ gõ xong rồi mới tô, tránh phá chữ đang soạn.
        guard textView.markedTextRange == nil else { scheduleHighlight(); return }
        let t = Appearance.theme
        let font = Appearance.codeFont()
        let lang: Language = textView.textStorage.length > 200_000 ? .plaintext : language
        let grammar = textView.textStorage.length > 80_000 ? nil : customGrammar
        SyntaxHighlighter.apply(to: textView.textStorage, language: lang, theme: t, font: font, grammar: grammar)
        spellIssues = []
        if lang == .markdown, SettingsStore.shared.settings.spellCheckMarkdown, textView.textStorage.length <= 100_000 {
            spellIssues = VietnameseSpell.apply(to: textView.textStorage)
        }
        textView.typingAttributes = [.font: font, .foregroundColor: t.fgColor]
        updateScrollExtent()
    }

    /// Cuộn ngang: textView rộng bằng dòng dài nhất (tối thiểu bằng khung nhìn) nằm trong `hScroll`.
    func updateScrollExtent() {
        guard SettingsStore.shared.settings.scrollHorizontal else { return }
        let tc = textView.textContainer
        let inset = textView.textContainerInset.left + textView.textContainerInset.right
        let viewport = hScroll.bounds.width
        guard viewport > 0 else { return }
        var total: CGFloat = 10_000
        if textView.textStorage.length <= 300_000 {
            textView.layoutManager.ensureLayout(for: tc)
            let used = textView.layoutManager.usedRect(for: tc).width
            total = max(used + tc.lineFragmentPadding * 2 + inset + 24, viewport)
        }
        if abs(tvWidthFixed.constant - total) > 0.5 { tvWidthFixed.constant = total }
        if !tvWidthFixed.isActive {
            tvWidthFill.isActive = false
            tvWidthFixed.isActive = true
        }
        let cw = total - inset + 120     // chừa chỗ để vài ký tự vừa gõ không bị cắt trước khi đo lại
        if abs(tc.size.width - cw) > 0.5 { tc.size = CGSize(width: cw, height: CGFloat.greatestFiniteMagnitude) }
    }

    /// Cuộn ngang để con trỏ gõ luôn nhìn thấy.
    func scrollCaretIntoView() {
        guard SettingsStore.shared.settings.scrollHorizontal,
              let r = textView.selectedTextRange else { return }
        let caret = textView.caretRect(for: r.end)
        guard caret.width.isFinite, caret.minX.isFinite else { return }
        hScroll.scrollRectToVisible(CGRect(x: caret.minX - 24, y: 0, width: 48, height: 1), animated: false)
    }

    // MARK: Language menu
    func rebuildLanguageMenu() {
        let langs = Language.allCases.map { lang in
            UIAction(title: lang.displayName, state: (lang == language && customGrammar == nil) ? .on : .off) { [weak self] _ in
                guard let self = self else { return }
                self.language = lang
                self.customGrammar = nil
                self.grammarChosenByUser = true
                self.rebuildLanguageMenu()
                self.rehighlightNow()
                self.updateStatus()
            }
        }
        var top: [UIMenuElement] = []
        if kind == .love {
            top.append(UIAction(title: "Xem log lần chạy gần nhất", image: UIImage(systemName: "text.alignleft")) { [weak self] _ in
                self?.logTapped()
            })
        }
        if SettingsStore.shared.settings.shellEnabled {
            top.append(UIAction(title: "Cửa sổ shell", image: UIImage(systemName: "terminal")) { [weak self] _ in
                self?.textView.resignFirstResponder()
                self?.presentShell()
            })
        }
        if currentPath != nil {
            top.append(UIAction(title: "Mở bằng hex editor", image: UIImage(systemName: "number.square")) { [weak self] _ in
                self?.openInHex()
            })
        }
        top.append(makeToolsMenu())
        top.append(UIAction(title: "Cài đặt", image: UIImage(systemName: "gearshape")) { [weak self] _ in
            self?.settingsTapped()
        })
        var langChildren: [UIMenuElement] = langs
        let imported = GrammarStore.shared.grammars.map { $0.grammar }
        if !imported.isEmpty {
            let acts = imported.map { g in
                UIAction(title: g.name, state: customGrammar === g ? .on : .off) { [weak self] _ in
                    guard let self = self else { return }
                    self.customGrammar = g
                    self.grammarChosenByUser = true
                    self.rebuildLanguageMenu()
                    self.rehighlightNow()
                    self.updateStatus()
                }
            }
            langChildren.append(UIMenu(title: "Đã nhập (TextMate)", options: .displayInline, children: acts))
        }
        top.append(UIMenu(title: "Ngôn ngữ tô màu: \(customGrammar?.name ?? language.displayName)",
                          image: UIImage(systemName: "chevron.left.forwardslash.chevron.right"),
                          children: langChildren))
        langItem.menu = UIMenu(children: top)
        updateNavItems()
    }

    // MARK: Title + status
    func updateTitle() {
        let t = Appearance.theme
        let name = currentPath ?? "Chưa chọn file"
        let text = NSMutableAttributedString(
            string: name + (isDirty ? " ●" : ""),
            attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .semibold),
                         .foregroundColor: t.fgColor])
        text.append(NSAttributedString(
            string: "\n" + project,
            attributes: [.font: UIFont.systemFont(ofSize: 11),
                         .foregroundColor: t.mutedColor]))
        titleLabel.attributedText = text
        titleLabel.sizeToFit()
        refreshTabs()
    }

    func updateStatus() {
        if let msg = flashText {
            statusLabel.text = msg
            statusLabel.textColor = Appearance.theme.accentColor
        } else if let doc = suggestDoc, suggestPopup != nil {
            statusLabel.text = doc
            statusLabel.textColor = Appearance.theme.mutedColor
        } else if let hint = signatureHintText() {
            statusLabel.attributedText = hint
        } else {
            statusLabel.text = statusSummary()
            statusLabel.textColor = Appearance.theme.mutedColor
        }
    }

    private func statusSummary() -> String {
        guard currentPath != nil else { return "Chọn hoặc tạo một file ở thanh bên" }
        if let v = viewer {
            switch v.kind {
            case .image: return "Ảnh · \(currentPath ?? "")"
            case .video: return "Video · \(currentPath ?? "")"
            case .audio: return "Âm thanh · \(currentPath ?? "")"
            case .hex:   return "Hex · \(currentPath ?? "")"
            }
        }
        let ns = (textView.text ?? "") as NSString
        let loc = min(textView.selectedRange.location, ns.length)
        // Dùng bảng đầu dòng đã cache thay vì quét lại cả file mỗi lần di con trỏ.
        let line = gutter.paragraphIndex(of: loc) + 1
        let lineStart = ns.lineRange(for: NSRange(location: loc, length: 0)).location
        let col = loc - lineStart + 1
        var summary = "\(customGrammar?.name ?? language.displayName) · Dòng \(line), Cột \(col) · \(ns.length) ký tự"
        if !spellIssues.isEmpty {
            summary += " · ⚠︎ \(spellIssues.count) lỗi chính tả"
            if let hit = spellIssues.first(where: { NSLocationInRange(loc, $0.range) || loc == $0.range.location + $0.range.length }) {
                let word = ns.substring(with: hit.range)
                summary = hit.suggestion.map { "⚠︎ \"\(word)\" → \"\($0)\"" } ?? "⚠︎ \"\(word)\" có thể sai chính tả"
            }
        }
        return summary
    }

    func flash(_ message: String) {
        flashWork?.cancel()
        flashText = message
        updateStatus()
        let w = DispatchWorkItem { [weak self] in
            self?.flashText = nil
            self?.updateStatus()
        }
        flashWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: w)
    }

    // MARK: Keyboard accessory bar (phím tắt cho code)
    private func makeAccessoryBar() -> UIView {
        let bar = UIInputView(frame: CGRect(x: 0, y: 0, width: 0, height: 44), inputViewStyle: .keyboard)
        bar.autoresizingMask = .flexibleWidth

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsHorizontalScrollIndicator = false
        bar.addSubview(scroll)

        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.spacing = 0
        scroll.addSubview(stack)

        let hide = makeKey(symbol: "keyboard.chevron.compact.down") { [weak self] in
            self?.textView.resignFirstResponder()
        }
        hide.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(hide)

        stack.addArrangedSubview(makeKey(symbol: "arrow.right.to.line") { [weak self] in self?.textView.insertText(indentUnit) })
        stack.addArrangedSubview(makeKey(symbol: "arrow.uturn.backward") { [weak self] in self?.textView.undoManager?.undo() })
        stack.addArrangedSubview(makeKey(symbol: "arrow.uturn.forward") { [weak self] in self?.textView.undoManager?.redo() })
        for (o, c) in [("(", ")"), ("{", "}"), ("[", "]"), ("\"", "\""), ("'", "'")] {
            stack.addArrangedSubview(makeKey(title: o + c) { [weak self] in self?.insertPair(o, c) })
        }
        for s in ["=", ".", ",", ":", ";", "-", "_", "#", "+", "*", "/", "<", ">", "|", "&", "~"] {
            stack.addArrangedSubview(makeKey(title: s) { [weak self] in self?.textView.insertText(s) })
        }

        NSLayoutConstraint.activate([
            hide.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            hide.topAnchor.constraint(equalTo: bar.topAnchor),
            hide.bottomAnchor.constraint(equalTo: bar.bottomAnchor),

            scroll.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            scroll.topAnchor.constraint(equalTo: bar.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bar.bottomAnchor),
            scroll.trailingAnchor.constraint(equalTo: hide.leadingAnchor),

            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])
        return bar
    }

    private func makeKey(title: String? = nil, symbol: String? = nil,
                         action: @escaping () -> Void) -> UIButton {
        var cfg = UIButton.Configuration.plain()
        if let symbol = symbol {
            cfg.image = UIImage(systemName: symbol)
        } else {
            cfg.title = title
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
                var a = attrs
                a.font = UIFont.monospacedSystemFont(ofSize: 18, weight: .medium)
                return a
            }
        }
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 11, bottom: 8, trailing: 11)
        cfg.baseForegroundColor = .label
        let b = UIButton(configuration: cfg, primaryAction: UIAction { _ in action() })
        b.widthAnchor.constraint(greaterThanOrEqualToConstant: 40).isActive = true
        return b
    }

    private func insertPair(_ open: String, _ close: String) {
        let sel = textView.selectedRange
        let ns = (textView.text ?? "") as NSString
        let selected = sel.location + sel.length <= ns.length ? ns.substring(with: sel) : ""
        textView.insertText(open + selected + close)
        let cursor = sel.location + (open as NSString).length + (selected as NSString).length
        textView.selectedRange = NSRange(location: cursor, length: 0)
    }
}

// MARK: - UITextViewDelegate
extension EditorViewController: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        guard canEdit else { return }
        if !isDirty { isDirty = true; updateTitle() }
        scheduleSave()
        scheduleHighlight()
        refreshGutter()
        updateStatus()
        updateScrollExtent()        // dòng vừa gõ dài hơn bề rộng cũ thì mở rộng ngay (không đợi tô màu)
        scheduleSymbolScan()
        updateSuggestions()
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        if suggestPopup != nil, !suggestTyping { hideSuggestions() }
        updateStatus()
        scrollCaretIntoView()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        gutter.setNeedsDisplay()
        if suggestPopup != nil { positionSuggestions() }
    }

    /// Enter → giữ nguyên thụt lề của dòng hiện tại, thụt thêm nếu dòng mở một khối.
    func textView(_ tv: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        guard text == "\n", range == tv.selectedRange, tv.markedTextRange == nil else { return true }
        let ns = (tv.text ?? "") as NSString
        guard range.location <= ns.length else { return true }
        let lineStart = ns.lineRange(for: NSRange(location: range.location, length: 0)).location
        let before = ns.substring(with: NSRange(location: lineStart, length: range.location - lineStart))
        var indent = String(before.prefix(while: { $0 == " " || $0 == "\t" }))
        if opensBlock(before.trimmingCharacters(in: .whitespaces)) { indent += indentUnit }
        tv.insertText("\n" + indent)
        return false
    }

    private func opensBlock(_ line: String) -> Bool {
        switch language {
        case .lua:
            if line.hasPrefix("--") { return false }
            for suffix in ["then", "do", "else", "repeat", "{", "("] where line.hasSuffix(suffix) { return true }
            return line.hasPrefix("function") || line.hasPrefix("local function")
                || line.contains("function(") || line.contains("function (")
        case .python:
            return line.hasSuffix(":")
        case .shell:
            return ["then", "do", "{", "("].contains { line.hasSuffix($0) }
        case .plaintext, .markdown:
            return false
        default:
            return line.hasSuffix("{") || line.hasSuffix("[") || line.hasSuffix("(")
        }
    }
}

// MARK: - Cột số dòng
/// Vẽ số dòng bên trái editor, đồng bộ với layoutManager của textView.
/// Với dòng bị xuống hàng, chỉ đánh số ở phần đầu của dòng.
final class LineNumberGutter: UIView {
    weak var textView: UITextView?
    var font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)
    var textColor = UIColor.gray
    var lineColor = UIColor.separator

    /// Vị trí (UTF-16) bắt đầu của từng đoạn/dòng. Luôn có ít nhất một phần tử (0).
    private(set) var lineStarts: [Int] = [0]

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentMode = .redraw
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Quét văn bản một lần mỗi khi nội dung đổi, thay vì quét lại ở mỗi lần vẽ.
    func rebuildLineStarts() {
        var starts = [0]
        var i = 0
        for ch in (textView?.text ?? "").utf16 {
            i += 1
            if ch == 10 { starts.append(i) }
        }
        lineStarts = starts
    }

    /// Chỉ số đoạn (bắt đầu từ 0) chứa ký tự ở vị trí `char`, tìm nhị phân.
    func paragraphIndex(of char: Int) -> Int {
        var lo = 0, hi = lineStarts.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if lineStarts[mid] <= char { lo = mid } else { hi = mid - 1 }
        }
        return lo
    }

    override func draw(_ rect: CGRect) {
        guard let tv = textView else { return }
        let lm = tv.layoutManager
        let text = tv.textStorage.string as NSString
        let offsetY = tv.contentOffset.y
        let topInset = tv.textContainerInset.top
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor]
        let width = bounds.width

        // đường kẻ phân cách bên phải
        lineColor.setFill()
        UIRectFill(CGRect(x: width - 0.5, y: 0, width: 0.5, height: bounds.height))

        func drawNumber(_ n: Int, in lineRect: CGRect) {
            let s = "\(n)" as NSString
            let size = s.size(withAttributes: attrs)
            let y = lineRect.minY + topInset - offsetY + (lineRect.height - size.height) / 2
            s.draw(at: CGPoint(x: width - 6 - size.width, y: y), withAttributes: attrs)
        }

        let visible = CGRect(x: 0, y: offsetY - topInset,
                             width: max(tv.textContainer.size.width, 1), height: bounds.height)
        let glyphs = lm.glyphRange(forBoundingRect: visible, in: tv.textContainer)
        if glyphs.length > 0 {
            let firstChar = lm.characterIndexForGlyph(at: glyphs.location)
            let idx = paragraphIndex(of: firstChar)
            let firstStartsParagraph = firstChar == 0 || text.character(at: firstChar - 1) == 10
            var next = idx + (firstStartsParagraph ? 1 : 2)
            lm.enumerateLineFragments(forGlyphRange: glyphs) { lineRect, _, _, lineGlyphs, _ in
                let chars = lm.characterRange(forGlyphRange: lineGlyphs, actualGlyphRange: nil)
                let startsParagraph = chars.location == 0 || text.character(at: chars.location - 1) == 10
                if startsParagraph {
                    drawNumber(next, in: lineRect)
                    next += 1
                }
            }
        }

        // Dòng cuối rỗng (văn bản trống hoặc kết thúc bằng xuống dòng)
        let extra = lm.extraLineFragmentRect
        if extra.height > 0 {
            drawNumber(lineStarts.count, in: extra)
        }
    }
}


// MARK: - Gợi ý code (cửa sổ nổi)
extension EditorViewController {
    /// Ngữ cảnh gợi ý tại con trỏ (tiền tố, receiver sau dấu chấm…); nil nếu không nên gợi ý.
    private func suggestContext() -> SuggestContext? {
        guard canEdit, SettingsStore.shared.settings.codeSuggest, mediaHost.isHidden,
              language != .plaintext, language != .markdown, textView.markedTextRange == nil,
              textView.selectedRange.length == 0 else { return nil }
        let ns = (textView.text ?? "") as NSString
        return CodeSuggester.context(text: ns, caret: textView.selectedRange.location, language: language)
    }

    /// Quét lại hàm/class/biến của file đang mở (nền, trễ 0,5 s sau lần gõ cuối).
    func scheduleSymbolScan(immediately: Bool = false) {
        symbolWork?.cancel()
        guard canEdit, language != .plaintext, language != .markdown else { fileSymbols = []; return }
        let text = textView.text ?? ""
        let lang = language
        let w = DispatchWorkItem { [weak self] in
            let syms = CodeSuggester.scanSymbols(text, language: lang)
            DispatchQueue.main.async {
                guard let self = self, self.language == lang else { return }
                self.fileSymbols = syms
                self.updateStatus()
            }
        }
        symbolWork = w
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + (immediately ? 0 : 0.5), execute: w)
        CodeSuggester.refreshProject(project, language: lang, excluding: currentPath)
    }

    func updateSuggestions() {
        suggestTyping = true
        defer { suggestTyping = false }
        guard let ctx = suggestContext() else { hideSuggestions(); return }
        let ns = (textView.text ?? "") as NSString
        let items = CodeSuggester.items(ctx: ctx, language: language, text: ns, caret: textView.selectedRange.location,
                                        symbols: fileSymbols, project: project)
        guard !items.isEmpty else { hideSuggestions(); return }
        let popup: SuggestPopupView
        if let p = suggestPopup { popup = p } else {
            popup = SuggestPopupView(frame: CGRect(origin: .zero, size: SuggestPopupView.savedSize))
            popup.onPick = { [weak self] it in self?.acceptSuggestion(it) }
            view.addSubview(popup)
            suggestPopup = popup
        }
        popup.applyTheme()
        popup.setItems(items)
        suggestDoc = items.first.map { $0.detail.isEmpty ? $0.text : $0.detail }
        positionSuggestions()
        updateStatus()
    }

    func hideSuggestions() {
        let had = suggestPopup != nil
        suggestPopup?.removeFromSuperview()
        suggestPopup = nil
        suggestDoc = nil
        if had { updateStatus() }
    }

    /// Đặt cửa sổ ngay dưới con trỏ (hoặc trên nếu hết chỗ), giữ trong màn hình.
    func positionSuggestions() {
        guard let popup = suggestPopup, let r = textView.selectedTextRange else { return }
        let caret = textView.convert(textView.caretRect(for: r.end), to: view)
        guard caret.minX.isFinite, caret.minY.isFinite else { return }
        let size = popup.bounds.size.width > 0 ? popup.bounds.size : SuggestPopupView.savedSize
        let area = view.bounds
        let bottomLimit = statusBar.frame.minY - 4
        var x = caret.minX
        x = min(max(x, 4), max(4, area.width - size.width - 4))
        var y = caret.maxY + 4
        if y + size.height > bottomLimit {
            let above = caret.minY - size.height - 4
            y = above >= view.safeAreaInsets.top ? above : max(view.safeAreaInsets.top, bottomLimit - size.height)
        }
        popup.frame = CGRect(x: x, y: y, width: size.width, height: size.height)
    }

    func acceptSuggestion(_ item: SuggestItem) {
        guard let ctx = suggestContext() else { hideSuggestions(); return }
        suggestTyping = true
        textView.selectedRange = ctx.range
        let ns = (textView.text ?? "") as NSString
        var s = item.insert ?? item.text
        var caretBack = 0
        if item.kind == .snippet {
            let lineStart = ns.lineRange(for: NSRange(location: ctx.range.location, length: 0)).location
            let before = ns.substring(with: NSRange(location: lineStart, length: ctx.range.location - lineStart))
            let indent = String(before.prefix(while: { $0 == " " || $0 == "\t" }))
            s = s.replacingOccurrences(of: "\t", with: indentUnit).replacingOccurrences(of: "\n", with: "\n" + indent)
            if let r = s.range(of: "$0") {
                caretBack = s[r.upperBound...].utf16.count
                s.removeSubrange(r)
            }
        } else if let a = item.args, item.insert == nil {
            let after = ctx.range.location + ctx.range.length
            let nextIsParen = after < ns.length && ns.character(at: after) == 40
            if !nextIsParen { s += "()"; caretBack = a.isEmpty ? 0 : 1 }
        }
        textView.insertText(s)
        if caretBack > 0 {
            let loc = textView.selectedRange.location - caretBack
            if loc >= 0 { textView.selectedRange = NSRange(location: loc, length: 0) }
        }
        suggestTyping = false
        hideSuggestions()
        updateStatus()
    }

    /// Chữ ký + tham số hiện tại khi con trỏ nằm trong ngoặc một lời gọi hàm đã biết.
    func signatureHintText() -> NSAttributedString? {
        guard canEdit, SettingsStore.shared.settings.codeSuggest, mediaHost.isHidden, textView.markedTextRange == nil,
              language != .plaintext, language != .markdown else { return nil }
        let ns = (textView.text ?? "") as NSString
        guard let h = CodeSuggester.signatureHint(text: ns, caret: textView.selectedRange.location, language: language,
                                                  symbols: fileSymbols, project: project) else { return nil }
        let t = Appearance.theme
        let mono = UIFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        let out = NSMutableAttributedString(string: h.text, attributes: [.font: mono, .foregroundColor: t.mutedColor])
        if let r = h.paramRange {
            out.addAttributes([.font: UIFont.monospacedSystemFont(ofSize: 11, weight: .bold), .foregroundColor: t.accentColor], range: r)
        }
        return out
    }
}


/// UIScrollView cho phép cử chỉ cuộn của nó chạy song song với UITextView lồng bên trong
/// (nếu không, vuốt ngang trong vùng chữ đôi khi bị textView "nuốt" nên cuộn ngang như bị vô hiệu).
final class SimulScrollView: UIScrollView, UIGestureRecognizerDelegate {
    // UIScrollView đã là delegate (không công khai) của cử chỉ cuộn của chính nó; khai báo lại phương thức này
    // (không dùng `override` vì UIScrollView không công bố nó) để đè lên khi chạy.
    @objc func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                                 shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === panGestureRecognizer, other is UIPanGestureRecognizer { return true }
        return other.view === self
    }
}
