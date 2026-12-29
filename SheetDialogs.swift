// SheetDialogs.swift — hộp thoại và màn hình phụ của dự án "Bảng, biểu đồ": sửa biểu đồ, định dạng có điều kiện,
// tìm/thay thế, bảng tổng hợp (pivot), thống kê mô tả. Chưa build/kiểm chứng.

import UIKit

// MARK: - Sửa biểu đồ

extension SheetViewController {
    func openChartEditor(_ id: String) {
        guard let spec = doc.sheet.charts.first(where: { $0.id == id }) else { return }
        typealias Sec = GHFormViewController.Section
        let values: [String: Any] = [
            "title": spec.title, "kind": spec.kind.rawValue, "range": spec.range, "sheet": spec.sheet,
            "rowsAsSeries": spec.rowsAsSeries, "headerRow": spec.headerRow, "labelCol": spec.labelCol,
            "legend": spec.legend, "stacked": spec.stacked, "percent": spec.percent, "labels": spec.labels, "grid": spec.grid,
            "smooth": spec.smooth, "markers": spec.markers, "trend": spec.trend, "xTitle": spec.xTitle, "yTitle": spec.yTitle,
            "ymin": spec.ymin.map { SheetFormat.general($0) } ?? "", "ymax": spec.ymax.map { SheetFormat.general($0) } ?? "",
            "logY": spec.logY, "palette": String(spec.palette), "bins": String(spec.bins), "hole": SheetFormat.general(spec.hole),
            "gaugeMax": SheetFormat.general(spec.gaugeMax), "fontScale": SheetFormat.general(spec.fontScale), "titleSize": SheetFormat.general(spec.titleSize),
        ]
        var form: GHFormViewController!
        let useSel = GHFormViewController.Row.link("Dùng vùng đang chọn trên bảng", "rectangle.dashed") { [weak self] in
            guard let self = self else { return }
            var g = self.sel
            if g.isSingle, let u = self.doc.sheet.usedRange { g = u }
            form.values["range"] = g.a1
            form.tableView.reloadData()
        }
        let sections: [Sec] = [
            Sec(header: "Chung", footer: nil, rows: [
                .text("title", "Tiêu đề", "Tên biểu đồ"),
                .choice("kind", "Loại biểu đồ"),
            ]),
            Sec(header: "Dữ liệu", footer: "Vùng có thể gồm nhiều khối cách nhau bằng dấu phẩy, ví dụ A1:A7,E1:E7 (khối đầu là nhãn). “Tên chuỗi” là hàng đầu của vùng, “Nhãn” là cột đầu. Nếu chọn “Mỗi hàng là một chuỗi” thì nghĩa này đảo lại.", rows: [
                .text("range", "Vùng dữ liệu", "A1:C10"),
                useSel,
                .choice("sheet", "Lấy từ trang"),
                .toggle("headerRow", "Hàng đầu là tên chuỗi"),
                .toggle("labelCol", "Cột đầu là nhãn"),
                .toggle("rowsAsSeries", "Mỗi hàng là một chuỗi"),
            ]),
            Sec(header: "Hiển thị", footer: "Xếp chồng áp dụng cho cột/vùng; 100% chuyển về tỉ lệ phần trăm. Đường xu hướng là hồi quy tuyến tính.", rows: [
                .choice("legend", "Chú giải"),
                .choice("palette", "Bảng màu"),
                .toggle("labels", "Hiện nhãn giá trị"),
                .toggle("grid", "Đường lưới"),
                .toggle("stacked", "Xếp chồng"),
                .toggle("percent", "Xếp chồng 100%"),
                .toggle("smooth", "Đường cong mượt"),
                .toggle("markers", "Điểm đánh dấu"),
                .toggle("trend", "Đường xu hướng"),
            ]),
            Sec(header: "Trục", footer: "Để trống giá trị nhỏ nhất/lớn nhất để tự động.", rows: [
                .text("xTitle", "Tên trục X", ""),
                .text("yTitle", "Tên trục Y", ""),
                .text("ymin", "Y nhỏ nhất", "tự động"),
                .text("ymax", "Y lớn nhất", "tự động"),
                .toggle("logY", "Thang logarit (Y)"),
            ]),
            Sec(header: "Riêng từng loại", footer: "Histogram: số khoảng. Vành khuyên: tỉ lệ lỗ giữa (0.2–0.85). Đồng hồ: giá trị tối đa.", rows: [
                .text("bins", "Số khoảng (histogram)", "8"),
                .text("hole", "Lỗ giữa (vành khuyên)", "0.55"),
                .text("gaugeMax", "Tối đa (đồng hồ)", "100"),
                .text("fontScale", "Cỡ chữ (×)", "1"),
                .text("titleSize", "Cỡ tiêu đề", "15"),
            ]),
        ]
        form = GHFormViewController(title: "Sửa biểu đồ", submitTitle: "Xong", sections: sections, values: values)
        form.options["kind"] = ChartKind.allCases.map { ($0.rawValue, $0.title) }
        form.options["legend"] = [("bottom", "Dưới"), ("top", "Trên"), ("right", "Phải"), ("none", "Ẩn")]
        form.options["palette"] = ChartPalette.names.enumerated().map { (String($0.offset), $0.element) }
        form.options["sheet"] = [("", "Trang chứa biểu đồ")] + doc.book.sheets.map { ($0.name, $0.name) }
        form.onSubmit = { [weak self] f in
            guard let self = self else { return }
            func dbl(_ k: String) -> Double? { Double(f.str(k).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) }
            let range = f.str("range").replacingOccurrences(of: " ", with: "").uppercased()
            guard !range.isEmpty, range.split(separator: ",").allSatisfy({ SheetRef.parseRange(String($0)) != nil }) else {
                f.present(self.simpleAlert("Vùng dữ liệu không hợp lệ", "Ví dụ: A1:C10 hoặc A1:A7,E1:E7"), animated: true)
                return
            }
            self.doc.beginChange()
            self.doc.mutateSheet { sh in
                guard let i = sh.charts.firstIndex(where: { $0.id == id }) else { return }
                var c = sh.charts[i]
                c.title = f.str("title"); c.kind = ChartKind(rawValue: f.str("kind")) ?? c.kind
                c.range = range; c.sheet = f.str("sheet")
                c.rowsAsSeries = f.flag("rowsAsSeries"); c.headerRow = f.flag("headerRow"); c.labelCol = f.flag("labelCol")
                c.legend = f.str("legend").isEmpty ? "bottom" : f.str("legend")
                c.palette = Int(f.str("palette")) ?? 0
                c.labels = f.flag("labels"); c.grid = f.flag("grid"); c.stacked = f.flag("stacked"); c.percent = f.flag("percent")
                c.smooth = f.flag("smooth"); c.markers = f.flag("markers"); c.trend = f.flag("trend")
                c.xTitle = f.str("xTitle"); c.yTitle = f.str("yTitle")
                c.ymin = dbl("ymin"); c.ymax = dbl("ymax"); c.logY = f.flag("logY")
                c.bins = max(2, min(60, Int(f.str("bins")) ?? 8)); c.hole = min(0.85, max(0.2, dbl("hole") ?? 0.55))
                c.gaugeMax = dbl("gaugeMax") ?? 100; c.fontScale = min(2.5, max(0.5, dbl("fontScale") ?? 1)); c.titleSize = min(40, max(8, dbl("titleSize") ?? 15))
                sh.charts[i] = c
            }
            self.navigationController?.popViewController(animated: true)
        }
        navigationController?.pushViewController(form, animated: true)
    }

    func simpleAlert(_ title: String, _ message: String? = nil) -> UIAlertController {
        let ac = UIAlertController(title: title, message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        return ac
    }
}

// MARK: - Định dạng có điều kiện

final class SheetCondListViewController: UITableViewController {
    private let host: SheetViewController
    init(host: SheetViewController) {
        self.host = host
        super.init(style: .insetGrouped)
        title = "Định dạng có điều kiện"
    }
    required init?(coder: NSCoder) { fatalError() }

    private var rules: [CondRule] { host.doc.sheet.cond }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addTapped))
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .sheetDocChanged, object: host.doc)
    }
    @objc private func refresh() { tableView.reloadData() }

    @objc private func addTapped() {
        var r = CondRule()
        var g = host.sel
        if g.isSingle, let u = host.doc.sheet.usedRange { g = u }
        r.range = g.a1
        edit(r, isNew: true)
    }

    override func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int { rules.count }
    override func tableView(_ tv: UITableView, titleForFooterInSection section: Int) -> String? {
        rules.isEmpty ? "Chưa có quy tắc. Bấm + để thêm: tô màu ô theo giá trị, thang màu, thanh dữ liệu, giá trị trùng, top/bottom N…" : "Chạm để sửa, vuốt trái để xoá."
    }
    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let r = rules[ip.row]
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        c.textLabel?.text = r.range + " — " + (CondRule.ops.first { $0.0 == r.op }?.1 ?? r.op)
        var d = r.v1
        if r.op == "between" { d = r.v1 + " … " + r.v2 }
        c.detailTextLabel?.text = d.isEmpty ? " " : d
        c.detailTextLabel?.textColor = .secondaryLabel
        let sw = UIView(frame: CGRect(x: 0, y: 0, width: 24, height: 24))
        sw.layer.cornerRadius = 5
        sw.backgroundColor = UIColor(sheetHex: r.bg) ?? .clear
        sw.layer.borderWidth = 1; sw.layer.borderColor = UIColor.separator.cgColor
        c.accessoryView = sw
        return c
    }
    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        edit(rules[ip.row], isNew: false)
    }
    override func tableView(_ tv: UITableView, commit style: UITableViewCell.EditingStyle, forRowAt ip: IndexPath) {
        guard style == .delete else { return }
        let id = rules[ip.row].id
        host.doc.beginChange()
        host.doc.mutateSheet { $0.cond.removeAll { $0.id == id } }
    }

    private static let presets: [(String, String, String)] = [
        ("red", "#FFC7CE", "#9C0006"), ("yellow", "#FFEB9C", "#9C5700"), ("green", "#C6EFCE", "#006100"), ("blue", "#BDD7EE", "#1F4E78"),
        ("orange", "#F8CBAD", "#843C0C"), ("purple", "#E4DFEC", "#3F3151"), ("gray", "#D9D9D9", "#262626"),
    ]
    private static let presetNames = ["red": "Đỏ nhạt", "yellow": "Vàng", "green": "Xanh lá", "blue": "Xanh dương", "orange": "Cam", "purple": "Tím", "gray": "Xám"]

    private func edit(_ rule: CondRule, isNew: Bool) {
        let colorKey = SheetCondListViewController.presets.first { $0.1 == rule.bg || $0.2 == rule.bg }?.0 ?? "red"
        var form: GHFormViewController!
        let useSel = GHFormViewController.Row.link("Dùng vùng đang chọn trên bảng", "rectangle.dashed") { [weak self] in
            guard let self = self else { return }
            form.values["range"] = self.host.sel.a1
            form.tableView.reloadData()
        }
        form = GHFormViewController(title: isNew ? "Quy tắc mới" : "Sửa quy tắc", submitTitle: "Lưu", sections: [
            GHFormViewController.Section(header: "Vùng áp dụng", footer: nil, rows: [.text("range", "Vùng", "A1:A10"), useSel]),
            GHFormViewController.Section(header: "Điều kiện", footer: "Với “N giá trị lớn nhất/nhỏ nhất” nhập N vào ô giá trị 1. Thang màu và thanh dữ liệu dùng màu đã chọn bên dưới.", rows: [
                .choice("op", "Kiểu"), .text("v1", "Giá trị 1", "số hoặc chữ"), .text("v2", "Giá trị 2 (nằm giữa)", ""),
            ]),
            GHFormViewController.Section(header: "Kiểu hiển thị", footer: nil, rows: [.choice("color", "Màu"), .toggle("bold", "Chữ đậm")]),
        ], values: ["range": rule.range, "op": rule.op, "v1": rule.v1, "v2": rule.v2, "color": colorKey, "bold": rule.bold])
        form.options["op"] = CondRule.ops.map { ($0.0, $0.1) }
        form.options["color"] = SheetCondListViewController.presets.map { ($0.0, SheetCondListViewController.presetNames[$0.0] ?? $0.0) }
        form.onSubmit = { [weak self] f in
            guard let self = self else { return }
            let range = f.str("range").replacingOccurrences(of: " ", with: "").uppercased()
            guard SheetRef.parseRange(range) != nil else { f.present(self.host.simpleAlert("Vùng không hợp lệ", "Ví dụ: B2:B50"), animated: true); return }
            var r = rule
            r.range = range; r.op = f.str("op").isEmpty ? "gt" : f.str("op"); r.v1 = f.str("v1"); r.v2 = f.str("v2"); r.bold = f.flag("bold")
            if let p = SheetCondListViewController.presets.first(where: { $0.0 == f.str("color") }) { r.bg = p.1; r.tc = p.2 }
            if ["scale2", "databar"].contains(r.op), let p = SheetCondListViewController.presets.first(where: { $0.0 == f.str("color") }) { r.bg = p.2 }
            self.host.doc.beginChange()
            self.host.doc.mutateSheet { sh in
                if let i = sh.cond.firstIndex(where: { $0.id == r.id }) { sh.cond[i] = r } else { sh.cond.append(r) }
            }
            self.navigationController?.popViewController(animated: true)
        }
        navigationController?.pushViewController(form, animated: true)
    }
}

extension SheetViewController {
    func openCondEditor() {
        if isEditingCell { commitEdit(move: false) }
        let nav = UINavigationController(rootViewController: SheetCondListViewController(host: self))
        nav.viewControllers.first?.navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak nav] _ in nav?.dismiss(animated: true) })
        present(nav, animated: true)
    }

    // MARK: tìm / thay thế

    func showFind() {
        if isEditingCell { commitEdit(move: false) }
        let ac = UIAlertController(title: "Tìm và thay thế", message: "Tìm trong chữ hiển thị của ô (không phân biệt hoa thường).", preferredStyle: .alert)
        ac.addTextField { $0.placeholder = "Tìm"; $0.text = self.lastFind; $0.autocorrectionType = .no; $0.autocapitalizationType = .none }
        ac.addTextField { $0.placeholder = "Thay bằng"; $0.text = self.lastReplace; $0.autocorrectionType = .no; $0.autocapitalizationType = .none }
        func grab() -> (String, String) {
            self.lastFind = ac.textFields?[0].text ?? ""
            self.lastReplace = ac.textFields?[1].text ?? ""
            return (self.lastFind, self.lastReplace)
        }
        ac.addAction(UIAlertAction(title: "Tìm tiếp", style: .default) { [weak self] _ in
            let (f, _) = grab()
            self?.findNext(f)
            self?.showFind()
        })
        ac.addAction(UIAlertAction(title: "Thay ô này", style: .default) { [weak self] _ in
            let (f, r) = grab()
            self?.replaceCurrent(f, r)
            self?.showFind()
        })
        ac.addAction(UIAlertAction(title: "Thay tất cả", style: .destructive) { [weak self] _ in
            let (f, r) = grab()
            self?.replaceAll(f, r)
        })
        ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        present(ac, animated: true)
    }

    func findNext(_ needle: String) {
        guard !needle.isEmpty, let u = doc.sheet.usedRange else { return }
        let calc = doc.calc, si = doc.activeIndex
        let total = (u.r1 + 1) * (u.c1 + 1)
        var idx = active.r * (u.c1 + 1) + active.c
        for _ in 0..<total {
            idx = (idx + 1) % total
            let r = idx / (u.c1 + 1), c = idx % (u.c1 + 1)
            if calc.display(si, r, c).range(of: needle, options: .caseInsensitive) != nil {
                selectCell(CellRef(r: r, c: c))
                return
            }
        }
        present(simpleAlert("Không tìm thấy", "“\(needle)”"), animated: true)
    }

    func replaceCurrent(_ needle: String, _ with: String) {
        guard !needle.isEmpty else { return }
        let raw = doc.sheet.raw(active.r, active.c)
        guard let r = raw.range(of: needle, options: .caseInsensitive) else { findNext(needle); return }
        let new = raw.replacingCharacters(in: r, with: with)
        let ref = active
        doc.beginChange()
        doc.mutateSheet { $0.setRaw(ref.r, ref.c, new) }
        findNext(needle)
    }

    func replaceAll(_ needle: String, _ with: String) {
        guard !needle.isEmpty else { return }
        var n = 0
        let sh0 = doc.sheet
        var changes: [(Int, Int, String)] = []
        for (key, cell) in sh0.cells {
            guard let ref = SheetRef.parse(key), cell.v.range(of: needle, options: .caseInsensitive) != nil else { continue }
            changes.append((ref.r, ref.c, cell.v.replacingOccurrences(of: needle, with: with, options: .caseInsensitive)))
            n += 1
        }
        doc.beginChange()
        doc.mutateSheet { sh in for ch in changes { sh.setRaw(ch.0, ch.1, ch.2) } }
        present(simpleAlert("Đã thay \(n) ô"), animated: true)
    }

    // MARK: bảng tổng hợp

    func makePivot() {
        if isEditingCell { commitEdit(move: false) }
        var g = sel
        if sel.isSingle, let u = doc.sheet.usedRange { g = u }
        guard g.rows >= 2, g.cols >= 2 else { present(simpleAlert("Cần vùng dữ liệu", "Chọn vùng có hàng tiêu đề và ít nhất 2 cột, 2 hàng."), animated: true); return }
        let calc = doc.calc, si = doc.activeIndex
        var cols: [(String, String)] = []
        for c in g.c0...g.c1 {
            let h = calc.display(si, g.r0, c)
            let cn = SheetRef.colName(c)
            cols.append((String(c), h.isEmpty ? "Cột \(cn)" : "\(h) (\(cn))"))
        }
        var form: GHFormViewController!
        form = GHFormViewController(title: "Bảng tổng hợp", submitTitle: "Tạo", sections: [
            GHFormViewController.Section(header: "Vùng \(g.a1) (hàng đầu là tiêu đề)", footer: "Gom các hàng theo giá trị của cột nhóm và tính một hàm trên cột giá trị. Kết quả là trang mới (tĩnh, không tự cập nhật) kèm biểu đồ cột.", rows: [
                .choice("key", "Nhóm theo cột"), .choice("val", "Cột giá trị"), .choice("fn", "Hàm"), .toggle("chart", "Tạo kèm biểu đồ"),
            ]),
        ], values: ["key": cols[0].0, "val": cols[min(1, cols.count - 1)].0, "fn": "sum", "chart": true])
        form.options["key"] = cols; form.options["val"] = cols
        form.options["fn"] = [("sum", "Tổng"), ("count", "Đếm"), ("avg", "Trung bình"), ("min", "Nhỏ nhất"), ("max", "Lớn nhất")]
        form.onSubmit = { [weak self] f in
            guard let self = self, let kc = Int(f.str("key")), let vc = Int(f.str("val")) else { return }
            self.buildPivot(g, keyCol: kc, valCol: vc, fn: f.str("fn"), chart: f.flag("chart"))
            self.navigationController?.popViewController(animated: true)
        }
        navigationController?.pushViewController(form, animated: true)
    }

    private func buildPivot(_ g: CellRange, keyCol: Int, valCol: Int, fn: String, chart: Bool) {
        let calc = doc.calc, si = doc.activeIndex
        var order: [String] = []
        var groups: [String: [Double]] = [:]
        var counts: [String: Int] = [:]
        for r in (g.r0 + 1)...g.r1 {
            var k = calc.display(si, r, keyCol)
            if k.isEmpty { k = "(trống)" }
            if groups[k] == nil { order.append(k); groups[k] = []; counts[k] = 0 }
            counts[k, default: 0] += 1
            if case .num(let d) = calc.value(si, r, valCol) { groups[k]?.append(d) }
        }
        let fnNames = ["sum": "Tổng", "count": "Đếm", "avg": "Trung bình", "min": "Nhỏ nhất", "max": "Lớn nhất"]
        let kh = calc.display(si, g.r0, keyCol), vh = calc.display(si, g.r0, valCol)
        var sh = SheetData(name: "Pivot")
        var n = 1
        var name = "Pivot"
        while doc.book.sheetIndex(named: name) != nil { n += 1; name = "Pivot \(n)" }
        sh.name = name
        sh.setRaw(0, 0, kh.isEmpty ? "Nhóm" : kh)
        sh.setRaw(0, 1, (fnNames[fn] ?? fn) + " " + (vh.isEmpty ? "giá trị" : vh))
        for c in 0...1 { sh.edit(0, c) { $0.b = true; $0.bg = "#1F6FEB"; $0.tc = "#FFFFFF" } }
        func agg(_ k: String) -> Double {
            let v = groups[k] ?? []
            switch fn {
            case "count": return Double(counts[k] ?? 0)
            case "avg": return v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count)
            case "min": return v.min() ?? 0
            case "max": return v.max() ?? 0
            default: return v.reduce(0, +)
            }
        }
        let sorted = order.sorted { calc.compare(SheetCalc.literal($0), SheetCalc.literal($1)) < 0 }
        for (i, k) in sorted.enumerated() {
            sh.setRaw(i + 1, 0, k)
            sh.setRaw(i + 1, 1, SheetFormat.general((agg(k) * 1e8).rounded() / 1e8))
        }
        sh.colW["0"] = 140; sh.colW["1"] = 140
        if chart && !sorted.isEmpty {
            var spec = ChartSpec()
            spec.kind = .column; spec.title = sh.cells["B1"]?.v ?? ""; spec.range = "A1:B\(sorted.count + 1)"; spec.legend = "none"
            spec.x = 270; spec.y = 12; spec.w = 340; spec.h = 240
            sh.charts = [spec]
        }
        doc.beginChange()
        doc.mutate { wb in wb.sheets.append(sh); wb.active = wb.sheets.count - 1 }
    }

    // MARK: thống kê mô tả

    func describeSelection() {
        let calc = doc.calc, si = doc.activeIndex
        var nums: [Double] = []
        var text = 0, blanks = 0, errs = 0
        guard sel.rows * sel.cols <= 200_000 else { return }
        for r in sel.r0...sel.r1 {
            for c in sel.c0...sel.c1 {
                switch calc.value(si, r, c) {
                case .num(let d): nums.append(d)
                case .str: text += 1
                case .empty: blanks += 1
                case .err: errs += 1
                default: break
                }
            }
        }
        func f(_ d: Double) -> String { SheetFormat.general((d * 1e6).rounded() / 1e6) }
        var lines = ["Vùng \(sel.a1): \(sel.rows * sel.cols) ô", "Số: \(nums.count) · Chữ: \(text) · Trống: \(blanks)" + (errs > 0 ? " · Lỗi: \(errs)" : "")]
        if !nums.isEmpty {
            let s = nums.sorted()
            let n = Double(nums.count)
            let sum = nums.reduce(0, +), mean = sum / n
            let varp = nums.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / n
            let median = s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
            func pct(_ p: Double) -> Double { let pos = p * Double(s.count - 1); let lo = Int(pos.rounded(.down)), hi = Int(pos.rounded(.up)); return s[lo] + (s[hi] - s[lo]) * (pos - Double(lo)) }
            lines += ["Tổng: \(f(sum))", "Trung bình: \(f(mean))", "Trung vị: \(f(median))", "Nhỏ nhất: \(f(s.first!))", "Lớn nhất: \(f(s.last!))",
                      "Khoảng: \(f(s.last! - s.first!))", "Q1: \(f(pct(0.25)))  Q3: \(f(pct(0.75)))", "Độ lệch chuẩn (mẫu): " + (nums.count > 1 ? f((varp * n / (n - 1)).squareRoot()) : "—"),
                      "Độ lệch chuẩn (tổng thể): \(f(varp.squareRoot()))", "Phương sai (tổng thể): \(f(varp))"]
        }
        present(simpleAlert("Thống kê mô tả", lines.joined(separator: "\n")), animated: true)
    }
}
