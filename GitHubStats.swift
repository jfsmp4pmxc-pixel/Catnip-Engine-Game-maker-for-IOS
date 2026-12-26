import UIKit

// Thống kê repo GitHub: sao, fork, theo dõi, lượt xem/clone 14 ngày, nguồn truy cập,
// trang được xem nhiều, ngôn ngữ, người đóng góp, release (lượt tải), issue/PR, nhánh, tag…
// Lượt xem/clone (traffic) chỉ chủ repo hoặc người có quyền push mới xem được.

private struct GHSRepo: Decodable {
    let fullName: String
    let htmlUrl: String
    let description: String?
    let stargazersCount: Int?
    let forksCount: Int?
    let subscribersCount: Int?
    let watchersCount: Int?
    let networkCount: Int?
    let openIssuesCount: Int?
    let size: Int?
    let language: String?
    let createdAt: Date?
    let pushedAt: Date?
    let defaultBranch: String?
    let isPrivate: Bool?
    let archived: Bool?
    let fork: Bool?
    let license: GHLicense?
    let topics: [String]?
    enum CodingKeys: String, CodingKey {
        case fullName, htmlUrl, description, stargazersCount, forksCount, subscribersCount, watchersCount, networkCount
        case openIssuesCount, size, language, createdAt, pushedAt, defaultBranch, isPrivate = "private", archived, fork, license, topics
    }
}

private struct GHSDay: Decodable { let timestamp: Date; let count: Int; let uniques: Int }
private struct GHSTraffic: Decodable {
    let count: Int
    let uniques: Int
    let views: [GHSDay]?
    let clones: [GHSDay]?
    var days: [GHSDay] { views ?? clones ?? [] }
}
private struct GHSReferrer: Decodable { let referrer: String; let count: Int; let uniques: Int }
private struct GHSPath: Decodable { let path: String; let title: String?; let count: Int; let uniques: Int }
private struct GHSContributor: Decodable { let login: String; let contributions: Int }
private struct GHSAsset: Decodable { let name: String; let downloadCount: Int }
private struct GHSRelease: Decodable { let tagName: String; let name: String?; let assets: [GHSAsset]; let prerelease: Bool?; let draft: Bool? }
private struct GHSCount: Decodable { let totalCount: Int }
private struct GHSRuns: Decodable { let totalCount: Int }
private struct GHSName: Decodable { let name: String }

private struct RepoStats {
    var repo: GHSRepo?
    var views: GHSTraffic?
    var clones: GHSTraffic?
    var referrers: [GHSReferrer]?
    var paths: [GHSPath]?
    var languages: [String: Int]?
    var contributors: [GHSContributor]?
    var releases: [GHSRelease]?
    var issuesOpen: Int?
    var issuesClosed: Int?
    var prsOpen: Int?
    var prsMerged: Int?
    var prsClosed: Int?
    var branches: Int?
    var tags: Int?
    var runs: Int?
    var trafficDenied = false
}

extension GitHubAPI {
    fileprivate func fetchStats(_ repo: String) async -> RepoStats {
        var out = RepoStats()
        async let r = try? get(GHSRepo.self, "/repos/\(repo)")
        async let v = try? get(GHSTraffic.self, "/repos/\(repo)/traffic/views")
        async let c = try? get(GHSTraffic.self, "/repos/\(repo)/traffic/clones")
        async let rf = try? get([GHSReferrer].self, "/repos/\(repo)/traffic/popular/referrers")
        async let pa = try? get([GHSPath].self, "/repos/\(repo)/traffic/popular/paths")
        async let lg = try? get([String: Int].self, "/repos/\(repo)/languages")
        async let ct = try? get([GHSContributor].self, "/repos/\(repo)/contributors", query: ["per_page": "100"])
        async let rl = try? get([GHSRelease].self, "/repos/\(repo)/releases", query: ["per_page": "100"])
        async let br = try? get([GHSName].self, "/repos/\(repo)/branches", query: ["per_page": "100"])
        async let tg = try? get([GHSName].self, "/repos/\(repo)/tags", query: ["per_page": "100"])
        async let rn = try? get(GHSRuns.self, "/repos/\(repo)/actions/runs", query: ["per_page": "1"])
        async let io = try? get(GHSCount.self, "/search/issues", query: ["q": "repo:\(repo) type:issue state:open", "per_page": "1"])
        async let ic = try? get(GHSCount.self, "/search/issues", query: ["q": "repo:\(repo) type:issue state:closed", "per_page": "1"])
        async let po = try? get(GHSCount.self, "/search/issues", query: ["q": "repo:\(repo) type:pr state:open", "per_page": "1"])
        async let pm = try? get(GHSCount.self, "/search/issues", query: ["q": "repo:\(repo) type:pr is:merged", "per_page": "1"])
        async let pc = try? get(GHSCount.self, "/search/issues", query: ["q": "repo:\(repo) type:pr state:closed is:unmerged", "per_page": "1"])

        out.repo = await r
        out.views = await v
        out.clones = await c
        out.referrers = await rf
        out.paths = await pa
        out.languages = await lg
        out.contributors = await ct
        out.releases = await rl
        out.branches = (await br)?.count
        out.tags = (await tg)?.count
        out.runs = (await rn)?.totalCount
        out.issuesOpen = (await io)?.totalCount
        out.issuesClosed = (await ic)?.totalCount
        out.prsOpen = (await po)?.totalCount
        out.prsMerged = (await pm)?.totalCount
        out.prsClosed = (await pc)?.totalCount
        out.trafficDenied = out.views == nil && out.clones == nil
        return out
    }
}

// MARK: - Biểu đồ cột 14 ngày

private final class DayBarsView: UIView {
    var total: [Int] = []
    var unique: [Int] = []
    var days: [Date] = []
    var tint1 = UIColor.systemBlue

    override init(frame: CGRect) { super.init(frame: frame); backgroundColor = .clear; isOpaque = false }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !total.isEmpty else { return }
        let n = total.count
        let labelH: CGFloat = 14
        let h = rect.height - labelH
        let maxV = CGFloat(max(1, total.max() ?? 1))
        let gap: CGFloat = 3
        let w = (rect.width - gap * CGFloat(n - 1)) / CGFloat(n)
        let df = DateFormatter(); df.dateFormat = "d/M"
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 8), .foregroundColor: UIColor.secondaryLabel]
        for i in 0..<n {
            let x = CGFloat(i) * (w + gap)
            let bh = max(total[i] > 0 ? 2 : 0, h * CGFloat(total[i]) / maxV)
            ctx.setFillColor(tint1.withAlphaComponent(0.35).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: CGRect(x: x, y: h - bh, width: w, height: bh), cornerRadius: 2).cgPath)
            ctx.fillPath()
            let u = i < unique.count ? unique[i] : 0
            let uh = max(u > 0 ? 2 : 0, h * CGFloat(u) / maxV)
            ctx.setFillColor(tint1.cgColor)
            ctx.addPath(UIBezierPath(roundedRect: CGRect(x: x, y: h - uh, width: w, height: uh), cornerRadius: 2).cgPath)
            ctx.fillPath()
            if i < days.count, i % 2 == 0 || n <= 7 {
                (df.string(from: days[i]) as NSString).draw(at: CGPoint(x: x, y: h + 2), withAttributes: attrs)
            }
        }
    }
}

private final class ChartCell: UITableViewCell {
    let titleLabel = UILabel()
    let sumLabel = UILabel()
    let bars = DayBarsView()
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        sumLabel.font = .systemFont(ofSize: 12)
        sumLabel.textColor = .secondaryLabel
        sumLabel.numberOfLines = 0
        for v in [titleLabel, sumLabel, bars] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; contentView.addSubview(v) }
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            sumLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            sumLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            sumLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            bars.topAnchor.constraint(equalTo: sumLabel.bottomAnchor, constant: 8),
            bars.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            bars.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            bars.heightAnchor.constraint(equalToConstant: 80),
            bars.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
}

// MARK: - Màn hình thống kê

final class GitHubStatsViewController: UITableViewController {
    private enum Row {
        case kv(String, String, String)               // nhãn, giá trị, biểu tượng
        case chart(String, String, [GHSDayLite], UIColor)
        case link(String, String, String)             // nhãn, url, biểu tượng
        case note(String)
    }
    fileprivate struct GHSDayLite { let date: Date; let count: Int; let uniques: Int }
    private struct Block { var header: String?; var footer: String?; var rows: [Row] }

    private let repo: String
    private var blocks: [Block] = []
    private var loaded = false
    private let spinner = UIActivityIndicatorView(style: .medium)

    init(repo: String) {
        self.repo = repo
        super.init(style: .insetGrouped)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Thống kê"
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: spinner)
        tableView.register(ChartCell.self, forCellReuseIdentifier: "chart")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "row")
        refreshControl = UIRefreshControl()
        refreshControl?.addTarget(self, action: #selector(load), for: .valueChanged)
        load()
    }

    @objc private func load() {
        spinner.startAnimating()
        Task { @MainActor in
            let s = await GitHubAPI.shared.fetchStats(self.repo)
            self.build(s)
            self.loaded = true
            self.spinner.stopAnimating()
            self.refreshControl?.endRefreshing()
            self.tableView.reloadData()
        }
    }

    private static func num(_ n: Int?) -> String {
        guard let n = n else { return "—" }
        let f = NumberFormatter(); f.numberStyle = .decimal
        return f.string(from: NSNumber(value: n)) ?? String(n)
    }
    private static func date(_ d: Date?) -> String {
        guard let d = d else { return "—" }
        let f = DateFormatter(); f.dateFormat = "dd/MM/yyyy"
        return f.string(from: d)
    }
    private static func ago(_ d: Date?) -> String {
        guard let d = d else { return "—" }
        let s = max(0, Int(Date().timeIntervalSince(d)))
        if s < 3600 { return "\(max(1, s / 60)) phút trước" }
        if s < 86400 { return "\(s / 3600) giờ trước" }
        if s < 86400 * 60 { return "\(s / 86400) ngày trước" }
        if s < 86400 * 730 { return "\(s / (86400 * 30)) tháng trước" }
        return "\(s / (86400 * 365)) năm trước"
    }
    private static func size(_ kb: Int?) -> String {
        guard let kb = kb else { return "—" }
        if kb < 1024 { return "\(kb) KB" }
        return String(format: "%.1f MB", Double(kb) / 1024)
    }
    private static func bytes(_ n: Int) -> String {
        if n < 1024 { return "\(n) B" }
        if n < 1024 * 1024 { return String(format: "%.1f KB", Double(n) / 1024) }
        return String(format: "%.1f MB", Double(n) / 1048576)
    }

    private func build(_ s: RepoStats) {
        var b: [Block] = []
        typealias N = GitHubStatsViewController
        if let r = s.repo {
            var gen: [Row] = [
                .kv("Sao (stars)", N.num(r.stargazersCount), "star"),
                .kv("Fork", N.num(r.forksCount), "tuningfork"),
                .kv("Người theo dõi (watchers)", N.num(r.subscribersCount ?? r.watchersCount), "eye"),
                .kv("Issue đang mở (gồm cả PR)", N.num(r.openIssuesCount), "exclamationmark.circle"),
            ]
            if let n = r.networkCount { gen.append(.kv("Mạng lưới fork", N.num(n), "point.3.connected.trianglepath.dotted")) }
            b.append(Block(header: r.fullName, footer: r.description, rows: gen))

            var info: [Row] = [
                .kv("Hiển thị", (r.isPrivate ?? false) ? "Riêng tư" : "Công khai", (r.isPrivate ?? false) ? "lock" : "globe"),
                .kv("Nhánh mặc định", r.defaultBranch ?? "—", "arrow.triangle.branch"),
                .kv("Ngôn ngữ chính", r.language ?? "—", "chevron.left.forwardslash.chevron.right"),
                .kv("Dung lượng", N.size(r.size), "internaldrive"),
                .kv("Tạo lúc", N.date(r.createdAt), "calendar"),
                .kv("Push gần nhất", N.date(r.pushedAt) + " (" + N.ago(r.pushedAt) + ")", "clock"),
            ]
            if let l = r.license?.name { info.append(.kv("Giấy phép", l, "doc.text")) }
            if r.archived == true { info.append(.kv("Trạng thái", "Đã lưu trữ (archived)", "archivebox")) }
            if r.fork == true { info.append(.kv("Loại", "Là bản fork", "tuningfork")) }
            if let t = r.topics, !t.isEmpty { info.append(.kv("Topics", t.joined(separator: ", "), "tag")) }
            b.append(Block(header: "Thông tin", footer: nil, rows: info))
        } else {
            b.append(Block(header: repo, footer: "Không tải được thông tin repo (mất mạng hoặc token thiếu quyền).", rows: []))
        }

        // Lượt truy cập
        if s.trafficDenied {
            b.append(Block(header: "Lượt truy cập (14 ngày)", footer: "GitHub chỉ cho xem lượt xem/clone với chủ repo hoặc người có quyền push. Hãy dùng token có quyền repo (đủ quyền push).", rows: [.note("Không có quyền xem lượt truy cập.")]))
        } else {
            var rows: [Row] = []
            if let v = s.views {
                let d = v.days.map { GHSDayLite(date: $0.timestamp, count: $0.count, uniques: $0.uniques) }
                rows.append(.chart("Lượt xem trang", "\(N.num(v.count)) lượt xem · \(N.num(v.uniques)) người xem riêng biệt", d, .systemBlue))
            }
            if let c = s.clones {
                let d = c.days.map { GHSDayLite(date: $0.timestamp, count: $0.count, uniques: $0.uniques) }
                rows.append(.chart("Lượt clone", "\(N.num(c.count)) lượt clone · \(N.num(c.uniques)) người clone riêng biệt", d, .systemGreen))
            }
            b.append(Block(header: "Lượt truy cập (14 ngày gần nhất)", footer: "Cột đậm = người riêng biệt, cột nhạt = tổng lượt. GitHub chỉ lưu 14 ngày.", rows: rows))
            if let rf = s.referrers, !rf.isEmpty {
                b.append(Block(header: "Nguồn truy cập hàng đầu", footer: nil,
                               rows: rf.map { .kv($0.referrer, "\(N.num($0.count)) lượt · \(N.num($0.uniques)) người", "arrow.turn.down.right") }))
            }
            if let pa = s.paths, !pa.isEmpty {
                var prow: [Row] = []
                for x in pa {
                    let label = "\(x.path)  ·  \(N.num(x.count)) lượt / \(N.num(x.uniques)) người"
                    prow.append(.link(label, "https://github.com" + x.path, "doc.richtext"))
                }
                b.append(Block(header: "Trang được xem nhiều nhất", footer: nil, rows: prow))
            }
        }

        // Hoạt động
        var act: [Row] = []
        if s.issuesOpen != nil || s.issuesClosed != nil {
            act.append(.kv("Issue đang mở", N.num(s.issuesOpen), "exclamationmark.circle"))
            act.append(.kv("Issue đã đóng", N.num(s.issuesClosed), "checkmark.circle"))
        }
        if s.prsOpen != nil || s.prsMerged != nil {
            act.append(.kv("Pull request đang mở", N.num(s.prsOpen), "arrow.triangle.pull"))
            act.append(.kv("Pull request đã gộp", N.num(s.prsMerged), "arrow.triangle.merge"))
            act.append(.kv("Pull request đóng (không gộp)", N.num(s.prsClosed), "xmark.circle"))
        }
        act.append(.kv("Nhánh", N.num(s.branches), "arrow.triangle.branch"))
        act.append(.kv("Tag", N.num(s.tags), "tag"))
        act.append(.kv("Lần chạy workflow", N.num(s.runs), "gearshape.2"))
        b.append(Block(header: "Hoạt động", footer: nil, rows: act))

        // Ngôn ngữ
        if let lg = s.languages, !lg.isEmpty {
            let total = max(1, lg.values.reduce(0, +))
            var rows: [Row] = []
            for (name, n) in lg.sorted(by: { $0.value > $1.value }) {
                let pct = String(format: "%.1f", Double(n) * 100 / Double(total))
                rows.append(.kv(name, "\(pct)% · \(N.bytes(n))", "chevron.left.forwardslash.chevron.right"))
            }
            b.append(Block(header: "Ngôn ngữ", footer: nil, rows: rows))
        }

        // Người đóng góp
        if let ct = s.contributors, !ct.isEmpty {
            let sum = ct.reduce(0) { $0 + $1.contributions }
            var rows: [Row] = [.kv("Số người đóng góp", ct.count >= 100 ? "100+" : String(ct.count), "person.3"),
                               .kv("Tổng commit (của những người này)", N.num(sum), "arrow.triangle.2.circlepath")]
            rows += ct.prefix(10).map { .kv("@\($0.login)", "\(N.num($0.contributions)) commit", "person.crop.circle") }
            b.append(Block(header: "Người đóng góp", footer: ct.count > 10 ? "Hiện 10 người nhiều commit nhất." : nil, rows: rows))
        }

        // Releases
        if let rl = s.releases, !rl.isEmpty {
            let all = rl.flatMap { $0.assets }.reduce(0) { $0 + $1.downloadCount }
            var rows: [Row] = [.kv("Số release", N.num(rl.count), "shippingbox"),
                               .kv("Tổng lượt tải file đính kèm", N.num(all), "arrow.down.circle")]
            for r in rl.prefix(10) {
                let dl = r.assets.reduce(0) { $0 + $1.downloadCount }
                rows.append(.kv(r.name?.isEmpty == false ? r.name! : r.tagName, r.assets.isEmpty ? "không có file" : "\(N.num(dl)) lượt tải", "shippingbox.fill"))
            }
            b.append(Block(header: "Releases", footer: rl.count > 10 ? "Hiện 10 release mới nhất." : nil, rows: rows))
        }

        if let r = s.repo {
            b.append(Block(header: nil, footer: nil, rows: [
                .link("Mở Insights trên GitHub", r.htmlUrl + "/pulse", "chart.bar.xaxis"),
                .link("Biểu đồ sao / người theo dõi", r.htmlUrl + "/stargazers", "star.circle"),
                .link("Mở repo trên GitHub", r.htmlUrl, "arrow.up.right.square"),
            ]))
        }
        blocks = b
    }

    // MARK: Bảng

    override func numberOfSections(in tableView: UITableView) -> Int { loaded ? blocks.count : 0 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { blocks[section].rows.count }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { blocks[section].header }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? { blocks[section].footer }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = blocks[indexPath.section].rows[indexPath.row]
        switch row {
        case .chart(let t, let sum, let days, let color):
            let c = tableView.dequeueReusableCell(withIdentifier: "chart", for: indexPath) as! ChartCell
            c.titleLabel.text = t
            c.sumLabel.text = sum
            c.bars.tint1 = color
            c.bars.total = days.map { $0.count }
            c.bars.unique = days.map { $0.uniques }
            c.bars.days = days.map { $0.date }
            c.bars.setNeedsDisplay()
            return c
        case .kv(let k, let v, let icon):
            let c = UITableViewCell(style: .value1, reuseIdentifier: nil)
            c.selectionStyle = .none
            c.textLabel?.text = k
            c.textLabel?.numberOfLines = 0
            c.detailTextLabel?.text = v
            c.detailTextLabel?.numberOfLines = 0
            c.imageView?.image = UIImage(systemName: icon)
            return c
        case .link(let t, _, let icon):
            let c = UITableViewCell(style: .default, reuseIdentifier: nil)
            c.textLabel?.text = t
            c.textLabel?.numberOfLines = 0
            c.textLabel?.textColor = view.tintColor
            c.imageView?.image = UIImage(systemName: icon)
            c.accessoryType = .disclosureIndicator
            return c
        case .note(let t):
            let c = UITableViewCell(style: .default, reuseIdentifier: nil)
            c.selectionStyle = .none
            c.textLabel?.text = t
            c.textLabel?.textColor = .secondaryLabel
            c.textLabel?.numberOfLines = 0
            return c
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if case .link(_, let u, _) = blocks[indexPath.section].rows[indexPath.row], let url = URL(string: u) {
            UIApplication.shared.open(url)
        }
    }
}
