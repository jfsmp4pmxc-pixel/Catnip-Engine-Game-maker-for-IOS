// SheetIO.swift — nhập/xuất của dự án "Bảng, biểu đồ": CSV/TSV, Markdown, HTML, JSON, PDF, Excel (.xlsx: tự viết/đọc file zip).
// Chưa build/kiểm chứng.

import UIKit
import Compression
import UniformTypeIdentifiers

// MARK: - CSV

enum SheetCSV {
    static func parse(_ text: String, delimiter: Character) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var chars = Array(text)
        if chars.first == "\u{FEFF}" { chars.removeFirst() }
        var i = 0
        var started = false
        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" { field.append("\""); i += 1 } else { inQuotes = false }
                } else { field.append(ch) }
            } else if ch == "\"" && field.isEmpty {
                inQuotes = true; started = true
            } else if ch == delimiter {
                row.append(field); field = ""; started = true
            } else if ch == "\n" || ch == "\r" || ch == "\r\n" {
                if ch == "\r" && i + 1 < chars.count && chars[i + 1] == "\n" { i += 1 }
                row.append(field); field = ""
                rows.append(row); row = []; started = false
            } else { field.append(ch); started = true }
            i += 1
        }
        if started || !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows
    }

    static func escape(_ s: String, _ delimiter: Character) -> String {
        if s.contains(delimiter) || s.contains("\"") || s.contains("\n") || s.contains("\r") {
            return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return s
    }

    static func format(_ rows: [[String]], delimiter: Character) -> String {
        rows.map { $0.map { escape($0, delimiter) }.joined(separator: String(delimiter)) }.joined(separator: "\n") + "\n"
    }

    static func detectDelimiter(_ text: String) -> Character {
        let first = text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: true).first.map(String.init) ?? ""
        let cands: [Character] = [",", ";", "\t", "|"]
        var best: Character = ","
        var bestN = 0
        for ch in cands {
            let n = first.reduce(0) { $0 + ($1 == ch ? 1 : 0) }
            if n > bestN { bestN = n; best = ch }
        }
        return best
    }
}

// MARK: - Zip tối giản

enum MiniZip {
    private static let crcTable: [UInt32] = (0..<256).map { n -> UInt32 in
        var c = UInt32(n)
        for _ in 0..<8 { c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1) }
        return c
    }
    static func crc32(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xFFFFFFFF
        for b in data { c = crcTable[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
        return c ^ 0xFFFFFFFF
    }

    private static func le16(_ v: Int) -> [UInt8] { [UInt8(v & 255), UInt8((v >> 8) & 255)] }
    private static func le32(_ v: UInt32) -> [UInt8] { [UInt8(v & 255), UInt8((v >> 8) & 255), UInt8((v >> 16) & 255), UInt8((v >> 24) & 255)] }

    /// Ghi zip không nén (method 0).
    static func write(_ files: [(String, Data)]) -> Data {
        var out = Data()
        var central = Data()
        for (name, data) in files {
            let nameBytes = Array(name.utf8)
            let crc = crc32(data)
            let offset = out.count
            var local: [UInt8] = [0x50, 0x4B, 0x03, 0x04]
            local += le16(20); local += le16(0x0800); local += le16(0); local += le16(0); local += le16(0x21)
            local += le32(crc); local += le32(UInt32(data.count)); local += le32(UInt32(data.count))
            local += le16(nameBytes.count); local += le16(0)
            out.append(contentsOf: local); out.append(contentsOf: nameBytes); out.append(data)
            var cd: [UInt8] = [0x50, 0x4B, 0x01, 0x02]
            cd += le16(20); cd += le16(20); cd += le16(0x0800); cd += le16(0); cd += le16(0); cd += le16(0x21)
            cd += le32(crc); cd += le32(UInt32(data.count)); cd += le32(UInt32(data.count))
            cd += le16(nameBytes.count); cd += le16(0); cd += le16(0); cd += le16(0); cd += le16(0)
            cd += le32(0); cd += le32(UInt32(offset))
            central.append(contentsOf: cd); central.append(contentsOf: nameBytes)
        }
        let cdOffset = out.count
        out.append(central)
        var end: [UInt8] = [0x50, 0x4B, 0x05, 0x06]
        end += le16(0); end += le16(0); end += le16(files.count); end += le16(files.count)
        end += le32(UInt32(central.count)); end += le32(UInt32(cdOffset)); end += le16(0)
        out.append(contentsOf: end)
        return out
    }

    private static func u16(_ d: [UInt8], _ o: Int) -> Int { Int(d[o]) | (Int(d[o + 1]) << 8) }
    private static func u32(_ d: [UInt8], _ o: Int) -> Int { Int(d[o]) | (Int(d[o + 1]) << 8) | (Int(d[o + 2]) << 16) | (Int(d[o + 3]) << 24) }

    /// Đọc zip → từ điển tên → dữ liệu (hỗ trợ stored và deflate).
    static func read(_ data: Data) -> [String: Data]? {
        let b = [UInt8](data)
        guard b.count > 22 else { return nil }
        var eocd = -1
        var i = b.count - 22
        while i >= max(0, b.count - 70000) {
            if b[i] == 0x50 && b[i + 1] == 0x4B && b[i + 2] == 0x05 && b[i + 3] == 0x06 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { return nil }
        let count = u16(b, eocd + 10)
        var p = u32(b, eocd + 16)
        var out: [String: Data] = [:]
        for _ in 0..<count {
            guard p + 46 <= b.count, b[p] == 0x50, b[p + 1] == 0x4B, b[p + 2] == 0x01, b[p + 3] == 0x02 else { break }
            let method = u16(b, p + 10)
            let csize = u32(b, p + 20), usize = u32(b, p + 24)
            let nlen = u16(b, p + 28), elen = u16(b, p + 30), clen = u16(b, p + 32)
            let lho = u32(b, p + 42)
            let name = String(decoding: b[(p + 46)..<(p + 46 + nlen)], as: UTF8.self)
            p += 46 + nlen + elen + clen
            guard lho + 30 <= b.count else { continue }
            let ln = u16(b, lho + 26), le = u16(b, lho + 28)
            let start = lho + 30 + ln + le
            guard start + csize <= b.count else { continue }
            let comp = Array(b[start..<(start + csize)])
            if method == 0 { out[name] = Data(comp) }
            else if method == 8 {
                var dst = [UInt8](repeating: 0, count: max(usize, 1))
                let n = comp.withUnsafeBufferPointer { src in
                    dst.withUnsafeMutableBufferPointer { d in
                        compression_decode_buffer(d.baseAddress!, d.count, src.baseAddress!, src.count, nil, COMPRESSION_ZLIB)
                    }
                }
                if n > 0 || usize == 0 { out[name] = Data(dst.prefix(n)) }
            }
        }
        return out
    }
}

// MARK: - XLSX

enum SheetXLSX {
    private static func esc(_ s: String) -> String {
        var o = ""
        for ch in s.unicodeScalars {
            switch ch {
            case "&": o += "&amp;"
            case "<": o += "&lt;"
            case ">": o += "&gt;"
            case "\"": o += "&quot;"
            default:
                if ch.value < 32 && ch != "\n" && ch != "\t" { continue }
                o.unicodeScalars.append(ch)
            }
        }
        return o
    }

    private static func numFmtCode(_ f: CellFormat) -> String? {
        let d = f.dec
        func zeros(_ k: Int) -> String { k > 0 ? "." + String(repeating: "0", count: k) : "" }
        switch f.nf ?? "general" {
        case "number": return "#,##0" + zeros(d ?? 2)
        case "fixed": return "0" + zeros(d ?? 2)
        case "percent": return "0" + zeros(d ?? 0) + "%"
        case "usd": return "\"$\"#,##0" + zeros(d ?? 2)
        case "eur": return "\"€\"#,##0" + zeros(d ?? 2)
        case "vnd": return "#,##0" + zeros(d ?? 0) + " \"₫\""
        case "date": return "dd/mm/yyyy"
        case "datetime": return "dd/mm/yyyy hh:mm"
        case "time": return "hh:mm:ss"
        case "sci": return "0" + zeros(d ?? 2) + "E+00"
        case "text": return "@"
        default: return d != nil ? "0" + zeros(d!) : nil
        }
    }

    static func write(_ wb: Workbook) -> Data {
        // bảng kiểu
        var fonts: [String] = ["<font><sz val=\"11\"/><name val=\"Calibri\"/></font>"]
        var fills: [String] = ["<fill><patternFill patternType=\"none\"/></fill>", "<fill><patternFill patternType=\"gray125\"/></fill>"]
        var numFmts: [String: Int] = [:]
        var xfs: [String] = ["<xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\"/>"]
        var xfIndex: [String: Int] = [:]
        func argb(_ hex: String?) -> String? {
            guard let h = hex?.replacingOccurrences(of: "#", with: ""), h.count == 6 else { return nil }
            return "FF" + h.uppercased()
        }
        func styleID(_ f: CellFormat) -> Int {
            if f.isEmpty { return 0 }
            let key = "\(f.b ?? false)|\(f.i ?? false)|\(f.u ?? false)|\(f.s ?? false)|\(f.tc ?? "")|\(f.bg ?? "")|\(f.nf ?? "")|\(f.dec ?? -1)|\(f.al ?? 0)|\(f.va ?? 0)|\(f.wrap ?? false)|\(f.fs ?? 0)|\(f.bd ?? 0)"
            if let i = xfIndex[key] { return i }
            var font = "<font>"
            if f.b == true { font += "<b/>" }
            if f.i == true { font += "<i/>" }
            if f.u == true { font += "<u/>" }
            if f.s == true { font += "<strike/>" }
            font += "<sz val=\"\(f.fs ?? 11)\"/>"
            if let c = argb(f.tc) { font += "<color rgb=\"\(c)\"/>" }
            font += "<name val=\"Calibri\"/></font>"
            var fontId = fonts.firstIndex(of: font) ?? -1
            if fontId < 0 { fonts.append(font); fontId = fonts.count - 1 }
            var fillId = 0
            if let c = argb(f.bg) {
                let fill = "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"\(c)\"/><bgColor indexed=\"64\"/></patternFill></fill>"
                fillId = fills.firstIndex(of: fill) ?? -1
                if fillId < 0 { fills.append(fill); fillId = fills.count - 1 }
            }
            var nid = 0
            if let code = numFmtCode(f) {
                if let n = numFmts[code] { nid = n } else { nid = 164 + numFmts.count; numFmts[code] = nid }
            }
            var xf = "<xf numFmtId=\"\(nid)\" fontId=\"\(fontId)\" fillId=\"\(fillId)\" borderId=\"\((f.bd ?? 0) > 0 ? 1 : 0)\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\""
            if f.al != nil || f.va != nil || f.wrap == true {
                let h = f.al == 1 ? "left" : (f.al == 2 ? "center" : (f.al == 3 ? "right" : ""))
                let v = f.va == 1 ? "top" : (f.va == 2 ? "center" : (f.va == 3 ? "bottom" : ""))
                xf += " applyAlignment=\"1\"><alignment" + (h.isEmpty ? "" : " horizontal=\"\(h)\"") + (v.isEmpty ? "" : " vertical=\"\(v)\"") + (f.wrap == true ? " wrapText=\"1\"" : "") + "/></xf>"
            } else { xf += "/>" }
            xfs.append(xf)
            xfIndex[key] = xfs.count - 1
            return xfs.count - 1
        }

        var sheetXML: [String] = []
        for sh in wb.sheets {
            var x = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\">"
            if sh.freezeR > 0 || sh.freezeC > 0 {
                x += "<sheetViews><sheetView workbookViewId=\"0\"" + (sh.showGrid ? "" : " showGridLines=\"0\"") + "><pane"
                if sh.freezeC > 0 { x += " xSplit=\"\(sh.freezeC)\"" }
                if sh.freezeR > 0 { x += " ySplit=\"\(sh.freezeR)\"" }
                x += " topLeftCell=\"\(SheetRef.name(sh.freezeR, sh.freezeC))\" activePane=\"bottomRight\" state=\"frozen\"/></sheetView></sheetViews>"
            } else if !sh.showGrid {
                x += "<sheetViews><sheetView showGridLines=\"0\" workbookViewId=\"0\"/></sheetViews>"
            }
            if !sh.colW.isEmpty {
                x += "<cols>"
                for (k, w) in sh.colW.sorted(by: { (Int($0.key) ?? 0) < (Int($1.key) ?? 0) }) {
                    guard let c = Int(k) else { continue }
                    x += "<col min=\"\(c + 1)\" max=\"\(c + 1)\" width=\"\(String(format: "%.2f", w / 7.0))\" customWidth=\"1\"/>"
                }
                x += "</cols>"
            }
            x += "<sheetData>"
            var byRow: [Int: [(Int, SheetCell)]] = [:]
            for (k, cell) in sh.cells { if let r = SheetRef.parse(k) { byRow[r.r, default: []].append((r.c, cell)) } }
            for r in byRow.keys.sorted() {
                var rowAttr = ""
                if let h = sh.rowH[String(r)] { rowAttr = " ht=\"\(String(format: "%.1f", h * 0.75))\" customHeight=\"1\"" }
                if sh.hiddenRows.contains(r) { rowAttr += " hidden=\"1\"" }
                x += "<row r=\"\(r + 1)\"\(rowAttr)>"
                for (c, cell) in byRow[r]!.sorted(by: { $0.0 < $1.0 }) {
                    let ref = SheetRef.name(r, c)
                    let s = styleID(cell.f ?? CellFormat())
                    let sAttr = s > 0 ? " s=\"\(s)\"" : ""
                    let raw = cell.v
                    if raw.isEmpty { x += "<c r=\"\(ref)\"\(sAttr)/>"; continue }
                    if raw.hasPrefix("=") && raw.count > 1 {
                        x += "<c r=\"\(ref)\"\(sAttr)><f>\(esc(String(raw.dropFirst())))</f></c>"
                        continue
                    }
                    switch SheetCalc.literal(raw) {
                    case .num(let d) where !raw.hasPrefix("'") && (SheetCalc.parseNumber(raw.trimmingCharacters(in: .whitespaces)) != nil || raw.hasSuffix("%")):
                        x += "<c r=\"\(ref)\"\(sAttr)><v>\(SheetFormat.general(d))</v></c>"
                    case .bool(let b):
                        x += "<c r=\"\(ref)\"\(sAttr) t=\"b\"><v>\(b ? 1 : 0)</v></c>"
                    default:
                        let t = raw.hasPrefix("'") ? String(raw.dropFirst()) : raw
                        x += "<c r=\"\(ref)\"\(sAttr) t=\"inlineStr\"><is><t xml:space=\"preserve\">\(esc(t))</t></is></c>"
                    }
                }
                x += "</row>"
            }
            x += "</sheetData>"
            if !sh.merges.isEmpty {
                x += "<mergeCells count=\"\(sh.merges.count)\">" + sh.merges.map { "<mergeCell ref=\"\($0)\"/>" }.joined() + "</mergeCells>"
            }
            x += "</worksheet>"
            sheetXML.append(x)
        }

        var styles = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<styleSheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\">"
        if !numFmts.isEmpty {
            styles += "<numFmts count=\"\(numFmts.count)\">" + numFmts.sorted { $0.value < $1.value }.map { "<numFmt numFmtId=\"\($0.value)\" formatCode=\"\(esc($0.key))\"/>" }.joined() + "</numFmts>"
        }
        styles += "<fonts count=\"\(fonts.count)\">" + fonts.joined() + "</fonts>"
        styles += "<fills count=\"\(fills.count)\">" + fills.joined() + "</fills>"
        styles += "<borders count=\"2\"><border><left/><right/><top/><bottom/><diagonal/></border><border><left style=\"thin\"><color auto=\"1\"/></left><right style=\"thin\"><color auto=\"1\"/></right><top style=\"thin\"><color auto=\"1\"/></top><bottom style=\"thin\"><color auto=\"1\"/></bottom><diagonal/></border></borders>"
        styles += "<cellStyleXfs count=\"1\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\"/></cellStyleXfs>"
        styles += "<cellXfs count=\"\(xfs.count)\">" + xfs.joined() + "</cellXfs></styleSheet>"

        var files: [(String, Data)] = []
        func add(_ n: String, _ s: String) { files.append((n, Data(s.utf8))) }
        var ct = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/><Override PartName=\"/xl/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml\"/>"
        for i in 0..<wb.sheets.count { ct += "<Override PartName=\"/xl/worksheets/sheet\(i + 1).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>" }
        ct += "</Types>"
        add("[Content_Types].xml", ct)
        add("_rels/.rels", "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>")
        var wbx = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets>"
        var rels = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"
        for (i, sh) in wb.sheets.enumerated() {
            wbx += "<sheet name=\"\(esc(sh.name))\" sheetId=\"\(i + 1)\" r:id=\"rId\(i + 1)\"/>"
            rels += "<Relationship Id=\"rId\(i + 1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet\(i + 1).xml\"/>"
        }
        wbx += "</sheets><calcPr fullCalcOnLoad=\"1\"/></workbook>"
        rels += "<Relationship Id=\"rId\(wb.sheets.count + 1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/></Relationships>"
        add("xl/workbook.xml", wbx)
        add("xl/_rels/workbook.xml.rels", rels)
        add("xl/styles.xml", styles)
        for (i, x) in sheetXML.enumerated() { add("xl/worksheets/sheet\(i + 1).xml", x) }
        return MiniZip.write(files)
    }

    // MARK: đọc

    private final class SheetParser: NSObject, XMLParserDelegate {
        var shared: [String]
        var cells: [(String, String, String)] = []   // ref, type, value hoặc =công thức
        var merges: [String] = []
        var widths: [Int: Double] = [:]
        private var ref = "", type = "", value = "", formula = ""
        private var text = ""
        private var inV = false, inT = false, inF = false, inIs = false
        init(shared: [String]) { self.shared = shared }

        func parser(_ p: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
            switch name {
            case "c": ref = a["r"] ?? ""; type = a["t"] ?? ""; value = ""; formula = ""
            case "v": inV = true; text = ""
            case "f": inF = true; text = ""
            case "is": inIs = true; value = ""
            case "t": if inIs { inT = true; text = "" }
            case "mergeCell": if let r = a["ref"] { merges.append(r) }
            case "col":
                if let mn = Int(a["min"] ?? ""), let mx = Int(a["max"] ?? ""), let w = Double(a["width"] ?? ""), mx - mn < 200 {
                    for c in mn...mx { widths[c - 1] = w * 7 }
                }
            default: break
            }
        }
        func parser(_ p: XMLParser, foundCharacters s: String) { if inV || inF || inT { text += s } }
        func parser(_ p: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            switch name {
            case "v": inV = false; value = text
            case "f": inF = false; formula = text
            case "t": if inT { inT = false; value += text }
            case "is": inIs = false; type = "inlineStr"
            case "c":
                if !formula.isEmpty { cells.append((ref, "f", "=" + formula)) }
                else if type == "s", let i = Int(value), i < shared.count { cells.append((ref, "s", shared[i])) }
                else if type == "b" { cells.append((ref, "b", value == "1" ? "TRUE" : "FALSE")) }
                else if !value.isEmpty { cells.append((ref, type, value)) }
            default: break
            }
        }
    }

    private final class SharedParser: NSObject, XMLParserDelegate {
        var items: [String] = []
        private var cur = ""
        private var inT = false
        func parser(_ p: XMLParser, didStartElement n: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
            if n == "si" { cur = "" }
            if n == "t" { inT = true }
        }
        func parser(_ p: XMLParser, foundCharacters s: String) { if inT { cur += s } }
        func parser(_ p: XMLParser, didEndElement n: String, namespaceURI: String?, qualifiedName: String?) {
            if n == "t" { inT = false }
            if n == "si" { items.append(cur) }
        }
    }

    private final class SimpleAttrs: NSObject, XMLParserDelegate {
        var found: [[String: String]] = []
        let tag: String
        init(tag: String) { self.tag = tag }
        func parser(_ p: XMLParser, didStartElement n: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
            if n == tag { found.append(a) }
        }
    }

    static func read(_ data: Data) -> [SheetData]? {
        guard let files = MiniZip.read(data), let wbData = files["xl/workbook.xml"] else { return nil }
        // tên sheet + rId
        let wbp = SimpleAttrs(tag: "sheet")
        let px = XMLParser(data: wbData); px.delegate = wbp; px.parse()
        let relp = SimpleAttrs(tag: "Relationship")
        if let rd = files["xl/_rels/workbook.xml.rels"] { let q = XMLParser(data: rd); q.delegate = relp; q.parse() }
        var target: [String: String] = [:]
        for a in relp.found { if let id = a["Id"], let t = a["Target"] { target[id] = t } }
        var shared: [String] = []
        if let sd = files["xl/sharedStrings.xml"] {
            let sp = SharedParser(); let q = XMLParser(data: sd); q.delegate = sp; q.parse(); shared = sp.items
        }
        var out: [SheetData] = []
        for a in wbp.found {
            let name = a["name"] ?? "Trang"
            guard let rid = a["r:id"] ?? a["id"], var t = target[rid] else { continue }
            if t.hasPrefix("/") { t.removeFirst() } else { t = "xl/" + t }
            guard let sx = files[t] ?? files[t.replacingOccurrences(of: "xl//", with: "xl/")] else { continue }
            let parser = SheetParser(shared: shared)
            let q = XMLParser(data: sx); q.delegate = parser; q.parse()
            var sh = SheetData(name: name)
            for (ref, type, v) in parser.cells {
                guard let r = SheetRef.parse(ref) else { continue }
                var raw = v
                if type == "s" || type == "inlineStr" || type == "str" {
                    // chữ trông như số/công thức thì thêm dấu ' để giữ nguyên
                    if v.hasPrefix("=") || SheetCalc.parseNumber(v) != nil || v.hasPrefix("'") { raw = "'" + v }
                }
                sh.setRaw(r.r, r.c, raw)
            }
            sh.merges = parser.merges
            for (c, w) in parser.widths where c < SheetRef.maxCols { sh.colW[String(c)] = max(20, w) }
            out.append(sh)
        }
        return out.isEmpty ? nil : out
    }
}

// MARK: - Nhập / xuất trên màn hình

enum SheetExportKind { case csv, tsv, markdown, html, json, xlsx, pdf }

extension SheetViewController: UIDocumentPickerDelegate {
    func importFile() {
        if isEditingCell { commitEdit(move: false) }
        var types: [UTType] = [.commaSeparatedText, .tabSeparatedText, .plainText, .text, .json]
        if let x = UTType(filenameExtension: "xlsx") { types.append(x) }
        if let t = UTType(filenameExtension: "tsv") { types.append(t) }
        let p = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        p.delegate = self
        present(p, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first, let data = try? Data(contentsOf: url) else { present(simpleAlert("Không đọc được file"), animated: true); return }
        let base = url.deletingPathExtension().lastPathComponent
        var sheets: [SheetData] = []
        if url.pathExtension.lowercased() == "xlsx" {
            guard let s = SheetXLSX.read(data) else { present(simpleAlert("Không đọc được file Excel", "File có thể bị hỏng hoặc dùng định dạng chưa hỗ trợ."), animated: true); return }
            sheets = s
        } else {
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { present(simpleAlert("Không đọc được chữ trong file"), animated: true); return }
            if url.pathExtension.lowercased() == "json", let s = SheetViewController.sheetFromJSON(data, name: base) { sheets = [s] }
            else {
                let delim: Character = url.pathExtension.lowercased() == "tsv" ? "\t" : SheetCSV.detectDelimiter(text)
                var sh = SheetData(name: base)
                for (r, row) in SheetCSV.parse(text, delimiter: delim).enumerated() where r < SheetRef.maxRows {
                    for (c, v) in row.enumerated() where c < SheetRef.maxCols && !v.isEmpty {
                        // chữ giống công thức/số nhưng người dùng không muốn tính: giữ nguyên (CSV thường là giá trị)
                        sh.setRaw(r, c, v.hasPrefix("=") ? "'" + v : v)
                    }
                }
                sheets = [sh]
            }
        }
        var imported = sheets
        for i in imported.indices {
            var name = imported[i].name
            var n = 2
            while doc.book.sheetIndex(named: name) != nil || imported[..<i].contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) { name = imported[i].name + " \(n)"; n += 1 }
            imported[i].name = name
        }
        doc.beginChange()
        doc.mutate { wb in wb.sheets += imported; wb.active = wb.sheets.count - imported.count }
        present(simpleAlert("Đã nhập \(imported.count) trang", imported.map { $0.name }.joined(separator: ", ")), animated: true)
    }

    private static func sheetFromJSON(_ data: Data, name: String) -> SheetData? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) else { return nil }
        var sh = SheetData(name: name)
        func str(_ v: Any) -> String {
            if let n = v as? NSNumber { return CFGetTypeID(n) == CFBooleanGetTypeID() ? (n.boolValue ? "TRUE" : "FALSE") : SheetFormat.general(n.doubleValue) }
            if let s = v as? String { return s.hasPrefix("=") ? "'" + s : s }
            if v is NSNull { return "" }
            return String(describing: v)
        }
        if let arr = obj as? [[String: Any]], !arr.isEmpty {
            var keys: [String] = []
            for o in arr { for k in o.keys.sorted() where !keys.contains(k) { keys.append(k) } }
            for (c, k) in keys.enumerated() { sh.setRaw(0, c, k); sh.edit(0, c) { $0.b = true } }
            for (r, o) in arr.enumerated() { for (c, k) in keys.enumerated() { if let v = o[k] { sh.setRaw(r + 1, c, str(v)) } } }
            return sh
        }
        if let arr = obj as? [[Any]] {
            for (r, row) in arr.enumerated() { for (c, v) in row.enumerated() { sh.setRaw(r, c, str(v)) } }
            return sh
        }
        return nil
    }

    // MARK: xuất

    func export(_ kind: SheetExportKind) {
        if isEditingCell { commitEdit(move: false) }
        let calc = doc.calc, si = doc.activeIndex
        let sh = doc.sheet
        let base = (sh.name.isEmpty ? project : project + "-" + sh.name).replacingOccurrences(of: "/", with: "-")
        if kind == .xlsx { shareData(SheetXLSX.write(doc.book), name: project + ".xlsx"); return }
        guard let u = sh.usedRange else { present(simpleAlert("Trang trống"), animated: true); return }
        func rows(visibleOnly: Bool = true) -> [[String]] {
            var out: [[String]] = []
            for r in 0...u.r1 {
                if visibleOnly && sh.hiddenRows.contains(r) { continue }
                var row: [String] = []
                for c in 0...u.c1 { row.append(calc.display(si, r, c)) }
                out.append(row)
            }
            return out
        }
        switch kind {
        case .csv: shareData(Data(("\u{FEFF}" + SheetCSV.format(rows(), delimiter: ",")).utf8), name: base + ".csv")
        case .tsv: shareData(Data(SheetCSV.format(rows(), delimiter: "\t").utf8), name: base + ".tsv")
        case .markdown:
            let rs = rows()
            guard let head = rs.first else { return }
            func cell(_ s: String) -> String { s.replacingOccurrences(of: "|", with: "\\|").replacingOccurrences(of: "\n", with: " ") }
            var md = "| " + head.map(cell).joined(separator: " | ") + " |\n| " + head.map { _ in "---" }.joined(separator: " | ") + " |\n"
            for r in rs.dropFirst() { md += "| " + r.map(cell).joined(separator: " | ") + " |\n" }
            shareData(Data(md.utf8), name: base + ".md")
        case .html: shareData(Data(htmlTable(u).utf8), name: base + ".html")
        case .json:
            let rs = rows()
            var out: Any = rs
            if rs.count > 1 {
                let keys = rs[0].enumerated().map { $0.element.isEmpty ? "col\($0.offset + 1)" : $0.element }
                out = rs.dropFirst().map { row -> [String: Any] in
                    var o: [String: Any] = [:]
                    for (i, k) in keys.enumerated() where i < row.count {
                        let v = row[i]
                        if let d = SheetCalc.parseNumber(v) { o[k] = d } else { o[k] = v }
                    }
                    return o
                }
            }
            if let d = try? JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]) { shareData(d, name: base + ".json") }
        case .xlsx: shareData(SheetXLSX.write(doc.book), name: project + ".xlsx")
        case .pdf: shareData(pdfData(u), name: base + ".pdf")
        }
    }

    private func htmlTable(_ u: CellRange) -> String {
        let calc = doc.calc, si = doc.activeIndex, sh = doc.sheet
        func esc(_ s: String) -> String { s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;") }
        var h = "<!DOCTYPE html>\n<html><head><meta charset=\"utf-8\"><title>\(esc(sh.name))</title><style>table{border-collapse:collapse;font-family:-apple-system,Helvetica,Arial,sans-serif;font-size:14px}td{border:1px solid #ccc;padding:4px 8px}</style></head><body>\n<table>\n"
        for r in 0...u.r1 where !sh.hiddenRows.contains(r) {
            h += "<tr>"
            for c in 0...u.c1 where !sh.hiddenCols.contains(c) {
                if let m = sh.merge(containing: r, c), !(m.r0 == r && m.c0 == c) { continue }
                let f = sh.format(r, c)
                var st: [String] = []
                if f.b == true { st.append("font-weight:bold") }
                if f.i == true { st.append("font-style:italic") }
                if let c = f.bg { st.append("background:\(c)") }
                if let c = f.tc { st.append("color:\(c)") }
                var al = f.al ?? 0
                if al == 0, case .num = calc.value(si, r, c) { al = 3 }
                if al == 3 { st.append("text-align:right") } else if al == 2 { st.append("text-align:center") }
                var span = ""
                if let m = sh.merge(containing: r, c) { span = " rowspan=\"\(m.rows)\" colspan=\"\(m.cols)\"" }
                h += "<td\(span)" + (st.isEmpty ? "" : " style=\"\(st.joined(separator: ";"))\"") + ">" + esc(calc.display(si, r, c)) + "</td>"
            }
            h += "</tr>\n"
        }
        return h + "</table>\n</body></html>\n"
    }

    private func pdfData(_ u: CellRange) -> Data {
        let calc = doc.calc, si = doc.activeIndex, sh = doc.sheet
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margin: CGFloat = 28
        var widths: [CGFloat] = []
        for c in 0...u.c1 { widths.append(sh.hiddenCols.contains(c) ? 0 : max(30, sh.columnWidth(c))) }
        let total = widths.reduce(0, +)
        let scale = min(1, (page.width - 2 * margin) / max(total, 1))
        let landscape = total * scale < 200
        _ = landscape
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        return renderer.pdfData { ctx in
            var y = margin
            ctx.beginPage()
            let title = (sh.name as NSString)
            title.draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 14)])
            y += 26
            for r in 0...u.r1 where !sh.hiddenRows.contains(r) {
                let h = max(16, sh.rowHeight(r) * 0.7)
                if y + h > page.height - margin { ctx.beginPage(); y = margin }
                var x = margin
                for c in 0...u.c1 where widths[c] > 0 {
                    let w = widths[c] * scale
                    let f = sh.format(r, c)
                    let rect = CGRect(x: x, y: y, width: w, height: h)
                    if let bg = UIColor(sheetHex: f.bg) { bg.setFill(); UIBezierPath(rect: rect).fill() }
                    UIColor(white: 0.8, alpha: 1).setStroke()
                    let p = UIBezierPath(rect: rect); p.lineWidth = 0.4; p.stroke()
                    let t = calc.display(si, r, c)
                    if !t.isEmpty {
                        let para = NSMutableParagraphStyle()
                        var al = f.al ?? 0
                        if al == 0, case .num = calc.value(si, r, c) { al = 3 }
                        para.alignment = al == 3 ? .right : (al == 2 ? .center : .left)
                        para.lineBreakMode = .byTruncatingTail
                        let font = UIFont.systemFont(ofSize: 9, weight: (f.b ?? false) ? .bold : .regular)
                        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(sheetHex: f.tc) ?? UIColor.black, .paragraphStyle: para]
                        (t as NSString).draw(in: rect.insetBy(dx: 3, dy: (h - font.lineHeight) / 2), withAttributes: attrs)
                    }
                    x += w
                }
                y += h
            }
            for spec in sh.charts {
                ctx.beginPage()
                let data = ChartDataBuilder.build(spec, book: doc.book, calc: calc, hostSheet: si)
                let w = page.width - 2 * margin
                let h = w * CGFloat(spec.h / max(spec.w, 1))
                ChartRenderer.draw(spec: spec, data: data, rect: CGRect(x: margin, y: margin, width: w, height: min(h, page.height - 2 * margin)))
            }
        }
    }
}
