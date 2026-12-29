// SheetChart.swift — lấy dữ liệu biểu đồ từ vùng ô và tự vẽ bằng UIKit/CoreGraphics (không dùng thư viện ngoài):
// cột, thanh ngang, đường, vùng, tròn, vành khuyên, phân tán, bong bóng, radar, histogram, kết hợp, thác nước, đồng hồ đo.
// Chưa build/kiểm chứng.

import UIKit

// MARK: - Dữ liệu

struct ChartSeriesData {
    var name: String
    var values: [Double?]
}

struct ChartData {
    var labels: [String] = []
    var series: [ChartSeriesData] = []
    var xs: [Double]? = nil          // phân tán / bong bóng
    var sizes: [Double]? = nil       // bong bóng
    var isEmpty: Bool { series.isEmpty || series.allSatisfy { $0.values.compactMap { $0 }.isEmpty } }
}

enum ChartPalette {
    static let names = ["Mặc định", "Pastel", "Đậm", "Xanh lá", "Ấm", "Xám xanh"]
    static let sets: [[String]] = [
        ["#4C78A8", "#F58518", "#54A24B", "#E45756", "#72B7B2", "#EECA3B", "#B279A2", "#FF9DA6", "#9D755D", "#BAB0AC"],
        ["#A6CEE3", "#FDBF6F", "#B2DF8A", "#FB9A99", "#CAB2D6", "#FFFF99", "#8DD3C7", "#FCCDE5", "#D9D9D9", "#BC80BD"],
        ["#1F77B4", "#D62728", "#2CA02C", "#FF7F0E", "#9467BD", "#8C564B", "#E377C2", "#17BECF", "#BCBD22", "#7F7F7F"],
        ["#0B3D20", "#14633A", "#1F8A4C", "#35A862", "#5CC080", "#8AD6A4", "#B4E8C6", "#D8F3E1", "#2E7D5B", "#7BC8A4"],
        ["#8C2D04", "#CC4C02", "#EC7014", "#FE9929", "#FEC44F", "#FEE391", "#D95F0E", "#993404", "#FB6A4A", "#FCAE91"],
        ["#2C3E50", "#34495E", "#5D6D7E", "#85929E", "#AEB6BF", "#566573", "#1B4F72", "#2874A6", "#5499C7", "#A9CCE3"],
    ]
    static func color(_ palette: Int, _ i: Int) -> UIColor {
        let set = sets[min(max(palette, 0), sets.count - 1)]
        return UIColor(sheetHex: set[i % set.count]) ?? .systemBlue
    }
}

enum ChartDataBuilder {
    static func build(_ spec: ChartSpec, book: Workbook, calc: SheetCalc, hostSheet: Int) -> ChartData {
        let si = spec.sheet.isEmpty ? hostSheet : (book.sheetIndex(named: spec.sheet) ?? hostSheet)
        var cols: [[CellRef]] = []
        var rowCount = 0
        for part in spec.range.split(separator: ",") {
            guard let rg = SheetRef.parseRange(part.trimmingCharacters(in: .whitespaces)) else { continue }
            if cols.isEmpty { rowCount = rg.rows }
            for c in rg.c0...rg.c1 {
                var col: [CellRef] = []
                for k in 0..<rowCount { col.append(CellRef(r: rg.r0 + k, c: c)) }
                cols.append(col)
            }
        }
        guard !cols.isEmpty, rowCount > 0 else { return ChartData() }

        let seriesCount = spec.rowsAsSeries ? rowCount : cols.count
        let catCount = spec.rowsAsSeries ? cols.count : rowCount
        func ref(_ i: Int, _ j: Int) -> CellRef { spec.rowsAsSeries ? cols[j][i] : cols[i][j] }
        func num(_ i: Int, _ j: Int) -> Double? {
            let r = ref(i, j)
            if case .num(let d) = calc.value(si, r.r, r.c) { return d }
            return nil
        }
        func text(_ i: Int, _ j: Int) -> String {
            let r = ref(i, j)
            return calc.display(si, r.r, r.c)
        }

        let startCat = spec.headerRow && catCount > 1 ? 1 : 0
        let startSeries = spec.labelCol && seriesCount > 1 ? 1 : 0
        var out = ChartData()
        for j in startCat..<catCount {
            out.labels.append(startSeries == 1 ? text(0, j) : String(j - startCat + 1))
        }
        if spec.kind == .scatter || spec.kind == .bubble {
            if startSeries == 1 {
                out.xs = (startCat..<catCount).map { num(0, $0) ?? Double($0 - startCat + 1) }
            } else {
                out.xs = (startCat..<catCount).map { Double($0 - startCat + 1) }
            }
        }
        for i in startSeries..<seriesCount {
            let name = spec.headerRow && catCount > 1 ? text(i, 0) : "Chuỗi \(i - startSeries + 1)"
            out.series.append(ChartSeriesData(name: name, values: (startCat..<catCount).map { num(i, $0) }))
        }
        if spec.kind == .bubble, out.series.count >= 2 {
            out.sizes = out.series[1].values.map { $0 ?? 1 }
            out.series.remove(at: 1)
        }
        if spec.kind == .histogram {
            var all: [Double] = []
            for s in out.series { all += s.values.compactMap { $0 } }
            let bins = max(2, min(spec.bins, 60))
            if let lo = all.min(), let hi = all.max() {
                let width = hi == lo ? 1 : (hi - lo) / Double(bins)
                var counts = [Double](repeating: 0, count: bins)
                for v in all {
                    var k = Int((v - lo) / width)
                    if k >= bins { k = bins - 1 }
                    counts[k] += 1
                }
                out.labels = (0..<bins).map { k in
                    let a = lo + Double(k) * width, b = a + width
                    return SheetFormat.general((a * 100).rounded() / 100) + "–" + SheetFormat.general((b * 100).rounded() / 100)
                }
                out.series = [ChartSeriesData(name: "Số lượng", values: counts.map { Optional($0) })]
            }
        }
        return out
    }
}

// MARK: - Vẽ

enum ChartRenderer {
    // MARK: tiện ích

    static func compact(_ d: Double) -> String {
        let a = abs(d)
        if a >= 1e9 { return trim(d / 1e9) + "B" }
        if a >= 1e6 { return trim(d / 1e6) + "M" }
        if a >= 1e4 { return trim(d / 1e3) + "K" }
        return trim(d)
    }
    private static func trim(_ d: Double) -> String {
        if d == d.rounded() { return String(Int64(d)) }
        var t = String(format: "%.2f", d)
        while t.hasSuffix("0") { t.removeLast() }
        if t.hasSuffix(".") { t.removeLast() }
        return t
    }

    private static func niceNum(_ x: Double, round: Bool) -> Double {
        if x <= 0 { return 1 }
        let e = floor(log10(x))
        let f = x / pow(10, e)
        let nf: Double
        if round { nf = f < 1.5 ? 1 : (f < 3 ? 2 : (f < 7 ? 5 : 10)) }
        else { nf = f <= 1 ? 1 : (f <= 2 ? 2 : (f <= 5 ? 5 : 10)) }
        return nf * pow(10, e)
    }

    static func niceScale(_ lo0: Double, _ hi0: Double, ticks: Int = 5) -> (min: Double, max: Double, step: Double) {
        var lo = lo0, hi = hi0
        if lo == hi {
            if lo == 0 { hi = 1 } else { let d = abs(lo) * 0.1; lo -= d; hi += d }
        }
        let range = niceNum(hi - lo, round: false)
        let step = niceNum(range / Double(max(2, ticks - 1)), round: true)
        return (floor(lo / step) * step, ceil(hi / step) * step, step)
    }

    private static func isDark(_ c: UIColor) -> Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return 0.299 * r + 0.587 * g + 0.114 * b < 0.5
    }

    private static func drawText(_ s: String, at p: CGPoint, font: UIFont, color: UIColor, ax: CGFloat = 0, ay: CGFloat = 0) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let size = (s as NSString).size(withAttributes: attrs)
        (s as NSString).draw(at: CGPoint(x: p.x - size.width * ax, y: p.y - size.height * ay), withAttributes: attrs)
    }
    private static func textSize(_ s: String, _ font: UIFont) -> CGSize {
        (s as NSString).size(withAttributes: [.font: font])
    }
    private static func clip(_ s: String, _ font: UIFont, _ maxW: CGFloat) -> String {
        if textSize(s, font).width <= maxW { return s }
        var t = s
        while t.count > 1 && textSize(t + "…", font).width > maxW { t.removeLast() }
        return t + "…"
    }

    // MARK: điểm vào

    static func image(spec: ChartSpec, data: ChartData, size: CGSize, scale: CGFloat = 2) -> UIImage {
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = scale
        return UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
            draw(spec: spec, data: data, rect: CGRect(origin: .zero, size: size))
        }
    }

    static func draw(spec: ChartSpec, data: ChartData, rect: CGRect) {
        let bg = UIColor(sheetHex: spec.bg) ?? .white
        bg.setFill()
        UIBezierPath(roundedRect: rect, cornerRadius: 8).fill()
        let dark = isDark(bg)
        let ink: UIColor = dark ? UIColor(white: 0.92, alpha: 1) : UIColor(white: 0.15, alpha: 1)
        let sub: UIColor = dark ? UIColor(white: 0.65, alpha: 1) : UIColor(white: 0.4, alpha: 1)
        let gridColor: UIColor = dark ? UIColor(white: 1, alpha: 0.12) : UIColor(white: 0, alpha: 0.10)
        let fs = CGFloat(spec.fontScale)
        let font = UIFont.systemFont(ofSize: 11 * fs)
        var area = rect.insetBy(dx: 10, dy: 8)

        if !spec.title.isEmpty {
            let tf = UIFont.systemFont(ofSize: CGFloat(spec.titleSize) * fs, weight: .semibold)
            drawText(clip(spec.title, tf, area.width), at: CGPoint(x: rect.midX, y: area.minY), font: tf, color: ink, ax: 0.5)
            area.origin.y += CGFloat(spec.titleSize) * fs + 10
            area.size.height -= CGFloat(spec.titleSize) * fs + 10
        }
        if data.isEmpty {
            drawText("Chưa có dữ liệu — kiểm tra vùng \(spec.range)", at: CGPoint(x: rect.midX, y: rect.midY), font: font, color: sub, ax: 0.5, ay: 0.5)
            return
        }

        // Chú giải
        let pieLike = spec.kind == .pie || spec.kind == .donut
        let legendNames: [String] = pieLike ? data.labels : data.series.map { $0.name }
        var legendPos = spec.legend
        if spec.kind == .gauge || spec.kind == .histogram || spec.kind == .waterfall { legendPos = "none" }
        if !pieLike && data.series.count <= 1 && spec.kind != .combo { if legendPos != "none" && spec.legend == "bottom" { legendPos = "none" } }
        if legendPos != "none" && !legendNames.isEmpty {
            area = drawLegend(names: legendNames, palette: spec.palette, font: font, ink: ink, area: area, position: legendPos,
                              swatchLine: spec.kind == .line)
        }

        switch spec.kind {
        case .pie, .donut: drawPie(spec, data, area, font, ink, bg)
        case .radar: drawRadar(spec, data, area, font, ink, sub, gridColor)
        case .gauge: drawGauge(spec, data, area, font, ink, sub)
        case .bar: drawHBars(spec, data, area, font, ink, sub, gridColor)
        default: drawCartesian(spec, data, area, font, ink, sub, gridColor)
        }
    }

    // MARK: chú giải

    private static func drawLegend(names: [String], palette: Int, font: UIFont, ink: UIColor, area: CGRect, position: String, swatchLine: Bool) -> CGRect {
        var out = area
        let sw: CGFloat = 10, gap: CGFloat = 6, pad: CGFloat = 14
        let lineH = font.lineHeight + 4
        if position == "right" {
            let maxW = min(area.width * 0.35, names.map { textSize($0, font).width }.max() ?? 40)
            let x = area.maxX - maxW - sw - gap
            var y = area.minY + 4
            for (i, n) in names.enumerated() {
                if y + lineH > area.maxY { break }
                ChartPalette.color(palette, i).setFill()
                UIBezierPath(roundedRect: CGRect(x: x, y: y + (lineH - sw) / 2, width: sw, height: sw), cornerRadius: 2).fill()
                drawText(clip(n, font, maxW), at: CGPoint(x: x + sw + gap, y: y + 2), font: font, color: ink)
                y += lineH
            }
            out.size.width -= maxW + sw + gap + 12
            return out
        }
        // hàng ngang, xuống dòng khi hết chỗ
        var rows: [[(Int, String, CGFloat)]] = [[]]
        var rowW: CGFloat = 0
        for (i, n) in names.enumerated() {
            let t = clip(n, font, area.width * 0.45)
            let w = sw + gap + textSize(t, font).width
            if rowW + w > area.width && !rows[rows.count - 1].isEmpty { rows.append([]); rowW = 0 }
            rows[rows.count - 1].append((i, t, w))
            rowW += w + pad
        }
        let maxRows = 3
        let shown = Array(rows.prefix(maxRows))
        let totalH = CGFloat(shown.count) * lineH
        var y = position == "top" ? area.minY : area.maxY - totalH
        for row in shown {
            let total = row.reduce(CGFloat(0)) { $0 + $1.2 } + CGFloat(row.count - 1) * pad
            var x = area.midX - total / 2
            for (i, t, w) in row {
                ChartPalette.color(palette, i).setFill()
                if swatchLine { UIBezierPath(roundedRect: CGRect(x: x, y: y + lineH / 2 - 1.5, width: sw, height: 3), cornerRadius: 1.5).fill() }
                else { UIBezierPath(roundedRect: CGRect(x: x, y: y + (lineH - sw) / 2, width: sw, height: sw), cornerRadius: 2).fill() }
                drawText(t, at: CGPoint(x: x + sw + gap, y: y + 2), font: font, color: ink)
                x += w + pad
            }
            y += lineH
        }
        if position == "top" { out.origin.y += totalH + 4 }
        out.size.height -= totalH + 4
        return out
    }

    // MARK: tròn / vành khuyên

    private static func drawPie(_ spec: ChartSpec, _ data: ChartData, _ area: CGRect, _ font: UIFont, _ ink: UIColor, _ bg: UIColor) {
        guard let s = data.series.first else { return }
        let vals = s.values.map { max(0, $0 ?? 0) }
        let total = vals.reduce(0, +)
        guard total > 0 else { return }
        let radius = max(10, min(area.width, area.height) / 2 - (spec.labels ? 22 : 6))
        let c = CGPoint(x: area.midX, y: area.midY)
        var angle = -CGFloat.pi / 2
        for (i, v) in vals.enumerated() where v > 0 {
            let sweep = CGFloat(v / total) * 2 * .pi
            let path = UIBezierPath()
            path.move(to: c)
            path.addArc(withCenter: c, radius: radius, startAngle: angle, endAngle: angle + sweep, clockwise: true)
            path.close()
            ChartPalette.color(spec.palette, i).setFill()
            path.fill()
            bg.setStroke()
            path.lineWidth = 1.5
            path.stroke()
            if spec.labels || sweep > 0.35 {
                let mid = angle + sweep / 2
                let pct = String(format: "%.0f%%", v / total * 100)
                let inside = spec.kind == .donut || !spec.labels
                let rr = inside ? radius * (spec.kind == .donut ? (1 + CGFloat(spec.hole)) / 2 : 0.65) : radius + 12
                let p = CGPoint(x: c.x + cos(mid) * rr, y: c.y + sin(mid) * rr)
                let col: UIColor = inside ? .white : ink
                drawText(spec.labels && !inside ? pct + " " + compact(v) : pct, at: p, font: UIFont.systemFont(ofSize: font.pointSize - 1, weight: .medium), color: col, ax: 0.5, ay: 0.5)
            }
            angle += sweep
        }
        if spec.kind == .donut {
            let hole = radius * CGFloat(min(max(spec.hole, 0.2), 0.85))
            bg.setFill()
            UIBezierPath(arcCenter: c, radius: hole, startAngle: 0, endAngle: 2 * .pi, clockwise: true).fill()
            drawText(compact(total), at: c, font: UIFont.systemFont(ofSize: font.pointSize + 5, weight: .bold), color: ink, ax: 0.5, ay: 0.5)
        }
    }

    // MARK: radar

    private static func drawRadar(_ spec: ChartSpec, _ data: ChartData, _ area: CGRect, _ font: UIFont, _ ink: UIColor, _ sub: UIColor, _ grid: UIColor) {
        let n = data.labels.count
        guard n >= 3 else {
            drawText("Radar cần ít nhất 3 nhãn", at: CGPoint(x: area.midX, y: area.midY), font: font, color: sub, ax: 0.5, ay: 0.5)
            return
        }
        let all = data.series.flatMap { $0.values.compactMap { $0 } }
        let hi = max(all.max() ?? 1, 0.000001)
        let sc = niceScale(0, hi, ticks: 5)
        let radius = max(10, min(area.width, area.height) / 2 - 24)
        let c = CGPoint(x: area.midX, y: area.midY)
        func pt(_ k: Int, _ f: CGFloat) -> CGPoint {
            let a = -CGFloat.pi / 2 + CGFloat(k) / CGFloat(n) * 2 * .pi
            return CGPoint(x: c.x + cos(a) * radius * f, y: c.y + sin(a) * radius * f)
        }
        grid.setStroke()
        let rings = Int((sc.max / sc.step).rounded())
        for ring in 1...max(1, rings) {
            let p = UIBezierPath()
            for k in 0..<n { let q = pt(k, CGFloat(ring) / CGFloat(max(1, rings))); if k == 0 { p.move(to: q) } else { p.addLine(to: q) } }
            p.close(); p.lineWidth = 1; p.stroke()
            drawText(compact(sc.step * Double(ring)), at: CGPoint(x: c.x + 3, y: c.y - radius * CGFloat(ring) / CGFloat(max(1, rings)) - 1), font: UIFont.systemFont(ofSize: font.pointSize - 2), color: sub)
        }
        for k in 0..<n {
            let p = UIBezierPath(); p.move(to: c); p.addLine(to: pt(k, 1)); p.lineWidth = 1; p.stroke()
            let q = pt(k, 1.12)
            drawText(clip(data.labels[k], font, 70), at: q, font: font, color: ink, ax: 0.5, ay: 0.5)
        }
        for (i, s) in data.series.enumerated() {
            let col = ChartPalette.color(spec.palette, i)
            let p = UIBezierPath()
            for k in 0..<n {
                let v = (k < s.values.count ? s.values[k] : 0) ?? 0
                let q = pt(k, CGFloat(v / sc.max))
                if k == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            p.close()
            col.withAlphaComponent(0.22).setFill(); p.fill()
            col.setStroke(); p.lineWidth = 2; p.stroke()
            if spec.markers {
                for k in 0..<n {
                    let v = (k < s.values.count ? s.values[k] : 0) ?? 0
                    let q = pt(k, CGFloat(v / sc.max))
                    col.setFill()
                    UIBezierPath(arcCenter: q, radius: 3, startAngle: 0, endAngle: 2 * .pi, clockwise: true).fill()
                }
            }
        }
    }

    // MARK: đồng hồ đo

    private static func drawGauge(_ spec: ChartSpec, _ data: ChartData, _ area: CGRect, _ font: UIFont, _ ink: UIColor, _ sub: UIColor) {
        let value = data.series.first?.values.compactMap { $0 }.first ?? 0
        let maxV = spec.gaugeMax > 0 ? spec.gaugeMax : 100
        let frac = CGFloat(min(max(value / maxV, 0), 1))
        let radius = min(area.width / 2 - 8, area.height - 24)
        let c = CGPoint(x: area.midX, y: area.minY + radius + 10)
        let lw = max(10, radius * 0.22)
        let bands: [(CGFloat, CGFloat, String)] = [(0, 0.5, "#E45756"), (0.5, 0.8, "#EECA3B"), (0.8, 1, "#54A24B")]
        for b in bands {
            let p = UIBezierPath(arcCenter: c, radius: radius - lw / 2, startAngle: CGFloat.pi + b.0 * CGFloat.pi, endAngle: CGFloat.pi + b.1 * CGFloat.pi, clockwise: true)
            p.lineWidth = lw
            (UIColor(sheetHex: b.2) ?? .gray).withAlphaComponent(0.85).setStroke()
            p.stroke()
        }
        let a = CGFloat.pi + frac * CGFloat.pi
        let needle = UIBezierPath()
        needle.move(to: c)
        needle.addLine(to: CGPoint(x: c.x + cos(a) * (radius - lw), y: c.y + sin(a) * (radius - lw)))
        needle.lineWidth = 3; needle.lineCapStyle = .round
        ink.setStroke(); needle.stroke()
        ink.setFill()
        UIBezierPath(arcCenter: c, radius: 6, startAngle: 0, endAngle: 2 * .pi, clockwise: true).fill()
        drawText(SheetFormat.general((value * 100).rounded() / 100), at: CGPoint(x: c.x, y: c.y + 12), font: UIFont.systemFont(ofSize: font.pointSize + 9, weight: .bold), color: ink, ax: 0.5)
        drawText("0", at: CGPoint(x: c.x - radius + lw / 2, y: c.y + 4), font: font, color: sub, ax: 0.5)
        drawText(compact(maxV), at: CGPoint(x: c.x + radius - lw / 2, y: c.y + 4), font: font, color: sub, ax: 0.5)
    }

    // MARK: thanh ngang

    private static func drawHBars(_ spec: ChartSpec, _ data: ChartData, _ area: CGRect, _ font: UIFont, _ ink: UIColor, _ sub: UIColor, _ grid: UIColor) {
        let cats = data.labels.count
        guard cats > 0 else { return }
        let n = data.series.count
        let stackMode = spec.stacked || spec.percent
        var lo = 0.0, hi = 0.0
        for j in 0..<cats {
            if stackMode {
                var pos = 0.0, neg = 0.0
                for s in data.series { let v = (j < s.values.count ? s.values[j] : 0) ?? 0; if v >= 0 { pos += v } else { neg += v } }
                if spec.percent { hi = 100; lo = min(lo, 0) } else { hi = max(hi, pos); lo = min(lo, neg) }
            } else {
                for s in data.series { let v = (j < s.values.count ? s.values[j] : 0) ?? 0; hi = max(hi, v); lo = min(lo, v) }
            }
        }
        if let m = spec.ymin { lo = m }
        if let m = spec.ymax { hi = m }
        let sc = niceScale(lo, hi)
        let tickFont = UIFont.systemFont(ofSize: font.pointSize - 1)
        let labelW = min(area.width * 0.3, (data.labels.map { textSize($0, tickFont).width }.max() ?? 30) + 6)
        let bottomPad: CGFloat = spec.yTitle.isEmpty ? 18 : 34
        let plot = CGRect(x: area.minX + labelW + (spec.xTitle.isEmpty ? 0 : 16), y: area.minY + 4,
                          width: area.width - labelW - (spec.xTitle.isEmpty ? 0 : 16) - 10, height: area.height - bottomPad - 4)
        guard plot.width > 20, plot.height > 20 else { return }
        func xOf(_ v: Double) -> CGFloat { plot.minX + CGFloat((v - sc.min) / (sc.max - sc.min)) * plot.width }
        var t = sc.min
        while t <= sc.max + sc.step / 2 {
            let x = xOf(t)
            if spec.grid { grid.setStroke(); let p = UIBezierPath(); p.move(to: CGPoint(x: x, y: plot.minY)); p.addLine(to: CGPoint(x: x, y: plot.maxY)); p.lineWidth = 1; p.stroke() }
            drawText(compact(t) + (spec.percent ? "%" : ""), at: CGPoint(x: x, y: plot.maxY + 3), font: tickFont, color: sub, ax: 0.5)
            t += sc.step
        }
        let catH = plot.height / CGFloat(cats)
        let groupH = catH * 0.72
        let barH = stackMode ? groupH : groupH / CGFloat(max(1, n))
        for j in 0..<cats {
            let top = plot.minY + CGFloat(j) * catH + (catH - groupH) / 2
            drawText(clip(data.labels[j], tickFont, labelW - 4), at: CGPoint(x: plot.minX - 4, y: plot.minY + (CGFloat(j) + 0.5) * catH), font: tickFont, color: ink, ax: 1, ay: 0.5)
            var posAcc = 0.0, negAcc = 0.0
            var colTotal = 0.0
            if spec.percent { for s in data.series { colTotal += abs((j < s.values.count ? s.values[j] : 0) ?? 0) } }
            for (i, s) in data.series.enumerated() {
                var v = (j < s.values.count ? s.values[j] : 0) ?? 0
                if spec.percent && colTotal > 0 { v = v / colTotal * 100 }
                var a = 0.0, b = v
                if stackMode { if v >= 0 { a = posAcc; b = posAcc + v; posAcc = b } else { a = negAcc; b = negAcc + v; negAcc = b } }
                let y = stackMode ? top : top + CGFloat(i) * barH
                let r = CGRect(x: min(xOf(a), xOf(b)), y: y + (stackMode ? 0 : 1), width: abs(xOf(b) - xOf(a)), height: barH - (stackMode ? 0 : 2))
                ChartPalette.color(spec.palette, i).setFill()
                UIBezierPath(rect: r).fill()
                if spec.labels && r.width > 14 {
                    drawText(compact(v), at: CGPoint(x: stackMode ? r.midX : r.maxX + 3, y: r.midY), font: tickFont, color: stackMode ? .white : ink, ax: stackMode ? 0.5 : 0, ay: 0.5)
                }
            }
        }
        sub.setStroke()
        let axis = UIBezierPath(); axis.move(to: CGPoint(x: xOf(0), y: plot.minY)); axis.addLine(to: CGPoint(x: xOf(0), y: plot.maxY)); axis.lineWidth = 1; axis.stroke()
        if !spec.yTitle.isEmpty { drawText(spec.yTitle, at: CGPoint(x: plot.midX, y: area.maxY - font.lineHeight), font: font, color: sub, ax: 0.5) }
        if !spec.xTitle.isEmpty { drawRotated(spec.xTitle, center: CGPoint(x: area.minX + 6, y: plot.midY), font: font, color: sub) }
    }

    private static func drawRotated(_ s: String, center: CGPoint, font: UIFont, color: UIColor) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: -.pi / 2)
        drawText(s, at: .zero, font: font, color: color, ax: 0.5, ay: 0.5)
        ctx.restoreGState()
    }

    // MARK: đồ thị toạ độ (cột, đường, vùng, kết hợp, phân tán, bong bóng, histogram, thác nước)

    private static func drawCartesian(_ spec: ChartSpec, _ data: ChartData, _ area: CGRect, _ font: UIFont, _ ink: UIColor, _ sub: UIColor, _ gridColor: UIColor) {
        let kind = spec.kind
        let scatterLike = kind == .scatter || kind == .bubble
        let cats = scatterLike ? (data.xs?.count ?? 0) : data.labels.count
        guard cats > 0 else { return }
        let n = data.series.count
        let stackMode = (spec.stacked || spec.percent) && (kind == .column || kind == .area || kind == .histogram)
        let tickFont = UIFont.systemFont(ofSize: font.pointSize - 1)

        // Giá trị đã chuẩn hoá theo kiểu xếp chồng
        var lo = Double.greatestFiniteMagnitude, hi = -Double.greatestFiniteMagnitude
        var bases = [[Double]](repeating: [Double](repeating: 0, count: cats), count: n)
        var tops = [[Double]](repeating: [Double](repeating: 0, count: cats), count: n)
        var waterfallTotals: [Double] = []
        if kind == .waterfall, let s = data.series.first {
            var acc = 0.0
            for j in 0..<cats {
                let v = (j < s.values.count ? s.values[j] : 0) ?? 0
                bases[0][j] = acc; acc += v; tops[0][j] = acc
                lo = min(lo, bases[0][j], tops[0][j]); hi = max(hi, bases[0][j], tops[0][j])
            }
            waterfallTotals = [acc]
            lo = min(lo, 0); hi = max(hi, 0)
        } else {
            for j in 0..<cats {
                var pos = 0.0, neg = 0.0, total = 0.0
                if spec.percent { for s in data.series { total += abs((j < s.values.count ? s.values[j] : 0) ?? 0) } }
                for (i, s) in data.series.enumerated() {
                    var v = (j < s.values.count ? s.values[j] : 0) ?? 0
                    if spec.percent && total > 0 { v = v / total * 100 }
                    if stackMode {
                        if v >= 0 { bases[i][j] = pos; pos += v; tops[i][j] = pos } else { bases[i][j] = neg; neg += v; tops[i][j] = neg }
                    } else { bases[i][j] = 0; tops[i][j] = v }
                    lo = min(lo, tops[i][j], bases[i][j]); hi = max(hi, tops[i][j], bases[i][j])
                }
            }
        }
        if lo == Double.greatestFiniteMagnitude { lo = 0; hi = 1 }
        let needZero = kind == .column || kind == .histogram || kind == .combo || kind == .area || kind == .waterfall
        if needZero { lo = min(lo, 0); hi = max(hi, 0) }
        if spec.percent && stackMode { hi = 100 }
        if let m = spec.ymin { lo = m }
        if let m = spec.ymax { hi = m }
        if hi <= lo { hi = lo + 1 }

        var sc = niceScale(lo, hi)
        var useLog = spec.logY && lo >= 0
        var logLo = 0.0, logHi = 1.0
        if useLog {
            let positives = (0..<n).flatMap { i in (0..<cats).map { tops[i][$0] } }.filter { $0 > 0 }
            if let mn = positives.min(), let mx = positives.max() {
                logLo = floor(log10(mn)); logHi = ceil(log10(max(mx, mn * 1.0001)))
                if logHi <= logLo { logHi = logLo + 1 }
                sc = (pow(10, logLo), pow(10, logHi), 0)
            } else { useLog = false }
        }
        func yFrac(_ v: Double) -> CGFloat {
            if useLog { return v <= 0 ? 0 : CGFloat((log10(v) - logLo) / (logHi - logLo)) }
            return CGFloat((v - sc.min) / (sc.max - sc.min))
        }

        // Nhãn trục X
        var scatterXs: (min: Double, max: Double, step: Double)?
        var xLabels: [String] = data.labels
        if scatterLike, let xs = data.xs, let mn = xs.min(), let mx = xs.max() {
            scatterXs = niceScale(mn, mx)
            xLabels = []
        }
        let yTickLabels: [String] = {
            var out: [String] = []
            if useLog { for e in Int(logLo)...Int(logHi) { out.append(compact(pow(10, Double(e)))) } }
            else { var t = sc.min; while t <= sc.max + sc.step / 2 { out.append(compact(t) + (spec.percent && stackMode ? "%" : "")); t += sc.step } }
            return out
        }()
        let leftW = (yTickLabels.map { textSize($0, tickFont).width }.max() ?? 20) + 8
        let yTitleW: CGFloat = spec.yTitle.isEmpty ? 0 : 16
        var plotLeft = area.minX + leftW + yTitleW
        var plotRight = area.maxX - 10
        if plotRight - plotLeft < 40 { plotLeft = area.minX + 30; plotRight = area.maxX - 4 }
        let catW0 = (plotRight - plotLeft) / CGFloat(max(1, cats))
        let widest = xLabels.map { textSize($0, tickFont).width }.max() ?? 0
        let rotate = !scatterLike && widest > catW0 - 4 && cats > 1
        let xLabelH: CGFloat = scatterLike ? 16 : (rotate ? min(60, widest * 0.72 + 8) : 18)
        let xTitleH: CGFloat = spec.xTitle.isEmpty ? 0 : 16
        let plot = CGRect(x: plotLeft, y: area.minY + 10, width: plotRight - plotLeft, height: area.height - 10 - xLabelH - xTitleH - 2)
        guard plot.width > 20, plot.height > 20 else { return }

        // Lưới ngang + nhãn Y
        let tickCount = yTickLabels.count
        for k in 0..<tickCount {
            let frac: CGFloat = useLog ? CGFloat(k) / CGFloat(max(1, tickCount - 1)) : yFrac(sc.min + sc.step * Double(k))
            let y = plot.maxY - frac * plot.height
            if spec.grid {
                gridColor.setStroke()
                let p = UIBezierPath(); p.move(to: CGPoint(x: plot.minX, y: y)); p.addLine(to: CGPoint(x: plot.maxX, y: y)); p.lineWidth = 1; p.stroke()
            }
            drawText(yTickLabels[k], at: CGPoint(x: plot.minX - 5, y: y), font: tickFont, color: sub, ax: 1, ay: 0.5)
        }
        // Lưới dọc cho phân tán
        func xOfScatter(_ v: Double) -> CGFloat {
            guard let sx = scatterXs else { return plot.minX }
            return plot.minX + CGFloat((v - sx.min) / (sx.max - sx.min)) * plot.width
        }
        if let sx = scatterXs {
            var t = sx.min
            while t <= sx.max + sx.step / 2 {
                let x = xOfScatter(t)
                if spec.grid { gridColor.setStroke(); let p = UIBezierPath(); p.move(to: CGPoint(x: x, y: plot.minY)); p.addLine(to: CGPoint(x: x, y: plot.maxY)); p.lineWidth = 1; p.stroke() }
                drawText(compact(t), at: CGPoint(x: x, y: plot.maxY + 3), font: tickFont, color: sub, ax: 0.5)
                t += sx.step
            }
        }
        // Đường gốc
        sub.setStroke()
        let zeroFrac = useLog ? 0 : yFrac(0)
        let zeroY = plot.maxY - min(max(zeroFrac, 0), 1) * plot.height
        let base = UIBezierPath(); base.move(to: CGPoint(x: plot.minX, y: zeroY)); base.addLine(to: CGPoint(x: plot.maxX, y: zeroY)); base.lineWidth = 1; base.stroke()

        let catW = plot.width / CGFloat(max(1, cats))
        func cx(_ j: Int) -> CGFloat { plot.minX + (CGFloat(j) + 0.5) * catW }
        func yOf(_ v: Double) -> CGFloat { plot.maxY - min(max(yFrac(v), -0.05), 1.05) * plot.height }

        // Nhãn trục X
        if !scatterLike {
            let step = rotate ? 1 : max(1, Int(ceil((widest + 6) / catW)))
            for j in stride(from: 0, to: cats, by: step) {
                let lab = j < xLabels.count ? xLabels[j] : ""
                if rotate, let ctx = UIGraphicsGetCurrentContext() {
                    ctx.saveGState()
                    ctx.translateBy(x: cx(j), y: plot.maxY + 4)
                    ctx.rotate(by: -.pi / 4)
                    drawText(clip(lab, tickFont, 90), at: .zero, font: tickFont, color: ink, ax: 1, ay: 0.3)
                    ctx.restoreGState()
                } else {
                    drawText(clip(lab, tickFont, catW * CGFloat(step) - 2), at: CGPoint(x: cx(j), y: plot.maxY + 4), font: tickFont, color: ink, ax: 0.5)
                }
            }
        }
        if !spec.xTitle.isEmpty { drawText(spec.xTitle, at: CGPoint(x: plot.midX, y: area.maxY - 14), font: font, color: sub, ax: 0.5) }
        if !spec.yTitle.isEmpty { drawRotated(spec.yTitle, center: CGPoint(x: area.minX + 7, y: plot.midY), font: font, color: sub) }

        // Cột
        func drawColumns(_ seriesIdx: [Int]) {
            let m = seriesIdx.count
            let groupW = catW * (kind == .histogram ? 0.96 : 0.74)
            let barW = stackMode || kind == .waterfall ? groupW : groupW / CGFloat(max(1, m))
            for j in 0..<cats {
                for (slot, i) in seriesIdx.enumerated() {
                    let a = bases[i][j], b = tops[i][j]
                    let x = stackMode || kind == .waterfall ? cx(j) - groupW / 2 : cx(j) - groupW / 2 + CGFloat(slot) * barW
                    let y0 = yOf(a), y1 = yOf(b)
                    let r = CGRect(x: x + (m > 1 && !stackMode ? 1 : 0), y: min(y0, y1), width: barW - (m > 1 && !stackMode ? 2 : 0), height: max(1, abs(y1 - y0)))
                    var col = ChartPalette.color(spec.palette, i)
                    if kind == .waterfall { col = b >= a ? UIColor(sheetHex: "#54A24B")! : UIColor(sheetHex: "#E45756")! }
                    col.setFill()
                    UIBezierPath(roundedRect: r, byRoundingCorners: stackMode ? [] : [.topLeft, .topRight], cornerRadii: CGSize(width: 3, height: 3)).fill()
                    if kind == .waterfall && j > 0 {
                        sub.setStroke()
                        let c = UIBezierPath(); c.move(to: CGPoint(x: x - catW + barW + (catW - barW) * 0.0, y: yOf(a))); c.addLine(to: CGPoint(x: x, y: yOf(a))); c.lineWidth = 0.8; c.stroke()
                    }
                    if spec.labels, r.height > 8 {
                        let v = kind == .waterfall ? b - a : (j < data.series[i].values.count ? (data.series[i].values[j] ?? 0) : 0)
                        drawText(compact(v), at: CGPoint(x: r.midX, y: stackMode ? r.midY : r.minY - 2), font: tickFont, color: stackMode ? .white : ink, ax: 0.5, ay: stackMode ? 0.5 : 1)
                    }
                }
            }
        }

        // Đường / vùng
        func linePath(_ pts: [CGPoint], smooth: Bool) -> UIBezierPath {
            let p = UIBezierPath()
            guard let f = pts.first else { return p }
            p.move(to: f)
            if smooth && pts.count > 2 {
                for k in 0..<pts.count - 1 {
                    let p0 = k > 0 ? pts[k - 1] : pts[k], p1 = pts[k], p2 = pts[k + 1], p3 = k + 2 < pts.count ? pts[k + 2] : pts[k + 1]
                    let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
                    let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
                    p.addCurve(to: p2, controlPoint1: c1, controlPoint2: c2)
                }
            } else { for q in pts.dropFirst() { p.addLine(to: q) } }
            return p
        }
        func drawLines(_ seriesIdx: [Int], fillArea: Bool) {
            for i in seriesIdx {
                let col = ChartPalette.color(spec.palette, i)
                var pts: [CGPoint] = []
                for j in 0..<cats {
                    guard j < data.series[i].values.count, data.series[i].values[j] != nil else { continue }
                    pts.append(CGPoint(x: cx(j), y: yOf(tops[i][j])))
                }
                guard !pts.isEmpty else { continue }
                if fillArea {
                    let line = linePath(pts, smooth: spec.smooth)
                    let area = UIBezierPath(cgPath: line.cgPath)
                    var lowerPts: [CGPoint] = []
                    for j in (0..<cats).reversed() where j < data.series[i].values.count && data.series[i].values[j] != nil {
                        lowerPts.append(CGPoint(x: cx(j), y: yOf(bases[i][j])))
                    }
                    for q in lowerPts { area.addLine(to: q) }
                    area.close()
                    col.withAlphaComponent(0.30).setFill(); area.fill()
                    col.setStroke(); line.lineWidth = 2; line.stroke()
                } else {
                    let line = linePath(pts, smooth: spec.smooth)
                    col.setStroke(); line.lineWidth = 2.2; line.lineJoinStyle = .round; line.stroke()
                }
                if spec.markers && !fillArea {
                    for q in pts {
                        UIColor.white.setFill()
                        let o = UIBezierPath(arcCenter: q, radius: 3.6, startAngle: 0, endAngle: 2 * .pi, clockwise: true)
                        o.fill(); col.setStroke(); o.lineWidth = 1.8; o.stroke()
                    }
                }
                if spec.labels {
                    for j in 0..<cats where j < data.series[i].values.count {
                        if let v = data.series[i].values[j] { drawText(compact(v), at: CGPoint(x: cx(j), y: yOf(tops[i][j]) - 6), font: tickFont, color: ink, ax: 0.5, ay: 1) }
                    }
                }
            }
        }

        switch kind {
        case .column, .histogram:
            drawColumns(Array(0..<n))
        case .waterfall:
            drawColumns([0])
            if let total = waterfallTotals.first {
                drawText("Tổng: " + compact(total), at: CGPoint(x: plot.maxX, y: plot.minY - 2), font: tickFont, color: sub, ax: 1, ay: 1)
            }
        case .line:
            drawLines(Array(0..<n), fillArea: false)
        case .area:
            drawLines(Array(0..<n), fillArea: true)
        case .combo:
            if n > 0 { drawColumns([0]) }
            if n > 1 { drawLines(Array(1..<n), fillArea: false) }
        case .scatter, .bubble:
            guard let xs = data.xs else { break }
            let maxSize = data.sizes?.max() ?? 1
            for i in 0..<n {
                let col = ChartPalette.color(spec.palette, i)
                for j in 0..<min(xs.count, data.series[i].values.count) {
                    guard let v = data.series[i].values[j] else { continue }
                    let q = CGPoint(x: xOfScatter(xs[j]), y: yOf(v))
                    var r: CGFloat = 4.5
                    if kind == .bubble, let sz = data.sizes, j < sz.count { r = 5 + 22 * CGFloat(sqrt(max(0, sz[j]) / max(maxSize, 0.0001))) }
                    col.withAlphaComponent(kind == .bubble ? 0.55 : 0.85).setFill()
                    let o = UIBezierPath(arcCenter: q, radius: r, startAngle: 0, endAngle: 2 * .pi, clockwise: true)
                    o.fill()
                    if kind == .bubble { col.setStroke(); o.lineWidth = 1.5; o.stroke() }
                    if spec.labels { drawText(compact(v), at: CGPoint(x: q.x, y: q.y - r - 2), font: tickFont, color: ink, ax: 0.5, ay: 1) }
                }
            }
        default: break
        }

        // Đường xu hướng (hồi quy tuyến tính)
        if spec.trend && kind != .waterfall && kind != .histogram {
            for i in 0..<n {
                var px: [Double] = [], py: [Double] = []
                for j in 0..<cats where j < data.series[i].values.count {
                    if let v = data.series[i].values[j] { px.append(scatterLike ? (data.xs?[j] ?? Double(j)) : Double(j)); py.append(v) }
                }
                guard px.count >= 2 else { continue }
                let m = Double(px.count)
                let mx = px.reduce(0, +) / m, my = py.reduce(0, +) / m
                var sxx = 0.0, sxy = 0.0
                for k in 0..<px.count { sxx += (px[k] - mx) * (px[k] - mx); sxy += (px[k] - mx) * (py[k] - my) }
                guard sxx > 0 else { continue }
                let slope = sxy / sxx, inter = my - slope * mx
                let x0 = px.min() ?? 0, x1 = px.max() ?? 1
                func screenX(_ x: Double) -> CGFloat { scatterLike ? xOfScatter(x) : cx(Int(x.rounded())) }
                let p = UIBezierPath()
                p.move(to: CGPoint(x: screenX(x0), y: yOf(inter + slope * x0)))
                p.addLine(to: CGPoint(x: screenX(x1), y: yOf(inter + slope * x1)))
                p.setLineDash([6, 4], count: 2, phase: 0)
                ChartPalette.color(spec.palette, i).withAlphaComponent(0.9).setStroke()
                p.lineWidth = 1.6; p.stroke()
            }
        }
    }
}

// MARK: - View

final class ChartView: UIView {
    var spec = ChartSpec() { didSet { setNeedsDisplay() } }
    var data = ChartData() { didSet { setNeedsDisplay() } }
    var selected = false { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 5
        layer.shadowOffset = CGSize(width: 0, height: 2)
        contentMode = .redraw
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        ChartRenderer.draw(spec: spec, data: data, rect: bounds)
        if selected {
            tintColor.setStroke()
            let p = UIBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), cornerRadius: 8)
            p.lineWidth = 2
            p.stroke()
            tintColor.setFill()
            UIBezierPath(arcCenter: CGPoint(x: bounds.maxX - 6, y: bounds.maxY - 6), radius: 8, startAngle: 0, endAngle: 2 * .pi, clockwise: true).fill()
        }
    }
}
