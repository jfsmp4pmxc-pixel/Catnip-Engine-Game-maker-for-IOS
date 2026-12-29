// ChartProject.swift — dự án "Biểu đồ": các biểu đồ lớn ở trên (vuốt ngang để đổi), lưới dữ liệu (SheetViewController chế độ .data) ở dưới.
// Dùng chung SheetDocument/ChartRenderer với dự án Bảng tính. Chưa build/kiểm chứng.

import UIKit

final class ChartProjectViewController: UIViewController, UIScrollViewDelegate {
    let project: String
    let doc: SheetDocument
    private let data: SheetViewController
    private let pager = UIScrollView()
    private let pageControl = UIPageControl()
    private let emptyLabel = UILabel()
    private var chartViews: [ChartView] = []
    private var current = 0
    private var gridHidden = false
    private var noteObs: NSObjectProtocol?
    private var pagerHeight: NSLayoutConstraint!
    private var pagerFull: NSLayoutConstraint!
    private var undoItem: UIBarButtonItem!
    private var redoItem: UIBarButtonItem!

    init(project: String) {
        self.project = project
        self.doc = SheetDocument(project: project)
        self.data = SheetViewController(project: project, doc: doc, mode: .data)
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        title = project

        pager.isPagingEnabled = true
        pager.showsHorizontalScrollIndicator = false
        pager.delegate = self
        pager.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pager)

        pageControl.translatesAutoresizingMaskIntoConstraints = false
        pageControl.pageIndicatorTintColor = .tertiaryLabel
        pageControl.currentPageIndicatorTintColor = .label
        pageControl.addTarget(self, action: #selector(pageChanged), for: .valueChanged)
        view.addSubview(pageControl)

        emptyLabel.text = "Chưa có biểu đồ.\nChọn vùng dữ liệu ở bảng bên dưới rồi bấm “+” để thêm."
        emptyLabel.numberOfLines = 0
        emptyLabel.textAlignment = .center
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.font = .systemFont(ofSize: 15)
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyLabel)

        addChild(data)
        data.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(data.view)
        data.didMove(toParent: self)

        let g = view.safeAreaLayoutGuide
        pagerHeight = pager.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.42)
        pagerFull = pager.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -28)
        NSLayoutConstraint.activate([
            pager.topAnchor.constraint(equalTo: g.topAnchor),
            pager.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pager.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pagerHeight,
            pageControl.topAnchor.constraint(equalTo: pager.bottomAnchor),
            pageControl.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            pageControl.heightAnchor.constraint(equalToConstant: 26),
            emptyLabel.centerXAnchor.constraint(equalTo: pager.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: pager.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            data.view.topAnchor.constraint(equalTo: pageControl.bottomAnchor),
            data.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            data.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            data.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        buildNav()
        noteObs = NotificationCenter.default.addObserver(forName: .sheetDocChanged, object: doc, queue: .main) { [weak self] _ in
            self?.reload()
        }
        reload()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        doc.flush()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutPages()
    }

    // MARK: thanh điều hướng

    private func buildNav() {
        undoItem = UIBarButtonItem(image: UIImage(systemName: "arrow.uturn.backward"), style: .plain, target: self, action: #selector(undoTapped))
        redoItem = UIBarButtonItem(image: UIImage(systemName: "arrow.uturn.forward"), style: .plain, target: self, action: #selector(redoTapped))
        let add = UIBarButtonItem(image: UIImage(systemName: "plus.circle"), menu: UIMenu(title: "Thêm biểu đồ từ vùng chọn", children:
            ChartKind.allCases.map { k in
                UIAction(title: k.title, image: UIImage(systemName: k.symbol)) { [weak self] _ in self?.addChart(k) }
            }))
        let cur = UIBarButtonItem(image: UIImage(systemName: "slider.horizontal.3"), menu: UIMenu(children: [
            UIDeferredMenuElement.uncached { [weak self] done in done(self?.currentChartMenu() ?? []) }
        ]))
        let more = UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"), menu: UIMenu(children: [
            UIDeferredMenuElement.uncached { [weak self] done in done(self?.moreMenu() ?? []) }
        ]))
        navigationItem.rightBarButtonItems = [more, cur, add, redoItem, undoItem]
    }

    @objc private func undoTapped() { doc.undo() }
    @objc private func redoTapped() { doc.redo() }

    private var currentID: String? {
        let cs = doc.sheet.charts
        return cs.indices.contains(current) ? cs[current].id : nil
    }

    private func currentChartMenu() -> [UIMenuElement] {
        guard let id = currentID else { return [UIAction(title: "Chưa có biểu đồ", attributes: .disabled) { _ in }] }
        var items = data.chartItemMenu(id)
        let n = doc.sheet.charts.count
        let idx = current
        items.insert(UIMenu(options: .displayInline, children: [
            UIAction(title: "Dời sang trái", image: UIImage(systemName: "arrow.left"), attributes: idx > 0 ? [] : .disabled) { [weak self] _ in self?.moveCurrent(-1) },
            UIAction(title: "Dời sang phải", image: UIImage(systemName: "arrow.right"), attributes: idx < n - 1 ? [] : .disabled) { [weak self] _ in self?.moveCurrent(1) }
        ]), at: 0)
        return items
    }

    private func moveCurrent(_ d: Int) {
        let i = current, j = current + d
        guard doc.sheet.charts.indices.contains(i), doc.sheet.charts.indices.contains(j) else { return }
        doc.beginChange()
        doc.mutateSheet { $0.charts.swapAt(i, j) }
        current = j
        reload()
    }

    private func moreMenu() -> [UIMenuElement] {
        let hasCharts = !doc.sheet.charts.isEmpty
        let dis: UIMenuElement.Attributes = hasCharts ? [] : .disabled
        return [
            UIAction(title: gridHidden ? "Hiện bảng dữ liệu" : "Ẩn bảng dữ liệu (xem biểu đồ lớn)", image: UIImage(systemName: gridHidden ? "tablecells" : "arrow.up.left.and.arrow.down.right")) { [weak self] _ in self?.toggleGrid() },
            UIMenu(title: "Xuất", image: UIImage(systemName: "square.and.arrow.up"), children: [
                UIAction(title: "Biểu đồ hiện tại: ảnh PNG", image: UIImage(systemName: "photo"), attributes: dis) { [weak self] _ in
                    if let id = self?.currentID { self?.data.exportChartPNG(id) }
                },
                UIAction(title: "Tất cả biểu đồ: ảnh PNG", image: UIImage(systemName: "photo.on.rectangle"), attributes: dis) { [weak self] _ in self?.exportAllPNG() },
                UIAction(title: "Tất cả biểu đồ: PDF", image: UIImage(systemName: "doc.richtext"), attributes: dis) { [weak self] _ in self?.exportPDF() },
                UIAction(title: "Dữ liệu: CSV", image: UIImage(systemName: "tablecells")) { [weak self] _ in self?.data.export(.csv) },
                UIAction(title: "Dữ liệu: Excel (.xlsx)", image: UIImage(systemName: "tablecells.badge.ellipsis")) { [weak self] _ in self?.data.export(.xlsx) }
            ]),
            UIAction(title: "Nhập CSV / TSV / Excel (.xlsx)…", image: UIImage(systemName: "square.and.arrow.down")) { [weak self] _ in self?.data.importFile() }
        ]
    }

    private func toggleGrid() {
        gridHidden.toggle()
        data.view.isHidden = gridHidden
        pagerHeight.isActive = !gridHidden
        pagerFull.isActive = gridHidden
        UIView.animate(withDuration: 0.25) { self.view.layoutIfNeeded() }
    }

    // MARK: thêm / hiển thị

    private func addChart(_ kind: ChartKind) {
        let before = doc.sheet.charts.count
        data.addChart(kind)
        if doc.sheet.charts.count > before { current = doc.sheet.charts.count - 1 }
    }

    private func reload() {
        let specs = doc.sheet.charts
        // thêm/bớt ChartView cho khớp
        while chartViews.count > specs.count { chartViews.removeLast().removeFromSuperview() }
        while chartViews.count < specs.count {
            let v = ChartView(frame: .zero)
            pager.addSubview(v)
            chartViews.append(v)
        }
        for (i, spec) in specs.enumerated() {
            chartViews[i].spec = spec
            chartViews[i].data = ChartDataBuilder.build(spec, book: doc.book, calc: doc.calc, hostSheet: doc.activeIndex)
        }
        if current >= specs.count { current = max(0, specs.count - 1) }
        pageControl.numberOfPages = specs.count
        pageControl.currentPage = current
        pageControl.isHidden = specs.count < 2
        emptyLabel.isHidden = !specs.isEmpty
        layoutPages()
        pager.setContentOffset(CGPoint(x: CGFloat(current) * pager.bounds.width, y: 0), animated: false)
    }

    private func layoutPages() {
        let w = pager.bounds.width, h = pager.bounds.height
        guard w > 0 else { return }
        for (i, v) in chartViews.enumerated() {
            v.frame = CGRect(x: CGFloat(i) * w + 14, y: 12, width: w - 28, height: max(60, h - 24))
        }
        pager.contentSize = CGSize(width: w * CGFloat(max(1, chartViews.count)), height: h)
    }

    @objc private func pageChanged() {
        current = pageControl.currentPage
        pager.setContentOffset(CGPoint(x: CGFloat(current) * pager.bounds.width, y: 0), animated: true)
    }

    func scrollViewDidEndDecelerating(_ s: UIScrollView) {
        guard s === pager, pager.bounds.width > 0 else { return }
        current = Int(round(pager.contentOffset.x / pager.bounds.width))
        pageControl.currentPage = current
    }

    // MARK: xuất

    private func render(_ spec: ChartSpec) -> UIImage {
        let d = ChartDataBuilder.build(spec, book: doc.book, calc: doc.calc, hostSheet: doc.activeIndex)
        return ChartRenderer.image(spec: spec, data: d, size: CGSize(width: 1200, height: 750), scale: 1)
    }

    private func exportAllPNG() {
        var urls: [URL] = []
        for (i, spec) in doc.sheet.charts.enumerated() {
            guard let png = render(spec).pngData() else { continue }
            let base = spec.title.isEmpty ? "bieu-do-\(i + 1)" : spec.title.replacingOccurrences(of: "/", with: "-")
            let u = FileManager.default.temporaryDirectory.appendingPathComponent("\(i + 1)-\(base).png")
            if (try? png.write(to: u, options: .atomic)) != nil { urls.append(u) }
        }
        guard !urls.isEmpty else { return }
        let vc = UIActivityViewController(activityItems: urls, applicationActivities: nil)
        vc.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItems?.first
        present(vc, animated: true)
    }

    private func exportPDF() {
        let page = CGRect(x: 0, y: 0, width: 842, height: 595)
        let r = UIGraphicsPDFRenderer(bounds: page)
        let pdf = r.pdfData { ctx in
            for spec in doc.sheet.charts {
                ctx.beginPage()
                let d = ChartDataBuilder.build(spec, book: doc.book, calc: doc.calc, hostSheet: doc.activeIndex)
                ChartRenderer.draw(spec: spec, data: d, rect: page.insetBy(dx: 36, dy: 36))
            }
        }
        data.shareData(pdf, name: project + ".pdf")
    }
}
