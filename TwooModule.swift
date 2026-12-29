// TwooModule.swift — module trình biên dịch 2oLang rời (giống cách Clang++): tải libcatnip2o.dylib từ GitHub Release
// "twoo-module" (workflow "Build 2oLang module"), cất ở Application Support/Catnip/TwooModule, nạp bằng dlopen.
// Trình biên dịch KHÔNG còn nằm trong app: nó là libcatnip2o.dylib riêng. Ưu tiên module người dùng đã cài/tải
// (Application Support), không có thì dùng module đi kèm app (Catnip.app/Modules). Cả hai đều thiếu → C2o báo chưa có module.

import UIKit
import Darwin
import MachO

enum TwooModule {
    static let defaultURL = "https://github.com/jfsmp4pmxc-pixel/Catnip-Engine-Game-maker-for-IOS/releases/download/twoo-module/libcatnip2o.dylib"

    static var dir: URL { CatnipPaths.root.appendingPathComponent("TwooModule", isDirectory: true) }
    static var libraryURL: URL { dir.appendingPathComponent("libcatnip2o.dylib") }
    static var isInstalled: Bool { FileManager.default.fileExists(atPath: libraryURL.path) }

    static var moduleURL: URL? {
        let custom = SettingsStore.shared.settings.twooModuleURL.trimmingCharacters(in: .whitespacesAndNewlines)
        return URL(string: custom.isEmpty ? defaultURL : custom)
    }

    typealias CompileFn = @convention(c) (UnsafePointer<CChar>?, UnsafePointer<CChar>?, UnsafePointer<CChar>?) -> Int32
    typealias RunFn = @convention(c) (UnsafePointer<CChar>?) -> Int32
    typealias TermFn = @convention(c) (Int32, Int32, Int32) -> Void
    typealias VersionFn = @convention(c) () -> UnsafePointer<CChar>?

    struct Backend {
        let compile: CompileFn
        let run: RunFn
        let setTerminal: TermFn
        let version: String
        let isModule: Bool
        var stop: (() -> Void)? = nil
    }

    private static var handle: UnsafeMutableRawPointer?
    private static var loaded: Backend?
    /// Lý do không nạp được module (để báo người dùng); nil nếu đang dùng được hoặc chưa cài.
    private(set) static var loadError: String?
    private(set) static var loadedFromBundle = false

    /// Module đi kèm app (workflow build chép vào Catnip.app/Modules/).
    static var bundledURL: URL { Bundle.main.bundleURL.appendingPathComponent("Modules/libcatnip2o.dylib") }
    static var hasBundled: Bool { FileManager.default.fileExists(atPath: bundledURL.path) }

    private static func make(_ h: UnsafeMutableRawPointer, close: Bool) -> Backend? {
        guard let c = dlsym(h, "twoo_compile"), let r = dlsym(h, "twoo_run_image"),
              let t = dlsym(h, "twoo_set_terminal"), let v = dlsym(h, "twoo_module_version") else {
            if close { dlclose(h) }
            loadError = "module thiếu hàm (twoo_compile / twoo_run_image / twoo_set_terminal / twoo_module_version)"
            return nil
        }
        if close { handle = h }
        let ver = unsafeBitCast(v, to: VersionFn.self)().map { String(cString: $0) } ?? "?"
        return Backend(compile: unsafeBitCast(c, to: CompileFn.self), run: unsafeBitCast(r, to: RunFn.self),
                       setTerminal: unsafeBitCast(t, to: TermFn.self), version: ver, isModule: true,
                       stop: dlsym(h, "twoo_request_stop").map { unsafeBitCast($0, to: (@convention(c) () -> Void).self) })
    }

    private static func open(_ url: URL) -> Backend? {
        guard let h = dlopen(url.path, RTLD_NOW | RTLD_LOCAL) else {
            loadError = dlerror().map { String(cString: $0) } ?? "không rõ"
            return nil
        }
        return make(h, close: true)
    }

    /// Nguồn của module đang dùng (để hiện ở Cài đặt).
    private(set) static var source = ""

    /// Các chỗ TrollFools / công cụ tiêm khác hay đặt dylib: gốc bundle, Frameworks, Modules, PlugIns…
    private static func injectedCandidates() -> [URL] {
        let fm = FileManager.default
        let base = Bundle.main.bundleURL
        var out: [URL] = []
        for sub in ["", "Frameworks", "Modules", "PlugIns", "Libraries", "@executable_path", "Frameworks/@executable_path"] {
            let d = sub.isEmpty ? base : base.appendingPathComponent(sub, isDirectory: true)
            guard let items = try? fm.contentsOfDirectory(atPath: d.path) else { continue }
            for n in items {
                let low = n.lowercased()
                guard low.contains("catnip2o") || low.contains("twoo") || low.contains("2olang") else { continue }
                let u = d.appendingPathComponent(n)
                if low.hasSuffix(".dylib") { out.append(u) }
                else if low.hasSuffix(".framework") {
                    let stem = (n as NSString).deletingPathExtension
                    out.append(u.appendingPathComponent(stem))
                }
            }
        }
        return out
    }

    /// Module đã được nạp sẵn vào tiến trình (TrollFools thêm lệnh nạp vào file chạy) hoặc nằm ở chỗ khác.
    private static func injectedBackend() -> Backend? {
        // 1) Ký hiệu đã có sẵn trong tiến trình
        if let h = dlopen(nil, RTLD_NOW), dlsym(h, "twoo_compile") != nil, let b = make(h, close: false) {
            source = "đã nạp sẵn trong tiến trình"; return b
        }
        // 2) Ảnh dyld đã nạp có tên chứa catnip2o/twoo
        for i in 0..<_dyld_image_count() {
            guard let cn = _dyld_get_image_name(i) else { continue }
            let name = String(cString: cn)
            let low = name.lowercased()
            guard low.contains("catnip2o") || low.contains("twoo") else { continue }
            if let h = dlopen(name, RTLD_NOW | RTLD_NOLOAD), let b = make(h, close: false) { source = "tiêm (TrollFools)"; return b }
        }
        // 3) Tìm file trong bundle
        for u in injectedCandidates() {
            if let b = open(u) { source = "tiêm (\(u.lastPathComponent))"; return b }
        }
        return nil
    }

    /// Module đã cài (Application Support) nếu nạp được, không thì module đi kèm app, không thì module tiêm ngoài; nil nếu không có cái nào dùng được.
    static var backend: Backend? {
        if let b = loaded { return b }
        loadError = nil
        if isInstalled, let b = open(libraryURL) { loaded = b; loadedFromBundle = false; source = "đã cài thêm"; return b }
        if hasBundled, let b = open(bundledURL) { loaded = b; loadedFromBundle = true; source = "đi kèm app"; return b }
        if let b = injectedBackend() { loaded = b; loadedFromBundle = true; return b }
        return nil
    }

    static func unload() {
        if let h = handle { dlclose(h) }
        handle = nil; loaded = nil; loadError = nil
    }

    static func uninstall() {
        unload()
        try? FileManager.default.removeItem(at: dir)
    }

    static var statusText: String {
        if let b = backend { return "Module \(b.version) (\(source))" }
        if let e = loadError { return "Chưa có module dùng được (\(e))" }
        return "Chưa có module"
    }

    // MARK: Tải / cập nhật

    /// Tải dylib mới, đặt thay module cũ (chỉ khi tải đủ và có dạng Mach-O). Gọi lại trên main thread.
    static func update(completion: @escaping (Result<String, Error>) -> Void) {
        guard let url = moduleURL else {
            completion(.failure(ToolchainError("Địa chỉ module không hợp lệ (Cài đặt → C2o).")))
            return
        }
        var req = URLRequest(url: url)
        req.setValue("Catnip", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 120
        URLSession.shared.downloadTask(with: req) { tmp, resp, err in
            func done(_ r: Result<String, Error>) { DispatchQueue.main.async { completion(r) } }
            if let err = err { done(.failure(err)); return }
            guard let tmp = tmp else { done(.failure(ToolchainError("Tải thất bại."))); return }
            if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                done(.failure(ToolchainError("Không tải được module (HTTP \(http.statusCode)). Module chỉ có sau khi chạy workflow \"Build 2oLang module\".")))
                return
            }
            let fm = FileManager.default
            do {
                let head = try FileHandle(forReadingFrom: tmp).readData(ofLength: 4)
                // Mach-O 64-bit little endian (CF FA ED FE) hoặc fat (CA FE BA BE)
                let ok = head == Data([0xCF, 0xFA, 0xED, 0xFE]) || head == Data([0xCA, 0xFE, 0xBA, 0xBE])
                guard ok else { done(.failure(ToolchainError("File tải về không phải dylib."))); return }
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                unload()
                try? fm.removeItem(at: libraryURL)
                try fm.moveItem(at: tmp, to: libraryURL)
                if let b = backend, !loadedFromBundle { done(.success("Đã cập nhật module \(b.version).")) }
                else { done(.failure(ToolchainError("Đã tải nhưng không nạp được: \(loadError ?? "không rõ").\nDylib tải về cần chữ ký hợp lệ: tiêm libcatnip2o.dylib bằng TrollFools nếu cần. Đang dùng module đi kèm app (nếu có)."))) }
            } catch { done(.failure(error)) }
        }.resume()
    }

    // MARK: Giao diện

    /// Mục "C2o" ở Cài đặt: cập nhật module trình biên dịch, thư viện .2o, gỡ module.
    static func presentManager(from vc: UIViewController?) {
        guard let vc = vc else { return }
        let have = TwooLibraries.installed
        let msg = "Trình biên dịch: \(statusText).\n"
            + "Thư viện đi kèm module: CioStyle. " + (have.isEmpty ? "Chưa tải thư viện nào." : "Đã tải: " + have.joined(separator: ", ") + ".")
        let sheet = UIAlertController(title: "C2o (.2o)", message: msg, preferredStyle: .actionSheet)
        func busy(_ title: String, _ work: @escaping (@escaping (Result<String, Error>) -> Void) -> Void) {
            let wait = UIAlertController(title: title, message: nil, preferredStyle: .alert)
            vc.present(wait, animated: true)
            work { result in
                wait.dismiss(animated: true) {
                    let done: UIAlertController
                    switch result {
                    case .success(let s): done = UIAlertController(title: "Xong", message: s, preferredStyle: .alert)
                    case .failure(let e): done = UIAlertController(title: "Không thực hiện được", message: e.localizedDescription, preferredStyle: .alert)
                    }
                    done.addAction(UIAlertAction(title: "OK", style: .default))
                    vc.present(done, animated: true)
                }
            }
        }
        sheet.addAction(UIAlertAction(title: "Cập nhật trình biên dịch (module)", style: .default) { _ in
            busy("Đang tải module…") { update(completion: $0) }
        })
        sheet.addAction(UIAlertAction(title: "Cập nhật thư viện .2o", style: .default) { _ in
            busy("Đang tải thư viện…") { TwooLibraries.update(completion: $0) }
        })
        if isInstalled {
            sheet.addAction(UIAlertAction(title: "Gỡ module đã cài (dùng bản đi kèm app)", style: .destructive) { _ in uninstall() })
        }
        sheet.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        sheet.popoverPresentationController?.sourceView = vc.view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 1, height: 1)
        vc.present(sheet, animated: true)
    }
}
