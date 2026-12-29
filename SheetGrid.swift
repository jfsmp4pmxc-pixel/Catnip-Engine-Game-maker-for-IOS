// SheetGrid.swift — hình học của lưới (cột/hàng, cố định, thu phóng), định dạng có điều kiện và canvas tự vẽ ô + tiêu đề.
// Canvas luôn ghim vào khung nhìn của UIScrollView và vẽ lại theo contentOffset (vẽ đúng phần đang thấy, nên bảng lớn vẫn mượt).
// Chưa build/kiểm chứng.

import UIKit

// MARK: - Hình học

final class SheetLayout {
    var zoom: CGFloat = 1
    let hw: CGFloat = 46        // bề rộng cột số hàng
    let hh: CGFloat = 26        // chiều cao hàng chữ cột
    var colX: [CGFloat] = [0]   // tổng cộng dồn, count = cols + 1
    var rowY: [CGFloat] = [0]
    var cols = 26
    var rows = 100
    var freezeR = 0
    var freezeC = 0
    var ox: CGFloat = 0
    var oy: CGFloat = 0
    var mergeMap: [Int: CellRange] = [:]

    func rebuild(sheet: SheetData, extraRows: Int, extraCols: Int) {
        let used = sheet.usedRange
        rows = min(SheetRef.maxRows, max((used?.r1 ?? 0) + 60, 100) + extraRows)
        cols = min(SheetRef.maxCols, max((used?.c1 ?? 0) + 8, 26) + extraCols)
        freezeR = min(sheet.freezeR, rows)
        freezeC = min(sheet.freezeC, cols)
        colX = [0]; rowY = [0]
        colX.reserveCapacity(cols + 1); rowY.reserveCapacity(rows + 1)
        for c in 0..<cols { colX.append(colX[c] + sheet.columnWidth(c) * zoom) }
        for r in 0..<rows { rowY.append(rowY[r] + sheet.rowHeight(r) * zoom) }
        mergeMap = [:]
        for m in sheet.merges {
            guard let rg = SheetRef.parseRange(m), rg.rows * rg.cols <= 5000 else { continue }
            for r in rg.r0...rg.r1 { for c in rg.c0...rg.c1 where c < 256 { mergeMap[r * 256 + c] = rg } }
        }
    }

    var contentSize: CGSize { CGSize(width: hw + (colX.last ?? 0) + 80, height: hh + (rowY.last ?? 0) + 80) }

    private func index(_ prefix: [CGFloat], _ v: CGFloat) -> Int {
        if v <= 0 { return 0 }
        var lo = 0, hi = prefix.count - 2
        if hi < 0 { return 0 }
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if prefix[mid] <= v { lo = mid } else { hi = mid - 1 }
        }
        return lo
    }

    func screenX(_ c: Int) -> CGFloat { c < freezeC ? hw + colX[c] : hw + colX[c] - ox }
    func screenY(_ r: Int) -> CGFloat { r < freezeR ? hh + rowY[r] : hh + rowY[r] - oy }

    func cellRect(_ r: Int, _ c: Int) -> CGRect {
        guard r >= 0, c >= 0, r < rows, c < cols else { return .zero }
        return CGRect(x: screenX(c), y: screenY(r), width: colX[c + 1] - colX[c], height: rowY[r + 1] - rowY[r])
    }

    func rangeRect(_ g: CellRange) -> CGRect {
        let r1 = min(g.r1, rows - 1), c1 = min(g.c1, cols - 1)
        let r0 = min(g.r0, rows - 1), c0 = min(g.c0, cols - 1)
        return CGRect(x: screenX(c0), y: screenY(r0), width: colX[c1 + 1] - colX[c0], height: rowY[r1 + 1] - rowY[r0])
    }

    func visibleCols(start: Int, width: CGFloat) -> Range<Int> {
        let lo = max(index(colX, ox + colX[min(start, cols)]), start)
        let hi = min(index(colX, ox + width - hw) + 1, cols)
        return lo < hi ? lo..<hi : lo..<lo
    }
    func visibleRows(start: Int, height: CGFloat) -> Range<Int> {
        let lo = max(index(rowY, oy + rowY[min(start, rows)]), start)
        let hi = min(index(rowY, oy + height - hh) + 1, rows)
        return lo < hi ? lo..<hi : lo..<lo
    }

    func colAt(_ x: CGFloat) -> Int {
        let fx = hw + colX[min(freezeC, cols)]
        if x < fx { return min(index(colX, x - hw), max(0, freezeC - 1)) }
        return min(max(index(colX, x - hw + ox), freezeC), cols - 1)
    }
    func rowAt(_ y: CGFloat) -> Int {
        let fy = hh + rowY[min(freezeR, rows)]
        if y < fy { return min(index(rowY, y - hh), max(0, freezeR - 1)) }
        return min(max(index(rowY, y - hh + oy), freezeR), rows - 1)
    }
}

// MARK: - Định dạng có điều kiện

struct CondStyle {
    var bg: UIColor?
    var tc: UIColor?
    var bold = false
    var bar: (CGFloat, UIColor)?
}

final class SheetCondEngine {
    private struct Prepared {
        let rule: CondRule
        let range: CellRange
        var lo = 0.0
        var hi = 0.0
        var mid = 0.0
        var threshold = 0.0
        var dups = Set<String>()
        let v1n: Double?
        let v2n: Double?
    }
    private var items: [Prepared] = []
    var isEmpty: Bool { items.isEmpty }

    init(sheet: SheetData, calc: SheetCalc, si: Int) {
        for rule in sheet.cond {
            guard let rg = SheetRef.parseRange(rule.range) else { continue }
            var p = Prepared(rule: rule, range: rg, v1n: SheetCalc.parseNumber(rule.v1.trimmingCharacters(in: .whitespaces)),
                             v2n: SheetCalc.parseNumber(rule.v2.trimmingCharacters(in: .whitespaces)))
            var nums: [Double] = []
            let needsNums = ["scale2", "scale3", "databar", "top", "bottom"].contains(rule.op)
            let needsDup = rule.op == "dup"
            if (needsNums || needsDup) && rg.rows * rg.cols <= 60000 {
                var counts: [String: Int] = [:]
                for r in rg.r0...rg.r1 {
                    for c in rg.c0...min(rg.c1, SheetRef.maxCols) {
                        if needsDup {
                            let t = calc.display(si, r, c).lowercased()
                            if !t.isEmpty { counts[t, default: 0] += 1 }
                        } else if case .num(let d) = calc.value(si, r, c) { nums.append(d) }
                    }
                }
                if needsDup { p.dups = Set(counts.filter { $0.value > 1 }.map { $0.key }) }
            }
            if !nums.isEmpty {
                p.lo = nums.min() ?? 0; p.hi = nums.max() ?? 0; p.mid = nums.sorted()[nums.count / 2]
                let n = max(1, Int(p.v1n ?? 3))
                let sorted = nums.sorted()
                if rule.op == "top" { p.threshold = sorted[max(0, sorted.count - n)] }
                if rule.op == "bottom" { p.threshold = sorted[min(sorted.count - 1, n - 1)] }
            }
            items.append(p)
        }
    }

    private func mix(_ a: UIColor, _ b: UIColor, _ t: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let k = min(max(t, 0), 1)
        return UIColor(red: r1 + (r2 - r1) * k, green: g1 + (g2 - g1) * k, blue: b1 + (b2 - b1) * k, alpha: 1)
    }

    func style(_ r: Int, _ c: Int, _ v: Val, text: String) -> CondStyle? {
        var out = CondStyle()
        var hit = false
        var num: Double?
        if case .num(let d) = v { num = d }
        for p in items where p.range.contains(r, c) {
            var match = false
            let rule = p.rule
            switch rule.op {
            case "gt", "ge", "lt", "le", "eq", "ne":
                if let d = num, let t = p.v1n {
                    switch rule.op {
                    case "gt": match = d > t
                    case "ge": match = d >= t
                    case "lt": match = d < t
                    case "le": match = d <= t
                    case "eq": match = d == t
                    default: match = d != t
                    }
                } else if rule.op == "eq" { match = text.caseInsensitiveCompare(rule.v1) == .orderedSame }
                else if rule.op == "ne" { match = text.caseInsensitiveCompare(rule.v1) != .orderedSame }
            case "between":
                if let d = num, let a = p.v1n, let b = p.v2n { match = d >= min(a, b) && d <= max(a, b) }
            case "contains": match = !rule.v1.isEmpty && text.range(of: rule.v1, options: .caseInsensitive) != nil
            case "empty": match = text.isEmpty
            case "notempty": match = !text.isEmpty
            case "dup": match = !text.isEmpty && p.dups.contains(text.lowercased())
            case "top": if let d = num { match = d >= p.threshold }
            case "bottom": if let d = num { match = d <= p.threshold }
            case "scale2":
                if let d = num, p.hi > p.lo {
                    out.bg = mix(.white, UIColor(sheetHex: rule.bg) ?? UIColor(sheetHex: "#63BE7B")!, CGFloat((d - p.lo) / (p.hi - p.lo)))
                    hit = true
                }
            case "scale3":
                if let d = num, p.hi > p.lo {
                    let low = UIColor(sheetHex: "#F8696B")!, mid = UIColor(sheetHex: "#FFEB84")!, high = UIColor(sheetHex: "#63BE7B")!
                    let t = CGFloat((d - p.lo) / (p.hi - p.lo))
                    out.bg = t < 0.5 ? mix(low, mid, t * 2) : mix(mid, high, (t - 0.5) * 2)
                    hit = true
                }
            case "databar":
                if let d = num, p.hi > min(0, p.lo) {
                    let base = min(0, p.lo)
                    out.bar = (CGFloat((d - base) / (p.hi - base)), UIColor(sheetHex: rule.bg) ?? UIColor(sheetHex: "#58A6FF")!)
                    hit = true
                }
            default: break
            }
            if match {
                hit = true
                if out.bg == nil { out.bg = UIColor(sheetHex: rule.bg) }
                if out.tc == nil { out.tc = UIColor(sheetHex: rule.tc) }
                if rule.bold { out.bold = true }
            }
        }
        return hit ? out : nil
    }
}

// MARK: - Canvas

final class SheetCanvas: UIView {
    enum Mode { case cells, headers }
    let mode: Mode
    weak var vc: SheetViewController?
    private var fontCache: [String: UIFont] = [:]

    init(mode: Mode) {
        self.mode = mode
        super.init(frame: .zero)
        backgroundColor = mode == .cells ? .systemBackground : .clear
        isOpaque = mode == .cells
        contentMode = .redraw
        isUserInteractionEnabled = mode == .cells
    }
    required init?(coder: NSCoder) { fatalError() }

    private func font(_ size: CGFloat, bold: Bool, italic: Bool) -> UIFont {
        let key = "\(size)|\(bold)|\(italic)"
        if let f = fontCache[key] { return f }
        var f = UIFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
        if italic, let d = f.fontDescriptor.withSymbolicTraits(bold ? [.traitBold, .traitItalic] : [.traitItalic]) { f = UIFont(descriptor: d, size: size) }
        fontCache[key] = f
        return f
    }

    override func draw(_ rect: CGRect) {
        guard let vc = vc else { return }
        if mode == .cells { drawCells(vc) } else { drawHeaders(vc) }
    }

    // MARK: ô

    private func drawCells(_ vc: SheetViewController) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let L = vc.layout
        let sh = vc.doc.sheet
        let calc = vc.doc.calc
        let si = vc.doc.activeIndex
        UIColor.systemBackground.setFill()
        ctx.fill(bounds)
        let fc = L.freezeC, fr = L.freezeR
        let x0 = L.hw + L.colX[fc], y0 = L.hh + L.rowY[fr]
        let sc = L.visibleCols(start: fc, width: bounds.width)
        let srows = L.visibleRows(start: fr, height: bounds.height)
        let quads: [(CGRect, Range<Int>, Range<Int>)] = [
            (CGRect(x: x0, y: y0, width: max(0, bounds.width - x0), height: max(0, bounds.height - y0)), sc, srows),
            (CGRect(x: x0, y: L.hh, width: max(0, bounds.width - x0), height: max(0, y0 - L.hh)), sc, 0..<fr),
            (CGRect(x: L.hw, y: y0, width: max(0, x0 - L.hw), height: max(0, bounds.height - y0)), 0..<fc, srows),
            (CGRect(x: L.hw, y: L.hh, width: max(0, x0 - L.hw), height: max(0, y0 - L.hh)), 0..<fc, 0..<fr),
        ]
        let scale = L.zoom
        for q in quads where q.0.width > 0 && q.0.height > 0 && !q.1.isEmpty && !q.2.isEmpty {
            ctx.saveGState()
            ctx.clip(to: q.0)
            var done = Set<String>()
            for r in q.2 {
                for c in q.1 {
                    var rr = r, cc = c
                    var rect = L.cellRect(r, c)
                    if let m = L.mergeMap[r * 256 + c] {
                        if done.contains(m.a1) { continue }
                        done.insert(m.a1)
                        rr = m.r0; cc = m.c0
                        rect = L.rangeRect(m)
                    }
                    if rect.width <= 0 || rect.height <= 0 { continue }
                    drawCell(ctx, vc, sh, calc, si, rr, cc, rect, scale)
                }
            }
            ctx.restoreGState()
        }
        // đường chia vùng cố định
        if fc > 0 || fr > 0 {
            UIColor.systemGray.setStroke()
            ctx.setLineWidth(1.5)
            if fc > 0 { ctx.move(to: CGPoint(x: x0, y: L.hh)); ctx.addLine(to: CGPoint(x: x0, y: bounds.height)) }
            if fr > 0 { ctx.move(to: CGPoint(x: L.hw, y: y0)); ctx.addLine(to: CGPoint(x: bounds.width, y: y0)) }
            ctx.strokePath()
        }
        drawSelection(ctx, vc)
    }

    private func drawCell(_ ctx: CGContext, _ vc: SheetViewController, _ sh: SheetData, _ calc: SheetCalc, _ si: Int,
                          _ r: Int, _ c: Int, _ rect: CGRect, _ scale: CGFloat) {
        let fmt = sh.format(r, c)
        let value = calc.value(si, r, c)
        let text = calc.display(si, r, c)
        var cs: CondStyle?
        if let eng = vc.cond { cs = eng.style(r, c, value, text: text) }
        if let bg = cs?.bg ?? UIColor(sheetHex: fmt.bg) {
            bg.setFill()
            ctx.fill(rect)
        }
        if let bar = cs?.bar {
            bar.1.withAlphaComponent(0.55).setFill()
            ctx.fill(CGRect(x: rect.minX + 1, y: rect.minY + 3, width: max(1, (rect.width - 2) * bar.0), height: rect.height - 6))
        }
        if sh.showGrid {
            UIColor.separator.setStroke()
            ctx.setLineWidth(0.5)
            ctx.move(to: CGPoint(x: rect.maxX - 0.25, y: rect.minY)); ctx.addLine(to: CGPoint(x: rect.maxX - 0.25, y: rect.maxY))
            ctx.move(to: CGPoint(x: rect.minX, y: rect.maxY - 0.25)); ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 0.25))
            ctx.strokePath()
        }
        if let bd = fmt.bd, bd > 0 {
            UIColor.label.setStroke()
            ctx.setLineWidth(1.2)
            let inset = rect.insetBy(dx: 0.6, dy: 0.6)
            switch bd {
            case 1, 6: ctx.stroke(inset)
            case 2: ctx.move(to: CGPoint(x: rect.minX, y: rect.maxY - 0.6)); ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 0.6)); ctx.strokePath()
            case 3: ctx.move(to: CGPoint(x: rect.minX, y: rect.minY + 0.6)); ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + 0.6)); ctx.strokePath()
            case 4: ctx.move(to: CGPoint(x: rect.minX + 0.6, y: rect.minY)); ctx.addLine(to: CGPoint(x: rect.minX + 0.6, y: rect.maxY)); ctx.strokePath()
            default: ctx.move(to: CGPoint(x: rect.maxX - 0.6, y: rect.minY)); ctx.addLine(to: CGPoint(x: rect.maxX - 0.6, y: rect.maxY)); ctx.strokePath()
            }
        }
        if text.isEmpty { return }
        let bold = (fmt.b ?? false) || (cs?.bold ?? false)
        let size = CGFloat(fmt.fs ?? 13) * scale
        if size < 5 { return }
        var color = cs?.tc ?? UIColor(sheetHex: fmt.tc) ?? UIColor.label
        var align = fmt.al ?? 0
        if align == 0 {
            switch value {
            case .num: align = 3
            case .bool, .err: align = 2
            default: align = 1
            }
        }
        if case .err = value { color = .systemRed }
        let para = NSMutableParagraphStyle()
        para.alignment = align == 3 ? .right : (align == 2 ? .center : .left)
        let wrap = fmt.wrap ?? false
        para.lineBreakMode = wrap ? .byWordWrapping : .byTruncatingTail
        var attrs: [NSAttributedString.Key: Any] = [.font: font(size, bold: bold, italic: fmt.i ?? false), .foregroundColor: color, .paragraphStyle: para]
        if fmt.u == true { attrs[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if fmt.s == true { attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        let area = rect.insetBy(dx: 4, dy: 1)
        let ns = text as NSString
        let h: CGFloat
        if wrap { h = min(area.height, ns.boundingRect(with: CGSize(width: area.width, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin, attributes: attrs, context: nil).height) }
        else { h = ns.size(withAttributes: attrs).height }
        var y = area.minY + (area.height - h) / 2
        if fmt.va == 1 { y = area.minY } else if fmt.va == 3 { y = area.maxY - h }
        ctx.saveGState()
        ctx.clip(to: rect.insetBy(dx: 1, dy: 0))
        ns.draw(with: CGRect(x: area.minX, y: y, width: area.width, height: h + 1), options: wrap ? .usesLineFragmentOrigin : [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: attrs, context: nil)
        ctx.restoreGState()
    }

    private func drawSelection(_ ctx: CGContext, _ vc: SheetViewController) {
        let L = vc.layout
        let tint = vc.view.tintColor ?? .systemBlue
        ctx.saveGState()
        ctx.clip(to: CGRect(x: L.hw, y: L.hh, width: max(0, bounds.width - L.hw), height: max(0, bounds.height - L.hh)))
        let sr = L.rangeRect(vc.sel)
        tint.withAlphaComponent(0.10).setFill()
        ctx.fill(sr)
        var activeRect = L.cellRect(vc.active.r, vc.active.c)
        if let m = L.mergeMap[vc.active.r * 256 + vc.active.c] { activeRect = L.rangeRect(m) }
        tint.setStroke()
        if !vc.sel.isSingle {
            ctx.setLineWidth(1.5)
            ctx.stroke(sr.insetBy(dx: 0.75, dy: 0.75))
        }
        ctx.setLineWidth(2.2)
        ctx.stroke(activeRect.insetBy(dx: 1.1, dy: 1.1))
        // tay nắm kéo rộng vùng chọn
        if !vc.isEditingCell {
            for p in [CGPoint(x: sr.minX, y: sr.minY), CGPoint(x: sr.maxX, y: sr.maxY)] {
                let o = CGRect(x: p.x - 5.5, y: p.y - 5.5, width: 11, height: 11)
                UIColor.white.setFill(); ctx.fillEllipse(in: o)
                tint.setStroke(); ctx.setLineWidth(2); ctx.strokeEllipse(in: o.insetBy(dx: 1, dy: 1))
            }
        }
        ctx.restoreGState()
    }

    // MARK: tiêu đề

    private func drawHeaders(_ vc: SheetViewController) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let L = vc.layout
        let sh = vc.doc.sheet
        let tint = vc.view.tintColor ?? .systemBlue
        let fc = L.freezeC, fr = L.freezeR
        let x0 = L.hw + L.colX[fc], y0 = L.hh + L.rowY[fr]
        let sc = L.visibleCols(start: fc, width: bounds.width)
        let srows = L.visibleRows(start: fr, height: bounds.height)
        UIColor.secondarySystemBackground.setFill()
        ctx.fill(CGRect(x: 0, y: 0, width: bounds.width, height: L.hh))
        ctx.fill(CGRect(x: 0, y: 0, width: L.hw, height: bounds.height))
        let f = UIFont.systemFont(ofSize: 12, weight: .medium)
        let fb = UIFont.systemFont(ofSize: 12, weight: .bold)
        let para = NSMutableParagraphStyle(); para.alignment = .center
        func label(_ s: String, _ rect: CGRect, _ selected: Bool) {
            if selected { tint.withAlphaComponent(0.2).setFill(); ctx.fill(rect) }
            let attrs: [NSAttributedString.Key: Any] = [.font: selected ? fb : f, .foregroundColor: selected ? tint : UIColor.secondaryLabel, .paragraphStyle: para]
            let h = (s as NSString).size(withAttributes: attrs).height
            (s as NSString).draw(in: CGRect(x: rect.minX, y: rect.minY + (rect.height - h) / 2, width: rect.width, height: h), withAttributes: attrs)
            UIColor.separator.setStroke(); ctx.setLineWidth(0.5)
            ctx.move(to: CGPoint(x: rect.maxX - 0.25, y: rect.minY)); ctx.addLine(to: CGPoint(x: rect.maxX - 0.25, y: rect.maxY))
            ctx.move(to: CGPoint(x: rect.minX, y: rect.maxY - 0.25)); ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 0.25))
            ctx.strokePath()
        }
        func cols(_ range: Range<Int>, clip: CGRect) {
            guard clip.width > 0 else { return }
            ctx.saveGState(); ctx.clip(to: clip)
            for c in range {
                let w = L.colX[c + 1] - L.colX[c]
                if w <= 0 { continue }
                let rect = CGRect(x: L.screenX(c), y: 0, width: w, height: L.hh)
                label(SheetRef.colName(c) + (sh.filterCol == c ? " ▾" : ""), rect, c >= vc.sel.c0 && c <= vc.sel.c1)
            }
            ctx.restoreGState()
        }
        func rows(_ range: Range<Int>, clip: CGRect) {
            guard clip.height > 0 else { return }
            ctx.saveGState(); ctx.clip(to: clip)
            for r in range {
                let h = L.rowY[r + 1] - L.rowY[r]
                if h <= 0 { continue }
                let rect = CGRect(x: 0, y: L.screenY(r), width: L.hw, height: h)
                label(String(r + 1), rect, r >= vc.sel.r0 && r <= vc.sel.r1)
            }
            ctx.restoreGState()
        }
        cols(sc, clip: CGRect(x: x0, y: 0, width: max(0, bounds.width - x0), height: L.hh))
        cols(0..<fc, clip: CGRect(x: L.hw, y: 0, width: max(0, x0 - L.hw), height: L.hh))
        rows(srows, clip: CGRect(x: 0, y: y0, width: L.hw, height: max(0, bounds.height - y0)))
        rows(0..<fr, clip: CGRect(x: 0, y: L.hh, width: L.hw, height: max(0, y0 - L.hh)))
        // góc
        UIColor.tertiarySystemBackground.setFill()
        ctx.fill(CGRect(x: 0, y: 0, width: L.hw, height: L.hh))
        let tri = UIBezierPath()
        tri.move(to: CGPoint(x: L.hw - 6, y: 6)); tri.addLine(to: CGPoint(x: L.hw - 6, y: L.hh - 6)); tri.addLine(to: CGPoint(x: 8, y: L.hh - 6)); tri.close()
        UIColor.tertiaryLabel.setFill(); tri.fill()
        UIColor.separator.setStroke()
        ctx.setLineWidth(0.5)
        ctx.stroke(CGRect(x: 0, y: 0, width: L.hw, height: L.hh))
    }
}
