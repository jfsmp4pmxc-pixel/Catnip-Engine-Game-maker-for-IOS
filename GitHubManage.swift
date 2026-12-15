// GitHubManage.swift — quản lý repo GitHub chi tiết: form tạo/sửa repo đầy đủ tuỳ chọn, commits, cộng tác viên, fork (kể cả fork bằng link).
// Dùng chung GitHubAPI (GitHub.swift). Chưa build/kiểm chứng.

import UIKit

private func ghOpen(_ s: String) {
    if let u = URL(string: s) { UIApplication.shared.open(u) }
}

private let ghRelative: RelativeDateTimeFormatter = {
    let f = RelativeDateTimeFormatter()
    f.locale = Locale(identifier: "vi_VN")
    f.unitsStyle = .short
    return f
}()

// MARK: - Mô hình

struct GHLicense: Decodable { let key: String?; let name: String? }
struct GHRepoRef: Decodable { let fullName: String; let htmlUrl: String; let defaultBranch: String? }
struct GHPerms: Decodable { let admin: Bool?; let push: Bool?; let pull: Bool? }

struct GHRepoDetail: Decodable {
    let id: Int
    let name: String
    let fullName: String
    let isPrivate: Bool
    let defaultBranch: String?
    let htmlUrl: String
    let description: String?
    let homepage: String?
    let fork: Bool?
    let archived: Bool?
    let isTemplate: Bool?
    let hasIssues: Bool?
    let hasProjects: Bool?
    let hasWiki: Bool?
    let hasDiscussions: Bool?
    let allowSquashMerge: Bool?
    let allowMergeCommit: Bool?
    let allowRebaseMerge: Bool?
    let deleteBranchOnMerge: Bool?
    let topics: [String]?
    let license: GHLicense?
    let parent: GHRepoRef?
    let owner: GHUser?
    let forksCount: Int?
    let stargazersCount: Int?
    let pushedAt: Date?
    let permissions: GHPerms?
    enum CodingKeys: String, CodingKey {
        case id, name, fullName, isPrivate = "private", defaultBranch, htmlUrl, description, homepage, fork, archived, isTemplate
        case hasIssues, hasProjects, hasWiki, hasDiscussions, allowSquashMerge, allowMergeCommit, allowRebaseMerge, deleteBranchOnMerge
        case topics, license, parent, owner, forksCount, stargazersCount, pushedAt, permissions
    }
}

struct GHCommitPerson: Decodable { let name: String?; let date: Date? }
struct GHCommitInner: Decodable { let message: String; let author: GHCommitPerson? }
struct GHCommitItem: Decodable {
    let sha: String
    let htmlUrl: String
    let commit: GHCommitInner
    let author: GHUser?
}
struct GHCommitFile: Decodable {
    let filename: String
    let status: String?
    let additions: Int?
    let deletions: Int?
    let patch: String?
}
struct GHCommitStats: Decodable { let additions: Int?; let deletions: Int?; let total: Int? }
struct GHCommitDetail: Decodable {
    let sha: String
    let htmlUrl: String
    let commit: GHCommitInner
    let author: GHUser?
    let stats: GHCommitStats?
    let files: [GHCommitFile]?
}

struct GHCollaborator: Decodable {
    let login: String
    let roleName: String?
}
struct GHInvitation: Decodable {
    let id: Int
    let invitee: GHUser?
    let permissions: String?
}

// MARK: - API

extension GitHubAPI {
    func repoDetail(_ repo: String) async throws -> GHRepoDetail { try await get(GHRepoDetail.self, "/repos/\(repo)") }

    func myRepoDetails() async throws -> [GHRepoDetail] {
        var all: [GHRepoDetail] = []
        for page in 1...4 {
            let batch = try await get([GHRepoDetail].self, "/user/repos",
                                      query: ["per_page": "100", "page": String(page), "sort": "pushed", "affiliation": "owner"])
            all += batch
            if batch.count < 100 { break }
        }
        return all
    }

    func orgs() async throws -> [GHUser] { try await get([GHUser].self, "/user/orgs", query: ["per_page": "100"]) }

    func createRepoFull(org: String?, body: [String: Any]) async throws -> GHRepoDetail {
        try await send(GHRepoDetail.self, "POST", org.map { "/orgs/\($0)/repos" } ?? "/user/repos", body: body)
    }
    func updateRepo(_ repo: String, body: [String: Any]) async throws -> GHRepoDetail {
        try await send(GHRepoDetail.self, "PATCH", "/repos/\(repo)", body: body)
    }
    func setTopics(_ repo: String, _ names: [String]) async throws {
        try await call("PUT", "/repos/\(repo)/topics", body: ["names": names])
    }

    // Commits
    func commits(_ repo: String, branch: String?, page: Int, perPage: Int = 30) async throws -> [GHCommitItem] {
        var q = ["per_page": String(perPage), "page": String(page)]
        if let b = branch, !b.isEmpty { q["sha"] = b }
        return try await get([GHCommitItem].self, "/repos/\(repo)/commits", query: q)
    }
    func commitDetail(_ repo: String, sha: String) async throws -> GHCommitDetail {
        try await get(GHCommitDetail.self, "/repos/\(repo)/commits/\(sha)")
    }
    func createBranch(_ repo: String, name: String, sha: String) async throws {
        try await call("POST", "/repos/\(repo)/git/refs", body: ["ref": "refs/heads/\(name)", "sha": sha])
    }
    /// Đặt nhánh về đúng commit `sha` (ghi đè lịch sử phía sau).
    func resetBranch(_ repo: String, branch: String, sha: String) async throws {
        try await call("PATCH", "/repos/\(repo)/git/refs/heads/\(branch)", body: ["sha": sha, "force": true])
    }

    // Cộng tác viên
    func collaborators(_ repo: String) async throws -> [GHCollaborator] {
        try await get([GHCollaborator].self, "/repos/\(repo)/collaborators", query: ["per_page": "100"])
    }
    func invitations(_ repo: String) async throws -> [GHInvitation] {
        try await get([GHInvitation].self, "/repos/\(repo)/invitations", query: ["per_page": "100"])
    }
    func addCollaborator(_ repo: String, user: String, permission: String) async throws {
        try await call("PUT", "/repos/\(repo)/collaborators/\(user)", body: ["permission": permission])
    }
    func removeCollaborator(_ repo: String, user: String) async throws {
        try await call("DELETE", "/repos/\(repo)/collaborators/\(user)")
    }
    func deleteInvitation(_ repo: String, id: Int) async throws {
        try await call("DELETE", "/repos/\(repo)/invitations/\(id)")
    }

    // Fork
    func forks(_ repo: String) async throws -> [GHRepoDetail] {
        try await get([GHRepoDetail].self, "/repos/\(repo)/forks", query: ["per_page": "50", "sort": "newest"])
    }
    /// Fork rồi chờ đến khi repo mới có commit (GitHub tạo fork bất đồng bộ).
    func fork(_ repo: String, name: String?, defaultBranchOnly: Bool, org: String?) async throws -> GHRepoDetail {
        var body: [String: Any] = ["default_branch_only": defaultBranchOnly]
        if let n = name, !n.isEmpty { body["name"] = n }
        if let o = org, !o.isEmpty { body["organization"] = o }
        let r = try await send(GHRepoDetail.self, "POST", "/repos/\(repo)/forks", body: body)
        for _ in 0..<25 {
            if (try? await commits(r.fullName, branch: nil, page: 1, perPage: 1)) != nil { break }
            try await Task.sleep(nanoseconds: 1_500_000_000)
        }
        return r
    }
    func syncFork(_ repo: String, branch: String) async throws -> String {
        let d = try await call("POST", "/repos/\(repo)/merge-upstream", body: ["branch": branch])
        let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any]
        return (obj?["message"] as? String) ?? "Đã đồng bộ."
    }
}

/// Lấy "owner/repo" từ link GitHub (https, ssh, có hoặc không .git / đường dẫn con) hoặc từ chuỗi owner/repo.
func parseGitHubRepoRef(_ input: String) -> String? {
    var t = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if let i = t.firstIndex(where: { $0 == "?" || $0 == "#" }) { t = String(t[..<i]) }
    if t.hasPrefix("git@github.com:") { t = String(t.dropFirst("git@github.com:".count)) }
    for p in ["https://", "http://", "ssh://git@"] where t.hasPrefix(p) { t = String(t.dropFirst(p.count)) }
    for p in ["www.github.com/", "github.com/"] where t.hasPrefix(p) { t = String(t.dropFirst(p.count)) }
    let parts = t.split(separator: "/").map(String.init)
    guard parts.count >= 2 else { return nil }
    var repo = parts[1]
    if repo.hasSuffix(".git") { repo.removeLast(4) }
    let ok = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.")
    for s in [parts[0], repo] {
        if s.isEmpty || s.unicodeScalars.contains(where: { !ok.contains($0) }) { return nil }
    }
    return parts[0] + "/" + repo
}

// MARK: - Form tổng quát

/// Form dạng bảng: ô chữ, công tắc, lựa chọn (menu). Giá trị nằm trong `values`.
final class GHFormViewController: UITableViewController, UITextFieldDelegate {
    enum Row {
        case text(String, String, String)          // key, tiêu đề, gợi ý
        case toggle(String, String)                // key, tiêu đề
        case choice(String, String)                // key, tiêu đề (lựa chọn ở `options[key]`)
        case link(String, String, () -> Void)     // tiêu đề, biểu tượng, hành động
    }
    struct Section { var header: String?; var footer: String?; var rows: [Row] }

    var sections: [Section]
    var values: [String: Any]
    var options: [String: [(value: String, label: String)]] = [:]
    var onSubmit: ((GHFormViewController) -> Void)?
    private let submitTitle: String
    private let spinner = UIActivityIndicatorView(style: .medium)

    init(title: String, submitTitle: String, sections: [Section], values: [String: Any]) {
        self.sections = sections
        self.values = values
        self.submitTitle = submitTitle
        super.init(style: .insetGrouped)
        self.title = title
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: submitTitle, style: .done, target: self, action: #selector(submitTapped))
        tableView.keyboardDismissMode = .interactive
    }

    func str(_ key: String) -> String { (values[key] as? String) ?? "" }
    func flag(_ key: String) -> Bool { (values[key] as? Bool) ?? false }

    func setBusy(_ busy: Bool) {
        if busy {
            spinner.startAnimating()
            navigationItem.rightBarButtonItem = UIBarButtonItem(customView: spinner)
        } else {
            navigationItem.rightBarButtonItem = UIBarButtonItem(title: submitTitle, style: .done, target: self, action: #selector(submitTapped))
        }
        tableView.isUserInteractionEnabled = !busy
    }

    @objc private func submitTapped() {
        view.endEditing(true)
        onSubmit?(self)
    }

    // MARK: Bảng

    override func numberOfSections(in tableView: UITableView) -> Int { sections.count }
    override func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int { sections[section].rows.count }
    override func tableView(_ tv: UITableView, titleForHeaderInSection section: Int) -> String? { sections[section].header }
    override func tableView(_ tv: UITableView, titleForFooterInSection section: Int) -> String? { sections[section].footer }

    private func label(for key: String) -> String {
        let v = str(key)
        return options[key]?.first { $0.value == v }?.label ?? (v.isEmpty ? "—" : v)
    }

    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        switch sections[ip.section].rows[ip.row] {
        case .text(let key, let title, let placeholder):
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.selectionStyle = .none
            let l = UILabel(); l.text = title; l.font = .systemFont(ofSize: 16)
            l.setContentHuggingPriority(.required, for: .horizontal)
            let f = UITextField()
            f.placeholder = placeholder
            f.text = str(key)
            f.autocapitalizationType = .none
            f.autocorrectionType = .no
            f.clearButtonMode = .whileEditing
            f.returnKeyType = .done
            f.delegate = self
            f.addAction(UIAction { [weak self, weak f] _ in self?.values[key] = f?.text ?? "" }, for: .editingChanged)
            for v in [l, f] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; cell.contentView.addSubview(v) }
            let g = cell.contentView.layoutMarginsGuide
            NSLayoutConstraint.activate([
                l.leadingAnchor.constraint(equalTo: g.leadingAnchor),
                l.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
                l.widthAnchor.constraint(equalToConstant: 112),
                f.leadingAnchor.constraint(equalTo: l.trailingAnchor, constant: 8),
                f.trailingAnchor.constraint(equalTo: g.trailingAnchor),
                f.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 12),
                f.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -12)
            ])
            return cell
        case .toggle(let key, let title):
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.selectionStyle = .none
            cell.textLabel?.text = title
            cell.textLabel?.numberOfLines = 0
            let sw = UISwitch()
            sw.isOn = flag(key)
            sw.addAction(UIAction { [weak self, weak sw] _ in self?.values[key] = sw?.isOn ?? false }, for: .valueChanged)
            cell.accessoryView = sw
            return cell
        case .choice(let key, let title):
            let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
            cell.textLabel?.text = title
            cell.detailTextLabel?.text = label(for: key)
            cell.accessoryType = .disclosureIndicator
            return cell
        case .link(let title, let icon, _):
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.textLabel?.text = title
            cell.textLabel?.textColor = view.tintColor
            cell.imageView?.image = UIImage(systemName: icon)
            return cell
        }
    }

    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        view.endEditing(true)
        switch sections[ip.section].rows[ip.row] {
        case .choice(let key, let title):
            let ac = UIAlertController(title: title, message: nil, preferredStyle: .actionSheet)
            for o in options[key] ?? [] {
                ac.addAction(UIAlertAction(title: (o.value == str(key) ? "✓ " : "") + o.label, style: .default) { [weak self] _ in
                    self?.values[key] = o.value
                    self?.tableView.reloadData()
                })
            }
            ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
            ac.popoverPresentationController?.sourceView = tv.cellForRow(at: ip)
            present(ac, animated: true)
        case .link(_, _, let action):
            action()
        default: break
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder() }
}

// MARK: - Các form repo

enum GitHubRepoForms {
    static let licenses: [(value: String, label: String)] = [
        ("", "Không có"), ("mit", "MIT"), ("apache-2.0", "Apache 2.0"), ("gpl-3.0", "GNU GPL v3"), ("gpl-2.0", "GNU GPL v2"),
        ("agpl-3.0", "GNU AGPL v3"), ("lgpl-3.0", "GNU LGPL v3"), ("lgpl-2.1", "GNU LGPL v2.1"), ("bsd-2-clause", "BSD 2-Clause"),
        ("bsd-3-clause", "BSD 3-Clause"), ("mpl-2.0", "Mozilla MPL 2.0"), ("unlicense", "The Unlicense"), ("cc0-1.0", "CC0 1.0"),
        ("epl-2.0", "Eclipse EPL 2.0"), ("bsl-1.0", "Boost 1.0"), ("isc", "ISC"), ("artistic-2.0", "Artistic 2.0"), ("zlib", "zlib")
    ]
    static let gitignores: [(value: String, label: String)] =
        [("", "Không có")] + ["Swift", "Objective-C", "Python", "Node", "Java", "C", "C++", "CSharp", "Go", "Rust", "Lua", "Unity",
                              "UnrealEngine", "Godot", "Kotlin", "Ruby", "Dart", "Global/macOS"].map { ($0, $0) }
    static let visibility: [(value: String, label: String)] = [("public", "Công khai (public)"), ("private", "Riêng tư (private)")]

    private static func topicList(_ s: String) -> [String] {
        s.split(whereSeparator: { $0 == "," || $0 == " " || $0 == "\n" })
            .map { $0.lowercased().trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// Form tạo repo mới đầy đủ tuỳ chọn. `done(repo, gắnVàoDựÁn)` gọi khi tạo xong.
    static func create(defaultName: String, done: @escaping (GHRepoDetail, Bool) -> Void) -> GHFormViewController {
        let form = GHFormViewController(
            title: "Tạo repo mới", submitTitle: "Tạo",
            sections: [
                .init(header: "Thông tin", footer: "Tên chỉ gồm chữ, số, dấu - _ .", rows: [
                    .choice("owner", "Chủ sở hữu"), .text("name", "Tên repo", "tên-repo"), .text("desc", "Mô tả", "tuỳ chọn"),
                    .text("homepage", "Trang chủ", "https://…"), .text("topics", "Chủ đề", "game, lua (cách nhau bằng dấu phẩy)"),
                    .choice("visibility", "Hiển thị")
                ]),
                .init(header: "Khởi tạo", footer: "Chọn .gitignore hoặc giấy phép thì repo luôn được khởi tạo kèm một commit.", rows: [
                    .toggle("readme", "Thêm file README"), .choice("gitignore", "Mẫu .gitignore"), .choice("license", "Giấy phép"),
                    .toggle("template", "Dùng làm repo mẫu (template)")
                ]),
                .init(header: "Tính năng", footer: nil, rows: [
                    .toggle("issues", "Issues"), .toggle("projects", "Projects"), .toggle("wiki", "Wiki"), .toggle("discussions", "Discussions")
                ]),
                .init(header: "Gộp pull request", footer: nil, rows: [
                    .toggle("squash", "Cho phép squash merge"), .toggle("mergeCommit", "Cho phép merge commit"),
                    .toggle("rebase", "Cho phép rebase merge"), .toggle("deleteBranch", "Tự xoá nhánh sau khi gộp")
                ]),
                .init(header: "Sau khi tạo", footer: nil, rows: [.toggle("attach", "Gắn repo vào dự án hiện tại")])
            ],
            values: ["owner": "", "name": defaultName, "desc": "", "homepage": "", "topics": "", "visibility": "private",
                     "readme": true, "gitignore": "", "license": "", "template": false,
                     "issues": true, "projects": true, "wiki": true, "discussions": false,
                     "squash": true, "mergeCommit": true, "rebase": true, "deleteBranch": false, "attach": true])
        form.options["visibility"] = visibility
        form.options["gitignore"] = gitignores
        form.options["license"] = licenses
        form.options["owner"] = [("", "Tài khoản của tôi")]
        Task { @MainActor in
            if let orgs = try? await GitHubAPI.shared.orgs(), !orgs.isEmpty {
                form.options["owner"] = [("", "Tài khoản của tôi")] + orgs.map { ($0.login, "Tổ chức " + $0.login) }
                form.tableView.reloadData()
            }
        }
        form.onSubmit = { f in
            let name = f.str("name").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { f.showError(GHError("Hãy nhập tên repo.")); return }
            var body: [String: Any] = [
                "name": name, "private": f.str("visibility") != "public",
                "auto_init": f.flag("readme") || !f.str("gitignore").isEmpty || !f.str("license").isEmpty,
                "has_issues": f.flag("issues"), "has_projects": f.flag("projects"), "has_wiki": f.flag("wiki"),
                "is_template": f.flag("template"),
                "allow_squash_merge": f.flag("squash"), "allow_merge_commit": f.flag("mergeCommit"),
                "allow_rebase_merge": f.flag("rebase"), "delete_branch_on_merge": f.flag("deleteBranch")
            ]
            if !f.str("desc").isEmpty { body["description"] = f.str("desc") }
            if !f.str("homepage").isEmpty { body["homepage"] = f.str("homepage") }
            if !f.str("gitignore").isEmpty { body["gitignore_template"] = f.str("gitignore") }
            if !f.str("license").isEmpty { body["license_template"] = f.str("license") }
            let payload = body
            let org = f.str("owner").isEmpty ? nil : f.str("owner")
            let topics = topicList(f.str("topics"))
            let discussions = f.flag("discussions")
            let attach = f.flag("attach")
            f.setBusy(true)
            Task { @MainActor in
                do {
                    var r = try await GitHubAPI.shared.createRepoFull(org: org, body: payload)
                    if !topics.isEmpty { try? await GitHubAPI.shared.setTopics(r.fullName, topics) }
                    if discussions, let u = try? await GitHubAPI.shared.updateRepo(r.fullName, body: ["has_discussions": true]) { r = u }
                    f.setBusy(false)
                    done(r, attach)
                } catch {
                    f.setBusy(false)
                    f.showError(error)
                }
            }
        }
        return form
    }

    /// Form sửa thiết lập repo (tên, mô tả, hiển thị, nhánh mặc định, tính năng, cách gộp PR, lưu trữ…).
    static func settings(_ repo: GHRepoDetail, branches: [String], done: @escaping (GHRepoDetail) -> Void) -> GHFormViewController {
        let canAdmin = repo.permissions?.admin ?? true
        let form = GHFormViewController(
            title: "Thiết lập repo", submitTitle: "Lưu",
            sections: [
                .init(header: repo.fullName, footer: canAdmin ? nil : "Tài khoản này không có quyền quản trị repo, một số thay đổi có thể bị từ chối.", rows: [
                    .text("name", "Tên repo", "tên-repo"), .text("desc", "Mô tả", "tuỳ chọn"), .text("homepage", "Trang chủ", "https://…"),
                    .text("topics", "Chủ đề", "game, lua"), .choice("visibility", "Hiển thị"), .choice("branch", "Nhánh mặc định")
                ]),
                .init(header: "Tính năng", footer: nil, rows: [
                    .toggle("issues", "Issues"), .toggle("projects", "Projects"), .toggle("wiki", "Wiki"),
                    .toggle("discussions", "Discussions"), .toggle("template", "Repo mẫu (template)")
                ]),
                .init(header: "Gộp pull request", footer: nil, rows: [
                    .toggle("squash", "Cho phép squash merge"), .toggle("mergeCommit", "Cho phép merge commit"),
                    .toggle("rebase", "Cho phép rebase merge"), .toggle("deleteBranch", "Tự xoá nhánh sau khi gộp")
                ]),
                .init(header: "Lưu trữ", footer: "Repo đã lưu trữ chỉ đọc: không push, không tạo issue.", rows: [.toggle("archived", "Lưu trữ (archive) repo")]),
                .init(header: nil, footer: nil, rows: [.link("Mở trên GitHub", "safari", { ghOpen(repo.htmlUrl) })])
            ],
            values: ["name": repo.name, "desc": repo.description ?? "", "homepage": repo.homepage ?? "",
                     "topics": (repo.topics ?? []).joined(separator: ", "),
                     "visibility": repo.isPrivate ? "private" : "public", "branch": repo.defaultBranch ?? "",
                     "issues": repo.hasIssues ?? true, "projects": repo.hasProjects ?? true, "wiki": repo.hasWiki ?? true,
                     "discussions": repo.hasDiscussions ?? false, "template": repo.isTemplate ?? false,
                     "squash": repo.allowSquashMerge ?? true, "mergeCommit": repo.allowMergeCommit ?? true,
                     "rebase": repo.allowRebaseMerge ?? true, "deleteBranch": repo.deleteBranchOnMerge ?? false,
                     "archived": repo.archived ?? false])
        form.options["visibility"] = visibility
        form.options["branch"] = (branches.isEmpty ? [repo.defaultBranch ?? "main"] : branches).map { ($0, $0) }
        form.onSubmit = { f in
            let name = f.str("name").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { f.showError(GHError("Tên repo không được để trống.")); return }
            var body: [String: Any] = [
                "name": name, "description": f.str("desc"), "homepage": f.str("homepage"),
                "private": f.str("visibility") != "public",
                "has_issues": f.flag("issues"), "has_projects": f.flag("projects"), "has_wiki": f.flag("wiki"),
                "has_discussions": f.flag("discussions"), "is_template": f.flag("template"),
                "allow_squash_merge": f.flag("squash"), "allow_merge_commit": f.flag("mergeCommit"),
                "allow_rebase_merge": f.flag("rebase"), "delete_branch_on_merge": f.flag("deleteBranch"),
                "archived": f.flag("archived")
            ]
            if !f.str("branch").isEmpty, f.str("branch") != repo.defaultBranch { body["default_branch"] = f.str("branch") }
            let payload = body
            let topics = topicList(f.str("topics"))
            let go = {
                f.setBusy(true)
                Task { @MainActor in
                    do {
                        var r = try await GitHubAPI.shared.updateRepo(repo.fullName, body: payload)
                        if topics != (repo.topics ?? []) { try await GitHubAPI.shared.setTopics(r.fullName, topics) }
                        if let again = try? await GitHubAPI.shared.repoDetail(r.fullName) { r = again }
                        f.setBusy(false)
                        done(r)
                    } catch {
                        f.setBusy(false)
                        f.showError(error)
                    }
                }
            }
            if body["private"] as? Bool != repo.isPrivate {
                let toPublic = (body["private"] as? Bool) == false
                f.confirmDestructive(title: toPublic ? "Chuyển sang công khai?" : "Chuyển sang riêng tư?",
                                     message: toPublic ? "Mọi người đều thấy code và lịch sử của repo." : "Repo sẽ ẩn với người ngoài; sao và theo dõi có thể mất.",
                                     button: "Tiếp tục", onConfirm: go)
            } else { go() }
        }
        return form
    }

    /// Form fork: đặt tên, chỉ nhánh mặc định, fork vào tổ chức nào.
    static func fork(source: GHRepoDetail, done: @escaping (GHRepoDetail, Bool) -> Void) -> GHFormViewController {
        let form = GHFormViewController(
            title: "Fork " + source.fullName, submitTitle: "Fork",
            sections: [
                .init(header: source.fullName,
                      footer: (source.description ?? "") + ((source.description ?? "").isEmpty ? "" : "\n") + "Fork xong có thể gắn thẳng vào dự án và tải về.",
                      rows: [.choice("owner", "Fork vào"), .text("name", "Tên fork", source.name),
                             .toggle("defaultOnly", "Chỉ sao chép nhánh mặc định"), .toggle("attach", "Gắn fork vào dự án hiện tại")])
            ],
            values: ["owner": "", "name": source.name, "defaultOnly": false, "attach": true])
        form.options["owner"] = [("", "Tài khoản của tôi")]
        Task { @MainActor in
            if let orgs = try? await GitHubAPI.shared.orgs(), !orgs.isEmpty {
                form.options["owner"] = [("", "Tài khoản của tôi")] + orgs.map { ($0.login, "Tổ chức " + $0.login) }
                form.tableView.reloadData()
            }
        }
        form.onSubmit = { f in
            let name = f.str("name").trimmingCharacters(in: .whitespacesAndNewlines)
            let org = f.str("owner").isEmpty ? nil : f.str("owner")
            let only = f.flag("defaultOnly"), attach = f.flag("attach")
            f.setBusy(true)
            Task { @MainActor in
                do {
                    let r = try await GitHubAPI.shared.fork(source.fullName, name: name == source.name ? nil : name, defaultBranchOnly: only, org: org)
                    f.setBusy(false)
                    done(r, attach)
                } catch {
                    f.setBusy(false)
                    f.showError(error)
                }
            }
        }
        return form
    }
}

// MARK: - Commits

final class GitHubCommitsViewController: UITableViewController {
    private let repo: String
    private var branch: String
    private var commits: [GHCommitItem] = []
    private var page = 1
    private var hasMore = true
    private var loading = false
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let branchButton = UIButton(type: .system)

    init(repo: String, branch: String) {
        self.repo = repo
        self.branch = branch
        super.init(style: .insetGrouped)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Commits"
        branchButton.setImage(UIImage(systemName: "arrow.triangle.branch"), for: .normal)
        branchButton.setTitle(" " + branch, for: .normal)
        branchButton.addAction(UIAction { [weak self] _ in self?.chooseBranch() }, for: .touchUpInside)
        navigationItem.rightBarButtonItems = [UIBarButtonItem(customView: branchButton), UIBarButtonItem(customView: spinner)]
        refreshControl = UIRefreshControl()
        refreshControl?.addTarget(self, action: #selector(reload), for: .valueChanged)
        reload()
    }

    @objc private func reload() {
        commits = []; page = 1; hasMore = true
        loadMore()
    }

    private func loadMore() {
        guard !loading, hasMore else { return }
        loading = true
        spinner.startAnimating()
        let p = page
        Task { @MainActor in
            do {
                let batch = try await GitHubAPI.shared.commits(self.repo, branch: self.branch, page: p)
                self.commits += batch
                self.hasMore = batch.count >= 30
                self.page = p + 1
            } catch {
                self.hasMore = false
                self.showError(error)
            }
            self.loading = false
            self.spinner.stopAnimating()
            self.refreshControl?.endRefreshing()
            self.tableView.reloadData()
        }
    }

    private func chooseBranch() {
        Task { @MainActor in
            do {
                let names = try await GitHubAPI.shared.listBranches(self.repo)
                let ac = UIAlertController(title: "Chọn nhánh", message: nil, preferredStyle: .actionSheet)
                for n in names {
                    ac.addAction(UIAlertAction(title: (n == self.branch ? "✓ " : "") + n, style: .default) { _ in
                        self.branch = n
                        self.branchButton.setTitle(" " + n, for: .normal)
                        self.reload()
                    })
                }
                ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
                ac.popoverPresentationController?.sourceView = self.branchButton
                self.present(ac, animated: true)
            } catch { self.showError(error) }
        }
    }

    override func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int { commits.count }
    override func tableView(_ tv: UITableView, titleForFooterInSection section: Int) -> String? {
        commits.isEmpty && !loading ? "Nhánh này chưa có commit." : nil
    }

    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = commits[ip.row]
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.textLabel?.text = c.commit.message.components(separatedBy: "\n").first
        cell.textLabel?.numberOfLines = 2
        var parts = [c.author?.login ?? c.commit.author?.name ?? "?"]
        if let d = c.commit.author?.date { parts.append(ghRelative.localizedString(for: d, relativeTo: Date())) }
        parts.append(String(c.sha.prefix(7)))
        cell.detailTextLabel?.text = parts.joined(separator: " · ")
        cell.accessoryType = .disclosureIndicator
        if ip.row == commits.count - 3 { loadMore() }
        return cell
    }

    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        navigationController?.pushViewController(
            GitHubCommitDetailViewController(repo: repo, branch: branch, sha: commits[ip.row].sha), animated: true)
    }
}

final class GitHubCommitDetailViewController: UITableViewController {
    private let repo: String
    private let branch: String
    private let sha: String
    private var detail: GHCommitDetail?

    init(repo: String, branch: String, sha: String) {
        self.repo = repo; self.branch = branch; self.sha = sha
        super.init(style: .insetGrouped)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(sha.prefix(7))
        Task { @MainActor in
            do { self.detail = try await GitHubAPI.shared.commitDetail(self.repo, sha: self.sha) }
            catch { self.showError(error) }
            self.tableView.reloadData()
        }
    }

    private var files: [GHCommitFile] { detail?.files ?? [] }

    override func numberOfSections(in tableView: UITableView) -> Int { 3 }
    override func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section { case 0: return detail == nil ? 0 : 1; case 1: return 5; default: return files.count }
    }
    override func tableView(_ tv: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "Nội dung"
        case 1: return "Thao tác"
        default:
            guard let s = detail?.stats else { return "File thay đổi" }
            return "File thay đổi · +\(s.additions ?? 0) −\(s.deletions ?? 0)"
        }
    }

    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        switch ip.section {
        case 0:
            let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
            cell.selectionStyle = .none
            cell.textLabel?.text = detail?.commit.message
            cell.textLabel?.numberOfLines = 0
            var parts = [detail?.author?.login ?? detail?.commit.author?.name ?? "?"]
            if let d = detail?.commit.author?.date { parts.append(DateFormatter.localizedString(from: d, dateStyle: .medium, timeStyle: .short)) }
            parts.append(sha)
            cell.detailTextLabel?.text = parts.joined(separator: "\n")
            cell.detailTextLabel?.numberOfLines = 0
            return cell
        case 1:
            let items: [(String, String, Bool)] = [("Sao chép SHA", "doc.on.doc", false), ("Mở trên GitHub", "safari", false),
                                                   ("Tạo nhánh từ commit này…", "arrow.triangle.branch", false),
                                                   ("Đặt nhánh “\(branch)” về commit này…", "arrow.uturn.backward.circle", true),
                                                   ("Sao chép lệnh git checkout", "terminal", false)]
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.textLabel?.text = items[ip.row].0
            cell.textLabel?.textColor = items[ip.row].2 ? .systemRed : view.tintColor
            cell.imageView?.image = UIImage(systemName: items[ip.row].1)
            cell.imageView?.tintColor = items[ip.row].2 ? .systemRed : view.tintColor
            return cell
        default:
            let f = files[ip.row]
            let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
            cell.textLabel?.text = f.filename
            cell.textLabel?.numberOfLines = 2
            cell.detailTextLabel?.text = "\(f.status ?? "") · +\(f.additions ?? 0) −\(f.deletions ?? 0)"
            cell.accessoryType = f.patch == nil ? .none : .disclosureIndicator
            return cell
        }
    }

    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        if ip.section == 2 {
            let f = files[ip.row]
            if let p = f.patch { navigationController?.pushViewController(GitHubPatchViewController(title: f.filename, patch: p), animated: true) }
            return
        }
        guard ip.section == 1 else { return }
        switch ip.row {
        case 0: UIPasteboard.general.string = sha
        case 1: ghOpen(detail?.htmlUrl ?? "https://github.com/\(repo)/commit/\(sha)")
        case 2:
            promptText(title: "Tạo nhánh", message: "Nhánh mới trỏ tới commit \(sha.prefix(7)).", placeholder: "tên-nhánh", confirm: "Tạo") { [weak self] name in
                guard let self = self else { return }
                let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !n.isEmpty else { return }
                Task { @MainActor in
                    do {
                        try await GitHubAPI.shared.createBranch(self.repo, name: n, sha: self.sha)
                        self.toast("Đã tạo nhánh \(n).")
                    } catch { self.showError(error) }
                }
            }
        case 3:
            confirmDestructive(title: "Đặt nhánh \(branch) về \(sha.prefix(7))?",
                               message: "Mọi commit sau commit này trên nhánh \(branch) sẽ bị bỏ khỏi nhánh (ghi đè lịch sử, không hoàn tác được từ app). Token cần quyền push.",
                               button: "Đặt lại") { [weak self] in
                guard let self = self else { return }
                Task { @MainActor in
                    do {
                        try await GitHubAPI.shared.resetBranch(self.repo, branch: self.branch, sha: self.sha)
                        self.toast("Nhánh \(self.branch) đã về \(self.sha.prefix(7)). Hãy Pull lại để cập nhật máy.")
                    } catch { self.showError(error) }
                }
            }
        default:
            UIPasteboard.general.string = "git fetch origin && git checkout \(sha)"
        }
    }

    private func toast(_ text: String) {
        let ac = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        present(ac, animated: true)
    }
}

final class GitHubPatchViewController: UIViewController {
    private let patch: String
    init(title: String, patch: String) {
        self.patch = patch
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let tv = UITextView()
        tv.isEditable = false
        tv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tv)
        NSLayoutConstraint.activate([
            tv.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tv.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tv.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tv.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor)
        ])
        let font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        let out = NSMutableAttributedString()
        for line in patch.components(separatedBy: "\n") {
            var color = UIColor.label
            var bg = UIColor.clear
            if line.hasPrefix("+") { color = .systemGreen; bg = UIColor.systemGreen.withAlphaComponent(0.10) }
            else if line.hasPrefix("-") { color = .systemRed; bg = UIColor.systemRed.withAlphaComponent(0.10) }
            else if line.hasPrefix("@@") { color = .systemBlue }
            out.append(NSAttributedString(string: line + "\n", attributes: [.font: font, .foregroundColor: color, .backgroundColor: bg]))
        }
        tv.attributedText = out
    }
}

// MARK: - Cộng tác viên

final class GitHubCollaboratorsViewController: UITableViewController {
    private let repo: String
    private var people: [GHCollaborator] = []
    private var invites: [GHInvitation] = []
    private var loaded = false
    private let spinner = UIActivityIndicatorView(style: .medium)

    static let roles: [(value: String, label: String)] = [
        ("pull", "Đọc (pull)"), ("triage", "Phân loại (triage)"), ("push", "Ghi (push)"), ("maintain", "Bảo trì (maintain)"), ("admin", "Quản trị (admin)")
    ]
    private static let roleNames = ["read": "Đọc", "triage": "Phân loại", "write": "Ghi", "maintain": "Bảo trì", "admin": "Quản trị"]

    init(repo: String) {
        self.repo = repo
        super.init(style: .insetGrouped)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Cộng tác viên"
        navigationItem.rightBarButtonItems = [UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addTapped)),
                                              UIBarButtonItem(customView: spinner)]
        refreshControl = UIRefreshControl()
        refreshControl?.addTarget(self, action: #selector(load), for: .valueChanged)
        load()
    }

    @objc private func load() {
        spinner.startAnimating()
        Task { @MainActor in
            do {
                self.people = try await GitHubAPI.shared.collaborators(self.repo)
                self.invites = (try? await GitHubAPI.shared.invitations(self.repo)) ?? []
            } catch { self.showError(error) }
            self.loaded = true
            self.spinner.stopAnimating()
            self.refreshControl?.endRefreshing()
            self.tableView.reloadData()
        }
    }

    @objc private func addTapped() {
        promptText(title: "Mời cộng tác viên", message: "Tên tài khoản GitHub. Người đó nhận lời mời qua email / thông báo.",
                   placeholder: "tên-tài-khoản", confirm: "Tiếp") { [weak self] text in
            guard let self = self else { return }
            let user = text.trimmingCharacters(in: CharacterSet(charactersIn: "@ \n"))
            guard !user.isEmpty else { return }
            self.chooseRole(title: "Quyền cho \(user)") { role in self.setRole(user, role) }
        }
    }

    private func chooseRole(title: String, _ done: @escaping (String) -> Void) {
        let ac = UIAlertController(title: title, message: nil, preferredStyle: .actionSheet)
        for r in Self.roles { ac.addAction(UIAlertAction(title: r.label, style: .default) { _ in done(r.value) }) }
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        ac.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItems?.first
        present(ac, animated: true)
    }

    private func setRole(_ user: String, _ role: String) {
        spinner.startAnimating()
        Task { @MainActor in
            do { try await GitHubAPI.shared.addCollaborator(self.repo, user: user, permission: role) }
            catch { self.showError(error) }
            self.load()
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }
    override func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int { section == 0 ? people.count : invites.count }
    override func tableView(_ tv: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Cộng tác viên (\(people.count))" : (invites.isEmpty ? nil : "Lời mời đang chờ (\(invites.count))")
    }
    override func tableView(_ tv: UITableView, titleForFooterInSection section: Int) -> String? {
        section == 0 && loaded ? "Chạm để đổi quyền, vuốt trái để xoá. Cần quyền quản trị repo." : nil
    }

    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        if ip.section == 0 {
            let p = people[ip.row]
            cell.textLabel?.text = "@" + p.login
            cell.detailTextLabel?.text = Self.roleNames[p.roleName ?? ""] ?? (p.roleName ?? "")
        } else {
            let i = invites[ip.row]
            cell.textLabel?.text = "@" + (i.invitee?.login ?? "?")
            cell.detailTextLabel?.text = "chờ · " + (Self.roleNames[i.permissions ?? ""] ?? (i.permissions ?? ""))
        }
        return cell
    }

    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        let user = ip.section == 0 ? people[ip.row].login : (invites[ip.row].invitee?.login ?? "")
        guard !user.isEmpty else { return }
        chooseRole(title: "Đổi quyền của \(user)") { [weak self] role in self?.setRole(user, role) }
    }

    override func tableView(_ tv: UITableView, trailingSwipeActionsConfigurationForRowAt ip: IndexPath) -> UISwipeActionsConfiguration? {
        let a = UIContextualAction(style: .destructive, title: ip.section == 0 ? "Xoá" : "Huỷ mời") { [weak self] _, _, done in
            guard let self = self else { done(false); return }
            let isPerson = ip.section == 0
            let name = isPerson ? self.people[ip.row].login : (self.invites[ip.row].invitee?.login ?? "")
            self.confirmDestructive(title: isPerson ? "Xoá @\(name) khỏi repo?" : "Huỷ lời mời @\(name)?",
                                    message: isPerson ? "Người này mất quyền truy cập repo." : "Lời mời sẽ bị thu hồi.",
                                    button: isPerson ? "Xoá" : "Huỷ mời") {
                Task { @MainActor in
                    do {
                        if isPerson { try await GitHubAPI.shared.removeCollaborator(self.repo, user: name) }
                        else { try await GitHubAPI.shared.deleteInvitation(self.repo, id: self.invites[ip.row].id) }
                    } catch { self.showError(error) }
                    self.load()
                }
            }
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [a])
    }
}

// MARK: - Forks

final class GitHubForksViewController: UITableViewController {
    enum Mode { case ofRepo(String), mine }

    private let mode: Mode
    private let me: String
    private let onAttach: (GHRepoDetail) -> Void
    private var upstream: GHRepoRef?
    private var source: GHRepoDetail?
    private var forks: [GHRepoDetail] = []
    private var loaded = false
    private let spinner = UIActivityIndicatorView(style: .medium)

    init(mode: Mode, me: String, onAttach: @escaping (GHRepoDetail) -> Void) {
        self.mode = mode; self.me = me; self.onAttach = onAttach
        super.init(style: .insetGrouped)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        switch mode {
        case .ofRepo: title = "Forks của repo"
        case .mine: title = "Fork của tôi"
        }
        var items = [UIBarButtonItem(customView: spinner)]
        if case .ofRepo = mode { items.insert(UIBarButtonItem(title: "Fork", style: .plain, target: self, action: #selector(forkThis)), at: 0) }
        navigationItem.rightBarButtonItems = items
        refreshControl = UIRefreshControl()
        refreshControl?.addTarget(self, action: #selector(load), for: .valueChanged)
        load()
    }

    @objc private func load() {
        spinner.startAnimating()
        Task { @MainActor in
            do {
                switch self.mode {
                case .ofRepo(let repo):
                    let d = try await GitHubAPI.shared.repoDetail(repo)
                    self.source = d
                    self.upstream = d.parent
                    self.forks = try await GitHubAPI.shared.forks(repo)
                case .mine:
                    self.forks = try await GitHubAPI.shared.myRepoDetails().filter { $0.fork == true }
                }
            } catch { self.showError(error) }
            self.loaded = true
            self.spinner.stopAnimating()
            self.refreshControl?.endRefreshing()
            self.tableView.reloadData()
        }
    }

    @objc private func forkThis() {
        guard let s = source else { return }
        let form = GitHubRepoForms.fork(source: s) { [weak self] r, attach in
            guard let self = self else { return }
            self.navigationController?.popToViewController(self, animated: true)
            self.load()
            if attach { self.onAttach(r) }
        }
        navigationController?.pushViewController(form, animated: true)
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }
    override func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int { section == 0 ? (upstream == nil ? 0 : 1) : forks.count }
    override func tableView(_ tv: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 0 { return upstream == nil ? nil : "Repo này là fork của" }
        switch mode { case .ofRepo: return "Fork của repo (\(forks.count))"; case .mine: return "Các fork của tôi (\(forks.count))" }
    }
    override func tableView(_ tv: UITableView, titleForFooterInSection section: Int) -> String? {
        section == 1 && loaded && forks.isEmpty ? "Chưa có fork nào." : (section == 1 ? "Chạm một fork để mở, kết nối với dự án, đồng bộ với repo gốc hoặc xoá." : nil)
    }

    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.accessoryType = .disclosureIndicator
        if ip.section == 0, let p = upstream {
            cell.textLabel?.text = p.fullName
            cell.detailTextLabel?.text = "repo gốc"
            cell.imageView?.image = UIImage(systemName: "arrow.triangle.branch")
        } else {
            let r = forks[ip.row]
            cell.textLabel?.text = r.fullName
            var d = ["★ \(r.stargazersCount ?? 0)"]
            if let p = r.pushedAt { d.append("push " + ghRelative.localizedString(for: p, relativeTo: Date())) }
            if let up = r.parent?.fullName { d.append("từ " + up) }
            cell.detailTextLabel?.text = d.joined(separator: " · ")
            cell.imageView?.image = UIImage(systemName: r.isPrivate ? "lock" : "tuningfork")
        }
        return cell
    }

    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        if ip.section == 0, let p = upstream {
            let ac = UIAlertController(title: p.fullName, message: nil, preferredStyle: .actionSheet)
            ac.addAction(UIAlertAction(title: "Mở trên GitHub", style: .default) { _ in ghOpen(p.htmlUrl) })
            ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
            ac.popoverPresentationController?.sourceView = tv.cellForRow(at: ip)
            present(ac, animated: true)
            return
        }
        let r = forks[ip.row]
        let mine = r.owner?.login == me
        let ac = UIAlertController(title: r.fullName, message: nil, preferredStyle: .actionSheet)
        ac.addAction(UIAlertAction(title: "Mở trên GitHub", style: .default) { _ in ghOpen(r.htmlUrl) })
        ac.addAction(UIAlertAction(title: "Kết nối với dự án này", style: .default) { [weak self] _ in self?.onAttach(r) })
        if mine {
            ac.addAction(UIAlertAction(title: "Đồng bộ với repo gốc (upstream)", style: .default) { [weak self] _ in self?.sync(r) })
            ac.addAction(UIAlertAction(title: "Xoá fork…", style: .destructive) { [weak self] _ in self?.deleteFork(r) })
        }
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        ac.popoverPresentationController?.sourceView = tv.cellForRow(at: ip)
        present(ac, animated: true)
    }

    private func sync(_ r: GHRepoDetail) {
        spinner.startAnimating()
        Task { @MainActor in
            do {
                let msg = try await GitHubAPI.shared.syncFork(r.fullName, branch: r.defaultBranch ?? "main")
                self.spinner.stopAnimating()
                let ac = UIAlertController(title: "Đồng bộ xong", message: msg, preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(ac, animated: true)
            } catch {
                self.spinner.stopAnimating()
                self.showError(error)
            }
        }
    }

    private func deleteFork(_ r: GHRepoDetail) {
        promptText(title: "Xoá fork \(r.fullName)?",
                   message: "Không thể hoàn tác. Token cần quyền delete_repo. Gõ đúng \(r.fullName) để xác nhận.",
                   placeholder: r.fullName, confirm: "Xoá fork") { [weak self] text in
            guard let self = self else { return }
            guard text.trimmingCharacters(in: .whitespacesAndNewlines) == r.fullName else {
                self.showError(GHError("Tên nhập vào không khớp, chưa xoá gì."))
                return
            }
            Task { @MainActor in
                do { try await GitHubAPI.shared.deleteRepo(r.fullName) }
                catch { self.showError(error) }
                self.load()
            }
        }
    }
}
