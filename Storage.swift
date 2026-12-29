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

import Foundation

// MARK: - Paths

enum CatnipPaths {
    static let fm = FileManager.default

    static var root: URL {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Catnip", isDirectory: true)
    }
    /// Dự án nằm trực tiếp trong Documents của app: Documents/<tên dự án>.
    static var projects: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    /// Nơi lưu dự án ở các phiên bản trước (chỉ dùng để chuyển dữ liệu sang Documents).
    static var legacyProjects: URL { root.appendingPathComponent("Projects", isDirectory: true) }
    static var settingsFile: URL { root.appendingPathComponent("settings.json") }
    /// Hình con trỏ chuột ảo do người dùng nhập (PNG); không có thì dùng assets/pointer.png hoặc mũi tên mặc định.
    static var pointerFile: URL { root.appendingPathComponent("pointer.png") }

    /// Tên thư mục trong Documents không phải dự án: Inbox (hệ thống) và iSH (hệ thống file của shell Linux).
    static let reservedProjectNames: Set<String> = ["Inbox", "iSH"]

    /// Tạo sẵn các thư mục cần thiết (cài đặt/font/theme ở Application Support, dự án ở Documents)
    /// rồi chuyển dự án cũ sang Documents một lần.
    static func prepare() {
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        try? fm.createDirectory(at: projects, withIntermediateDirectories: true)
        migrateLegacyProjects()
    }

    /// Chuyển Application Support/Catnip/Projects/* sang Documents. Chạy lại nhiều lần vẫn an toàn:
    /// trùng tên thì thêm số, không bao giờ ghi đè dự án đã có.
    private static func migrateLegacyProjects() {
        let old = legacyProjects
        guard let items = try? fm.contentsOfDirectory(at: old, includingPropertiesForKeys: [.isDirectoryKey],
                                                      options: [.skipsHiddenFiles]) else { return }
        for src in items {
            guard (try? src.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
            var name = src.lastPathComponent
            if reservedProjectNames.contains(name) { name += " (cũ)" }
            var dst = projects.appendingPathComponent(name, isDirectory: true)
            var n = 2
            while fm.fileExists(atPath: dst.path) {
                dst = projects.appendingPathComponent("\(name) \(n)", isDirectory: true)
                n += 1
            }
            try? fm.moveItem(at: src, to: dst)
        }
        // Chỉ xoá thư mục cũ khi đã trống, để không mất dữ liệu nếu có bước chuyển thất bại.
        if (try? fm.contentsOfDirectory(atPath: old.path))?.isEmpty == true {
            try? fm.removeItem(at: old)
        }
    }
}

// MARK: - Errors

enum StoreError: LocalizedError {
    case invalidName
    case alreadyExists
    case notFound
    case io(String)

    var errorDescription: String? {
        switch self {
        case .invalidName:   return "Tên không hợp lệ"
        case .alreadyExists: return "Đã tồn tại"
        case .notFound:      return "Không tìm thấy"
        case .io(let m):     return m
        }
    }
}

// MARK: - Settings

struct AppSettings: Codable {
    var themeName: String = "dark"
    var fontSize: Double = 14
    var lastProject: String?
    var lastFile: String?
    var expandedFolders: [String] = []
    var showLineNumbers: Bool = true
    var wrapLines: Bool = false      // (cũ, không còn dùng: editor luôn ngắt dòng mềm)
    var shellKind: String = "auto"     // "auto" (iSH nếu có, không thì Catnip Shell), "catnip", "ish", "custom"
    var customShell: String = ""       // lệnh shell tuỳ chỉnh chạy trong iSH, ví dụ /bin/zsh hoặc /bin/bash -l
    var scrollHorizontal: Bool = false // true = không ngắt dòng, cuộn ngang; false = ngắt dòng mềm
    var lockPortrait: Bool = false   // true = luôn giữ chiều dọc (cả màn hình lẫn bàn phím)
    var fontName: String?            // PostScript name của font editor; nil = font hệ thống
    var shellEnabled: Bool = false   // bật cửa sổ shell (thư mục gốc là Documents)
    var terminalFontSize: Double = 13   // cỡ chữ của shell (iSH và shell tích hợp)
    var markdownFontSize: Double = 16   // cỡ chữ của trình xem Markdown
    var markdownTheme: String = "auto"  // "auto" (theo giao diện app), "githubLight", "githubDark"
    var tabWidth: Int = 2               // số dấu cách của một mức thụt lề
    var useTabs: Bool = false           // true = thụt lề bằng ký tự Tab
    var suggestFontSize: Double = 14     // cỡ chữ cửa sổ gợi ý code
    var codeSuggest: Bool = true         // cửa sổ gợi ý code khi gõ
    var language: String = "vi"         // ngôn ngữ giao diện: "vi" | "en"
    var engineToolScale: Double = 0.8    // cỡ bộ công cụ nổi của Catnip Engine (0.5…1.3)
    var engineCursorSpeed: Double = 1.2  // tốc độ con trỏ chuột ảo (0.3…4)
    var engineCursorSize: Double = 32    // chiều cao con trỏ chuột ảo (pt, 16…96)
    var engineToolsRight: Bool = true    // bộ công cụ nổi nằm bên phải (bảng zoom/lưới sang bên đối diện)
    var engineVirtualCursor: Bool = true // điều khiển trình soạn Catnip Engine bằng con trỏ chuột ảo (tắt = cảm ứng thường)
    var showHiddenFiles: Bool = false   // hiện file/thư mục ẩn (tên bắt đầu bằng dấu chấm) trong cây file
    var spellCheckMarkdown: Bool = true // soát lỗi chính tả tiếng Việt trong file Markdown (tô đỏ)
    var clangSetupDone: Bool = false    // đã qua bước tải Clang++ ở setup (cài xong hoặc bỏ qua)
    var cppEngine: String = "clang"     // "clang" = Clang++ native JIT (mặc định), "gpp" = g++ trong iSH (dự phòng)
    var twooModuleURL: String = ""      // địa chỉ module 2oLang tuỳ chỉnh; rỗng = release twoo-module của repo
    var clangPackURL: String = ""       // địa chỉ gói Clang tuỳ chỉnh; rỗng = release clang-toolchain của repo
    var ishSetupDone: Bool = false      // đã qua màn hình cài môi trường Linux lần đầu (cài xong hoặc bỏ qua)

    init() {}

    /// Giải mã chịu lỗi: thiếu trường nào thì dùng mặc định, để thêm cài đặt mới sau này không làm mất cài đặt cũ.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        themeName       = try c.decodeIfPresent(String.self, forKey: .themeName) ?? "dark"
        fontSize        = min(max(try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? 14, 2), 32)
        lastProject     = try c.decodeIfPresent(String.self, forKey: .lastProject)
        lastFile        = try c.decodeIfPresent(String.self, forKey: .lastFile)
        expandedFolders = try c.decodeIfPresent([String].self, forKey: .expandedFolders) ?? []
        showLineNumbers = try c.decodeIfPresent(Bool.self, forKey: .showLineNumbers) ?? true
        wrapLines       = try c.decodeIfPresent(Bool.self, forKey: .wrapLines) ?? false
        shellKind       = try c.decodeIfPresent(String.self, forKey: .shellKind) ?? "auto"
        customShell     = try c.decodeIfPresent(String.self, forKey: .customShell) ?? ""
        scrollHorizontal = try c.decodeIfPresent(Bool.self, forKey: .scrollHorizontal) ?? false
        lockPortrait    = try c.decodeIfPresent(Bool.self, forKey: .lockPortrait) ?? false
        fontName        = try c.decodeIfPresent(String.self, forKey: .fontName)
        shellEnabled    = try c.decodeIfPresent(Bool.self, forKey: .shellEnabled) ?? false
        terminalFontSize = min(max(try c.decodeIfPresent(Double.self, forKey: .terminalFontSize) ?? 13, 8), 32)
        markdownFontSize = min(max(try c.decodeIfPresent(Double.self, forKey: .markdownFontSize) ?? 16, 10), 32)
        markdownTheme   = try c.decodeIfPresent(String.self, forKey: .markdownTheme) ?? "auto"
        tabWidth        = min(max(try c.decodeIfPresent(Int.self, forKey: .tabWidth) ?? 2, 1), 8)
        useTabs         = try c.decodeIfPresent(Bool.self, forKey: .useTabs) ?? false
        showHiddenFiles = try c.decodeIfPresent(Bool.self, forKey: .showHiddenFiles) ?? false
        suggestFontSize = min(max(try c.decodeIfPresent(Double.self, forKey: .suggestFontSize) ?? 14, 9), 28)
        codeSuggest = try c.decodeIfPresent(Bool.self, forKey: .codeSuggest) ?? true
        language = (try c.decodeIfPresent(String.self, forKey: .language)) == "en" ? "en" : "vi"
        engineToolScale = min(max(try c.decodeIfPresent(Double.self, forKey: .engineToolScale) ?? 0.8, 0.5), 1.3)
        engineCursorSpeed = min(max(try c.decodeIfPresent(Double.self, forKey: .engineCursorSpeed) ?? 1.2, 0.3), 4)
        engineVirtualCursor = try c.decodeIfPresent(Bool.self, forKey: .engineVirtualCursor) ?? true
        engineCursorSize = min(max(try c.decodeIfPresent(Double.self, forKey: .engineCursorSize) ?? 32, 16), 96)
        engineToolsRight = try c.decodeIfPresent(Bool.self, forKey: .engineToolsRight) ?? true
        spellCheckMarkdown = try c.decodeIfPresent(Bool.self, forKey: .spellCheckMarkdown) ?? true
        clangSetupDone  = try c.decodeIfPresent(Bool.self, forKey: .clangSetupDone) ?? false
        clangPackURL    = try c.decodeIfPresent(String.self, forKey: .clangPackURL) ?? ""
        twooModuleURL   = try c.decodeIfPresent(String.self, forKey: .twooModuleURL) ?? ""
        cppEngine       = try c.decodeIfPresent(String.self, forKey: .cppEngine) ?? "clang"
        ishSetupDone    = try c.decodeIfPresent(Bool.self, forKey: .ishSetupDone) ?? false
    }
}

final class SettingsStore {
    static let shared = SettingsStore()

    private(set) var settings = AppSettings()
    private var pendingSave: DispatchWorkItem?

    private init() {
        CatnipPaths.prepare()
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: CatnipPaths.settingsFile),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else { return }
        settings = decoded
    }

    /// Sửa cài đặt rồi tự lưu (gộp nhiều lần sửa liên tiếp thành một lần ghi).
    func update(_ change: (inout AppSettings) -> Void) {
        change(&settings)
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    func saveNow() {
        pendingSave?.cancel()
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(settings) else { return }
        try? data.write(to: CatnipPaths.settingsFile, options: .atomic)
    }
}

// MARK: - File entry (dùng cho cây thư mục)

struct FileEntry {
    let path: String        // đường dẫn tương đối trong dự án, vd "src/player.lua"
    let isFolder: Bool

    var name: String  { (path as NSString).lastPathComponent }
    var depth: Int    { path.split(separator: "/").count - 1 }
}

// MARK: - Project kind

enum ProjectKind: String, Codable, CaseIterable {
    case love, scratch, python, twoObj, catnip, ui, cpp, java, sheet, chart, word

    var displayName: String {
        switch self {
        case .love:    return "LÖVE"
        case .scratch: return "Scratch"
        case .python:  return "Python"
        case .twoObj:  return "C2o"
        case .catnip:  return "Catnip Engine"
        case .ui:      return "UI"
        case .cpp:     return "C++"
        case .java:    return "Java"
        case .sheet:   return "Bảng tính"
        case .chart:   return "Biểu đồ"
        case .word:    return "Văn bản (Word)"
        }
    }

    var summary: String {
        switch self {
        case .love:    return "Game 2D dùng LÖVE (Lua), chạy được ngay"
        case .scratch: return "Dự án bình thường, tự do tạo file"
        case .ui:      return "Giao diện SwiftUI, xem trước tương tác được"
        case .cpp:     return "C++ chạy bằng Clang++ trong app (CLI, console, SDL3)"
        case .java:    return "Soạn code Java (tô màu cú pháp) và học qua hướng dẫn; chưa có nút Chạy"
        case .sheet:   return "Bảng tính kiểu Excel: công thức, định dạng, lọc, sắp xếp, nhập/xuất CSV và xlsx"
        case .chart:   return "Biểu đồ từ dữ liệu: 13 loại, sửa chi tiết, xuất ảnh PNG/PDF"
        case .word:    return "Soạn thảo văn bản giàu định dạng: kiểu chữ, danh sách, ảnh, bảng, xuất docx/PDF/HTML"
        case .python:  return "Python chạy trong shell iSH (CLI); đồ hoạ native đang làm"
        case .twoObj:  return "C2o (Catnip 2oLang, .2o) biên dịch ra mã arm64 và chạy ngay trong app"
        case .catnip:  return "Game engine trực quan: cảnh, đối tượng, thuộc tính, tối ưu cho cảm ứng (đang phát triển)"
        }
    }

    var symbol: String {
        switch self {
        case .love:    return "gamecontroller.fill"
        case .scratch: return "doc.text"
        case .python:  return "chevron.left.forwardslash.chevron.right"
        case .twoObj:  return "cube"
        case .catnip:  return "pawprint.fill"
        case .ui:      return "rectangle.on.rectangle"
        case .cpp:     return "terminal"
        case .java:    return "cup.and.saucer.fill"
        case .sheet:   return "tablecells"
        case .chart:   return "chart.xyaxis.line"
        case .word:    return "doc.richtext"
        }
    }

    /// Chỉ LÖVE và dự án thường dùng được; các loại còn lại là "coming soon".
    var isAvailable: Bool { self == .love || self == .catnip || self == .scratch || self == .ui || self == .cpp || self == .python || self == .twoObj || self == .java || self == .sheet || self == .chart || self == .word }
    /// Chỉ dự án LÖVE mới có nút Chạy.
    var canRun: Bool { self == .love || self == .cpp || self == .python || self == .twoObj }
    /// Dự án UI có nút Preview (thay cho Chạy).
    var canPreview: Bool { self == .ui }
}

enum TwooTemplate {
    static let main = """
    // Dự án C2o (Catnip 2oLang) — bấm Chạy: biên dịch ra mã arm64 và chạy ngay trong app.
    global {
    }

    var {
        db string ten = "Peter";
        db int tuoi = 25;
    }

    entry {
        msg "Xin chào, " + ten + "!\\n", green;
        msg "Năm sau bạn " + (tuoi + 1) + " tuổi.\\n";
        exit;
    }
    """
}

enum JavaTemplate {
    static let main = """
    // Dự án Java — hiện mới là trình soạn thảo (chưa có nút Chạy).
    // Xem Hướng dẫn → "Java" để học từ cơ bản.
    public class Main {
        public static void main(String[] args) {
            String ten = "Catnip";
            System.out.println("Xin chào, " + ten + "!");
        }
    }
    """
}

enum CppTemplate {
    static let main = """
    // Dự án C++ — bấm Chạy để biên dịch bằng Clang++ ngay trong app.
    // Console tương tác: cout/cin hoạt động như terminal.
    #include <iostream>
    #include <string>

    int main() {
        std::string name;
        std::cout << "Tên bạn là gì? " << std::flush;
        std::getline(std::cin, name);
        std::cout << "Xin chào, " << name << "!\\n";
        return 0;
    }
    """
}

enum PythonTemplate {
    static let main = """
    # Dự án Python — bấm Chạy để chạy main.py trong shell.
    name = input("Tên bạn là gì? ")
    print(f"Xin chào, {name}!")
    """
}

private struct ProjectMeta: Codable { var kind: ProjectKind }

// MARK: - Project store

final class ProjectStore {
    static let shared = ProjectStore()
    private let fm = FileManager.default

    private init() { CatnipPaths.prepare() }

    // MARK: Validation

    /// Chỉ cho phép đường dẫn tương đối, không có ".." hay ký tự cấm, để không thoát khỏi sandbox dự án.
    static func isValidRelativePath(_ p: String, allowHidden: Bool = SettingsStore.shared.settings.showHiddenFiles) -> Bool {
        let parts = p.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard !p.isEmpty, !p.hasPrefix("/") else { return false }
        for part in parts {
            if part.isEmpty || part == "." || part == ".." { return false }
            if part.hasPrefix(".") && !allowHidden { return false }
            if part.contains("\\") || part.contains(":") { return false }
        }
        return true
    }

    static func isValidProjectName(_ n: String) -> Bool {
        !n.contains("/") && isValidRelativePath(n, allowHidden: false) && !CatnipPaths.reservedProjectNames.contains(n)
    }

    // MARK: Projects

    func projectURL(_ name: String) -> URL {
        CatnipPaths.projects.appendingPathComponent(name, isDirectory: true)
    }

    /// Có quét file ẩn (tên bắt đầu bằng dấu chấm) không, theo cài đặt "Hiện file/thư mục ẩn".
    private var hiddenOptions: FileManager.DirectoryEnumerationOptions {
        SettingsStore.shared.settings.showHiddenFiles ? [] : [.skipsHiddenFiles]
    }
    /// File/thư mục nội bộ không bao giờ hiện trong cây file (siêu dữ liệu của app, .git, rác của macOS).
    private static func isInternalName(_ n: String) -> Bool {
        n == ".catnip.json" || n == ".git" || n == ".DS_Store"
    }

    func listProjects() -> [String] {
        let items = (try? fm.contentsOfDirectory(at: CatnipPaths.projects,
                                                 includingPropertiesForKeys: [.isDirectoryKey],
                                                 options: [.skipsHiddenFiles])) ?? []
        return items
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .map { $0.lastPathComponent }
            .filter { !CatnipPaths.reservedProjectNames.contains($0) }
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    @discardableResult
    func createProject(_ name: String, kind: ProjectKind = .love) throws -> String {
        guard kind.isAvailable else { throw StoreError.io("\(kind.displayName) sắp ra mắt") }
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isValidProjectName(n) else { throw StoreError.invalidName }
        let url = projectURL(n)
        guard !fm.fileExists(atPath: url.path) else { throw StoreError.alreadyExists }
        do {
            try fm.createDirectory(at: url, withIntermediateDirectories: true)
            try writeMeta(kind, into: url)
            switch kind {
            case .love:
                try writeTemplate(into: url, title: n)
            case .scratch:
                try "# \(n)\n".write(to: url.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
            case .ui:
                try UIPreviewTemplate.contentView.write(to: url.appendingPathComponent("ContentView.swift"), atomically: true, encoding: .utf8)
            case .cpp:
                try CppTemplate.main.write(to: url.appendingPathComponent("main.cpp"), atomically: true, encoding: .utf8)
            case .python:
                try PythonTemplate.main.write(to: url.appendingPathComponent("main.py"), atomically: true, encoding: .utf8)
            case .twoObj:
                try TwooTemplate.main.write(to: url.appendingPathComponent("main.2o"), atomically: true, encoding: .utf8)
            case .java:
                try JavaTemplate.main.write(to: url.appendingPathComponent("Main.java"), atomically: true, encoding: .utf8)
            case .catnip:
                EngineSceneStore.save(EngineScene.makeDefault(), project: n)
            case .sheet:
                SheetStore.save(Workbook.sampleTable(), project: n)
            case .chart:
                SheetStore.save(Workbook.sample(), project: n)
            case .word:
                WordStore.saveNew(project: n)
            }
        } catch {
            throw StoreError.io(error.localizedDescription)
        }
        return n
    }

    func renameProject(_ old: String, to new: String) throws {
        let n = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isValidProjectName(n) else { throw StoreError.invalidName }
        let dst = projectURL(n)
        guard !fm.fileExists(atPath: dst.path) else { throw StoreError.alreadyExists }
        do { try fm.moveItem(at: projectURL(old), to: dst) }
        catch { throw StoreError.io(error.localizedDescription) }
        GitHubLinks.rename(old, to: n)
    }

    func deleteProject(_ name: String) throws {
        do { try fm.removeItem(at: projectURL(name)) }
        catch { throw StoreError.io(error.localizedDescription) }
        GitHubLinks.remove(name)
    }

    /// Loại dự án, đọc từ .catnip.json (file ẩn). Dự án cũ chưa có file này thì đoán theo main.lua.
    func kind(of project: String) -> ProjectKind {
        let dir = projectURL(project)
        if let data = try? Data(contentsOf: dir.appendingPathComponent(".catnip.json")),
           let meta = try? JSONDecoder().decode(ProjectMeta.self, from: data) {
            return meta.kind
        }
        return fm.fileExists(atPath: dir.appendingPathComponent("main.lua").path) ? .love : .scratch
    }

    private func writeMeta(_ kind: ProjectKind, into dir: URL) throws {
        let data = try JSONEncoder().encode(ProjectMeta(kind: kind))
        try data.write(to: dir.appendingPathComponent(".catnip.json"), options: .atomic)
    }

    /// Mẫu dự án LÖVE tối thiểu để chạy được ngay.
    private func writeTemplate(into url: URL, title: String) throws {
        let conf = """
        -- conf.lua : cấu hình LÖVE
        function love.conf(t)
          t.title = "\(title.replacingOccurrences(of: "\"", with: ""))"
          t.window.width = 960
          t.window.height = 540
        end
        """
        let main = """
        -- main.lua : điểm vào của game
        local x, y = 100, 100

        function love.load()
          love.graphics.setBackgroundColor(0.1, 0.1, 0.15)
        end

        function love.update(dt)
          if love.keyboard.isDown("right") then x = x + 200 * dt end
          if love.keyboard.isDown("left")  then x = x - 200 * dt end
          if love.keyboard.isDown("down")  then y = y + 200 * dt end
          if love.keyboard.isDown("up")    then y = y - 200 * dt end
        end

        function love.draw()
          love.graphics.setColor(1, 0.8, 0.2)
          love.graphics.circle("fill", x, y, 24)
          love.graphics.setColor(1, 1, 1)
          love.graphics.print("Hello Catnip!", 10, 10)
        end
        """
        try conf.write(to: url.appendingPathComponent("conf.lua"), atomically: true, encoding: .utf8)
        try main.write(to: url.appendingPathComponent("main.lua"), atomically: true, encoding: .utf8)
    }

    // MARK: Files

    private func fileURL(_ project: String, _ path: String) throws -> URL {
        guard Self.isValidRelativePath(path) else { throw StoreError.invalidName }
        return projectURL(project).appendingPathComponent(path)
    }

    func tree(project: String, expanded: Set<String>) -> [FileEntry] {
        var out: [FileEntry] = []
        func walk(_ rel: String) {
            let dir = rel.isEmpty ? projectURL(project) : projectURL(project).appendingPathComponent(rel)
            let items = (try? fm.contentsOfDirectory(at: dir,
                                                     includingPropertiesForKeys: [.isDirectoryKey],
                                                     options: hiddenOptions)) ?? []
            var folders: [String] = [], files: [String] = []
            for u in items {
                if Self.isInternalName(u.lastPathComponent) { continue }
                let isDir = (try? u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                if isDir { folders.append(u.lastPathComponent) } else { files.append(u.lastPathComponent) }
            }
            let cmp: (String, String) -> Bool = { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            for f in folders.sorted(by: cmp) {
                let p = rel.isEmpty ? f : rel + "/" + f
                out.append(FileEntry(path: p, isFolder: true))
                if expanded.contains(p) { walk(p) }
            }
            for f in files.sorted(by: cmp) {
                let p = rel.isEmpty ? f : rel + "/" + f
                out.append(FileEntry(path: p, isFolder: false))
            }
        }
        walk("")
        return out
    }

    /// Mọi file (không tính thư mục) trong dự án, kể cả trong thư mục đang thu gọn.
    func allFiles(project: String) -> [String] {
        let base = projectURL(project)
        guard let en = fm.enumerator(at: base,
                                     includingPropertiesForKeys: [.isDirectoryKey],
                                     options: hiddenOptions) else { return [] }
        var out: [String] = []
        let basePath = base.standardizedFileURL.path + "/"
        for case let url as URL in en {
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            if Self.isInternalName(url.lastPathComponent) { if isDir { en.skipDescendants() }; continue }
            if isDir { continue }
            let full = url.standardizedFileURL.path
            if full.hasPrefix(basePath) { out.append(String(full.dropFirst(basePath.count))) }
        }
        return out.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// Sao chép một file từ bên ngoài (ảnh, âm thanh, font...) vào dự án.
    /// Trùng tên thì thêm số (vd "hit 2.wav"). Trả về đường dẫn tương đối của file mới.
    func importFile(project: String, from source: URL, toFolder folder: String?) throws -> String {
        var name = source.lastPathComponent
        for bad in ["/", ":", "\\"] { name = name.replacingOccurrences(of: bad, with: "_") }
        while name.hasPrefix(".") { name.removeFirst() }
        guard !name.isEmpty else { throw StoreError.invalidName }

        let rel = folder ?? ""
        if !rel.isEmpty, !Self.isValidRelativePath(rel) { throw StoreError.invalidName }
        let dir = rel.isEmpty ? projectURL(project) : projectURL(project).appendingPathComponent(rel)

        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var candidate = name
        var n = 2
        while fm.fileExists(atPath: dir.appendingPathComponent(candidate).path) {
            candidate = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"
            n += 1
        }
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: dir.appendingPathComponent(candidate))
        } catch {
            throw StoreError.io(error.localizedDescription)
        }
        return rel.isEmpty ? candidate : rel + "/" + candidate
    }

    private static let binaryExtensions: Set<String> = [
        "png","jpg","jpeg","gif","bmp","tga","webp","ico","icns","dds","hdr",
        "wav","mp3","ogg","oga","flac","m4a","aac","mod","xm","it","s3m",
        "ttf","otf","ttc","woff","woff2","fnt",
        "love","zip","gz","7z","rar","pdf","mp4","mov","avi","bin","dat","so","a","dylib",
        "heic","heif","tif","tiff","m4v","3gp","3g2","mkv","webm","wmv","caf","aif","aiff","opus","wma","amr","oga","o","exe","dll","class","jar","wasm"
    ]

    /// Có nên mở file này như văn bản không (loại trừ file nhị phân và file quá lớn).
    func isTextFile(project: String, path: String) -> Bool {
        let ext = (path as NSString).pathExtension.lowercased()
        if Self.binaryExtensions.contains(ext) { return false }
        guard let url = try? fileURL(project, path),
              let size = (try? fm.attributesOfItem(atPath: url.path))?[.size] as? NSNumber else { return false }
        return size.intValue <= 2_000_000
    }

    func read(project: String, path: String) -> String? {
        guard let url = try? fileURL(project, path) else { return nil }
        if let text = try? String(contentsOf: url, encoding: .utf8) { return text }
        // File do công cụ khác ghi (ứng dụng Tệp, shell) có thể không phải UTF-8: thử tự nhận dạng bảng mã.
        var used = String.Encoding.utf8
        return try? String(contentsOf: url, usedEncoding: &used)
    }

    // MARK: Phát hiện thay đổi từ bên ngoài (ứng dụng Tệp, shell iSH…)

    func projectExists(_ project: String) -> Bool {
        var isDir: ObjCBool = false
        return fm.fileExists(atPath: projectURL(project).path, isDirectory: &isDir) && isDir.boolValue
    }

    func fileExists(project: String, path: String) -> Bool {
        guard let url = try? fileURL(project, path) else { return false }
        var isDir: ObjCBool = false
        return fm.fileExists(atPath: url.path, isDirectory: &isDir) && !isDir.boolValue
    }

    func modificationDate(project: String, path: String) -> Date? {
        guard let url = try? fileURL(project, path) else { return nil }
        return (try? fm.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    /// Chữ ký nhanh của cả dự án (đường dẫn + kích thước + ngày sửa của mọi mục, kể cả thư mục).
    /// Khác nhau giữa hai lần gọi nghĩa là có gì đó đã đổi.
    func signature(project: String) -> Int {
        let base = projectURL(project)
        guard let en = fm.enumerator(at: base,
                                     includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey, .isDirectoryKey],
                                     options: hiddenOptions) else { return 0 }
        var hasher = Hasher()
        var count = 0
        for case let url as URL in en {
            count += 1
            if count > 10_000 { break }
            hasher.combine(url.path)
            let v = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isDirectoryKey])
            hasher.combine(v?.fileSize ?? -1)
            hasher.combine(v?.contentModificationDate?.timeIntervalSince1970 ?? 0)
            hasher.combine(v?.isDirectory ?? false)
        }
        hasher.combine(count)
        return hasher.finalize()
    }

    func write(project: String, path: String, content: String) throws {
        let url = try fileURL(project, path)
        do {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try content.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            throw StoreError.io(error.localizedDescription)
        }
    }

    func createFile(project: String, path: String) throws {
        let url = try fileURL(project, path)
        guard !fm.fileExists(atPath: url.path) else { throw StoreError.alreadyExists }
        try write(project: project, path: path, content: "")
    }

    func createFolder(project: String, path: String) throws {
        let url = try fileURL(project, path)
        guard !fm.fileExists(atPath: url.path) else { throw StoreError.alreadyExists }
        do { try fm.createDirectory(at: url, withIntermediateDirectories: true) }
        catch { throw StoreError.io(error.localizedDescription) }
    }

    func rename(project: String, from: String, to: String) throws {
        let src = try fileURL(project, from)
        let dst = try fileURL(project, to)
        guard fm.fileExists(atPath: src.path) else { throw StoreError.notFound }
        guard !fm.fileExists(atPath: dst.path) else { throw StoreError.alreadyExists }
        do {
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.moveItem(at: src, to: dst)
        } catch { throw StoreError.io(error.localizedDescription) }
    }

    func delete(project: String, path: String) throws {
        let url = try fileURL(project, path)
        do { try fm.removeItem(at: url) }
        catch { throw StoreError.io(error.localizedDescription) }
    }

    /// Sao chép hoặc di chuyển một file/thư mục sang `folder` (nil = gốc) của `toProject`.
    /// Trùng tên thì thêm " copy"/số. Trả về đường dẫn tương đối mới.
    /// Di chuyển trong cùng một vị trí thì không làm gì và trả về đường dẫn cũ.
    @discardableResult
    func transfer(fromProject: String, path: String, toProject: String, folder: String?, move: Bool) throws -> String {
        let src = try fileURL(fromProject, path)
        guard fm.fileExists(atPath: src.path) else { throw StoreError.notFound }
        let rel = folder ?? ""
        if !rel.isEmpty, !Self.isValidRelativePath(rel) { throw StoreError.invalidName }
        let dir = rel.isEmpty ? projectURL(toProject) : projectURL(toProject).appendingPathComponent(rel)

        // Không cho dán thư mục vào chính nó hoặc vào thư mục con của nó.
        let srcStd = src.standardizedFileURL.path
        let dirStd = dir.standardizedFileURL.path
        if dirStd == srcStd || dirStd.hasPrefix(srcStd + "/") { throw StoreError.io("Không thể dán thư mục vào chính nó") }

        let name = (path as NSString).lastPathComponent
        let sameSpot = dir.appendingPathComponent(name).standardizedFileURL.path == srcStd
        if move && sameSpot { return path }

        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        func make(_ suffix: String) -> String { ext.isEmpty ? name + suffix : "\(base)\(suffix).\(ext)" }
        var candidate = name
        if fm.fileExists(atPath: dir.appendingPathComponent(candidate).path) {
            candidate = make(" copy")
            var n = 2
            while fm.fileExists(atPath: dir.appendingPathComponent(candidate).path) {
                candidate = make(" copy \(n)"); n += 1
            }
        }
        let dst = dir.appendingPathComponent(candidate)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            if move && fromProject == toProject {
                try fm.moveItem(at: src, to: dst)
            } else {
                try fm.copyItem(at: src, to: dst)
                if move { try fm.removeItem(at: src) }
            }
        } catch { throw StoreError.io(error.localizedDescription) }
        return rel.isEmpty ? candidate : rel + "/" + candidate
    }
}
