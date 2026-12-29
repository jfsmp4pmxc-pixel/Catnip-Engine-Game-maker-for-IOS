// SheetActions.swift — các thao tác trên bảng: định dạng, sao chép/dán, điền, sắp xếp, lọc, chèn/xoá hàng cột, gộp ô, trang tính, menu.
// Chưa build/kiểm chứng.

import UIKit

enum PasteMode { case all, values, formats, transpose }

extension SheetViewController {
    // MARK: tiện ích

    private func forCells(_ g: CellRange, _ body: (Int, Int) -> Void) {
        let lastR = min(g.r1, SheetRef.maxRows - 1), lastC = min(g.c1, SheetRef.maxCols - 1)
        if g.r0 > lastR || g.c0 > lastC { return }
        if (lastR - g.r0 + 1) * (lastC - g.c0 + 1) > 120_000 { return }
        for r in g.r0...lastR { for c in g.c0...lastC { body(r, c) } }
    }

    func alert(_ title: String, _ message: String? = nil) {
        let ac = UIAlertController(title: title, message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        present(ac, animated: true)
    }

    func prompt(_ title: String, message: String? = nil, text: String = "", placeholder: String = "", ok: String = "OK", _ done: @escaping (String) -> Void) {
        let ac = UIAlertController(title: title, message: message, preferredStyle: .alert)
        ac.addTextField { $0.text = text; $0.placeholder = placeholder; $0.autocorrectionType = .no; $0.autocapitalizationType = .none }
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        ac.addAction(UIAlertAction(title: ok, style: .default) { [weak ac] _ in done(ac?.textFields?.first?.text ?? "") })
        present(ac, animated: true)
    }

    // MARK: định dạng

    func applyFormat(_ body: @escaping (inout CellFormat) -> Void) {
        if isEditingCell { commitEdit(move: false) }
        let g = sel
        doc.beginChange()
        doc.mutateSheet { sh in
            let lastR = min(g.r1, SheetRef.maxRows - 1), lastC = min(g.c1, SheetRef.maxCols - 1)
            if (lastR - g.r0 + 1) * (lastC - g.c0 + 1) > 120_000 { return }
            for r in g.r0...lastR { for c in g.c0...lastC { sh.edit(r, c, body) } }
        }
    }

    func toggleFormat(_ get: (CellFormat) -> Bool?, set: @escaping (inout CellFormat, Bool) -> Void) {
        let now = get(doc.sheet.format(active.r, active.c)) ?? false
        applyFormat { set(&$0, now ? false : true) }
    }

    func changeDecimals(_ d: Int) {
        if isEditingCell { commitEdit(move: false) }
        let g = sel
        doc.beginChange()
        doc.mutateSheet { sh in
            let lastR = min(g.r1, SheetRef.maxRows - 1), lastC = min(g.c1, SheetRef.maxCols - 1)
            if (lastR - g.r0 + 1) * (lastC - g.c0 + 1) > 120_000 { return }
            for r in g.r0...lastR { for c in g.c0...lastC {
                sh.edit(r, c) { f in
                    var base = f.dec ?? 0
                    if f.dec == nil {
                        switch f.nf ?? "general" { case "number", "usd", "eur", "fixed", "sci": base = 2; case "percent", "vnd": base = 0; default: base = 0 }
                    }
                    f.dec = max(0, min(10, base + d))
                }
            } }
        }
    }

    func changeFontSize(_ d: Double) {
        applyFormat { $0.fs = min(48, max(7, ($0.fs ?? 13) + d)) }
    }

    func clearFormats() { applyFormat { f in f = CellFormat() } }

    func clearContents() {
        if isEditingCell { cancelEdit() }
        let g = sel
        doc.beginChange()
        doc.mutateSheet { sh in
            let lastR = min(g.r1, SheetRef.maxRows - 1), lastC = min(g.c1, SheetRef.maxCols - 1)
            if (lastR - g.r0 + 1) * (lastC - g.c0 + 1) > 120_000 { return }
            for r in g.r0...lastR { for c in g.c0...lastC { sh.setRaw(r, c, "") } }
        }
    }

    // MARK: sao chép / dán

    func copySel(cut: Bool) {
        if isEditingCell { return }
        var grid: [[SheetCell?]] = []
        var lines: [String] = []
        let sh = doc.sheet
        let calc = doc.calc, si = doc.activeIndex
        guard sel.rows * sel.cols <= 120_000 else { return }
        for r in sel.r0...sel.r1 {
            var row: [SheetCell?] = []
            var cols: [String] = []
            for c in sel.c0...sel.c1 {
                row.append(sh.cell(r, c))
                var t = calc.display(si, r, c)
                if t.contains("\t") || t.contains("\n") || t.contains("\"") { t = "\"" + t.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
                cols.append(t)
            }
            grid.append(row)
            lines.append(cols.joined(separator: "\t"))
        }
        let text = lines.joined(separator: "\n")
        UIPasteboard.general.string = text
        clip = SheetClip(cells: grid, origin: CellRef(r: sel.r0, c: sel.c0), text: text, changeCount: UIPasteboard.general.changeCount)
        if cut { clearContents() }
    }

    func paste(_ mode: PasteMode) {
        if isEditingCell { cancelEdit() }
        let dest = CellRef(r: sel.r0, c: sel.c0)
        var source: [[SheetCell?]] = []
        var origin = dest
        var internalClip = false
        if let c = clip, UIPasteboard.general.changeCount == c.changeCount {
            source = c.cells; origin = c.origin; internalClip = true
        } else if let t = UIPasteboard.general.string, !t.isEmpty {
            for row in SheetCSV.parse(t, delimiter: "\t") {
                source.append(row.map { $0.isEmpty ? nil : SheetCell(v: $0, f: nil) })
            }
            if source.isEmpty { return }
        } else { return }
        let rowsN = source.count, colsN = source.map { $0.count }.max() ?? 0
        // giá trị đã tính của vùng nguồn (cho "chỉ giá trị")
        var values: [[String]] = []
        if mode == .values && internalClip {
            let calc = doc.calc, si = doc.activeIndex
            for i in 0..<rowsN {
                var row: [String] = []
                for j in 0..<colsN {
                    let v = calc.value(si, origin.r + i, origin.c + j)
                    row.append(source[i].count > j && source[i][j] != nil ? calc.toText(v) : "")
                }
                values.append(row)
            }
        }
        doc.beginChange()
        doc.mutateSheet { sh in
            for i in 0..<rowsN {
                for j in 0..<colsN {
                    let cell: SheetCell? = j < source[i].count ? source[i][j] : nil
                    let r = mode == .transpose ? dest.r + j : dest.r + i
                    let c = mode == .transpose ? dest.c + i : dest.c + j
                    if r >= SheetRef.maxRows || c >= SheetRef.maxCols { continue }
                    let dr = r - (origin.r + i), dc = c - (origin.c + j)
                    switch mode {
                    case .formats:
                        sh.setFormat(r, c, cell?.f)
                    case .values:
                        sh.setRaw(r, c, internalClip ? values[i][j] : (cell?.v ?? ""))
                    default:
                        var raw = cell?.v ?? ""
                        if raw.hasPrefix("=") && internalClip { raw = FormulaText.shift(raw, dr: dr, dc: dc) }
                        var nc = SheetCell(v: raw, f: cell?.f)
                        if nc.f?.isEmpty == true { nc.f = nil }
                        if nc.v.isEmpty && nc.f == nil { sh.cells[SheetRef.key(r, c)] = nil } else { sh.cells[SheetRef.key(r, c)] = nc }
                    }
                }
            }
        }
        let endR = mode == .transpose ? dest.r + colsN - 1 : dest.r + rowsN - 1
        let endC = mode == .transpose ? dest.c + rowsN - 1 : dest.c + colsN - 1
        selectRange(CellRange(r0: dest.r, c0: dest.c, r1: min(endR, SheetRef.maxRows - 1), c1: min(endC, SheetRef.maxCols - 1)))
    }

    // MARK: điền

    func fillCopy(down: Bool) {
        if isEditingCell { cancelEdit() }
        guard (down && sel.rows > 1) || (!down && sel.cols > 1) else { return }
        let g = sel
        doc.beginChange()
        doc.mutateSheet { sh in
            if down {
                for c in g.c0...g.c1 {
                    guard let src = sh.cell(g.r0, c) else { for r in (g.r0 + 1)...g.r1 { sh.setRaw(r, c, ""); sh.setFormat(r, c, nil) }; continue }
                    for r in (g.r0 + 1)...g.r1 {
                        var v = src.v
                        if v.hasPrefix("=") { v = FormulaText.shift(v, dr: r - g.r0, dc: 0) }
                        sh.cells[SheetRef.key(r, c)] = SheetCell(v: v, f: src.f)
                    }
                }
            } else {
                for r in g.r0...g.r1 {
                    guard let src = sh.cell(r, g.c0) else { for c in (g.c0 + 1)...g.c1 { sh.setRaw(r, c, ""); sh.setFormat(r, c, nil) }; continue }
                    for c in (g.c0 + 1)...g.c1 {
                        var v = src.v
                        if v.hasPrefix("=") { v = FormulaText.shift(v, dr: 0, dc: c - g.c0) }
                        sh.cells[SheetRef.key(r, c)] = SheetCell(v: v, f: src.f)
                    }
                }
            }
        }
    }

    /// Điền chuỗi: số tăng đều (theo 2 ô đầu), ngày, chữ có số cuối ("Q1" → "Q2"), công thức dịch tham chiếu.
    func fillSeries(down: Bool) {
        if isEditingCell { cancelEdit() }
        let g = sel
        guard (down && g.rows > 1) || (!down && g.cols > 1) else { return }
        let calc = doc.calc, si = doc.activeIndex
        doc.beginChange()
        doc.mutateSheet { sh in
            let lines = down ? Array(g.c0...g.c1) : Array(g.r0...g.r1)
            let count = down ? g.rows : g.cols
            for line in lines {
                func at(_ k: Int) -> (Int, Int) { down ? (g.r0 + k, line) : (line, g.c0 + k) }
                let (r0, c0) = at(0)
                let first = sh.raw(r0, c0)
                var seeds = 1
                var step = 1.0
                var base: Double?
                if !first.hasPrefix("="), case .num(let a) = calc.value(si, r0, c0) {
                    base = a
                    let (r1, c1) = at(1)
                    if !sh.raw(r1, c1).hasPrefix("="), case .num(let b) = calc.value(si, r1, c1) { step = b - a; seeds = 2 }
                }
                if seeds >= count { continue }
                for k in seeds..<count {
                    let (r, c) = at(k)
                    if first.hasPrefix("=") {
                        sh.setRaw(r, c, FormulaText.shift(first, dr: down ? k : 0, dc: down ? 0 : k))
                    } else if let a = base {
                        let v = a + step * Double(k)
                        let isDate = SheetCalc.parseNumber(first) == nil && SheetCalc.parseDate(first) != nil
                        if isDate { sh.setRaw(r, c, SheetFormat.excelText(v, first.contains("-") ? "yyyy-mm-dd" : "dd/mm/yyyy")) }
                        else { sh.setRaw(r, c, SheetFormat.general((v * 1e10).rounded() / 1e10)) }
                    } else if let t = SheetViewController.splitTrailingNumber(first) {
                        sh.setRaw(r, c, t.0 + String(format: "%0\(t.2)d", t.1 + k))
                    } else {
                        sh.setRaw(r, c, first)
                    }
                    if let f = sh.cell(r0, c0)?.f { sh.edit(r, c) { $0 = f } }
                }
            }
        }
    }

    private static func splitTrailingNumber(_ s: String) -> (String, Int, Int)? {
        var digits = ""
        for ch in s.reversed() { if ch.isNumber { digits.insert(ch, at: digits.startIndex) } else { break } }
        guard !digits.isEmpty, let n = Int(digits) else { return nil }
        return (String(s.dropLast(digits.count)), n, digits.count)
    }

    // MARK: sắp xếp

    private func looksLikeHeader(_ u: CellRange) -> Bool {
        guard u.r1 >= 1 else { return false }
        let calc = doc.calc, si = doc.activeIndex
        var allText = true, anyNumBelow = false
        for c in u.c0...u.c1 {
            let h = calc.value(si, 0, c)
            if case .str = h {} else if h.isEmptyVal {} else { allText = false }
            if case .num = calc.value(si, 1, c) { anyNumBelow = true }
        }
        return allText && anyNumBelow
    }

    func sortSel(asc: Bool) {
        if isEditingCell { commitEdit(move: false) }
        var rg = sel
        if sel.isSingle {
            guard let u = doc.sheet.usedRange else { return }
            rg = u
            if looksLikeHeader(u) { rg.r0 = 1 }
        }
        guard rg.rows > 1 else { return }
        let col = min(max(active.c, rg.c0), rg.c1)
        let calc = doc.calc, si = doc.activeIndex
        var items: [(old: Int, key: Val)] = []
        for r in rg.r0...rg.r1 { items.append((r, calc.value(si, r, col))) }
        items.sort { a, b in
            let ea = a.key.isEmptyVal, eb = b.key.isEmptyVal
            if ea != eb { return eb }   // ô trống luôn xuống cuối
            let c = calc.compare(a.key, b.key)
            if c == 0 { return a.old < b.old }
            return asc ? c < 0 : c > 0
        }
        let order = items.map { $0.old }
        if order == Array(rg.r0...rg.r1) { return }
        doc.beginChange()
        doc.mutateSheet { sh in
            var snap: [Int: [SheetCell?]] = [:]
            for r in rg.r0...rg.r1 { snap[r] = (rg.c0...rg.c1).map { sh.cell(r, $0) } }
            for (i, old) in order.enumerated() {
                let nr = rg.r0 + i
                for (j, c) in (rg.c0...rg.c1).enumerated() {
                    guard var cell = snap[old]?[j] else { sh.cells[SheetRef.key(nr, c)] = nil; continue }
                    if cell.v.hasPrefix("=") { cell.v = FormulaText.shift(cell.v, dr: nr - old, dc: 0) }
                    sh.cells[SheetRef.key(nr, c)] = cell
                }
            }
        }
        selectRange(rg)
    }

    // MARK: lọc

    func filterColumn() {
        if isEditingCell { commitEdit(move: false) }
        let col = active.c
        let ac = UIAlertController(title: "Lọc cột \(SheetRef.colName(col))", message: nil, preferredStyle: .actionSheet)
        let withText: [(String, String)] = [("contains", "Chứa chữ…"), ("eq", "Bằng…"), ("ne", "Khác…"), ("gt", "Lớn hơn…"), ("lt", "Nhỏ hơn…"), ("ge", "Lớn hơn hoặc bằng…"), ("le", "Nhỏ hơn hoặc bằng…")]
        for (op, title) in withText {
            ac.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                self?.prompt("Lọc cột \(SheetRef.colName(col))", message: title.replacingOccurrences(of: "…", with: ""), placeholder: "giá trị") { t in self?.applyFilter(col: col, op: op, text: t) }
            })
        }
        ac.addAction(UIAlertAction(title: "Chỉ ô trống", style: .default) { [weak self] _ in self?.applyFilter(col: col, op: "empty", text: "") })
        ac.addAction(UIAlertAction(title: "Chỉ ô không trống", style: .default) { [weak self] _ in self?.applyFilter(col: col, op: "notempty", text: "") })
        ac.addAction(UIAlertAction(title: "Bỏ lọc", style: .destructive) { [weak self] _ in self?.clearFilter() })
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        ac.popoverPresentationController?.sourceView = view
        ac.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        present(ac, animated: true)
    }

    func applyFilter(col: Int, op: String, text: String) {
        guard let u = doc.sheet.usedRange else { return }
        let start = looksLikeHeader(u) ? 1 : 0
        guard u.r1 >= start else { return }
        let calc = doc.calc, si = doc.activeIndex
        let needle = text.trimmingCharacters(in: .whitespaces)
        let num = SheetCalc.parseNumber(needle)
        var hide: [Int] = []
        for r in start...u.r1 {
            let v = calc.value(si, r, col)
            let t = calc.display(si, r, col)
            var keep = false
            switch op {
            case "contains": keep = t.range(of: needle, options: .caseInsensitive) != nil
            case "eq": if let n = num, case .num(let d) = v { keep = d == n } else { keep = t.caseInsensitiveCompare(needle) == .orderedSame }
            case "ne": if let n = num, case .num(let d) = v { keep = d != n } else { keep = t.caseInsensitiveCompare(needle) != .orderedSame }
            case "gt": if let n = num, case .num(let d) = v { keep = d > n }
            case "lt": if let n = num, case .num(let d) = v { keep = d < n }
            case "ge": if let n = num, case .num(let d) = v { keep = d >= n }
            case "le": if let n = num, case .num(let d) = v { keep = d <= n }
            case "empty": keep = t.isEmpty
            default: keep = !t.isEmpty
            }
            if !keep { hide.append(r) }
        }
        let names = ["contains": "chứa", "eq": "=", "ne": "≠", "gt": ">", "lt": "<", "ge": "≥", "le": "≤", "empty": "trống", "notempty": "không trống"]
        doc.beginChange()
        doc.mutateSheet { sh in
            sh.hiddenRows = hide
            sh.filterCol = col
            sh.filterDesc = SheetRef.colName(col) + " " + (names[op] ?? op) + (text.isEmpty ? "" : " " + text)
        }
    }

    func clearFilter() {
        doc.beginChange()
        doc.mutateSheet { sh in sh.hiddenRows = []; sh.filterCol = -1; sh.filterDesc = "" }
    }

    // MARK: chèn / xoá hàng cột

    private static func shiftIndex(_ i: Int, k: Int, n: Int, delete: Bool, isEnd: Bool) -> Int? {
        if !delete { return i >= k ? i + n : i }
        if i < k { return i }
        if i >= k + n { return i - n }
        return isEnd ? k - 1 : k
    }

    private static func remapRange(_ s: String, isRow: Bool, k: Int, n: Int, delete: Bool) -> String? {
        var parts: [String] = []
        for part in s.split(separator: ",") {
            guard let g = SheetRef.parseRange(part.trimmingCharacters(in: .whitespaces)) else { continue }
            var r0 = g.r0, r1 = g.r1, c0 = g.c0, c1 = g.c1
            if isRow {
                guard let a = shiftIndex(r0, k: k, n: n, delete: delete, isEnd: false), let b = shiftIndex(r1, k: k, n: n, delete: delete, isEnd: true) else { continue }
                r0 = a; r1 = b
            } else {
                guard let a = shiftIndex(c0, k: k, n: n, delete: delete, isEnd: false), let b = shiftIndex(c1, k: k, n: n, delete: delete, isEnd: true) else { continue }
                c0 = a; c1 = b
            }
            if r0 > r1 || c0 > c1 || r1 < 0 || c1 < 0 { continue }
            parts.append(CellRange(r0: r0, c0: c0, r1: r1, c1: c1).a1)
        }
        return parts.isEmpty ? nil : parts.joined(separator: ",")
    }

    func restructure(isRow: Bool, at k: Int, count n: Int, delete: Bool) {
        if isEditingCell { cancelEdit() }
        doc.beginChange()
        doc.mutateSheet { sh in
            func map(_ i: Int) -> Int? {
                if delete {
                    if i < k { return i }
                    if i >= k + n { return i - n }
                    return nil
                }
                return i >= k ? i + n : i
            }
            let mapRow: (Int) -> Int? = isRow ? map : { $0 }
            let mapCol: (Int) -> Int? = isRow ? { $0 } : map
            var out: [String: SheetCell] = [:]
            for (key, cell) in sh.cells {
                guard let ref = SheetRef.parse(key), let nr = mapRow(ref.r), let nc = mapCol(ref.c), nr < SheetRef.maxRows, nc < SheetRef.maxCols else { continue }
                var cl = cell
                if cl.v.hasPrefix("=") { cl.v = FormulaText.remap(cl.v, mapRow: mapRow, mapCol: mapCol) }
                out[SheetRef.key(nr, nc)] = cl
            }
            sh.cells = out
            func remapSizes(_ d: [String: Double]) -> [String: Double] {
                var o: [String: Double] = [:]
                for (key, v) in d { if let i = Int(key), let ni = map(i) { o[String(ni)] = v } }
                return o
            }
            if isRow { sh.rowH = remapSizes(sh.rowH); sh.hiddenRows = sh.hiddenRows.compactMap { map($0) } }
            else { sh.colW = remapSizes(sh.colW); sh.hiddenCols = sh.hiddenCols.compactMap { map($0) } }
            sh.merges = sh.merges.compactMap { SheetViewController.remapRange($0, isRow: isRow, k: k, n: n, delete: delete) }
            for i in sh.cond.indices {
                if let r = SheetViewController.remapRange(sh.cond[i].range, isRow: isRow, k: k, n: n, delete: delete) { sh.cond[i].range = r } else { sh.cond[i].range = "ZZ9999" }
            }
            sh.cond.removeAll { $0.range == "ZZ9999" }
            for i in sh.charts.indices where sh.charts[i].sheet.isEmpty {
                if let r = SheetViewController.remapRange(sh.charts[i].range, isRow: isRow, k: k, n: n, delete: delete) { sh.charts[i].range = r }
            }
        }
        selectCell(active)
    }

    func insertRows(after: Bool) {
        let n = sel.rows
        restructure(isRow: true, at: after ? sel.r1 + 1 : sel.r0, count: n, delete: false)
    }
    func insertCols(after: Bool) {
        let n = sel.cols
        restructure(isRow: false, at: after ? sel.c1 + 1 : sel.c0, count: n, delete: false)
    }
    func deleteRows() { restructure(isRow: true, at: sel.r0, count: sel.rows, delete: true) }
    func deleteCols() { restructure(isRow: false, at: sel.c0, count: sel.cols, delete: true) }

    func hideSelection(rows: Bool) {
        doc.beginChange()
        let g = sel
        doc.mutateSheet { sh in
            if rows { for r in g.r0...g.r1 where !sh.hiddenRows.contains(r) { sh.hiddenRows.append(r) } }
            else { for c in g.c0...g.c1 where !sh.hiddenCols.contains(c) { sh.hiddenCols.append(c) } }
        }
    }
    func showAllHidden() {
        doc.beginChange()
        doc.mutateSheet { $0.hiddenRows = []; $0.hiddenCols = []; $0.filterCol = -1; $0.filterDesc = "" }
    }

    func autofitColumns() {
        let calc = doc.calc, si = doc.activeIndex, sh = doc.sheet
        var widths: [String: Double] = [:]
        for c in sel.c0...sel.c1 {
            var maxW: CGFloat = 40
            if let u = sh.usedRange {
                for r in 0...u.r1 {
                    let t = calc.display(si, r, c)
                    if t.isEmpty { continue }
                    let f = sh.format(r, c)
                    let font = UIFont.systemFont(ofSize: CGFloat(f.fs ?? 13), weight: (f.b ?? false) ? .semibold : .regular)
                    maxW = max(maxW, (t as NSString).size(withAttributes: [.font: font]).width + 16)
                }
            }
            widths[String(c)] = Double(min(maxW, 420))
        }
        doc.beginChange()
        doc.mutateSheet { for (k, v) in widths { $0.colW[k] = v } }
    }

    // MARK: gộp ô, cố định

    func toggleMerge() {
        if isEditingCell { commitEdit(move: false) }
        let sh = doc.sheet
        let g = sel
        let hit = sh.merges.filter { m in
            guard let o = SheetRef.parseRange(m) else { return false }
            return o.r0 <= g.r1 && o.r1 >= g.r0 && o.c0 <= g.c1 && o.c1 >= g.c0
        }
        doc.beginChange()
        if !hit.isEmpty {
            doc.mutateSheet { $0.merges.removeAll { hit.contains($0) } }
        } else if !g.isSingle {
            doc.mutateSheet { s in
                for r in g.r0...g.r1 { for c in g.c0...g.c1 where !(r == g.r0 && c == g.c0) { s.setRaw(r, c, "") } }
                s.merges.append(g.a1)
            }
        }
        selectRange(g)
    }

    func setFreeze(rows: Int, cols: Int) {
        doc.beginChange()
        doc.mutateSheet { $0.freezeR = max(0, rows); $0.freezeC = max(0, cols) }
    }

    // MARK: trang tính

    func addSheet() {
        if isEditingCell { commitEdit(move: false) }
        var n = doc.book.sheets.count + 1
        while doc.book.sheetIndex(named: "Trang \(n)") != nil { n += 1 }
        doc.beginChange()
        doc.mutate { wb in wb.sheets.append(SheetData(name: "Trang \(n)")); wb.active = wb.sheets.count - 1 }
    }

    private func uniqueName(_ base: String) -> String {
        var name = base
        var k = 2
        while doc.book.sheetIndex(named: name) != nil { name = base + " \(k)"; k += 1 }
        return name
    }

    func tabMenu(_ i: Int) -> UIMenu {
        let rename = UIAction(title: "Đổi tên…", image: UIImage(systemName: "pencil")) { [weak self] _ in
            guard let self = self else { return }
            self.prompt("Đổi tên trang", text: self.doc.book.sheets[i].name) { t in
                let name = t.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty, !name.contains("'"), !name.contains("!") else { self.alert("Tên không hợp lệ", "Không dùng dấu ' hoặc !."); return }
                if let e = self.doc.book.sheetIndex(named: name), e != i { self.alert("Tên đã có"); return }
                self.doc.beginChange()
                self.doc.mutate { $0.sheets[i].name = name }
            }
        }
        let dup = UIAction(title: "Nhân bản", image: UIImage(systemName: "plus.square.on.square")) { [weak self] _ in
            guard let self = self else { return }
            self.doc.beginChange()
            self.doc.mutate { wb in
                var copy = wb.sheets[i]
                copy.name = self.uniqueName(copy.name + " (bản sao)")
                for k in copy.charts.indices { copy.charts[k].id = UUID().uuidString }
                wb.sheets.insert(copy, at: i + 1)
                wb.active = i + 1
            }
        }
        let left = UIAction(title: "Dời sang trái", image: UIImage(systemName: "arrow.left"), attributes: i == 0 ? .disabled : []) { [weak self] _ in
            self?.doc.beginChange()
            self?.doc.mutate { wb in wb.sheets.swapAt(i, i - 1); wb.active = i - 1 }
        }
        let right = UIAction(title: "Dời sang phải", image: UIImage(systemName: "arrow.right"), attributes: i >= doc.book.sheets.count - 1 ? .disabled : []) { [weak self] _ in
            self?.doc.beginChange()
            self?.doc.mutate { wb in wb.sheets.swapAt(i, i + 1); wb.active = i + 1 }
        }
        let del = UIAction(title: "Xoá trang", image: UIImage(systemName: "trash"), attributes: doc.book.sheets.count <= 1 ? [.destructive, .disabled] : .destructive) { [weak self] _ in
            guard let self = self else { return }
            let ac = UIAlertController(title: "Xoá trang “\(self.doc.book.sheets[i].name)”?", message: "Có thể hoàn tác bằng nút ↶.", preferredStyle: .alert)
            ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
            ac.addAction(UIAlertAction(title: "Xoá", style: .destructive) { _ in
                self.doc.beginChange()
                self.doc.mutate { wb in wb.sheets.remove(at: i); wb.active = min(i, wb.sheets.count - 1) }
            })
            self.present(ac, animated: true)
        }
        return UIMenu(children: [rename, dup, UIMenu(options: .displayInline, children: [left, right]), del])
    }

    // MARK: menu

    private func act(_ title: String, _ icon: String? = nil, destructive: Bool = false, _ body: @escaping () -> Void) -> UIAction {
        UIAction(title: title, image: icon.flatMap { UIImage(systemName: $0) }, attributes: destructive ? .destructive : []) { _ in body() }
    }

    func cellMenuItems() -> [UIMenuElement] {
        [
            UIMenu(options: .displayInline, children: [
                act("Cắt", "scissors") { [weak self] in self?.copySel(cut: true) },
                act("Sao chép", "doc.on.doc") { [weak self] in self?.copySel(cut: false) },
                act("Dán", "doc.on.clipboard") { [weak self] in self?.paste(.all) },
                UIMenu(title: "Dán đặc biệt", image: UIImage(systemName: "doc.on.clipboard.fill"), children: [
                    act("Chỉ giá trị") { [weak self] in self?.paste(.values) },
                    act("Chỉ định dạng") { [weak self] in self?.paste(.formats) },
                    act("Hoán vị hàng ↔ cột") { [weak self] in self?.paste(.transpose) },
                ]),
            ]),
            UIMenu(options: .displayInline, children: [
                act("Xoá nội dung", "xmark.circle") { [weak self] in self?.clearContents() },
                act("Xoá định dạng", "eraser") { [weak self] in self?.clearFormats() },
            ]),
            UIMenu(options: .displayInline, children: [
                act("Chèn hàng phía trên", "arrow.up.to.line") { [weak self] in self?.insertRows(after: false) },
                act("Chèn cột bên trái", "arrow.left.to.line") { [weak self] in self?.insertCols(after: false) },
                act("Xoá hàng", "minus.rectangle", destructive: true) { [weak self] in self?.deleteRows() },
                act("Xoá cột", "minus.rectangle.portrait", destructive: true) { [weak self] in self?.deleteCols() },
            ]),
            UIMenu(options: .displayInline, children: [
                act("Sắp xếp A → Z", "arrow.up") { [weak self] in self?.sortSel(asc: true) },
                act("Sắp xếp Z → A", "arrow.down") { [weak self] in self?.sortSel(asc: false) },
            ]),
        ]
    }

    func showColumnMenu(_ c: Int, from p: CGPoint) {
        let ac = UIAlertController(title: "Cột \(SheetRef.colName(c))", message: nil, preferredStyle: .actionSheet)
        let items: [(String, () -> Void)] = [
            ("Sắp xếp A → Z", { [weak self] in self?.sortSel(asc: true) }), ("Sắp xếp Z → A", { [weak self] in self?.sortSel(asc: false) }),
            ("Lọc cột…", { [weak self] in self?.filterColumn() }), ("Tự vừa độ rộng", { [weak self] in self?.autofitColumns() }),
            ("Chèn cột bên trái", { [weak self] in self?.insertCols(after: false) }), ("Chèn cột bên phải", { [weak self] in self?.insertCols(after: true) }),
            ("Ẩn cột", { [weak self] in self?.hideSelection(rows: false) }), ("Xoá cột", { [weak self] in self?.deleteCols() }),
        ]
        for (t, f) in items { ac.addAction(UIAlertAction(title: t, style: t.hasPrefix("Xoá") ? .destructive : .default) { _ in f() }) }
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        ac.popoverPresentationController?.sourceView = cells
        ac.popoverPresentationController?.sourceRect = CGRect(x: p.x, y: p.y, width: 1, height: 1)
        present(ac, animated: true)
    }

    func showRowMenu(_ r: Int, from p: CGPoint) {
        let ac = UIAlertController(title: "Hàng \(r + 1)", message: nil, preferredStyle: .actionSheet)
        let items: [(String, () -> Void)] = [
            ("Chèn hàng phía trên", { [weak self] in self?.insertRows(after: false) }), ("Chèn hàng phía dưới", { [weak self] in self?.insertRows(after: true) }),
            ("Ẩn hàng", { [weak self] in self?.hideSelection(rows: true) }), ("Xoá hàng", { [weak self] in self?.deleteRows() }),
        ]
        for (t, f) in items { ac.addAction(UIAlertAction(title: t, style: t.hasPrefix("Xoá") ? .destructive : .default) { _ in f() }) }
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        ac.popoverPresentationController?.sourceView = cells
        ac.popoverPresentationController?.sourceRect = CGRect(x: p.x, y: p.y, width: 1, height: 1)
        present(ac, animated: true)
    }

    func moreMenuItems() -> [UIMenuElement] {
        let sh = doc.sheet
        let edit = UIMenu(options: .displayInline, children: [
            act("Tìm và thay thế…", "magnifyingglass") { [weak self] in self?.showFind() },
            act("Đi tới ô…", "arrow.right.to.line") { [weak self] in self?.nameLabelTapped() },
            UIMenu(title: "Điền", image: UIImage(systemName: "arrow.down.to.line"), children: [
                act("Điền xuống (sao chép ô đầu)") { [weak self] in self?.fillCopy(down: true) },
                act("Điền sang phải (sao chép ô đầu)") { [weak self] in self?.fillCopy(down: false) },
                act("Điền chuỗi xuống (1,2,3… Q1,Q2…)") { [weak self] in self?.fillSeries(down: true) },
                act("Điền chuỗi sang phải") { [weak self] in self?.fillSeries(down: false) },
            ]),
            UIMenu(title: "Sắp xếp & lọc", image: UIImage(systemName: "arrow.up.arrow.down"), children: [
                act("Sắp xếp A → Z theo cột hiện tại") { [weak self] in self?.sortSel(asc: true) },
                act("Sắp xếp Z → A theo cột hiện tại") { [weak self] in self?.sortSel(asc: false) },
                act("Lọc cột hiện tại…") { [weak self] in self?.filterColumn() },
                act("Bỏ lọc") { [weak self] in self?.clearFilter() },
            ]),
        ])
        let structure = UIMenu(options: .displayInline, children: [
            UIMenu(title: "Hàng & cột", image: UIImage(systemName: "tablecells"), children: [
                act("Chèn hàng phía trên") { [weak self] in self?.insertRows(after: false) },
                act("Chèn hàng phía dưới") { [weak self] in self?.insertRows(after: true) },
                act("Chèn cột bên trái") { [weak self] in self?.insertCols(after: false) },
                act("Chèn cột bên phải") { [weak self] in self?.insertCols(after: true) },
                act("Xoá hàng", destructive: true) { [weak self] in self?.deleteRows() },
                act("Xoá cột", destructive: true) { [weak self] in self?.deleteCols() },
                act("Ẩn hàng") { [weak self] in self?.hideSelection(rows: true) },
                act("Ẩn cột") { [weak self] in self?.hideSelection(rows: false) },
                act("Hiện tất cả hàng/cột ẩn") { [weak self] in self?.showAllHidden() },
                act("Tự vừa độ rộng cột") { [weak self] in self?.autofitColumns() },
            ]),
            UIMenu(title: "Cố định hàng/cột", image: UIImage(systemName: "pin"), children: [
                act("Cố định hàng 1") { [weak self] in self?.setFreeze(rows: 1, cols: self?.doc.sheet.freezeC ?? 0) },
                act("Cố định cột A") { [weak self] in self?.setFreeze(rows: self?.doc.sheet.freezeR ?? 0, cols: 1) },
                act("Cố định đến ô hiện tại") { [weak self] in self?.setFreeze(rows: self?.active.r ?? 0, cols: self?.active.c ?? 0) },
                act("Bỏ cố định") { [weak self] in self?.setFreeze(rows: 0, cols: 0) },
            ]),
            act(sh.showGrid ? "Ẩn đường lưới" : "Hiện đường lưới", "grid") { [weak self] in
                self?.doc.beginChange(); self?.doc.mutateSheet { $0.showGrid.toggle() }
            },
            UIMenu(title: "Thu phóng", image: UIImage(systemName: "plus.magnifyingglass"), children: [50, 75, 100, 125, 150, 200].map { z in
                act("\(z)%") { [weak self] in self?.setZoom(CGFloat(z) / 100) }
            }),
        ])
        let data = UIMenu(options: .displayInline, children: [
            act("Định dạng có điều kiện…", "paintpalette") { [weak self] in self?.openCondEditor() },
            act("Bảng tổng hợp (Pivot)…", "tablecells.badge.ellipsis") { [weak self] in self?.makePivot() },
            act("Thống kê mô tả vùng chọn", "sum") { [weak self] in self?.describeSelection() },
        ])
        let io = UIMenu(title: "Nhập / xuất", image: UIImage(systemName: "square.and.arrow.up"), children: [
            act("Nhập CSV / TSV / Excel (.xlsx)…", "square.and.arrow.down") { [weak self] in self?.importFile() },
            act("Xuất trang này: CSV") { [weak self] in self?.export(.csv) },
            act("Xuất trang này: TSV") { [weak self] in self?.export(.tsv) },
            act("Xuất trang này: Markdown") { [weak self] in self?.export(.markdown) },
            act("Xuất trang này: HTML") { [weak self] in self?.export(.html) },
            act("Xuất trang này: JSON") { [weak self] in self?.export(.json) },
            act("Xuất cả sổ: Excel (.xlsx)") { [weak self] in self?.export(.xlsx) },
            act("Xuất trang này: PDF") { [weak self] in self?.export(.pdf) },
        ])
        return [edit, structure, data, io]
    }

    func nameLabelTapped() {
        prompt("Đi tới ô / vùng", message: "Ví dụ: C12 hoặc A1:D20", placeholder: "A1", ok: "Đi") { [weak self] t in
            guard let self = self, let g = SheetRef.parseRange(t.trimmingCharacters(in: .whitespaces).uppercased()) else { return }
            self.selectRange(g)
            self.scrollToVisible(CellRef(r: g.r0, c: g.c0))
        }
    }

    func setZoom(_ z: CGFloat) {
        layout.zoom = z
        relayout()
        updateStatus()
    }

    // MARK: biểu đồ

    func chartMenuItems() -> [UIMenuElement] {
        let create = UIMenu(title: "Thêm biểu đồ từ vùng chọn", image: UIImage(systemName: "plus.circle"), children: ChartKind.allCases.map { k in
            UIAction(title: k.title, image: UIImage(systemName: k.symbol)) { [weak self] _ in self?.addChart(k) }
        })
        var items: [UIMenuElement] = [create]
        let charts = doc.sheet.charts
        if !charts.isEmpty {
            items.append(UIMenu(title: "Biểu đồ trong trang này", options: .displayInline, children: charts.enumerated().map { (i, c) in
                UIMenu(title: c.title.isEmpty ? "Biểu đồ \(i + 1) (\(c.kind.title))" : c.title, image: UIImage(systemName: c.kind.symbol), children: chartItemMenu(c.id))
            }))
        }
        return items
    }

    func chartItemMenu(_ id: String) -> [UIMenuElement] {
        [
            act("Sửa biểu đồ…", "slider.horizontal.3") { [weak self] in self?.openChartEditor(id) },
            act("Màu nền…", "paintbucket") { [weak self] in self?.pickColor(.chartBg, chartID: id) },
            act("Nhân bản", "plus.square.on.square") { [weak self] in
                guard let self = self, var c = self.doc.sheet.charts.first(where: { $0.id == id }) else { return }
                c.id = UUID().uuidString; c.x += 24; c.y += 24
                self.doc.beginChange(); self.doc.mutateSheet { $0.charts.append(c) }
                self.selectedChartID = c.id; self.layoutCharts()
            },
            act("Xuất ảnh PNG", "photo") { [weak self] in self?.exportChartPNG(id) },
            act("Xoá biểu đồ", "trash", destructive: true) { [weak self] in
                self?.doc.beginChange(); self?.doc.mutateSheet { $0.charts.removeAll { $0.id == id } }
            },
        ]
    }

    /// Đoán hàng đầu có phải tên cột, cột đầu có phải nhãn.
    private func guessHeaders(_ g: CellRange) -> (Bool, Bool) {
        let calc = doc.calc, si = doc.activeIndex
        var header = false, label = false
        var headerText = 0, headerCount = 0
        for c in g.c0...g.c1 {
            let v = calc.value(si, g.r0, c)
            if !v.isEmptyVal { headerCount += 1; if case .str = v { headerText += 1 } }
        }
        header = headerCount > 0 && headerText == headerCount && g.rows > 1
        if g.cols > 1 {
            var texts = 0, count = 0
            for r in (header ? g.r0 + 1 : g.r0)...g.r1 {
                let v = calc.value(si, r, g.c0)
                if !v.isEmptyVal { count += 1; if case .str = v { texts += 1 } else if SheetCalc.parseDate(calc.toText(v)) != nil { texts += 1 } }
            }
            label = count > 0 && texts * 2 >= count
        }
        return (header, label)
    }

    func addChart(_ kind: ChartKind) {
        if isEditingCell { commitEdit(move: false) }
        var g = sel
        if sel.isSingle, let u = doc.sheet.usedRange { g = u }
        var spec = ChartSpec()
        spec.kind = kind
        spec.range = g.a1
        let (h, l) = guessHeaders(g)
        spec.headerRow = h
        spec.labelCol = l || kind == .scatter || kind == .bubble
        if kind == .pie || kind == .donut { spec.legend = "right"; spec.labels = true }
        if kind == .combo { spec.legend = "bottom" }
        spec.title = kind.title
        let z = layout.zoom
        spec.x = Double(max(0, scroll.contentOffset.x) / z) + 16
        spec.y = Double(max(0, scroll.contentOffset.y) / z) + 16
        spec.w = Double(min(360, (scroll.bounds.width - layout.hw - 24) / z))
        spec.h = 240
        doc.beginChange()
        doc.mutateSheet { $0.charts.append(spec) }
        selectedChartID = spec.id
        layoutCharts()
        openChartEditor(spec.id)
    }

    func exportChartPNG(_ id: String) {
        guard let spec = doc.sheet.charts.first(where: { $0.id == id }) else { return }
        let data = ChartDataBuilder.build(spec, book: doc.book, calc: doc.calc, hostSheet: doc.activeIndex)
        let img = ChartRenderer.image(spec: spec, data: data, size: CGSize(width: spec.w * 2, height: spec.h * 2), scale: 1)
        guard let png = img.pngData() else { return }
        let name = (spec.title.isEmpty ? "bieu-do" : spec.title).replacingOccurrences(of: "/", with: "-") + ".png"
        shareData(png, name: name)
    }

    func shareData(_ data: Data, name: String) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try data.write(to: url, options: .atomic) } catch { alert("Không ghi được file", error.localizedDescription); return }
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        vc.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItems?.first
        vc.popoverPresentationController?.sourceView = view
        present(vc, animated: true)
    }
}
