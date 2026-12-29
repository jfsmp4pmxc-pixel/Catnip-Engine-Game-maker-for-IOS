// WordModel.swift — dự án "Văn bản (Word)": lưu trữ (RTFD phẳng), phông, kiểu đoạn, mẫu văn bản. Chưa build/kiểm chứng.

import UIKit

enum WordFonts {
    static let defaultFamily = "Helvetica Neue"
    static let families = ["Helvetica Neue", "Arial", "Times New Roman", "Georgia", "Palatino", "Baskerville", "Didot",
                           "Verdana", "Trebuchet MS", "Gill Sans", "Optima", "Avenir Next", "Courier New", "Menlo"]

    static func font(family: String, size: CGFloat, bold: Bool = false, italic: Bool = false) -> UIFont {
        var traits: UIFontDescriptor.SymbolicTraits = []
        if bold { traits.insert(.traitBold) }
        if italic { traits.insert(.traitItalic) }
        let base = UIFontDescriptor(fontAttributes: [.family: family])
        let d = base.withSymbolicTraits(traits) ?? base
        return UIFont(descriptor: d, size: size)
    }

    static func withTrait(_ f: UIFont, _ t: UIFontDescriptor.SymbolicTraits, _ on: Bool) -> UIFont {
        var tr = f.fontDescriptor.symbolicTraits
        if on { tr.insert(t) } else { tr.remove(t) }
        if let d = f.fontDescriptor.withSymbolicTraits(tr) { return UIFont(descriptor: d, size: f.pointSize) }
        return f
    }

    static func isBold(_ f: UIFont) -> Bool { f.fontDescriptor.symbolicTraits.contains(.traitBold) }
    static func isItalic(_ f: UIFont) -> Bool { f.fontDescriptor.symbolicTraits.contains(.traitItalic) }

    static let known: Set<String> = Set(UIFont.familyNames)
    static func safeFamily(_ name: String?) -> String {
        guard let n = name, known.contains(n) else { return defaultFamily }
        return n
    }
}

/// Kiểu đoạn dựng sẵn.
enum WordStyle: String, CaseIterable {
    case normal, title, h1, h2, h3, quote, code

    var title: String {
        switch self {
        case .normal: return "Văn bản thường"
        case .title:  return "Tiêu đề lớn"
        case .h1:     return "Đề mục 1"
        case .h2:     return "Đề mục 2"
        case .h3:     return "Đề mục 3"
        case .quote:  return "Trích dẫn"
        case .code:   return "Mã"
        }
    }
    var size: CGFloat {
        switch self {
        case .normal: return 14
        case .title:  return 30
        case .h1:     return 24
        case .h2:     return 19
        case .h3:     return 16
        case .quote:  return 14
        case .code:   return 13
        }
    }
    var bold: Bool { self == .title || self == .h1 || self == .h2 || self == .h3 }
    var italic: Bool { self == .quote }
}

enum WordDefaults {
    static let size: CGFloat = 14
    static var ink: UIColor { UIColor.black }

    static func paragraph(align: NSTextAlignment = .natural, before: CGFloat = 0, after: CGFloat = 8, line: CGFloat = 1.15,
                          head: CGFloat = 0, first: CGFloat = 0) -> NSMutableParagraphStyle {
        let p = NSMutableParagraphStyle()
        p.alignment = align
        p.paragraphSpacingBefore = before
        p.paragraphSpacing = after
        p.lineHeightMultiple = line
        p.headIndent = head
        p.firstLineHeadIndent = first
        return p
    }

    static func attrs() -> [NSAttributedString.Key: Any] {
        [.font: WordFonts.font(family: WordFonts.defaultFamily, size: size),
         .foregroundColor: ink,
         .paragraphStyle: paragraph()]
    }

    static let listIndent: CGFloat = 26

    static func listParagraph() -> NSMutableParagraphStyle {
        let p = paragraph(after: 4, head: listIndent, first: 0)
        p.tabStops = [NSTextTab(textAlignment: .left, location: listIndent, options: [:])]
        p.defaultTabInterval = listIndent
        return p
    }
}

/// Dựng văn bản có định dạng nhanh (dùng cho mẫu).
final class WordBuilder {
    let out = NSMutableAttributedString()
    var family = WordFonts.defaultFamily

    func add(_ text: String, size: CGFloat = 14, bold: Bool = false, italic: Bool = false, color: UIColor = WordDefaults.ink,
             align: NSTextAlignment = .natural, before: CGFloat = 0, after: CGFloat = 8, head: CGFloat = 0, first: CGFloat = 0,
             family fam: String? = nil, background: UIColor? = nil) {
        var a: [NSAttributedString.Key: Any] = [
            .font: WordFonts.font(family: fam ?? family, size: size, bold: bold, italic: italic),
            .foregroundColor: color,
            .paragraphStyle: WordDefaults.paragraph(align: align, before: before, after: after, head: head, first: first)
        ]
        if let b = background { a[.backgroundColor] = b }
        out.append(NSAttributedString(string: text + "\n", attributes: a))
    }
    func title(_ t: String) { add(t, size: 30, bold: true, align: .center, after: 14) }
    func h1(_ t: String) { add(t, size: 24, bold: true, before: 10, after: 8) }
    func h2(_ t: String) { add(t, size: 19, bold: true, before: 8, after: 6) }
    func h3(_ t: String) { add(t, size: 16, bold: true, before: 6, after: 4) }
    func p(_ t: String) { add(t) }
    func quote(_ t: String) { add(t, italic: true, color: UIColor.darkGray, head: 20, first: 20) }
    func blank() { add("", after: 4) }
    func bullet(_ t: String) {
        let a: [NSAttributedString.Key: Any] = [
            .font: WordFonts.font(family: family, size: 14),
            .foregroundColor: WordDefaults.ink,
            .paragraphStyle: WordDefaults.listParagraph()
        ]
        out.append(NSAttributedString(string: "•\t" + t + "\n", attributes: a))
    }
    func numbered(_ n: Int, _ t: String) {
        let a: [NSAttributedString.Key: Any] = [
            .font: WordFonts.font(family: family, size: 14),
            .foregroundColor: WordDefaults.ink,
            .paragraphStyle: WordDefaults.listParagraph()
        ]
        out.append(NSAttributedString(string: "\(n).\t" + t + "\n", attributes: a))
    }
    func rule() { add(String(repeating: "─", count: 34), size: 10, color: UIColor.lightGray, align: .center, after: 6) }
}

enum WordTemplate: String, CaseIterable {
    case welcome, blank, letter, report, minutes, resume, proposal

    var title: String {
        switch self {
        case .welcome:  return "Giới thiệu tính năng"
        case .blank:    return "Trang trống"
        case .letter:   return "Thư / công văn"
        case .report:   return "Báo cáo"
        case .minutes:  return "Biên bản họp"
        case .resume:   return "Sơ yếu lý lịch (CV)"
        case .proposal: return "Đề xuất dự án"
        }
    }
    var symbol: String {
        switch self {
        case .welcome:  return "sparkles"
        case .blank:    return "doc"
        case .letter:   return "envelope"
        case .report:   return "doc.text"
        case .minutes:  return "person.3"
        case .resume:   return "person.text.rectangle"
        case .proposal: return "lightbulb"
        }
    }

    func build() -> NSAttributedString {
        let b = WordBuilder()
        switch self {
        case .blank:
            b.p("")
        case .welcome:
            b.title("Chào mừng đến với Văn bản")
            b.p("Đây là trình soạn thảo văn bản kiểu Word trong Catnip. Bạn có thể xoá nội dung này hoặc chọn một mẫu khác ở menu “⋯ → Mẫu văn bản”.")
            b.h1("Định dạng chữ")
            b.p("Chọn chữ rồi dùng thanh công cụ: đậm, nghiêng, gạch chân, gạch ngang, đổi phông, cỡ chữ, màu chữ và màu tô nổi.")
            b.h1("Đoạn và danh sách")
            b.bullet("Căn trái, giữa, phải, đều hai bên; thụt lề; giãn dòng và giãn đoạn.")
            b.bullet("Danh sách dấu đầu dòng, đánh số, hộp kiểm — bấm Enter để tiếp tục, Enter trên mục trống để thoát.")
            b.numbered(1, "Chèn ảnh từ thư viện, liên kết, đường kẻ ngang, bảng.")
            b.numbered(2, "Tìm và thay thế, mục lục theo đề mục, đếm từ.")
            b.h1("Nhập và xuất")
            b.p("Mở được .docx, .rtf, .html, .txt; xuất ra .docx (mở được bằng Word), PDF, HTML, Markdown, RTF, TXT hoặc in trực tiếp.")
            b.quote("Mẹo: văn bản tự lưu sau mỗi lần sửa.")
        case .letter:
            b.add("CÔNG TY / ĐƠN VỊ", size: 13, bold: true, align: .left, after: 2)
            b.add("Số: …/…", size: 12, after: 2)
            b.add("Hà Nội, ngày … tháng … năm …", size: 12, italic: true, align: .right, after: 18)
            b.add("THƯ MỜI / THÔNG BÁO", size: 20, bold: true, align: .center, after: 14)
            b.p("Kính gửi: …")
            b.p("Nội dung thứ nhất của thư. Nêu rõ mục đích, thời gian và địa điểm.")
            b.p("Nội dung thứ hai: đề nghị hoặc thông tin cần phản hồi.")
            b.p("Trân trọng cảm ơn.")
            b.add("Người gửi", size: 14, bold: true, align: .right, before: 16, after: 2)
            b.add("(ký, ghi rõ họ tên)", size: 12, italic: true, align: .right, after: 2)
        case .report:
            b.title("Báo cáo")
            b.add("Tác giả · Ngày …", size: 12, color: UIColor.gray, align: .center, after: 16)
            b.h1("1. Tóm tắt")
            b.p("Tóm tắt ngắn gọn mục tiêu, kết quả và kết luận chính của báo cáo.")
            b.h1("2. Bối cảnh")
            b.p("Mô tả vấn đề, phạm vi và dữ liệu sử dụng.")
            b.h1("3. Kết quả")
            b.h2("3.1. Kết quả chính")
            b.bullet("Điểm nổi bật thứ nhất")
            b.bullet("Điểm nổi bật thứ hai")
            b.h2("3.2. Phân tích")
            b.p("Phân tích chi tiết, dẫn số liệu và biểu đồ.")
            b.h1("4. Kết luận và đề xuất")
            b.numbered(1, "Kết luận")
            b.numbered(2, "Việc cần làm tiếp theo")
        case .minutes:
            b.title("Biên bản họp")
            b.add("Thời gian: …    Địa điểm: …", size: 13, after: 4)
            b.add("Chủ trì: …    Thư ký: …", size: 13, after: 4)
            b.add("Thành phần tham dự: …", size: 13, after: 10)
            b.rule()
            b.h2("Nội dung thảo luận")
            b.numbered(1, "Vấn đề thứ nhất — ý kiến, kết luận.")
            b.numbered(2, "Vấn đề thứ hai — ý kiến, kết luận.")
            b.h2("Việc cần làm")
            b.bullet("☐ Việc 1 — người phụ trách — hạn")
            b.bullet("☐ Việc 2 — người phụ trách — hạn")
            b.h2("Cuộc họp tiếp theo")
            b.p("Thời gian: …")
        case .resume:
            b.add("HỌ VÀ TÊN", size: 28, bold: true, align: .center, after: 2)
            b.add("Vị trí ứng tuyển", size: 15, italic: true, color: UIColor.darkGray, align: .center, after: 4)
            b.add("email@example.com · 0900 000 000 · Hà Nội", size: 12, color: UIColor.gray, align: .center, after: 10)
            b.rule()
            b.h2("MỤC TIÊU NGHỀ NGHIỆP")
            b.p("Một hai câu về định hướng và giá trị bạn mang lại.")
            b.h2("KINH NGHIỆM LÀM VIỆC")
            b.add("Công ty ABC — Chức danh", size: 14, bold: true, after: 0)
            b.add("2022 – nay", size: 12, italic: true, color: UIColor.gray, after: 4)
            b.bullet("Thành tựu hoặc trách nhiệm chính (có số liệu).")
            b.bullet("Dự án nổi bật.")
            b.h2("HỌC VẤN")
            b.p("Trường Đại học … — Ngành … (2018 – 2022)")
            b.h2("KỸ NĂNG")
            b.bullet("Kỹ năng 1 · Kỹ năng 2 · Kỹ năng 3")
        case .proposal:
            b.title("Đề xuất dự án")
            b.h1("Vấn đề")
            b.p("Vấn đề cần giải quyết và vì sao quan trọng.")
            b.h1("Giải pháp")
            b.p("Cách tiếp cận đề xuất.")
            b.h1("Kế hoạch")
            b.numbered(1, "Giai đoạn 1: …")
            b.numbered(2, "Giai đoạn 2: …")
            b.numbered(3, "Giai đoạn 3: …")
            b.h1("Nguồn lực và chi phí")
            b.p("Nhân sự, thời gian, ngân sách.")
            b.h1("Rủi ro")
            b.bullet("Rủi ro và cách giảm thiểu.")
        }
        return b.out
    }
}

enum WordStore {
    static let fileName = "document.rtfd"

    static func url(_ project: String) -> URL {
        ProjectStore.shared.projectURL(project).appendingPathComponent(fileName)
    }

    static func encode(_ a: NSAttributedString) -> Data? {
        try? a.data(from: NSRange(location: 0, length: a.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtfd])
    }

    static func decode(_ d: Data) -> NSAttributedString? {
        try? NSAttributedString(data: d, options: [.documentType: NSAttributedString.DocumentType.rtfd], documentAttributes: nil)
    }

    static func load(_ project: String) -> NSAttributedString {
        if let d = try? Data(contentsOf: url(project)), let a = decode(d) { return a }
        return WordTemplate.welcome.build()
    }

    static func save(_ a: NSAttributedString, project: String) {
        guard let d = encode(a) else { return }
        try? d.write(to: url(project), options: .atomic)
    }

    static func saveNew(project: String) {
        save(WordTemplate.welcome.build(), project: project)
    }
}
