// CodeSuggest.swift — gợi ý code: cửa sổ nổi cạnh con trỏ, kéo góc dưới-phải để đổi kích thước (nhớ cỡ cho lần sau).
// Gợi ý theo ngữ cảnh: sau dấu `.`/`:`/`::`/`->` (module LÖVE/Lua/Python/C++/JS/C2o, thành viên self/this, kiểu suy ra từ phép gán),
// hàm/class/biến trong file và cả dự án (kèm chữ ký), snippet, từ khoá, từ trong file. Gợi ý tham số khi đang gõ lời gọi hàm.
// Chưa build/kiểm chứng.

import UIKit

struct SuggestItem {
    enum Kind { case keyword, type, word, function, variable, property, module, snippet, klass }
    let text: String
    let kind: Kind
    var detail: String = ""       // mô tả ngắn (hiện ở thanh trạng thái khi mục đứng đầu)
    var insert: String? = nil     // chữ chèn thay cho `text` (snippet: có \t, \n và $0 = chỗ đặt con trỏ)
    var args: String? = nil       // nil = không phải hàm; "" = hàm không tham số
    var origin: String = ""       // file chứa định nghĩa (symbol của dự án)
}

struct CodeSymbol {
    let name: String
    let kind: SuggestItem.Kind
    var args: String? = nil
    var owner: String? = nil
}

// MARK: - Danh mục API chuẩn

enum CodeAPI {
    struct Entry { let name: String; let args: String?; let desc: String }
    struct Table {
        var modules: [String: [Entry]] = [:]
        var flat: [String: Entry] = [:]      // "love.graphics.draw" hoặc "print" (global)
    }
    /// Các tập phương thức của kiểu (không phải module import được).
    static let typeSets: Set<String> = ["str", "list", "dict", "Array"]

    private static var cache: [String: Table] = [:]

    static func table(for lang: Language) -> Table {
        let key: String, src: String
        switch lang {
        case .lua: key = "lua"; src = CodeAPIData.lua
        case .python: key = "py"; src = CodeAPIData.python
        case .c, .cpp: key = "cpp"; src = CodeAPIData.cpp
        case .javascript: key = "js"; src = CodeAPIData.js
        case .twoo: key = "twoo"; src = CodeAPIData.twoo
        default: return Table()
        }
        if let c = cache[key] { return c }
        var t = Table()
        var mod = "@global"
        for raw in src.split(separator: "\n") {
            let line = String(raw)
            if line.hasPrefix("## ") { mod = String(line.dropFirst(3)); continue }
            guard let f = line.first, f.isLetter || f == "_" else { continue }
            var head = line, desc = ""
            if let r = line.range(of: " -- ") { head = String(line[..<r.lowerBound]); desc = String(line[r.upperBound...]) }
            var name = head
            var args: String? = nil
            if head.hasSuffix(")"), let p = head.firstIndex(of: "(") {
                name = String(head[..<p])
                args = String(head[head.index(after: p)..<head.index(before: head.endIndex)])
            }
            let e = Entry(name: name, args: args, desc: desc)
            t.modules[mod, default: []].append(e)
            t.flat[mod == "@global" ? name : mod + "." + name] = e
        }
        cache[key] = t
        return t
    }

    static func item(_ e: Entry, module: String?) -> SuggestItem {
        let full = module.map { $0 + "." + e.name } ?? e.name
        let sig = e.args.map { "(\($0))" } ?? ""
        return SuggestItem(text: e.name, kind: e.args != nil ? .function : .property,
                           detail: full + sig + (e.desc.isEmpty ? "" : " — " + e.desc), args: e.args)
    }

    /// Thành viên của `receiver` (module hoặc tập kiểu), gồm cả module con (love → graphics, audio…).
    static func members(of receiver: String, language: Language) -> [SuggestItem] {
        let t = table(for: language)
        var out: [SuggestItem] = []
        if let es = t.modules[receiver] { out += es.map { item($0, module: typeSets.contains(receiver) ? nil : receiver) } }
        let pre = receiver + "."
        var kids = Set<String>()
        for k in t.modules.keys where k.hasPrefix(pre) {
            let rest = k.dropFirst(pre.count)
            kids.insert(String(rest.split(separator: ".").first ?? ""))
        }
        for k in kids.sorted() where !k.isEmpty { out.append(SuggestItem(text: k, kind: .module, detail: receiver + "." + k)) }
        return out
    }

    /// Module cấp đầu để gợi ý ở vị trí tự do (love, string, math, os…).
    static func topModules(language: Language) -> [SuggestItem] {
        let t = table(for: language)
        var names = Set<String>()
        for k in t.modules.keys where k != "@global" && !typeSets.contains(k) {
            names.insert(String(k.split(separator: ".").first ?? ""))
        }
        return names.sorted().map { SuggestItem(text: $0, kind: .module, detail: "module") }
    }

    static func globals(language: Language) -> [SuggestItem] {
        (table(for: language).modules["@global"] ?? []).map { item($0, module: nil) }
    }

    /// Tra chữ ký của lời gọi `name` (có thể kèm đường dẫn module, vd. love.graphics.draw).
    static func lookup(_ qualified: String, language: Language) -> Entry? {
        let t = table(for: language)
        if let e = t.flat[qualified] { return e }
        // lời gọi kiểu obj:method / alias.hàm: thử tên cuối làm hàm chuẩn
        if let last = qualified.split(whereSeparator: { $0 == "." || $0 == ":" }).last { return t.flat[String(last)] }
        return nil
    }
}

// MARK: - Snippet

enum CodeSnippets {
    /// (từ kích hoạt, mô tả, nội dung). \t = một mức thụt lề, $0 = vị trí con trỏ.
    static func list(for lang: Language) -> [(String, String, String)] {
        switch lang {
        case .lua:
            return [("if", "if … then … end", "if $0 then\n\t\nend"),
                    ("ifelse", "if … else … end", "if $0 then\n\t\nelse\n\t\nend"),
                    ("for", "for i = 1, n do", "for i = 1, $0 do\n\t\nend"),
                    ("forp", "for k, v in pairs", "for k, v in pairs($0) do\n\t\nend"),
                    ("fori", "for i, v in ipairs", "for i, v in ipairs($0) do\n\t\nend"),
                    ("while", "while … do … end", "while $0 do\n\t\nend"),
                    ("repeat", "repeat … until", "repeat\n\t\nuntil $0"),
                    ("function", "function name() … end", "function $0()\n\t\nend"),
                    ("lfunc", "local function", "local function $0()\n\t\nend"),
                    ("loveload", "function love.load()", "function love.load()\n\t$0\nend"),
                    ("loveupdate", "function love.update(dt)", "function love.update(dt)\n\t$0\nend"),
                    ("lovedraw", "function love.draw()", "function love.draw()\n\t$0\nend")]
        case .python:
            return [("if", "if …:", "if $0:\n\t"),
                    ("ifelse", "if … else", "if $0:\n\t\nelse:\n\t"),
                    ("for", "for … in …:", "for $0 in :\n\t"),
                    ("forr", "for i in range(n)", "for i in range($0):\n\t"),
                    ("while", "while …:", "while $0:\n\t"),
                    ("def", "def name():", "def $0():\n\t"),
                    ("class", "class Name:", "class $0:\n\tdef __init__(self):\n\t\t"),
                    ("try", "try / except", "try:\n\t$0\nexcept Exception as e:\n\tprint(e)"),
                    ("with", "with open(...)", "with open($0) as f:\n\t"),
                    ("main", "if __name__ == \"__main__\"", "if __name__ == \"__main__\":\n\t$0")]
        case .twoo:
            return [("if", "if (…) { }", "if ($0) {\n\t\n}"),
                    ("ifelse", "if … else", "if ($0) {\n\t\n} else {\n\t\n}"),
                    ("while", "while (…) { }", "while ($0) {\n\t\n}"),
                    ("switch", "switch (…) { case }", "switch ($0) {\n\tcase 1 {\n\t\t\n\t}\n\tdefault {\n\t\t\n\t}\n}"),
                    ("define", "define hàm", "define $0() {\n\t\n}"),
                    ("class", "class Tên { }", "class $0 {\n\tpublic {\n\t\t\n\t}\n}"),
                    ("entry", "entry { }", "entry {\n\t$0\n}")]
        case .c, .cpp:
            return [("if", "if (…) { }", "if ($0) {\n\t\n}"),
                    ("ifelse", "if … else", "if ($0) {\n\t\n} else {\n\t\n}"),
                    ("for", "for (int i…)", "for (int i = 0; i < $0; i++) {\n\t\n}"),
                    ("while", "while (…) { }", "while ($0) {\n\t\n}"),
                    ("switch", "switch (…)", "switch ($0) {\ncase 1:\n\tbreak;\ndefault:\n\tbreak;\n}"),
                    ("main", "int main()", "int main(int argc, char **argv) {\n\t$0\n\treturn 0;\n}"),
                    ("struct", "struct Name { }", "struct $0 {\n\t\n};"),
                    ("class", "class Name { }", "class $0 {\npublic:\n\t\n};"),
                    ("incl", "#include <…>", "#include <$0>")]
        case .java, .csharp, .dart:
            return [("if", "if (…) { }", "if ($0) {\n\t\n}"),
                    ("ifelse", "if … else", "if ($0) {\n\t\n} else {\n\t\n}"),
                    ("for", "for (int i…)", "for (int i = 0; i < $0; i++) {\n\t\n}"),
                    ("while", "while (…) { }", "while ($0) {\n\t\n}"),
                    ("try", "try / catch", "try {\n\t$0\n} catch (Exception e) {\n\t\n}"),
                    ("class", "class Name { }", "class $0 {\n\t\n}"),
                    ("main", "public static void main", "public static void main(String[] args) {\n\t$0\n}")]
        case .javascript, .php:
            return [("if", "if (…) { }", "if ($0) {\n\t\n}"),
                    ("ifelse", "if … else", "if ($0) {\n\t\n} else {\n\t\n}"),
                    ("for", "for (let i…)", "for (let i = 0; i < $0; i++) {\n\t\n}"),
                    ("forof", "for (const x of …)", "for (const x of $0) {\n\t\n}"),
                    ("while", "while (…) { }", "while ($0) {\n\t\n}"),
                    ("function", "function name() { }", "function $0() {\n\t\n}"),
                    ("arrow", "const f = () => { }", "const $0 = () => {\n\t\n};"),
                    ("class", "class Name { }", "class $0 {\n\tconstructor() {\n\t\t\n\t}\n}"),
                    ("log", "console.log()", "console.log($0);"),
                    ("try", "try / catch", "try {\n\t$0\n} catch (e) {\n\t\n}")]
        case .swift:
            return [("if", "if … { }", "if $0 {\n\t\n}"),
                    ("ifelse", "if … else", "if $0 {\n\t\n} else {\n\t\n}"),
                    ("iflet", "if let", "if let $0 = x {\n\t\n}"),
                    ("guard", "guard … else", "guard $0 else {\n\treturn\n}"),
                    ("for", "for … in …", "for $0 in  {\n\t\n}"),
                    ("while", "while … { }", "while $0 {\n\t\n}"),
                    ("func", "func name() { }", "func $0() {\n\t\n}"),
                    ("struct", "struct Name { }", "struct $0 {\n\t\n}"),
                    ("class", "class Name { }", "class $0 {\n\t\n}"),
                    ("switch", "switch … { case }", "switch $0 {\ncase :\n\tbreak\ndefault:\n\tbreak\n}")]
        case .rust:
            return [("fn", "fn name() { }", "fn $0() {\n\t\n}"),
                    ("if", "if … { }", "if $0 {\n\t\n}"),
                    ("for", "for … in …", "for $0 in  {\n\t\n}"),
                    ("match", "match … { }", "match $0 {\n\t_ => {}\n}"),
                    ("struct", "struct Name { }", "struct $0 {\n\t\n}"),
                    ("impl", "impl Name { }", "impl $0 {\n\t\n}"),
                    ("main", "fn main()", "fn main() {\n\t$0\n}")]
        case .go:
            return [("if", "if … { }", "if $0 {\n\t\n}"),
                    ("for", "for … { }", "for $0 {\n\t\n}"),
                    ("func", "func name() { }", "func $0() {\n\t\n}"),
                    ("main", "func main()", "func main() {\n\t$0\n}"),
                    ("struct", "type … struct { }", "type $0 struct {\n\t\n}")]
        case .shell:
            return [("if", "if … then … fi", "if [ $0 ]; then\n\t\nfi"),
                    ("for", "for … in … do", "for i in $0; do\n\t\ndone"),
                    ("while", "while … do", "while [ $0 ]; do\n\t\ndone"),
                    ("func", "name() { }", "$0() {\n\t\n}")]
        default:
            return []
        }
    }
}

// MARK: - Bộ gợi ý

struct SuggestContext {
    var prefix: String
    var range: NSRange
    var receiver: String?       // nil = vị trí tự do
    var sep: String = ""
}

enum CodeSuggester {
    private static var cache: [Language: [SuggestItem]] = [:]
    private static var projectCache: [String: [(String, [CodeSymbol])]] = [:]
    private static var projectStamp: [String: Date] = [:]
    private static var projectBusy = Set<String>()
    private static let queue = DispatchQueue(label: "catnip.suggest", qos: .utility)

    static let notNames: Set<String> = ["if", "for", "while", "switch", "return", "else", "catch", "sizeof", "new", "delete", "do",
                                        "elseif", "until", "and", "or", "not", "in", "case", "then", "end", "function", "defined"]

    /// Từ khoá/tên kiểu của ngôn ngữ, lấy từ chính các luật tô màu (chuỗi `a|b|c` trong regex).
    static func builtins(for lang: Language) -> [SuggestItem] {
        if let c = cache[lang] { return c }
        var out: [SuggestItem] = []
        var seen = Set<String>()
        for rule in SyntaxHighlighter.rules(for: lang) {
            let kind: SuggestItem.Kind
            switch rule.kind {
            case .keyword, .bool: kind = .keyword
            case .type: kind = .type
            default: continue
            }
            let pat = rule.regex.pattern
            guard pat.contains("|") else { continue }
            for tok in pat.split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "_") }) {
                let w = String(tok)
                guard w.count >= 2, w.first!.isLetter || w.first == "_", w != "A", w != "Z" else { continue }
                if w.allSatisfy({ $0.isNumber }) { continue }
                if seen.insert(w).inserted { out.append(SuggestItem(text: w, kind: kind)) }
            }
        }
        cache[lang] = out
        return out
    }

    // MARK: Phân tích ngữ cảnh tại con trỏ

    private static func isIdent(_ c: unichar) -> Bool {
        guard let sc = Unicode.Scalar(c) else { return false }
        return CharacterSet.alphanumerics.contains(sc) || sc == "_"
    }

    /// Tìm tiền tố + receiver (nếu đang gõ sau `.`, `:`, `::`, `->`).
    static func context(text ns: NSString, caret: Int, language: Language) -> SuggestContext? {
        guard caret <= ns.length else { return nil }
        var start = caret
        while start > 0, isIdent(ns.character(at: start - 1)) { start -= 1 }
        if start < ns.length, start < caret, let f = Unicode.Scalar(ns.character(at: start)), CharacterSet.decimalDigits.contains(f) { return nil }
        if caret < ns.length, isIdent(ns.character(at: caret)) { return nil }   // caret giữa một từ
        let prefix = ns.substring(with: NSRange(location: start, length: caret - start))
        let range = NSRange(location: start, length: caret - start)
        if let (recv, sep) = receiver(ns, before: start, language: language) {
            return SuggestContext(prefix: prefix, range: range, receiver: recv, sep: sep)
        }
        guard prefix.count >= 2 else { return nil }
        return SuggestContext(prefix: prefix, range: range, receiver: nil)
    }

    private static func receiver(_ ns: NSString, before start: Int, language: Language) -> (String, String)? {
        var i = start
        guard i > 0 else { return nil }
        let c = ns.character(at: i - 1)
        var sep = ""
        if c == 46 {                                   // .
            if i >= 2, ns.character(at: i - 2) == 46 { return nil }   // `..` nối chuỗi (Lua), `...`
            sep = "."; i -= 1
        } else if c == 58 {                            // :
            if i >= 2, ns.character(at: i - 2) == 58 {
                guard language == .cpp || language == .rust || language == .php else { return nil }
                sep = "::"; i -= 2
            } else {
                guard language == .lua else { return nil }
                sep = ":"; i -= 1
            }
        } else if c == 62, i >= 2, ns.character(at: i - 2) == 45 {   // ->
            guard language == .c || language == .cpp || language == .php else { return nil }
            sep = "->"; i -= 2
        } else { return nil }
        guard i > 0 else { return nil }
        let last = ns.character(at: i - 1)
        if last == 34 || last == 39 { return ("\"", sep) }
        if last == 93 { return ("[]", sep) }
        if last == 125 { return ("{}", sep) }
        var j = i
        while j > 0 { let ch = ns.character(at: j - 1); if isIdent(ch) || ch == 46 { j -= 1 } else { break } }
        guard j < i else { return nil }
        let r = ns.substring(with: NSRange(location: j, length: i - j))
        if let f = r.unicodeScalars.first, CharacterSet.decimalDigits.contains(f) { return nil }
        return (r, sep)
    }

    // MARK: Quét định nghĩa

    private struct Pat { let re: NSRegularExpression; let kind: SuggestItem.Kind; let name: Int; let args: Int?; let owner: Int? }

    private static func pat(_ p: String, _ kind: SuggestItem.Kind, name: Int = 1, args: Int? = nil, owner: Int? = nil) -> Pat {
        Pat(re: (try? NSRegularExpression(pattern: p, options: [.anchorsMatchLines])) ?? NSRegularExpression(),
            kind: kind, name: name, args: args, owner: owner)
    }

    private static var patCache: [Language: [Pat]] = [:]

    private static func patterns(for lang: Language) -> [Pat] {
        if let c = patCache[lang] { return c }
        var p: [Pat] = []
        let ident = #"[A-Za-z_]\w*"#
        switch lang {
        case .lua:
            p = [pat(#"^[ \t]*(?:local[ \t]+)?function[ \t]+(?:("# + ident + #")[.:])?("# + ident + #")[ \t]*\(([^)\n]*)\)"#, .function, name: 2, args: 3, owner: 1),
                 pat(#"^[ \t]*(?:local[ \t]+)?("# + ident + #")[ \t]*=[ \t]*function[ \t]*\(([^)\n]*)\)"#, .function, name: 1, args: 2),
                 pat(#"^[ \t]*local[ \t]+("# + ident + #")"#, .variable),
                 pat(#"^[ \t]*([A-Z]\w*)[ \t]*=[ \t]*\{"#, .klass),
                 pat(#"\bfor[ \t]+("# + ident + #")"#, .variable)]
        case .python:
            p = [pat(#"^([ \t]*)(?:async[ \t]+)?def[ \t]+("# + ident + #")[ \t]*\(([^)\n]*)\)"#, .function, name: 2, args: 3, owner: 1),
                 pat(#"^[ \t]*class[ \t]+("# + ident + #")"#, .klass),
                 pat(#"^("# + ident + #")[ \t]*(?::[^=\n]+)?="#, .variable),
                 pat(#"\bfor[ \t]+("# + ident + #")[ \t]+in\b"#, .variable),
                 pat(#"^[ \t]*import[ \t]+("# + ident + #")"#, .module)]
        case .twoo:
            p = [pat(#"\bdefine[ \t]+(?:(?:int|float|double|long|short|char|bool|string|void)[ \t]+)?("# + ident + #")[ \t]*\(([^)\n]*)\)"#, .function, name: 1, args: 2),
                 pat(#"\bclass[ \t]+("# + ident + #")"#, .klass),
                 pat(#"\bgroup[ \t]+("# + ident + #")"#, .klass),
                 pat(#"^[ \t]*(?:var[ \t]+)?(?:(?:int|float|double|long|short|char|bool|string|obj)[ \t]+)("# + ident + #")[ \t]*="#, .variable),
                 pat(#"^[ \t]*("# + ident + #")[ \t]*="#, .variable)]
        default:
            p = [pat(#"\bfunc[ \t]+(?:\([^)\n]*\)[ \t]*)?("# + ident + #")[ \t]*(?:<[^>\n]*>)?[ \t]*\(([^)\n]*)\)"#, .function, name: 1, args: 2),
                 pat(#"\b(?:function|fn|def)[ \t*]+("# + ident + #")[ \t]*(?:<[^>\n]*>)?[ \t]*\(([^)\n]*)\)"#, .function, name: 1, args: 2),
                 pat(#"^[ \t]*(?:(?:public|private|protected|static|final|virtual|inline|const|constexpr|extern|unsigned|signed|async|override|abstract|export|internal|sealed|readonly)[ \t]+)*[A-Za-z_][\w:<>,*&\[\]]*[ \t]+[*&]*("# + ident + #")[ \t]*\(([^;{)\n]*)\)[ \t]*(?:const[ \t]*)?(?:override[ \t]*)?(?:\{|$)"#, .function, name: 1, args: 2),
                 pat(#"\b(?:const|let|var)[ \t]+("# + ident + #")[ \t]*=[ \t]*(?:async[ \t]*)?\(([^)\n]*)\)[ \t]*=>"#, .function, name: 1, args: 2),
                 pat(#"\b(?:class|struct|enum|interface|trait|protocol|extension|namespace|type)[ \t]+("# + ident + #")"#, .klass),
                 pat(#"\b(?:let|var|const|val|auto)[ \t]+("# + ident + #")"#, .variable),
                 pat(#"^[ \t]*(?:(?:const|static|unsigned)[ \t]+)*(?:int|float|double|char|bool|long|short|string|String|size_t|uint\d+_t|int\d+_t)[ \t]*[*&]*[ \t]+("# + ident + #")[ \t]*(?:=|;|\[|,)"#, .variable)]
        }
        patCache[lang] = p
        return p
    }

    /// Quét tên hàm/class/biến định nghĩa trong `text` (không phụ thuộc vị trí con trỏ).
    static func scanSymbols(_ text: String, language: Language) -> [CodeSymbol] {
        guard text.utf16.count < 600_000 else { return [] }
        let ns = text as NSString
        var out: [CodeSymbol] = []
        var seen = Set<String>()
        let all = NSRange(location: 0, length: ns.length)
        // Python: class + thụt lề để xác định phương thức thuộc class nào
        var classes: [(Int, Int, String)] = []   // (vị trí, thụt lề, tên)
        if language == .python, let re = try? NSRegularExpression(pattern: #"^([ \t]*)class[ \t]+([A-Za-z_]\w*)"#, options: [.anchorsMatchLines]) {
            re.enumerateMatches(in: text, range: all) { m, _, _ in
                guard let m = m else { return }
                classes.append((m.range.location, m.range(at: 1).length, ns.substring(with: m.range(at: 2))))
            }
        }
        for pt in patterns(for: language) {
            pt.re.enumerateMatches(in: text, range: all) { m, _, _ in
                guard let m = m, m.range(at: pt.name).location != NSNotFound else { return }
                let name = ns.substring(with: m.range(at: pt.name))
                guard !notNames.contains(name), name.count >= 2 else { return }
                var args: String? = nil
                if let a = pt.args, m.range(at: a).location != NSNotFound { args = ns.substring(with: m.range(at: a)).trimmingCharacters(in: .whitespaces) }
                var owner: String? = nil
                if let o = pt.owner, m.range(at: o).location != NSNotFound {
                    if language == .python {
                        let indent = m.range(at: o).length
                        if indent > 0 { owner = classes.last(where: { $0.0 < m.range.location && $0.1 < indent })?.2 }
                    } else { owner = ns.substring(with: m.range(at: o)) }
                }
                let key = name + "#\(pt.kind)" + (owner ?? "")
                if seen.insert(key).inserted { out.append(CodeSymbol(name: name, kind: pt.kind, args: args, owner: owner)) }
            }
        }
        return out
    }

    /// Cache định nghĩa của các file khác trong dự án (quét nền, tối đa ~80 file nhỏ).
    static func refreshProject(_ project: String, language: Language, excluding path: String?) {
        let key = project + "|" + language.rawValue
        if let t = projectStamp[key], Date().timeIntervalSince(t) < 4 { return }
        guard !projectBusy.contains(key) else { return }
        projectBusy.insert(key)
        projectStamp[key] = Date()
        queue.async {
            let store = ProjectStore.shared
            var result: [(String, [CodeSymbol])] = []
            for f in store.allFiles(project: project).prefix(400) {
                guard Language.detect(f) == language, f != path else { continue }
                if result.count >= 80 { break }
                guard let txt = store.read(project: project, path: f), txt.utf16.count < 200_000 else { continue }
                let syms = scanSymbols(txt, language: language).filter { $0.kind != .variable }
                if !syms.isEmpty { result.append((f, syms)) }
            }
            DispatchQueue.main.async { projectCache[key] = result; projectBusy.remove(key) }
        }
    }

    static func projectSymbols(_ project: String, language: Language) -> [(String, [CodeSymbol])] {
        projectCache[project + "|" + language.rawValue] ?? []
    }

    private static func fromSymbol(_ s: CodeSymbol, origin: String = "") -> SuggestItem {
        let sig = s.args.map { "(\($0))" } ?? ""
        let own = s.owner.map { $0 + "." } ?? ""
        let detail = own + s.name + sig + (origin.isEmpty ? "" : "  · " + origin)
        return SuggestItem(text: s.name, kind: s.kind, detail: detail, args: s.kind == .function ? (s.args ?? "") : nil, origin: origin)
    }

    // MARK: Ứng viên

    static func items(ctx: SuggestContext, language: Language, text: NSString, caret: Int,
                      symbols: [CodeSymbol], project: String) -> [SuggestItem] {
        let p = ctx.prefix.lowercased()
        func match(_ s: String) -> Bool { p.isEmpty || s.lowercased().hasPrefix(p) }
        var result: [SuggestItem] = []
        var seen = Set<String>()
        func add(_ it: SuggestItem) { if seen.insert(it.text).inserted { result.append(it) } }
        func sorted(_ xs: [SuggestItem]) -> [SuggestItem] {
            xs.sorted { a, b in
                let ae = a.text.hasPrefix(ctx.prefix), be = b.text.hasPrefix(ctx.prefix)
                if ae != be { return ae }
                return a.text.count != b.text.count ? a.text.count < b.text.count : a.text < b.text
            }
        }
        let projSyms = projectSymbols(project, language: language)

        if let recv = ctx.receiver {
            var cands: [SuggestItem] = []
            let t = CodeAPI.table(for: language)
            var key = recv
            if language == .cpp || language == .c, recv == "std" { key = "std" }
            let known = !CodeAPI.members(of: key, language: language).isEmpty
            if known {
                cands = CodeAPI.members(of: key, language: language)
            } else {
                // kiểu suy ra: literal hoặc phép gán gần nhất
                var typeKey: String? = nil
                if recv == "\"" { typeKey = language == .lua ? "string" : "str" }
                else if recv == "[]" { typeKey = language == .javascript ? "Array" : "list" }
                else if recv == "{}" { typeKey = language == .python ? "dict" : nil }
                else if !recv.contains(".") { typeKey = inferType(of: recv, in: text, language: language) }
                if let k = typeKey, t.modules[k] != nil { cands = CodeAPI.members(of: k, language: language) }
                // thành viên đã dùng/định nghĩa: recv.xxx, self.xxx, hàm thuộc class
                var props = Set<String>()
                let escaped = NSRegularExpression.escapedPattern(for: recv)
                let selfy = recv == "self" || recv == "this" || recv == "this_"
                let pattern = selfy ? #"\b(?:self|this)(?:\.|->|:)([A-Za-z_]\w*)"# : #"\b"# + escaped + #"(?:\.|->|::|:)([A-Za-z_]\w*)"#
                if text.length < 400_000, let re = try? NSRegularExpression(pattern: pattern) {
                    re.enumerateMatches(in: text as String, range: NSRange(location: 0, length: text.length)) { m, _, _ in
                        guard let m = m, m.range(at: 1).location + m.range(at: 1).length != caret else { return }
                        props.insert(text.substring(with: m.range(at: 1)))
                    }
                }
                let ownerSyms = symbols.filter { s in
                    guard s.owner != nil else { return false }
                    return selfy || s.owner == recv || recv.hasSuffix("." + (s.owner ?? "~"))
                }
                for s in ownerSyms { cands.append(fromSymbol(s)); props.remove(s.name) }
                if ownerSyms.isEmpty, !selfy {
                    // chưa biết kiểu: phương thức của mọi class trong file/dự án
                    for s in symbols where s.owner != nil { cands.append(fromSymbol(s)); props.remove(s.name) }
                }
                for n in props.sorted() { cands.append(SuggestItem(text: n, kind: .property, detail: "thành viên của \(recv)")) }
                if typeKey == nil, language == .javascript { cands += CodeAPI.members(of: "Array", language: language) }
            }
            for c in sorted(cands.filter { match($0.text) }) { add(c) }
            if result.isEmpty, p.count >= 2 {
                for c in sorted(cands.filter { $0.text.lowercased().contains(p) }) { add(c) }
            }
            return Array(result.prefix(80))
        }

        seen.insert(ctx.prefix)
        // 1. định nghĩa trong file (hàm/class/biến), rồi của các file khác trong dự án
        for s in sorted(symbols.filter { $0.owner == nil && match($0.name) }.map { fromSymbol($0) }) { add(s) }
        for (f, ss) in projSyms {
            for s in sorted(ss.filter { $0.owner == nil && match($0.name) }.map { fromSymbol($0, origin: (f as NSString).lastPathComponent) }) { add(s) }
        }
        // 2. từ khoá / kiểu
        for it in sorted(builtins(for: language).filter { match($0.text) }) { add(it) }
        // 3. snippet
        for (trig, label, body) in CodeSnippets.list(for: language) where match(trig) {
            result.append(SuggestItem(text: trig, kind: .snippet, detail: label, insert: body))
        }
        // 4. module và hàm chuẩn
        for it in sorted(CodeAPI.topModules(language: language).filter { match($0.text) }) { add(it) }
        for it in sorted(CodeAPI.globals(language: language).filter { match($0.text) }) { add(it) }
        // 5. từ khác trong file
        if text.length < 400_000, let re = try? NSRegularExpression(pattern: "[A-Za-z_][A-Za-z0-9_]{2,}") {
            var words: [String: Int] = [:]
            re.enumerateMatches(in: text as String, range: NSRange(location: 0, length: text.length)) { m, _, _ in
                guard let m = m, !(m.range.location <= caret && m.range.location + m.range.length >= caret) else { return }
                let w = text.substring(with: m.range)
                if w.lowercased().hasPrefix(p) { words[w, default: 0] += 1 }
            }
            let ws = words.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            for (w, _) in ws where !seen.contains(w) { add(SuggestItem(text: w, kind: .word)) }
        }
        return Array(result.prefix(80))
    }

    /// Suy ra kiểu của biến `name` từ phép gán gần nhất (chuỗi, list, dict).
    static func inferType(of name: String, in text: NSString, language: Language) -> String? {
        guard text.length < 400_000, let re = try? NSRegularExpression(
            pattern: #"\b"# + NSRegularExpression.escapedPattern(for: name) + #"\b[ \t]*(?::[^=\n]+)?=[ \t]*([^\n]{0,12})"#) else { return nil }
        var last: String? = nil
        re.enumerateMatches(in: text as String, range: NSRange(location: 0, length: text.length)) { m, _, _ in
            if let m = m { last = text.substring(with: m.range(at: 1)) }
        }
        guard let rhs = last?.trimmingCharacters(in: .whitespaces), let f = rhs.first else { return nil }
        switch language {
        case .python:
            if f == "\"" || f == "'" || rhs.hasPrefix("str(") || rhs.hasPrefix("input(") || rhs.hasPrefix("f\"") || rhs.hasPrefix("f'") { return "str" }
            if f == "[" || rhs.hasPrefix("list(") { return "list" }
            if f == "{" || rhs.hasPrefix("dict(") { return "dict" }
        case .lua:
            if f == "\"" || f == "'" || rhs.hasPrefix("tostring(") { return "string" }
        case .javascript:
            if f == "[" { return "Array" }
        default: break
        }
        return nil
    }

    // MARK: Gợi ý tham số của lời gọi hàm

    struct SignatureHint { let text: String; let paramRange: NSRange? }

    /// Nếu con trỏ đang nằm trong ngoặc của một lời gọi hàm đã biết, trả chữ ký và tham số hiện tại.
    static func signatureHint(text ns: NSString, caret: Int, language: Language,
                              symbols: [CodeSymbol], project: String) -> SignatureHint? {
        guard caret <= ns.length, ns.length < 600_000 else { return nil }
        var depth = 0, commas = 0
        var i = caret
        let limit = max(0, caret - 400)
        var open = -1
        while i > limit {
            i -= 1
            let c = ns.character(at: i)
            if c == 10 && depth == 0 && caret - i > 300 { break }
            switch c {
            case 41, 93, 125: depth += 1                       // ) ] }
            case 91, 123: if depth > 0 { depth -= 1 } else { return nil }   // [ {
            case 40:                                           // (
                if depth > 0 { depth -= 1 } else { open = i }
            case 44: if depth == 0 { commas += 1 }             // ,
            case 59: if depth == 0 { return nil }              // ;
            default: break
            }
            if open >= 0 { break }
        }
        guard open > 0 else { return nil }
        var j = open
        while j > 0 { let ch = ns.character(at: j - 1); if isIdent(ch) || ch == 46 || ch == 58 { j -= 1 } else { break } }
        guard j < open else { return nil }
        let qual = ns.substring(with: NSRange(location: j, length: open - j))
        let name = String(qual.split(whereSeparator: { $0 == "." || $0 == ":" }).last ?? "")
        guard !name.isEmpty, !notNames.contains(name) else { return nil }
        var args: String? = nil
        var shown = qual
        if let e = CodeAPI.lookup(qual, language: language), let a = e.args { args = a }
        else if let s = symbols.first(where: { $0.name == name && $0.kind == .function }) { args = s.args }
        else {
            for (_, ss) in projectSymbols(project, language: language) {
                if let s = ss.first(where: { $0.name == name && $0.kind == .function }) { args = s.args; break }
            }
        }
        guard let a = args else { return nil }
        shown = qual
        let params = splitParams(a)
        let head = shown + "("
        var full = head
        var range: NSRange? = nil
        for (k, ptxt) in params.enumerated() {
            if k > 0 { full += ", " }
            if k == min(commas, max(params.count - 1, 0)) || (params.last?.hasPrefix("...") == true && commas >= params.count && k == params.count - 1) {
                range = NSRange(location: (full as NSString).length, length: (ptxt as NSString).length)
            }
            full += ptxt
        }
        full += ")"
        return SignatureHint(text: full, paramRange: range)
    }

    private static func splitParams(_ a: String) -> [String] {
        let t = a.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return [] }
        var out: [String] = []
        var depth = 0
        var cur = ""
        for ch in t {
            if ch == "<" || ch == "(" || ch == "[" { depth += 1 }
            if ch == ">" || ch == ")" || ch == "]" { depth -= 1 }
            if ch == "," && depth <= 0 { out.append(cur.trimmingCharacters(in: .whitespaces)); cur = "" } else { cur.append(ch) }
        }
        out.append(cur.trimmingCharacters(in: .whitespaces))
        return out
    }
}

/// Cửa sổ gợi ý: bảng + tay nắm đổi kích thước ở góc dưới-phải.
final class SuggestPopupView: UIView, UITableViewDataSource, UITableViewDelegate {
    private let table = UITableView(frame: .zero, style: .plain)
    private let grip = UIImageView(image: UIImage(systemName: "arrow.up.left.and.arrow.down.right"))
    private(set) var items: [SuggestItem] = []
    private(set) var selected = 0
    var onPick: ((SuggestItem) -> Void)?

    static var fontSize: CGFloat { CGFloat(SettingsStore.shared.settings.suggestFontSize) }
    static var rowHeight: CGFloat { fontSize + 14 }

    static let minSize = CGSize(width: 140, height: 60)
    static var savedSize: CGSize {
        get {
            let d = UserDefaults.standard
            let w = d.double(forKey: "suggestW"), h = d.double(forKey: "suggestH")
            return (w > 0 && h > 0) ? CGSize(width: w, height: h) : CGSize(width: 240, height: 180)
        }
        set { UserDefaults.standard.set(Double(newValue.width), forKey: "suggestW"); UserDefaults.standard.set(Double(newValue.height), forKey: "suggestH") }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 8
        layer.borderWidth = 1
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.35
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 3)
        table.dataSource = self
        table.delegate = self
        table.rowHeight = Self.rowHeight
        table.separatorStyle = .none
        table.layer.cornerRadius = 8
        table.clipsToBounds = true
        table.showsVerticalScrollIndicator = true
        addSubview(table)
        grip.contentMode = .center
        grip.transform = CGAffineTransform(rotationAngle: .pi / 2)
        grip.isUserInteractionEnabled = true
        grip.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(resize(_:))))
        addSubview(grip)
        applyTheme()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme() {
        let t = Appearance.theme
        backgroundColor = t.bg2Color
        table.backgroundColor = t.bg2Color
        layer.borderColor = t.borderColor.cgColor
        grip.tintColor = t.mutedColor
        grip.backgroundColor = t.bg3Color.withAlphaComponent(0.9)
        grip.layer.cornerRadius = 4
        table.rowHeight = Self.rowHeight      // cỡ chữ có thể vừa đổi trong Cài đặt
        table.reloadData()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        table.frame = bounds
        grip.frame = CGRect(x: bounds.width - 26, y: bounds.height - 26, width: 22, height: 22)
    }

    func setItems(_ new: [SuggestItem]) {
        items = new
        selected = 0
        table.reloadData()
        if !items.isEmpty { table.scrollToRow(at: IndexPath(row: 0, section: 0), at: .top, animated: false) }
    }

    @objc private func resize(_ g: UIPanGestureRecognizer) {
        guard let sup = superview else { return }
        let d = g.translation(in: sup)
        g.setTranslation(.zero, in: sup)
        var f = frame
        f.size.width = min(max(f.width + d.x, Self.minSize.width), sup.bounds.width - f.minX - 4)
        f.size.height = min(max(f.height + d.y, Self.minSize.height), 420)
        frame = f
        if g.state == .ended || g.state == .cancelled { Self.savedSize = f.size }
    }

    // MARK: Bảng
    func numberOfSections(in tableView: UITableView) -> Int { 1 }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { items.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "c") ?? UITableViewCell(style: .default, reuseIdentifier: "c")
        let it = items[indexPath.row]
        let t = Appearance.theme
        cell.backgroundColor = indexPath.row == selected ? t.hoverColor : .clear
        cell.selectionStyle = .none
        let sym: String
        let tint: UIColor
        switch it.kind {
        case .keyword:  sym = "textformat.abc"; tint = t.tokenColor(.keyword)
        case .type:     sym = "cube"; tint = t.tokenColor(.type)
        case .word:     sym = "text.alignleft"; tint = t.mutedColor
        case .function: sym = "function"; tint = t.tokenColor(.function)
        case .variable: sym = "v.square"; tint = t.tokenColor(.attr)
        case .property: sym = "p.square"; tint = t.tokenColor(.attr)
        case .module:   sym = "shippingbox"; tint = t.tokenColor(.type)
        case .snippet:  sym = "curlybraces"; tint = t.accentColor
        case .klass:    sym = "cube.fill"; tint = t.tokenColor(.type)
        }
        cell.imageView?.image = UIImage(systemName: sym)
        cell.imageView?.tintColor = tint
        let mono = UIFont.monospacedSystemFont(ofSize: Self.fontSize, weight: .regular)
        let at = NSMutableAttributedString(string: it.text, attributes: [.font: mono, .foregroundColor: t.fgColor])
        if let a = it.args, it.kind == .function {
            at.append(NSAttributedString(string: "(" + a + ")", attributes: [
                .font: UIFont.monospacedSystemFont(ofSize: max(Self.fontSize - 2, 8), weight: .regular), .foregroundColor: t.mutedColor]))
        } else if it.kind == .snippet {
            at.append(NSAttributedString(string: "  " + it.detail, attributes: [
                .font: UIFont.systemFont(ofSize: max(Self.fontSize - 3, 8)), .foregroundColor: t.mutedColor]))
        } else if !it.origin.isEmpty {
            at.append(NSAttributedString(string: "  " + it.origin, attributes: [
                .font: UIFont.systemFont(ofSize: max(Self.fontSize - 3, 8)), .foregroundColor: t.mutedColor]))
        }
        cell.textLabel?.attributedText = at
        cell.textLabel?.lineBreakMode = .byTruncatingTail
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        onPick?(items[indexPath.row])
    }
}
