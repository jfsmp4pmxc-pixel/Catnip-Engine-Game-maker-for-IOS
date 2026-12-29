// WordIO.swift — nhập/xuất văn bản: .docx (tự viết/đọc, dùng MiniZip), HTML, Markdown, RTF, TXT, PDF, in. Chưa build/kiểm chứng.

import UIKit
import UniformTypeIdentifiers

enum WordExportKind { case docx, pdf, html, markdown, rtf, txt }

extension UIColor {
    var wordHex: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if getRed(&r, green: &g, blue: &b, alpha: &a) {
            return String(format: "%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
        }
        var w: CGFloat = 0
        if getWhite(&w, alpha: &a) { let v = Int((w * 255).rounded()); return String(format: "%02X%02X%02X", v, v, v) }
        return "000000"
    }
    convenience init?(wordHex: String?) {
        guard let h = wordHex?.replacingOccurrences(of: "#", with: ""), h.count == 6, let v = Int(h, radix: 16) else { return nil }
        self.init(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
}

// MARK: - Duyệt đoạn / run

struct WordPara {
    let range: NSRange          // không gồm ký tự xuống dòng cuối
    let style: NSParagraphStyle?
    let firstFont: UIFont?
}

enum WordWalk {
    static func paragraphs(_ a: NSAttributedString) -> [WordPara] {
        let ns = a.string as NSString
        var out: [WordPara] = []
        if ns.length == 0 { return [WordPara(range: NSRange(location: 0, length: 0), style: nil, firstFont: nil)] }
        var loc = 0
        while loc < ns.length {
            let pr = ns.paragraphRange(for: NSRange(location: loc, length: 0))
            if pr.length == 0 { break }
            var tr = pr
            if ns.character(at: NSMaxRange(pr) - 1) == 10 { tr.length -= 1 }
            let style = a.attribute(.paragraphStyle, at: pr.location, effectiveRange: nil) as? NSParagraphStyle
            let font = a.attribute(.font, at: pr.location, effectiveRange: nil) as? UIFont
            out.append(WordPara(range: tr, style: style, firstFont: font))
            loc = NSMaxRange(pr)
        }
        return out
    }

    /// 0 = thường, 1…3 = đề mục, 4 = tiêu đề lớn.
    static func headingLevel(_ f: UIFont?) -> Int {
        guard let f = f, WordFonts.isBold(f) else { return 0 }
        if f.pointSize >= 28 { return 4 }
        if f.pointSize >= 22 { return 1 }
        if f.pointSize >= 18 { return 2 }
        if f.pointSize >= 16 { return 3 }
        return 0
    }

    static func isMono(_ f: UIFont?) -> Bool {
        guard let n = f?.familyName else { return false }
        return n == "Menlo" || n == "Courier New" || n == "Courier"
    }
}

// MARK: - XML

enum WordXML {
    static func esc(_ s: String) -> String {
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
}

// MARK: - DOCX

enum WordDocx {
    static func write(_ a: NSAttributedString) -> Data {
        var rels: [String] = []
        var media: [(String, Data)] = []
        var relN = 2
        var picN = 1
        var body = ""
        let ns = a.string as NSString

        func rPr(_ attrs: [NSAttributedString.Key: Any]) -> String {
            var x = ""
            let f = attrs[.font] as? UIFont
            if let f = f {
                x += "<w:rFonts w:ascii=\"\(WordXML.esc(f.familyName))\" w:hAnsi=\"\(WordXML.esc(f.familyName))\" w:cs=\"\(WordXML.esc(f.familyName))\"/>"
                if WordFonts.isBold(f) { x += "<w:b/>" }
                if WordFonts.isItalic(f) { x += "<w:i/>" }
            }
            if ((attrs[.strikethroughStyle] as? Int) ?? 0) != 0 { x += "<w:strike/>" }
            if let c = attrs[.foregroundColor] as? UIColor { x += "<w:color w:val=\"\(c.wordHex)\"/>" }
            if let f = f { x += "<w:sz w:val=\"\(Int((f.pointSize * 2).rounded()))\"/><w:szCs w:val=\"\(Int((f.pointSize * 2).rounded()))\"/>" }
            if let b = attrs[.backgroundColor] as? UIColor { x += "<w:shd w:val=\"clear\" w:color=\"auto\" w:fill=\"\(b.wordHex)\"/>" }
            if ((attrs[.underlineStyle] as? Int) ?? 0) != 0 { x += "<w:u w:val=\"single\"/>" }
            return x.isEmpty ? "" : "<w:rPr>" + x + "</w:rPr>"
        }

        func textRuns(_ s: String, _ props: String) -> String {
            var x = ""
            var buf = ""
            func flush() {
                if buf.isEmpty { return }
                x += "<w:r>" + props + "<w:t xml:space=\"preserve\">" + WordXML.esc(buf) + "</w:t></w:r>"
                buf = ""
            }
            for ch in s {
                if ch == "\t" { flush(); x += "<w:r>" + props + "<w:tab/></w:r>" }
                else if ch == "\u{2028}" || ch == "\u{000B}" { flush(); x += "<w:r>" + props + "<w:br/></w:r>" }
                else { buf.append(ch) }
            }
            flush()
            return x
        }

        func drawing(_ att: NSTextAttachment) -> String {
            guard let img = att.image ?? att.image(forBounds: att.bounds, textContainer: nil, characterIndex: 0),
                  let png = img.pngData() else { return "" }
            let name = "image\(picN).png"
            let rid = "rId\(relN)"
            relN += 1
            media.append(("word/media/" + name, png))
            rels.append("<Relationship Id=\"\(rid)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/image\" Target=\"media/\(name)\"/>")
            var w = att.bounds.width, h = att.bounds.height
            if w <= 1 || h <= 1 { w = img.size.width; h = img.size.height }
            let cx = Int(w * 12700), cy = Int(h * 12700)
            let n = picN
            picN += 1
            var x = "<w:r><w:drawing><wp:inline distT=\"0\" distB=\"0\" distL=\"0\" distR=\"0\"><wp:extent cx=\"\(cx)\" cy=\"\(cy)\"/>"
            x += "<wp:docPr id=\"\(n)\" name=\"Picture \(n)\"/><a:graphic xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\">"
            x += "<a:graphicData uri=\"http://schemas.openxmlformats.org/drawingml/2006/picture\"><pic:pic xmlns:pic=\"http://schemas.openxmlformats.org/drawingml/2006/picture\">"
            x += "<pic:nvPicPr><pic:cNvPr id=\"\(n)\" name=\"\(name)\"/><pic:cNvPicPr/></pic:nvPicPr>"
            x += "<pic:blipFill><a:blip r:embed=\"\(rid)\"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>"
            x += "<pic:spPr><a:xfrm><a:off x=\"0\" y=\"0\"/><a:ext cx=\"\(cx)\" cy=\"\(cy)\"/></a:xfrm><a:prstGeom prst=\"rect\"><a:avLst/></a:prstGeom></pic:spPr>"
            x += "</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>"
            return x
        }

        for p in WordWalk.paragraphs(a) {
            var ppr = ""
            switch WordWalk.headingLevel(p.firstFont) {
            case 4: ppr += "<w:pStyle w:val=\"Title\"/>"
            case 1: ppr += "<w:pStyle w:val=\"Heading1\"/>"
            case 2: ppr += "<w:pStyle w:val=\"Heading2\"/>"
            case 3: ppr += "<w:pStyle w:val=\"Heading3\"/>"
            default: break
            }
            if let ps = p.style {
                var sp = ""
                if ps.paragraphSpacingBefore > 0 { sp += " w:before=\"\(Int(ps.paragraphSpacingBefore * 20))\"" }
                sp += " w:after=\"\(Int(ps.paragraphSpacing * 20))\""
                if ps.lineHeightMultiple > 0 { sp += " w:line=\"\(Int(ps.lineHeightMultiple * 240))\" w:lineRule=\"auto\"" }
                ppr += "<w:spacing" + sp + "/>"
                if ps.headIndent > 0 || ps.firstLineHeadIndent > 0 {
                    let left = Int(ps.headIndent * 20)
                    let diff = Int((ps.firstLineHeadIndent - ps.headIndent) * 20)
                    var ind = " w:left=\"\(left)\""
                    if diff >= 0 { ind += " w:firstLine=\"\(diff)\"" } else { ind += " w:hanging=\"\(-diff)\"" }
                    ppr += "<w:ind" + ind + "/>"
                }
                switch ps.alignment {
                case .center: ppr += "<w:jc w:val=\"center\"/>"
                case .right: ppr += "<w:jc w:val=\"right\"/>"
                case .justified: ppr += "<w:jc w:val=\"both\"/>"
                default: break
                }
            }
            var runs = ""
            if p.range.length > 0 {
                a.enumerateAttributes(in: p.range, options: []) { attrs, rg, _ in
                    var inner = ""
                    if let att = attrs[.attachment] as? NSTextAttachment {
                        inner = drawing(att)
                    } else {
                        let t = ns.substring(with: rg)
                        inner = textRuns(t, rPr(attrs))
                    }
                    if let link = attrs[.link] {
                        let url = (link as? URL)?.absoluteString ?? (link as? String) ?? ""
                        if !url.isEmpty {
                            let rid = "rId\(relN)"
                            relN += 1
                            rels.append("<Relationship Id=\"\(rid)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink\" Target=\"\(WordXML.esc(url))\" TargetMode=\"External\"/>")
                            inner = "<w:hyperlink r:id=\"\(rid)\" w:history=\"1\">" + inner + "</w:hyperlink>"
                        }
                    }
                    runs += inner
                }
            }
            body += "<w:p>" + (ppr.isEmpty ? "" : "<w:pPr>" + ppr + "</w:pPr>") + runs + "</w:p>"
        }
        let sect = "<w:sectPr><w:pgSz w:w=\"11906\" w:h=\"16838\"/><w:pgMar w:top=\"1134\" w:right=\"1134\" w:bottom=\"1134\" w:left=\"1134\" w:header=\"708\" w:footer=\"708\" w:gutter=\"0\"/></w:sectPr>"
        var docXML = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<w:document xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\" xmlns:wp=\"http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing\"><w:body>"
        docXML += body + sect + "</w:body></w:document>"

        let styles = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Helvetica Neue" w:hAnsi="Helvetica Neue" w:cs="Helvetica Neue"/><w:sz w:val="28"/><w:szCs w:val="28"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:after="160" w:line="276" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults><w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style><w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:jc w:val="center"/></w:pPr><w:rPr><w:b/><w:sz w:val="60"/></w:rPr></w:style><w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:outlineLvl w:val="0"/></w:pPr><w:rPr><w:b/><w:sz w:val="48"/></w:rPr></w:style><w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:outlineLvl w:val="1"/></w:pPr><w:rPr><w:b/><w:sz w:val="38"/></w:rPr></w:style><w:style w:type="paragraph" w:styleId="Heading3"><w:name w:val="heading 3"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:outlineLvl w:val="2"/></w:pPr><w:rPr><w:b/><w:sz w:val="32"/></w:rPr></w:style></w:styles>
        """
        var ct = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Default Extension=\"png\" ContentType=\"image/png\"/>"
        ct += "<Override PartName=\"/word/document.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml\"/>"
        ct += "<Override PartName=\"/word/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml\"/></Types>"
        let rootRels = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"word/document.xml\"/></Relationships>"
        var docRels = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/>"
        docRels += rels.joined() + "</Relationships>"

        var files: [(String, Data)] = []
        files.append(("[Content_Types].xml", Data(ct.utf8)))
        files.append(("_rels/.rels", Data(rootRels.utf8)))
        files.append(("word/document.xml", Data(docXML.utf8)))
        files.append(("word/styles.xml", Data(styles.utf8)))
        files.append(("word/_rels/document.xml.rels", Data(docRels.utf8)))
        files.append(contentsOf: media)
        return MiniZip.write(files)
    }

    // MARK: đọc

    private struct StyleDef {
        var size: CGFloat?
        var bold: Bool?
        var italic: Bool?
        var color: String?
        var align: NSTextAlignment?
    }

    private final class StylesParser: NSObject, XMLParserDelegate {
        var styles: [String: StyleDef] = [:]
        var defaultSize: CGFloat = 12
        private var cur: String?
        private var inPPr = false

        private func on(_ a: [String: String]) -> Bool {
            let v = a["w:val"] ?? "1"
            return !(v == "0" || v == "false" || v == "off")
        }
        func parser(_ p: XMLParser, didStartElement n: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
            switch n {
            case "w:style": cur = a["w:styleId"]; if let c = cur { styles[c] = StyleDef() }
            case "w:pPr": inPPr = true
            case "w:sz":
                if let v = a["w:val"], let d = Double(v) {
                    if let c = cur { styles[c]?.size = CGFloat(d / 2) } else { defaultSize = CGFloat(d / 2) }
                }
            case "w:b": if let c = cur, !inPPr { styles[c]?.bold = on(a) }
            case "w:i": if let c = cur, !inPPr { styles[c]?.italic = on(a) }
            case "w:color": if let c = cur, let v = a["w:val"], v != "auto" { styles[c]?.color = v }
            case "w:jc":
                if let c = cur {
                    switch a["w:val"] ?? "" {
                    case "center": styles[c]?.align = .center
                    case "right", "end": styles[c]?.align = .right
                    case "both": styles[c]?.align = .justified
                    default: break
                    }
                }
            default: break
            }
        }
        func parser(_ p: XMLParser, didEndElement n: String, namespaceURI: String?, qualifiedName: String?) {
            if n == "w:pPr" { inPPr = false }
            if n == "w:style" { cur = nil }
        }
    }

    private static let highlightColors: [String: String] = [
        "yellow": "FFFF00", "green": "00FF00", "cyan": "00FFFF", "magenta": "FF00FF", "blue": "0000FF", "red": "FF0000",
        "darkBlue": "000080", "darkCyan": "008080", "darkGreen": "008000", "darkMagenta": "800080", "darkRed": "800000",
        "darkYellow": "808000", "darkGray": "808080", "lightGray": "C0C0C0", "black": "000000"
    ]

    private final class BodyParser: NSObject, XMLParserDelegate {
        let out = NSMutableAttributedString()
        var styles: [String: StyleDef] = [:]
        var defaultSize: CGFloat = 12
        var rels: [String: (target: String, external: Bool)] = [:]
        var files: [String: Data] = [:]

        // đoạn
        var paraStart = 0
        var pStyle = ""
        var align: NSTextAlignment = .natural
        var left: CGFloat = 0, firstLine: CGFloat = 0, hanging: CGFloat = 0
        var before: CGFloat = 0, after: CGFloat = 8, lineMult: CGFloat = 1.15
        var isList = false, listLevel = 0
        var inPPr = false, inRPr = false, inPRPr = false
        var tableDepth = 0
        // run
        var bold: Bool?, italic: Bool?, underline = false, strike = false
        var size: CGFloat?, colorHex: String?, family: String?, fill: String?
        var runBuf = ""
        var curText = ""
        var inT = false
        var inRun = false
        var link: URL?
        var imageRID: String?
        var extentW: CGFloat = 0, extentH: CGFloat = 0

        private func flag(_ a: [String: String]) -> Bool {
            let v = a["w:val"] ?? "1"
            return !(v == "0" || v == "false" || v == "off" || v == "none")
        }

        func parser(_ p: XMLParser, didStartElement n: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
            switch n {
            case "w:p":
                paraStart = out.length
                pStyle = ""; align = .natural; left = 0; firstLine = 0; hanging = 0
                before = 0; after = 8; lineMult = 1.15; isList = false; listLevel = 0
            case "w:pPr": inPPr = true
            case "w:rPr": if inPPr { inPRPr = true } else { inRPr = true }
            case "w:pStyle": pStyle = a["w:val"] ?? ""
            case "w:numPr": isList = true
            case "w:ilvl": listLevel = Int(a["w:val"] ?? "0") ?? 0
            case "w:jc":
                if inPPr && !inPRPr {
                    switch a["w:val"] ?? "" {
                    case "center": align = .center
                    case "right", "end": align = .right
                    case "both", "distribute": align = .justified
                    default: align = .left
                    }
                }
            case "w:ind":
                if inPPr {
                    left = CGFloat(Double(a["w:left"] ?? a["w:start"] ?? "0") ?? 0) / 20
                    firstLine = CGFloat(Double(a["w:firstLine"] ?? "0") ?? 0) / 20
                    hanging = CGFloat(Double(a["w:hanging"] ?? "0") ?? 0) / 20
                }
            case "w:spacing":
                if inPPr {
                    if let b = a["w:before"], let d = Double(b) { before = CGFloat(d / 20) }
                    if let b = a["w:after"], let d = Double(b) { after = CGFloat(d / 20) }
                    if let l = a["w:line"], let d = Double(l), (a["w:lineRule"] ?? "auto") == "auto" { lineMult = CGFloat(d / 240) }
                }
            case "w:r": inRun = true; bold = nil; italic = nil; underline = false; strike = false; size = nil; colorHex = nil; family = nil; fill = nil; runBuf = ""; imageRID = nil
            case "w:b": if inRPr { bold = flag(a) }
            case "w:i": if inRPr { italic = flag(a) }
            case "w:u": if inRPr { underline = flag(a) }
            case "w:strike": if inRPr { strike = flag(a) }
            case "w:sz": if inRPr, let v = a["w:val"], let d = Double(v) { size = CGFloat(d / 2) }
            case "w:color": if inRPr, let v = a["w:val"], v != "auto" { colorHex = v }
            case "w:rFonts": if inRPr { family = a["w:ascii"] ?? a["w:hAnsi"] }
            case "w:shd": if inRPr, let v = a["w:fill"], v != "auto" { fill = v }
            case "w:highlight": if inRPr, let v = a["w:val"], let h = WordDocx.highlightColors[v] { fill = h }
            case "w:t": inT = true; curText = ""
            case "w:tab": if inRun && !inPPr { runBuf += "\t" }
            case "w:br": if inRun, (a["w:type"] ?? "") != "page" { runBuf += "\u{2028}" }
            case "w:tbl": tableDepth += 1
            case "w:hyperlink":
                if let rid = a["r:id"], let r = rels[rid], r.external { link = URL(string: r.target) }
            case "a:blip": imageRID = a["r:embed"]
            case "wp:extent":
                extentW = CGFloat(Double(a["cx"] ?? "0") ?? 0) / 12700
                extentH = CGFloat(Double(a["cy"] ?? "0") ?? 0) / 12700
            default: break
            }
        }

        func parser(_ p: XMLParser, foundCharacters s: String) { if inT { curText += s } }

        private func runAttrs() -> [NSAttributedString.Key: Any] {
            let st = styles[pStyle]
            var sz = size ?? st?.size
            var b = bold ?? st?.bold ?? false
            if sz == nil {
                switch pStyle {
                case "Title": sz = 28; b = bold ?? true
                case "Heading1": sz = 22; b = bold ?? true
                case "Heading2": sz = 18; b = bold ?? true
                case "Heading3": sz = 16; b = bold ?? true
                default: sz = defaultSize
                }
            }
            let i = italic ?? st?.italic ?? false
            let fam = WordFonts.safeFamily(family)
            var a: [NSAttributedString.Key: Any] = [.font: WordFonts.font(family: fam, size: sz ?? defaultSize, bold: b, italic: i)]
            let col = colorHex ?? st?.color
            a[.foregroundColor] = UIColor(wordHex: col) ?? WordDefaults.ink
            if let f = fill, let c = UIColor(wordHex: f) { a[.backgroundColor] = c }
            if underline { a[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            if strike { a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if let l = link {
                a[.link] = l
                a[.foregroundColor] = UIColor.systemBlue
                a[.underlineStyle] = NSUnderlineStyle.single.rawValue
            }
            return a
        }

        func parser(_ p: XMLParser, didEndElement n: String, namespaceURI: String?, qualifiedName: String?) {
            switch n {
            case "w:t": inT = false; runBuf += curText
            case "w:pPr": inPPr = false
            case "w:rPr": if inPRPr { inPRPr = false } else { inRPr = false }
            case "w:r":
                inRun = false
                if let rid = imageRID, let rel = rels[rid], !rel.external {
                    var path = rel.target
                    if path.hasPrefix("/") { path.removeFirst() } else { path = "word/" + path }
                    if let d = files[path], let img = UIImage(data: d) {
                        let att = NSTextAttachment()
                        att.image = img
                        var w = extentW > 1 ? extentW : img.size.width
                        var h = extentH > 1 ? extentH : img.size.height
                        if w > 520 { h = h * 520 / w; w = 520 }
                        att.bounds = CGRect(x: 0, y: 0, width: w, height: h)
                        let s = NSMutableAttributedString(attachment: att)
                        s.addAttributes(runAttrs(), range: NSRange(location: 0, length: s.length))
                        out.append(s)
                    }
                }
                if !runBuf.isEmpty { out.append(NSAttributedString(string: runBuf, attributes: runAttrs())) }
                runBuf = ""
                imageRID = nil
            case "w:hyperlink": link = nil
            case "w:tc": if tableDepth > 0 { out.append(NSAttributedString(string: "\t", attributes: runAttrs())) }
            case "w:tr":
                if out.length > 0, out.string.hasSuffix("\t") {
                    out.deleteCharacters(in: NSRange(location: out.length - 1, length: 1))
                }
                out.append(NSAttributedString(string: "\n", attributes: [.font: WordFonts.font(family: WordFonts.defaultFamily, size: defaultSize), .foregroundColor: WordDefaults.ink, .paragraphStyle: WordDefaults.paragraph(after: 2)]))
            case "w:tbl": tableDepth = max(0, tableDepth - 1)
            case "w:p":
                if tableDepth > 0 { return }
                let st = styles[pStyle]
                var al = align
                if al == .natural, let sa = st?.align { al = sa }
                if isList {
                    let prefix = NSAttributedString(string: "•\t", attributes: runAttrs())
                    out.insert(prefix, at: paraStart)
                }
                let ps = NSMutableParagraphStyle()
                ps.alignment = al
                ps.paragraphSpacingBefore = before
                ps.paragraphSpacing = after
                ps.lineHeightMultiple = max(1, min(3, lineMult))
                if isList {
                    let h = max(left, WordDefaults.listIndent * CGFloat(listLevel + 1))
                    ps.headIndent = h
                    ps.firstLineHeadIndent = h - WordDefaults.listIndent
                    ps.tabStops = [NSTextTab(textAlignment: .left, location: h, options: [:])]
                } else {
                    ps.headIndent = left
                    ps.firstLineHeadIndent = max(0, left + firstLine - hanging)
                }
                var endAttrs = runAttrs()
                endAttrs[.link] = nil
                out.append(NSAttributedString(string: "\n", attributes: endAttrs))
                out.addAttribute(.paragraphStyle, value: ps, range: NSRange(location: paraStart, length: out.length - paraStart))
            default: break
            }
        }
    }

    private final class RelsParser: NSObject, XMLParserDelegate {
        var rels: [String: (target: String, external: Bool)] = [:]
        func parser(_ p: XMLParser, didStartElement n: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
            if n == "Relationship", let id = a["Id"], let t = a["Target"] {
                rels[id] = (target: t, external: (a["TargetMode"] ?? "") == "External")
            }
        }
    }

    static func read(_ data: Data) -> NSAttributedString? {
        guard let files = MiniZip.read(data), let doc = files["word/document.xml"] else { return nil }
        let bp = BodyParser()
        bp.files = files
        if let sd = files["word/styles.xml"] {
            let sp = StylesParser()
            let x = XMLParser(data: sd); x.delegate = sp; x.parse()
            bp.styles = sp.styles
            bp.defaultSize = sp.defaultSize
        }
        if let rd = files["word/_rels/document.xml.rels"] {
            let rp = RelsParser()
            let x = XMLParser(data: rd); x.delegate = rp; x.parse()
            bp.rels = rp.rels
        }
        let x = XMLParser(data: doc)
        x.delegate = bp
        x.parse()
        return bp.out.length > 0 ? bp.out : nil
    }
}

// MARK: - Markdown / HTML

enum WordText {
    static func markdown(_ a: NSAttributedString) -> String {
        let ns = a.string as NSString
        var out = ""
        for p in WordWalk.paragraphs(a) {
            let line = p.range.length > 0 ? ns.substring(with: p.range) : ""
            let plen = WordList.prefixLength(line)
            var marker = ""
            if plen > 0 {
                if line.hasPrefix("•") { marker = "- " }
                else if line.hasPrefix("☐") { marker = "- [ ] " }
                else if line.hasPrefix("☑") { marker = "- [x] " }
                else { marker = String(line.prefix(plen - 1)) + " " }
            }
            let bodyRange = NSRange(location: p.range.location + plen, length: p.range.length - plen)
            var inline = bodyRange.length > 0 ? mdInline(a, bodyRange) : ""
            let level = WordWalk.headingLevel(p.firstFont)
            if level > 0 {
                let hashes = String(repeating: "#", count: level == 4 ? 1 : level)
                inline = inline.replacingOccurrences(of: "**", with: "")
                out += hashes + " " + inline + "\n\n"
            } else if plen > 0 {
                out += marker + inline + "\n"
            } else if let ps = p.style, ps.headIndent >= 20, let f = p.firstFont, WordFonts.isItalic(f) {
                out += "> " + inline + "\n\n"
            } else if WordWalk.isMono(p.firstFont), !inline.isEmpty {
                out += "```\n" + inline.replacingOccurrences(of: "`", with: "") + "\n```\n\n"
            } else {
                out += inline + "\n\n"
            }
        }
        return out
    }

    private static func mdInline(_ a: NSAttributedString, _ range: NSRange) -> String {
        let ns = a.string as NSString
        var out = ""
        a.enumerateAttributes(in: range, options: []) { attrs, rg, _ in
            if attrs[.attachment] != nil { out += "![ảnh]()"; return }
            var t = ns.substring(with: rg).replacingOccurrences(of: "\u{2028}", with: "  \n").replacingOccurrences(of: "\t", with: "    ")
            if t.isEmpty { return }
            let f = attrs[.font] as? UIFont
            let lead = String(t.prefix(while: { $0 == " " }))
            t = String(t.dropFirst(lead.count))
            let trail = String(t.reversed().prefix(while: { $0 == " " }).reversed())
            t = String(t.dropLast(trail.count))
            if t.isEmpty { out += lead + trail; return }
            if WordWalk.isMono(f) { t = "`" + t + "`" }
            else {
                let b = f.map { WordFonts.isBold($0) } ?? false
                let i = f.map { WordFonts.isItalic($0) } ?? false
                if b && i { t = "***" + t + "***" } else if b { t = "**" + t + "**" } else if i { t = "*" + t + "*" }
                if ((attrs[.strikethroughStyle] as? Int) ?? 0) != 0 { t = "~~" + t + "~~" }
            }
            if let l = attrs[.link] {
                let url = (l as? URL)?.absoluteString ?? (l as? String) ?? ""
                if !url.isEmpty { t = "[" + t + "](" + url + ")" }
            }
            out += lead + t + trail
        }
        return out
    }

    static func html(_ a: NSAttributedString, title: String) -> String {
        let ns = a.string as NSString
        var out = "<!DOCTYPE html>\n<html><head><meta charset=\"utf-8\"><title>" + WordXML.esc(title) + "</title>"
        out += "<style>body{max-width:820px;margin:2em auto;padding:0 1em;font-family:-apple-system,Helvetica,Arial,sans-serif;line-height:1.5}p{margin:0 0 .6em}img{max-width:100%}</style></head><body>\n"
        for p in WordWalk.paragraphs(a) {
            var style = ""
            if let ps = p.style {
                switch ps.alignment {
                case .center: style += "text-align:center;"
                case .right: style += "text-align:right;"
                case .justified: style += "text-align:justify;"
                default: break
                }
                if ps.headIndent > 0 { style += "margin-left:\(Int(ps.headIndent))px;" }
                if ps.paragraphSpacingBefore > 0 { style += "margin-top:\(Int(ps.paragraphSpacingBefore))px;" }
            }
            var inner = ""
            if p.range.length > 0 {
                a.enumerateAttributes(in: p.range, options: []) { attrs, rg, _ in
                    if let att = attrs[.attachment] as? NSTextAttachment {
                        if let img = att.image, let png = img.pngData() {
                            let w = att.bounds.width > 1 ? Int(att.bounds.width) : Int(img.size.width)
                            inner += "<img src=\"data:image/png;base64," + png.base64EncodedString() + "\" width=\"\(w)\">"
                        }
                        return
                    }
                    var t = WordXML.esc(ns.substring(with: rg))
                    t = t.replacingOccurrences(of: "\u{2028}", with: "<br>").replacingOccurrences(of: "\t", with: "&emsp;&emsp;")
                    var css = ""
                    let f = attrs[.font] as? UIFont
                    if let f = f {
                        css += "font-family:'\(f.familyName)';font-size:\(Int(f.pointSize.rounded()))pt;"
                    }
                    if let c = attrs[.foregroundColor] as? UIColor, c.wordHex != "000000" { css += "color:#\(c.wordHex);" }
                    if let b = attrs[.backgroundColor] as? UIColor { css += "background:#\(b.wordHex);" }
                    var s = "<span style=\"" + css + "\">" + t + "</span>"
                    if let f = f, WordFonts.isBold(f) { s = "<b>" + s + "</b>" }
                    if let f = f, WordFonts.isItalic(f) { s = "<i>" + s + "</i>" }
                    if ((attrs[.underlineStyle] as? Int) ?? 0) != 0, attrs[.link] == nil { s = "<u>" + s + "</u>" }
                    if ((attrs[.strikethroughStyle] as? Int) ?? 0) != 0 { s = "<s>" + s + "</s>" }
                    if let l = attrs[.link] {
                        let url = (l as? URL)?.absoluteString ?? (l as? String) ?? ""
                        if !url.isEmpty { s = "<a href=\"" + WordXML.esc(url) + "\">" + s + "</a>" }
                    }
                    inner += s
                }
            }
            if inner.isEmpty { inner = "&nbsp;" }
            let tag: String
            switch WordWalk.headingLevel(p.firstFont) {
            case 4: tag = "h1"
            case 1: tag = "h1"
            case 2: tag = "h2"
            case 3: tag = "h3"
            default: tag = "p"
            }
            out += "<\(tag) style=\"\(style)\">" + inner + "</\(tag)>\n"
        }
        return out + "</body></html>\n"
    }
}

// MARK: - Xuất / nhập / in trên màn hình

extension WordViewController {
    func shareData(_ data: Data, name: String) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try data.write(to: url, options: .atomic) } catch { alert("Không ghi được file", error.localizedDescription); return }
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        vc.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItems?.first
        vc.popoverPresentationController?.sourceView = view
        present(vc, animated: true)
    }

    private var plainName: String { project.replacingOccurrences(of: "/", with: "-") }

    func export(_ kind: WordExportKind) {
        flush()
        let a = textView.attributedText ?? NSAttributedString()
        switch kind {
        case .docx: shareData(WordDocx.write(a), name: plainName + ".docx")
        case .pdf: shareData(pdfData(a), name: plainName + ".pdf")
        case .html: shareData(Data(WordText.html(a, title: project).utf8), name: plainName + ".html")
        case .markdown: shareData(Data(WordText.markdown(a).utf8), name: plainName + ".md")
        case .txt: shareData(Data(a.string.utf8), name: plainName + ".txt")
        case .rtf:
            if let d = try? a.data(from: NSRange(location: 0, length: a.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]) {
                shareData(d, name: plainName + ".rtf")
            }
        }
    }

    private func pdfData(_ a: NSAttributedString) -> Data {
        let page = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        let fmt = UISimpleTextPrintFormatter(attributedText: a)
        let r = UIPrintPageRenderer()
        r.addPrintFormatter(fmt, startingAtPageAt: 0)
        r.setValue(NSValue(cgRect: page), forKey: "paperRect")
        r.setValue(NSValue(cgRect: page.insetBy(dx: 56, dy: 56)), forKey: "printableRect")
        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, page, nil)
        r.prepare(forDrawingPages: NSRange(location: 0, length: max(1, r.numberOfPages)))
        for i in 0..<max(1, r.numberOfPages) {
            UIGraphicsBeginPDFPage()
            r.drawPage(at: i, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()
        return data as Data
    }

    func printDoc() {
        flush()
        let pc = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .general
        info.jobName = project
        pc.printInfo = info
        let fmt = UISimpleTextPrintFormatter(attributedText: textView.attributedText ?? NSAttributedString())
        fmt.perPageContentInsets = UIEdgeInsets(top: 56, left: 56, bottom: 56, right: 56)
        pc.printFormatter = fmt
        pc.present(animated: true, completionHandler: nil)
    }

    func importFile(replace: Bool) {
        importReplace = replace
        var types: [UTType] = [.plainText, .text, .rtf, .rtfd, .html]
        if let d = UTType(filenameExtension: "docx") { types.append(d) }
        if let m = UTType(filenameExtension: "md") { types.append(m) }
        let p = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        p.delegate = self
        present(p, animated: true)
    }

    func handleImported(_ url: URL) {
        guard let data = try? Data(contentsOf: url) else { alert("Không đọc được file"); return }
        var result: NSAttributedString?
        switch url.pathExtension.lowercased() {
        case "docx":
            result = WordDocx.read(data)
        case "rtf":
            result = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
        case "rtfd":
            result = WordStore.decode(data)
        case "html", "htm":
            result = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.html, .characterEncoding: String.Encoding.utf8.rawValue], documentAttributes: nil)
        default:
            if let s = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
                var a = WordDefaults.attrs()
                a[.paragraphStyle] = WordDefaults.paragraph()
                result = NSAttributedString(string: s, attributes: a)
            }
        }
        guard let imported = result, imported.length > 0 else { alert("Không nhập được file", "Định dạng chưa hỗ trợ hoặc file bị hỏng."); return }
        pushSnap()
        if importReplace {
            textView.attributedText = imported
            textView.selectedRange = NSRange(location: 0, length: 0)
        } else {
            let r = textView.selectedRange
            textView.textStorage.replaceCharacters(in: r, with: imported)
            textView.selectedRange = NSRange(location: r.location + imported.length, length: 0)
        }
        didEdit()
        pushSnap()
    }
}
