// SheetModel.swift — dữ liệu của dự án "Bảng, biểu đồ": sổ tính (workbook) → trang tính (sheet) → ô, định dạng,
// định dạng có điều kiện, biểu đồ, hoàn tác, lưu file `sheet.cnsheet` (JSON). Chưa build/kiểm chứng.

import UIKit

extension Notification.Name {
    /// Dữ liệu bảng đổi (object = SheetDocument).
    static let sheetDocChanged = Notification.Name("catnip.sheet.docChanged")
}

// MARK: - Toạ độ ô

struct CellRef: Hashable {
    var r: Int   // hàng, bắt đầu từ 0
    var c: Int   // cột, bắt đầu từ 0
}

struct CellRange: Equatable {
    var r0: Int, c0: Int, r1: Int, c1: Int
    init(r0: Int, c0: Int, r1: Int, c1: Int) {
        self.r0 = min(r0, r1); self.c0 = min(c0, c1); self.r1 = max(r0, r1); self.c1 = max(c0, c1)
    }
    init(_ a: CellRef, _ b: CellRef) { self.init(r0: a.r, c0: a.c, r1: b.r, c1: b.c) }
    init(_ a: CellRef) { self.init(r0: a.r, c0: a.c, r1: a.r, c1: a.c) }
    var rows: Int { r1 - r0 + 1 }
    var cols: Int { c1 - c0 + 1 }
    var isSingle: Bool { r0 == r1 && c0 == c1 }
    func contains(_ r: Int, _ c: Int) -> Bool { r >= r0 && r <= r1 && c >= c0 && c <= c1 }
    var a1: String { isSingle ? SheetRef.name(r0, c0) : SheetRef.name(r0, c0) + ":" + SheetRef.name(r1, c1) }
}

enum SheetRef {
    static let maxRows = 5000
    static let maxCols = 200

    private static let letters: [String] = (0..<702).map { colNameSlow($0) }
    private static func colNameSlow(_ c: Int) -> String {
        var n = c + 1
        var s = ""
        while n > 0 {
            let m = (n - 1) % 26
            s = String(UnicodeScalar(UInt8(65 + m))) + s
            n = (n - 1) / 26
        }
        return s
    }
    static func colName(_ c: Int) -> String { c >= 0 && c < letters.count ? letters[c] : colNameSlow(max(0, c)) }
    static func name(_ r: Int, _ c: Int) -> String { colName(c) + String(r + 1) }

    static func colIndex(_ s: String) -> Int? {
        var n = 0
        if s.isEmpty || s.count > 3 { return nil }
        for ch in s.uppercased().unicodeScalars {
            guard ch.value >= 65 && ch.value <= 90 else { return nil }
            n = n * 26 + Int(ch.value - 64)
        }
        return n - 1
    }

    /// "A1", "$B$3" → (hàng, cột). Không hợp lệ → nil.
    static func parse(_ text: String) -> CellRef? {
        var letters = ""
        var digits = ""
        for ch in text {
            if ch == "$" { continue }
            if ch.isLetter && digits.isEmpty { letters.append(ch) }
            else if ch.isNumber { digits.append(ch) }
            else { return nil }
        }
        guard let c = colIndex(letters), let r = Int(digits), r >= 1 else { return nil }
        return CellRef(r: r - 1, c: c)
    }

    /// "A1:C5" hoặc "B2" → vùng.
    static func parseRange(_ text: String) -> CellRange? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        if parts.count == 1, let a = parse(parts[0]) { return CellRange(a) }
        if parts.count == 2, let a = parse(parts[0]), let b = parse(parts[1]) { return CellRange(a, b) }
        return nil
    }

    static func key(_ r: Int, _ c: Int) -> String { name(r, c) }
}

// MARK: - Màu hex

extension UIColor {
    convenience init?(sheetHex: String?) {
        guard var s = sheetHex?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return nil }
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    var sheetHex: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(round(r * 255)), Int(round(g * 255)), Int(round(b * 255)))
    }
}

extension KeyedDecodingContainer {
    func get<T: Decodable>(_ key: Key, _ def: T) -> T { (try? decodeIfPresent(T.self, forKey: key)) ?? def }
}

// MARK: - Định dạng ô

struct CellFormat: Codable, Equatable {
    var b: Bool?          // đậm
    var i: Bool?          // nghiêng
    var u: Bool?          // gạch chân
    var s: Bool?          // gạch ngang
    var al: Int?          // 1 trái, 2 giữa, 3 phải
    var va: Int?          // 1 trên, 2 giữa, 3 dưới
    var tc: String?       // màu chữ (#RRGGBB)
    var bg: String?       // màu nền
    var nf: String?       // kiểu số: general number fixed percent usd vnd eur date datetime time sci text
    var dec: Int?         // số chữ số thập phân
    var wrap: Bool?       // xuống dòng
    var bd: Int?          // viền: 1 tất cả, 2 dưới, 3 trên, 4 trái, 5 phải, 6 ngoài (chỉ áp theo ô)
    var fs: Double?       // cỡ chữ
    var isEmpty: Bool { self == CellFormat() }
}

struct SheetCell: Codable, Equatable {
    var v: String = ""
    var f: CellFormat?
}

// MARK: - Định dạng có điều kiện

struct CondRule: Codable, Equatable {
    var id: String = UUID().uuidString
    var range: String = "A1:A10"
    var op: String = "gt"        // gt lt ge le eq ne between contains empty notempty dup top bottom scale2 scale3 databar
    var v1: String = ""
    var v2: String = ""
    var bg: String? = "#FFC7CE"
    var tc: String? = "#9C0006"
    var bold: Bool = false
    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        id = c.get(.id, UUID().uuidString); range = c.get(.range, "A1"); op = c.get(.op, "gt")
        v1 = c.get(.v1, ""); v2 = c.get(.v2, ""); bg = c.get(.bg, nil as String?); tc = c.get(.tc, nil as String?); bold = c.get(.bold, false)
    }
    enum Keys: String, CodingKey { case id, range, op, v1, v2, bg, tc, bold }

    static let ops: [(String, String)] = [
        ("gt", "Lớn hơn"), ("ge", "Lớn hơn hoặc bằng"), ("lt", "Nhỏ hơn"), ("le", "Nhỏ hơn hoặc bằng"),
        ("eq", "Bằng"), ("ne", "Khác"), ("between", "Nằm giữa"), ("contains", "Chứa chữ"),
        ("empty", "Ô trống"), ("notempty", "Ô không trống"), ("dup", "Giá trị trùng"),
        ("top", "N giá trị lớn nhất"), ("bottom", "N giá trị nhỏ nhất"),
        ("scale2", "Thang màu 2 màu"), ("scale3", "Thang màu 3 màu"), ("databar", "Thanh dữ liệu"),
    ]
}

// MARK: - Biểu đồ

enum ChartKind: String, Codable, CaseIterable {
    case column, bar, line, area, pie, donut, scatter, bubble, radar, histogram, combo, waterfall, gauge

    var title: String {
        switch self {
        case .column: return "Cột"
        case .bar: return "Thanh ngang"
        case .line: return "Đường"
        case .area: return "Vùng"
        case .pie: return "Tròn"
        case .donut: return "Vành khuyên"
        case .scatter: return "Phân tán (XY)"
        case .bubble: return "Bong bóng"
        case .radar: return "Radar"
        case .histogram: return "Histogram"
        case .combo: return "Kết hợp cột + đường"
        case .waterfall: return "Thác nước"
        case .gauge: return "Đồng hồ đo"
        }
    }
    var symbol: String {
        switch self {
        case .column: return "chart.bar.fill"
        case .bar: return "chart.bar.xaxis"
        case .line: return "chart.xyaxis.line"
        case .area: return "chart.line.uptrend.xyaxis"
        case .pie: return "chart.pie.fill"
        case .donut: return "circle.circle"
        case .scatter: return "chart.dots.scatter"
        case .bubble: return "circle.grid.3x3.fill"
        case .radar: return "hexagon"
        case .histogram: return "chart.bar.doc.horizontal"
        case .combo: return "chart.bar.xaxis.ascending"
        case .waterfall: return "arrow.up.arrow.down"
        case .gauge: return "gauge"
        }
    }
}

struct ChartSpec: Codable, Equatable {
    var id: String = UUID().uuidString
    var kind: ChartKind = .column
    var title: String = ""
    var range: String = "A1:B5"
    var sheet: String = ""             // rỗng = trang chứa biểu đồ
    var rowsAsSeries: Bool = false     // mỗi HÀNG là một chuỗi (mặc định mỗi CỘT)
    var headerRow: Bool = true         // hàng đầu là tên chuỗi
    var labelCol: Bool = true          // cột đầu là nhãn trục X
    var x: Double = 20
    var y: Double = 20
    var w: Double = 320
    var h: Double = 220
    var legend: String = "bottom"      // none top bottom right
    var stacked: Bool = false
    var percent: Bool = false          // xếp chồng 100%
    var labels: Bool = false           // nhãn giá trị
    var grid: Bool = true
    var smooth: Bool = false
    var markers: Bool = true
    var trend: Bool = false            // đường xu hướng tuyến tính
    var xTitle: String = ""
    var yTitle: String = ""
    var ymin: Double?
    var ymax: Double?
    var logY: Bool = false
    var palette: Int = 0
    var bins: Int = 8                  // histogram
    var hole: Double = 0.55            // vành khuyên
    var bg: String?                    // màu nền biểu đồ
    var fontScale: Double = 1
    var gaugeMax: Double = 100         // đồng hồ đo
    var titleSize: Double = 15

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        id = c.get(.id, UUID().uuidString); kind = c.get(.kind, ChartKind.column); title = c.get(.title, "")
        range = c.get(.range, "A1:B5"); sheet = c.get(.sheet, ""); rowsAsSeries = c.get(.rowsAsSeries, false)
        headerRow = c.get(.headerRow, true); labelCol = c.get(.labelCol, true)
        x = c.get(.x, 20); y = c.get(.y, 20); w = c.get(.w, 320); h = c.get(.h, 220)
        legend = c.get(.legend, "bottom"); stacked = c.get(.stacked, false); percent = c.get(.percent, false)
        labels = c.get(.labels, false); grid = c.get(.grid, true); smooth = c.get(.smooth, false)
        markers = c.get(.markers, true); trend = c.get(.trend, false); xTitle = c.get(.xTitle, ""); yTitle = c.get(.yTitle, "")
        ymin = c.get(.ymin, nil as Double?); ymax = c.get(.ymax, nil as Double?); logY = c.get(.logY, false)
        palette = c.get(.palette, 0); bins = c.get(.bins, 8); hole = c.get(.hole, 0.55)
        bg = c.get(.bg, nil as String?); fontScale = c.get(.fontScale, 1); gaugeMax = c.get(.gaugeMax, 100)
        titleSize = c.get(.titleSize, 15)
    }
    enum Keys: String, CodingKey {
        case id, kind, title, range, sheet, rowsAsSeries, headerRow, labelCol, x, y, w, h, legend, stacked, percent
        case labels, grid, smooth, markers, trend, xTitle, yTitle, ymin, ymax, logY, palette, bins, hole, bg, fontScale, gaugeMax, titleSize
    }
}

// MARK: - Trang tính và sổ tính

struct SheetData: Codable, Equatable {
    var name: String = "Trang 1"
    var cells: [String: SheetCell] = [:]
    var colW: [String: Double] = [:]        // theo chỉ số cột
    var rowH: [String: Double] = [:]
    var hiddenRows: [Int] = []
    var hiddenCols: [Int] = []
    var merges: [String] = []               // "A1:B2"
    var charts: [ChartSpec] = []
    var cond: [CondRule] = []
    var freezeR: Int = 0
    var freezeC: Int = 0
    var showGrid: Bool = true
    var filterCol: Int = -1                 // cột đang lọc (-1 = không)
    var filterDesc: String = ""

    init() {}
    init(name: String) { self.name = name }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        name = c.get(.name, "Trang"); cells = c.get(.cells, [:]); colW = c.get(.colW, [:]); rowH = c.get(.rowH, [:])
        hiddenRows = c.get(.hiddenRows, []); hiddenCols = c.get(.hiddenCols, []); merges = c.get(.merges, [])
        charts = c.get(.charts, []); cond = c.get(.cond, []); freezeR = c.get(.freezeR, 0); freezeC = c.get(.freezeC, 0)
        showGrid = c.get(.showGrid, true); filterCol = c.get(.filterCol, -1); filterDesc = c.get(.filterDesc, "")
    }
    enum Keys: String, CodingKey {
        case name, cells, colW, rowH, hiddenRows, hiddenCols, merges, charts, cond, freezeR, freezeC, showGrid, filterCol, filterDesc
    }

    func cell(_ r: Int, _ c: Int) -> SheetCell? { cells[SheetRef.key(r, c)] }
    func raw(_ r: Int, _ c: Int) -> String { cells[SheetRef.key(r, c)]?.v ?? "" }
    func format(_ r: Int, _ c: Int) -> CellFormat { cells[SheetRef.key(r, c)]?.f ?? CellFormat() }

    mutating func setRaw(_ r: Int, _ c: Int, _ text: String) {
        let k = SheetRef.key(r, c)
        var cell = cells[k] ?? SheetCell()
        cell.v = text
        if text.isEmpty && (cell.f == nil || cell.f!.isEmpty) { cells[k] = nil } else { cells[k] = cell }
    }
    mutating func setFormat(_ r: Int, _ c: Int, _ f: CellFormat?) {
        let k = SheetRef.key(r, c)
        var cell = cells[k] ?? SheetCell()
        cell.f = (f == nil || f!.isEmpty) ? nil : f
        if cell.v.isEmpty && cell.f == nil { cells[k] = nil } else { cells[k] = cell }
    }
    mutating func edit(_ r: Int, _ c: Int, _ body: (inout CellFormat) -> Void) {
        var f = format(r, c)
        body(&f)
        setFormat(r, c, f)
    }

    func columnWidth(_ c: Int) -> CGFloat { hiddenCols.contains(c) ? 0 : CGFloat(colW[String(c)] ?? 92) }
    func rowHeight(_ r: Int) -> CGFloat { hiddenRows.contains(r) ? 0 : CGFloat(rowH[String(r)] ?? 30) }

    /// Hàng/cột cuối có dữ liệu (để lấy vùng "tất cả").
    var usedRange: CellRange? {
        var maxR = -1, maxC = -1
        for k in cells.keys {
            if let ref = SheetRef.parse(k) { maxR = max(maxR, ref.r); maxC = max(maxC, ref.c) }
        }
        return maxR < 0 ? nil : CellRange(r0: 0, c0: 0, r1: maxR, c1: maxC)
    }

    /// Vùng gộp chứa ô (r,c), nếu có.
    func merge(containing r: Int, _ c: Int) -> CellRange? {
        for m in merges {
            if let rg = SheetRef.parseRange(m), rg.contains(r, c) { return rg }
        }
        return nil
    }
}

struct Workbook: Codable, Equatable {
    var sheets: [SheetData] = [SheetData(name: "Trang 1")]
    var active: Int = 0

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        sheets = c.get(.sheets, [SheetData(name: "Trang 1")])
        if sheets.isEmpty { sheets = [SheetData(name: "Trang 1")] }
        active = min(max(c.get(.active, 0), 0), sheets.count - 1)
    }
    enum Keys: String, CodingKey { case sheets, active }

    func sheetIndex(named n: String) -> Int? {
        sheets.firstIndex { $0.name.caseInsensitiveCompare(n) == .orderedSame }
    }

    /// Bảng mẫu: doanh số theo tháng, công thức tổng/trung bình/tăng trưởng, định dạng và 2 biểu đồ.
    /// Mẫu cho dự án Bảng tính (không có biểu đồ).
    static func sampleTable() -> Workbook {
        var w = sample()
        for i in w.sheets.indices { w.sheets[i].charts = [] }
        return w
    }

    static func sample() -> Workbook {
        var s = SheetData(name: "Doanh số")
        let head = ["Tháng", "Hà Nội", "Đà Nẵng", "TP.HCM", "Tổng", "Tăng trưởng"]
        for (i, h) in head.enumerated() {
            s.setRaw(0, i, h)
            s.edit(0, i) { $0.b = true; $0.bg = "#1F6FEB"; $0.tc = "#FFFFFF"; $0.al = 2 }
        }
        let months = ["T1", "T2", "T3", "T4", "T5", "T6"]
        let hn = [120, 135, 150, 142, 168, 180]
        let dn = [80, 85, 92, 99, 105, 118]
        let hcm = [200, 215, 230, 260, 275, 310]
        for i in 0..<6 {
            let r = i + 1
            s.setRaw(r, 0, months[i])
            s.setRaw(r, 1, String(hn[i])); s.setRaw(r, 2, String(dn[i])); s.setRaw(r, 3, String(hcm[i]))
            s.setRaw(r, 4, "=SUM(B\(r + 1):D\(r + 1))")
            s.edit(r, 4) { $0.b = true; $0.nf = "number"; $0.dec = 0 }
            if i > 0 {
                s.setRaw(r, 5, "=E\(r + 1)/E\(r)-1")
                s.edit(r, 5) { $0.nf = "percent"; $0.dec = 1 }
            }
        }
        s.setRaw(7, 0, "Tổng"); s.edit(7, 0) { $0.b = true }
        for c in 1...4 {
            let col = SheetRef.colName(c)
            s.setRaw(7, c, "=SUM(\(col)2:\(col)7)")
            s.edit(7, c) { $0.b = true; $0.nf = "number"; $0.dec = 0; $0.bd = 3 }
        }
        s.setRaw(8, 0, "Trung bình");
        for c in 1...4 {
            let col = SheetRef.colName(c)
            s.setRaw(8, c, "=AVERAGE(\(col)2:\(col)7)")
            s.edit(8, c) { $0.nf = "number"; $0.dec = 1 }
        }
        s.setRaw(9, 0, "Cao nhất")
        for c in 1...4 {
            let col = SheetRef.colName(c)
            s.setRaw(9, c, "=MAX(\(col)2:\(col)7)")
        }
        s.colW["0"] = 100
        s.colW["4"] = 100
        s.colW["5"] = 110
        var rule = CondRule()
        rule.range = "E2:E7"; rule.op = "databar"; rule.bg = "#58A6FF"
        s.cond.append(rule)
        var rule2 = CondRule()
        rule2.range = "F3:F7"; rule2.op = "lt"; rule2.v1 = "0"
        s.cond.append(rule2)
        s.freezeR = 1

        var c1 = ChartSpec()
        c1.kind = .column; c1.title = "Doanh số theo tháng"; c1.range = "A1:D7"
        c1.x = 16; c1.y = 380; c1.w = 340; c1.h = 230; c1.labels = false
        var c2 = ChartSpec()
        c2.kind = .line; c2.title = "Tổng doanh số"; c2.range = "A1:A7,E1:E7"
        c2.x = 372; c2.y = 380; c2.w = 300; c2.h = 230; c2.trend = true; c2.legend = "none"
        s.charts = [c1, c2]

        var wb = Workbook()
        wb.sheets = [s]
        return wb
    }
}

// MARK: - Lưu file

enum SheetStore {
    static let fileName = "sheet.cnsheet"
    static func url(_ project: String) -> URL {
        ProjectStore.shared.projectURL(project).appendingPathComponent(fileName)
    }
    static func load(_ project: String) -> Workbook {
        if let data = try? Data(contentsOf: url(project)),
           let w = try? JSONDecoder().decode(Workbook.self, from: data) { return w }
        return Workbook.sample()
    }
    static func save(_ wb: Workbook, project: String) {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(wb) { try? data.write(to: url(project), options: .atomic) }
    }
}

// MARK: - Tài liệu đang soạn (hoàn tác, lưu trễ)

final class SheetDocument {
    let project: String
    private(set) var book: Workbook
    private var undoStack: [Workbook] = []
    private var redoStack: [Workbook] = []
    private var saveWork: DispatchWorkItem?
    private(set) var dirty = false
    /// Bộ tính; tạo lại mỗi lần dữ liệu đổi (lười).
    private var calcCache: SheetCalc?

    init(project: String) {
        self.project = project
        self.book = SheetStore.load(project)
        if !FileManager.default.fileExists(atPath: SheetStore.url(project).path) { SheetStore.save(book, project: project) }
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var activeIndex: Int { book.active }
    var sheet: SheetData { book.sheets[book.active] }

    var calc: SheetCalc {
        if let c = calcCache { return c }
        let c = SheetCalc(book: book)
        calcCache = c
        return c
    }

    func notify() { NotificationCenter.default.post(name: .sheetDocChanged, object: self) }

    /// Gọi trước một thay đổi để có điểm hoàn tác (mỗi thao tác một lần).
    func beginChange() {
        undoStack.append(book)
        if undoStack.count > 80 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    func mutate(_ body: (inout Workbook) -> Void) {
        body(&book)
        calcCache = nil
        dirty = true
        scheduleSave()
        notify()
    }

    func mutateSheet(_ body: (inout SheetData) -> Void) {
        mutate { wb in body(&wb.sheets[wb.active]) }
    }

    func setActive(_ i: Int) {
        guard i >= 0 && i < book.sheets.count && i != book.active else { return }
        book.active = i
        calcCache = nil
        dirty = true
        scheduleSave()
        notify()
    }

    func undo() {
        guard let prev = undoStack.popLast() else { return }
        redoStack.append(book)
        book = prev
        calcCache = nil
        dirty = true; scheduleSave(); notify()
    }
    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(book)
        book = next
        calcCache = nil
        dirty = true; scheduleSave(); notify()
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.flush() }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: w)
    }
    func flush() {
        saveWork?.cancel()
        guard dirty else { return }
        SheetStore.save(book, project: project)
        dirty = false
    }
}
