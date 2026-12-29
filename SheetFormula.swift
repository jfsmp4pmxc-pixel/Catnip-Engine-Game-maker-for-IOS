// SheetFormula.swift — bộ máy công thức kiểu Excel: tách từ vựng, phân tích cú pháp, tính giá trị (~150 hàm),
// định dạng số/ngày, dịch tham chiếu khi sao chép/chèn/xoá hàng cột. Chưa build/kiểm chứng.

import Foundation

// MARK: - Giá trị

enum Val {
    case num(Double)
    case str(String)
    case bool(Bool)
    case err(String)
    case empty
    case arr([[Val]])

    var isErr: Bool { if case .err = self { return true }; return false }
    var isEmptyVal: Bool { if case .empty = self { return true }; return false }
}

// MARK: - Cây cú pháp

indirect enum FNode {
    case num(Double)
    case str(String)
    case bool(Bool)
    case ref(String?, CellRef)
    case range(String?, CellRef, CellRef)      // r = -1 / c = -1 nghĩa là "đến hết dữ liệu" (cột/hàng nguyên)
    case unary(String, FNode)
    case bin(String, FNode, FNode)
    case call(String, [FNode])
    case err(String)
}

// MARK: - Phân tích cú pháp

final class FormulaParser {
    private let s: [Character]
    private var i = 0

    init(_ text: String) { s = Array(text) }

    static func parse(_ text: String) -> FNode {
        var t = text
        if t.hasPrefix("=") { t.removeFirst() }
        let p = FormulaParser(t)
        guard let n = p.expr() else { return .err("#ERROR!") }
        p.skipWS()
        if p.i < p.s.count { return .err("#ERROR!") }
        return n
    }

    private func skipWS() { while i < s.count && (s[i] == " " || s[i] == "\t" || s[i] == "\n") { i += 1 } }
    private func peek() -> Character? { i < s.count ? s[i] : nil }
    private func match(_ str: String) -> Bool {
        skipWS()
        let a = Array(str)
        if i + a.count > s.count { return false }
        for k in 0..<a.count where s[i + k] != a[k] { return false }
        i += a.count
        return true
    }
    private func lookahead(_ str: String) -> Bool {
        let save = i
        let ok = match(str)
        i = save
        return ok
    }

    func expr() -> FNode? { cmp() }

    private func cmp() -> FNode? {
        guard var l = concat() else { return nil }
        while true {
            skipWS()
            var op: String?
            for o in ["<=", ">=", "<>", "=", "<", ">"] where lookahead(o) { op = o; break }
            guard let o = op else { break }
            _ = match(o)
            guard let r = concat() else { return nil }
            l = .bin(o, l, r)
        }
        return l
    }

    private func concat() -> FNode? {
        guard var l = add() else { return nil }
        while match("&") {
            guard let r = add() else { return nil }
            l = .bin("&", l, r)
        }
        return l
    }

    private func add() -> FNode? {
        guard var l = mul() else { return nil }
        while true {
            skipWS()
            if match("+") { guard let r = mul() else { return nil }; l = .bin("+", l, r) }
            else if match("-") { guard let r = mul() else { return nil }; l = .bin("-", l, r) }
            else { break }
        }
        return l
    }

    private func mul() -> FNode? {
        guard var l = pow() else { return nil }
        while true {
            skipWS()
            if match("*") { guard let r = pow() else { return nil }; l = .bin("*", l, r) }
            else if match("/") { guard let r = pow() else { return nil }; l = .bin("/", l, r) }
            else { break }
        }
        return l
    }

    private func pow() -> FNode? {
        guard var l = unary() else { return nil }
        while match("^") {
            guard let r = unary() else { return nil }
            l = .bin("^", l, r)
        }
        return l
    }

    private func unary() -> FNode? {
        skipWS()
        if match("-") { guard let e = unary() else { return nil }; return .unary("-", e) }
        if match("+") { return unary() }
        return postfix()
    }

    private func postfix() -> FNode? {
        guard var e = primary() else { return nil }
        while true {
            skipWS()
            if peek() == "%" { i += 1; e = .unary("%", e) } else { break }
        }
        return e
    }

    private func isIdentChar(_ c: Character) -> Bool { c.isLetter || c.isNumber || c == "_" || c == "." || c == "$" }

    private func primary() -> FNode? {
        skipWS()
        guard let c = peek() else { return nil }
        if c == "(" {
            i += 1
            guard let e = expr() else { return nil }
            guard match(")") else { return nil }
            return e
        }
        if c == "\"" {
            i += 1
            var out = ""
            while i < s.count {
                if s[i] == "\"" {
                    if i + 1 < s.count && s[i + 1] == "\"" { out.append("\""); i += 2; continue }
                    i += 1
                    return .str(out)
                }
                out.append(s[i]); i += 1
            }
            return nil
        }
        if c == "#" {
            var t = ""
            while i < s.count && (s[i] == "#" || s[i].isLetter || s[i] == "/" || s[i] == "!" || s[i] == "?" || s[i].isNumber) { t.append(s[i]); i += 1 }
            return .err(t.uppercased())
        }
        if c.isNumber || (c == "." && i + 1 < s.count && s[i + 1].isNumber) {
            var t = ""
            while i < s.count && (s[i].isNumber || s[i] == ".") { t.append(s[i]); i += 1 }
            if i < s.count && (s[i] == "e" || s[i] == "E") {
                var j = i + 1
                var exp = "e"
                if j < s.count && (s[j] == "+" || s[j] == "-") { exp.append(s[j]); j += 1 }
                if j < s.count && s[j].isNumber {
                    while j < s.count && s[j].isNumber { exp.append(s[j]); j += 1 }
                    t += exp
                    i = j
                }
            }
            // Số bắt đầu bằng chữ số có thể là hàng (vd "1:3") — không hỗ trợ; coi là số.
            guard let d = Double(t) else { return nil }
            return .num(d)
        }
        if c == "'" {
            // 'Tên trang'!A1
            i += 1
            var name = ""
            while i < s.count && s[i] != "'" { name.append(s[i]); i += 1 }
            guard i < s.count else { return nil }
            i += 1
            guard i < s.count, s[i] == "!" else { return nil }
            i += 1
            return refOrRange(sheet: name)
        }
        if c.isLetter || c == "_" || c == "$" {
            let save = i
            var id = ""
            while i < s.count && isIdentChar(s[i]) { id.append(s[i]); i += 1 }
            if peek() == "(" {
                i += 1
                var args: [FNode] = []
                skipWS()
                if peek() == ")" { i += 1; return .call(id.uppercased(), args) }
                while true {
                    skipWS()
                    if peek() == "," || peek() == ")" || peek() == ";" { args.append(.str("")); if peek() == ")" { i += 1; break }; i += 1; continue }
                    guard let a = expr() else { return nil }
                    args.append(a)
                    skipWS()
                    if peek() == "," || peek() == ";" { i += 1; continue }
                    if peek() == ")" { i += 1; break }
                    return nil
                }
                return .call(id.uppercased(), args)
            }
            if peek() == "!" {
                i += 1
                return refOrRange(sheet: id)
            }
            let up = id.uppercased()
            if up == "TRUE" { return .bool(true) }
            if up == "FALSE" { return .bool(false) }
            i = save
            return refOrRange(sheet: nil)
        }
        return nil
    }

    /// Đọc tham chiếu ô / vùng bắt đầu tại vị trí hiện tại.
    private func refOrRange(sheet: String?) -> FNode? {
        skipWS()
        var a = ""
        while i < s.count && isIdentChar(s[i]) { a.append(s[i]); i += 1 }
        if a.isEmpty { return nil }
        // cột nguyên: A:A
        let letters = a.replacingOccurrences(of: "$", with: "")
        if peek() == ":" , letters.allSatisfy({ $0.isLetter }), let c0 = SheetRef.colIndex(letters) {
            let save = i
            i += 1
            var b = ""
            while i < s.count && isIdentChar(s[i]) { b.append(s[i]); i += 1 }
            let lb = b.replacingOccurrences(of: "$", with: "")
            if lb.allSatisfy({ $0.isLetter }), let c1 = SheetRef.colIndex(lb) {
                return .range(sheet, CellRef(r: 0, c: min(c0, c1)), CellRef(r: -1, c: max(c0, c1)))
            }
            i = save
        }
        guard let ref = SheetRef.parse(a) else {
            return .err("#NAME?")
        }
        if peek() == ":" {
            i += 1
            var b = ""
            while i < s.count && isIdentChar(s[i]) { b.append(s[i]); i += 1 }
            guard let ref2 = SheetRef.parse(b) else { return .err("#REF!") }
            return .range(sheet, ref, ref2)
        }
        return .ref(sheet, ref)
    }
}

// MARK: - Bộ tính

struct CalcCtx { var sheet: Int; var r: Int; var c: Int }

final class SheetCalc {
    let book: Workbook
    private var cache: [String: Val] = [:]
    private var visiting = Set<String>()
    private var astCache: [String: FNode] = [:]
    private let epochOffsetDays = 25569.0

    init(book: Workbook) { self.book = book }

    // MARK: Giá trị ô

    func value(_ s: Int, _ r: Int, _ c: Int) -> Val {
        guard s >= 0 && s < book.sheets.count else { return .err("#REF!") }
        let raw = book.sheets[s].raw(r, c)
        if raw.isEmpty { return .empty }
        if !(raw.hasPrefix("=") && raw.count > 1) { return SheetCalc.literal(raw) }
        let key = "\(s):\(r):\(c)"
        if let v = cache[key] { return v }
        if visiting.contains(key) { return .err("#CYCLE!") }
        visiting.insert(key)
        let node: FNode
        if let n = astCache[raw] { node = n } else { node = FormulaParser.parse(raw); astCache[raw] = node }
        var v = eval(node, CalcCtx(sheet: s, r: r, c: c))
        if case .arr(let a) = v { v = a.first?.first ?? .empty }
        visiting.remove(key)
        cache[key] = v
        return v
    }

    /// Hiểu chữ người dùng gõ (không phải công thức): số, %, TRUE/FALSE, ngày dd/mm/yyyy, 'chữ.
    static func literal(_ raw: String) -> Val {
        if raw.hasPrefix("'") { return .str(String(raw.dropFirst())) }
        let t = raw.trimmingCharacters(in: .whitespaces)
        if let d = parseNumber(t) { return .num(d) }
        let up = t.uppercased()
        if up == "TRUE" { return .bool(true) }
        if up == "FALSE" { return .bool(false) }
        if t.hasSuffix("%"), let d = parseNumber(String(t.dropLast())) { return .num(d / 100) }
        if let d = parseDate(t) { return .num(d) }
        if t.hasPrefix("#") && t.hasSuffix("!") { return .err(t) }
        return .str(raw)
    }

    static func parseNumber(_ t: String) -> Double? {
        if t.isEmpty { return nil }
        var hasDigit = false
        for ch in t.unicodeScalars {
            if ch.value >= 48 && ch.value <= 57 { hasDigit = true; continue }
            if "+-.eE".unicodeScalars.contains(ch) { continue }
            return nil
        }
        if !hasDigit { return nil }
        return Double(t)
    }

    /// "31/12/2026", "2026-12-31" → số thứ tự ngày (như Excel).
    static func parseDate(_ t: String) -> Double? {
        let sep: Character = t.contains("/") ? "/" : (t.contains("-") ? "-" : " ")
        if sep == " " { return nil }
        let parts = t.split(separator: sep).map(String.init)
        guard parts.count == 3, let a = Int(parts[0]), let b = Int(parts[1]), let c = Int(parts[2]) else { return nil }
        var y = 0, m = 0, d = 0
        if parts[0].count == 4 { y = a; m = b; d = c } else if parts[2].count == 4 { d = a; m = b; y = c } else { return nil }
        guard m >= 1 && m <= 12 && d >= 1 && d <= 31 else { return nil }
        return SheetCalc.serial(y, m, d)
    }

    // MARK: Ngày tháng

    private static var utcCal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }()

    static func serial(_ y: Int, _ m: Int, _ d: Int) -> Double? {
        var comp = DateComponents()
        comp.year = y; comp.month = 1; comp.day = 1
        guard let base = utcCal.date(from: comp) else { return nil }
        guard let withMonth = utcCal.date(byAdding: .month, value: m - 1, to: base) else { return nil }
        guard let final = utcCal.date(byAdding: .day, value: d - 1, to: withMonth) else { return nil }
        return (final.timeIntervalSince1970 / 86400.0).rounded(.down) + 25569.0
    }

    static func date(fromSerial s: Double) -> Date { Date(timeIntervalSince1970: (s - 25569.0) * 86400.0) }

    static func comps(_ s: Double) -> DateComponents {
        utcCal.dateComponents([.year, .month, .day, .hour, .minute, .second, .weekday], from: date(fromSerial: s))
    }

    static func nowSerial() -> Double {
        let off = Double(TimeZone.current.secondsFromGMT())
        return (Date().timeIntervalSince1970 + off) / 86400.0 + 25569.0
    }

    // MARK: Hiển thị

    private var displayCache: [String: String] = [:]

    func display(_ s: Int, _ r: Int, _ c: Int) -> String {
        let dkey = "\(s):\(r):\(c)"
        if let t = displayCache[dkey] { return t }
        let t = displayUncached(s, r, c)
        displayCache[dkey] = t
        return t
    }

    private func displayUncached(_ s: Int, _ r: Int, _ c: Int) -> String {
        let sh = book.sheets[s]
        let raw = sh.raw(r, c)
        if raw.isEmpty { return "" }
        let fmt = sh.format(r, c)
        let v = value(s, r, c)
        return SheetFormat.text(v, fmt: fmt, raw: raw)
    }

    // MARK: Tính biểu thức

    private func scalar(_ v: Val) -> Val {
        if case .arr(let a) = v { return a.first?.first ?? .empty }
        return v
    }

    private func sheetIndex(_ name: String?, _ ctx: CalcCtx) -> Int? {
        guard let n = name else { return ctx.sheet }
        return book.sheetIndex(named: n)
    }

    func rangeValues(_ sheet: Int, _ a: CellRef, _ b: CellRef) -> [[Val]] {
        var r1 = max(a.r, b.r)
        let r0 = max(0, min(a.r, b.r))
        if a.r < 0 || b.r < 0 || r1 < 0 {
            r1 = book.sheets[sheet].usedRange?.r1 ?? 0
        }
        let c0 = min(a.c, b.c), c1 = max(a.c, b.c)
        if r1 < r0 || c1 < c0 { return [] }
        if (r1 - r0 + 1) * (c1 - c0 + 1) > 400_000 { return [[.err("#REF!")]] }
        var out: [[Val]] = []
        out.reserveCapacity(r1 - r0 + 1)
        for r in r0...r1 {
            var row: [Val] = []
            row.reserveCapacity(c1 - c0 + 1)
            for c in c0...c1 { row.append(value(sheet, r, c)) }
            out.append(row)
        }
        return out
    }

    func eval(_ n: FNode, _ ctx: CalcCtx) -> Val {
        switch n {
        case .num(let d): return .num(d)
        case .str(let s): return .str(s)
        case .bool(let b): return .bool(b)
        case .err(let e): return .err(e)
        case .ref(let sh, let ref):
            guard let si = sheetIndex(sh, ctx) else { return .err("#REF!") }
            return value(si, ref.r, ref.c)
        case .range(let sh, let a, let b):
            guard let si = sheetIndex(sh, ctx) else { return .err("#REF!") }
            return .arr(rangeValues(si, a, b))
        case .unary(let op, let e):
            let v = scalar(eval(e, ctx))
            if v.isErr { return v }
            guard let d = toNum(v) else { return .err("#VALUE!") }
            return .num(op == "-" ? -d : d / 100)
        case .bin(let op, let l, let r):
            return binary(op, scalar(eval(l, ctx)), scalar(eval(r, ctx)))
        case .call(let name, let args):
            return call(name, args, ctx)
        }
    }

    // MARK: Ép kiểu

    func toNum(_ v: Val) -> Double? {
        switch v {
        case .num(let d): return d
        case .bool(let b): return b ? 1 : 0
        case .empty: return 0
        case .str(let s):
            let t = s.trimmingCharacters(in: .whitespaces)
            if let d = SheetCalc.parseNumber(t) { return d }
            if t.hasSuffix("%"), let d = SheetCalc.parseNumber(String(t.dropLast())) { return d / 100 }
            if let d = SheetCalc.parseDate(t) { return d }
            return nil
        default: return nil
        }
    }

    func toText(_ v: Val) -> String {
        switch v {
        case .num(let d): return SheetFormat.general(d)
        case .str(let s): return s
        case .bool(let b): return b ? "TRUE" : "FALSE"
        case .err(let e): return e
        case .empty: return ""
        case .arr(let a): return a.first?.first.map { toText($0) } ?? ""
        }
    }

    func toBool(_ v: Val) -> Bool? {
        switch v {
        case .bool(let b): return b
        case .num(let d): return d != 0
        case .empty: return false
        case .str(let s):
            let u = s.uppercased()
            if u == "TRUE" { return true }
            if u == "FALSE" { return false }
            return nil
        default: return nil
        }
    }

    private func binary(_ op: String, _ a: Val, _ b: Val) -> Val {
        if a.isErr { return a }
        if b.isErr { return b }
        switch op {
        case "+", "-", "*", "/", "^":
            guard let x = toNum(a), let y = toNum(b) else { return .err("#VALUE!") }
            switch op {
            case "+": return .num(x + y)
            case "-": return .num(x - y)
            case "*": return .num(x * y)
            case "/": return y == 0 ? .err("#DIV/0!") : .num(x / y)
            default:
                let p = Foundation.pow(x, y)
                return p.isNaN || p.isInfinite ? .err("#NUM!") : .num(p)
            }
        case "&":
            return .str(toText(a) + toText(b))
        default:
            let c = compare(a, b)
            switch op {
            case "=": return .bool(c == 0)
            case "<>": return .bool(c != 0)
            case "<": return .bool(c < 0)
            case ">": return .bool(c > 0)
            case "<=": return .bool(c <= 0)
            default: return .bool(c >= 0)
            }
        }
    }

    private func rank(_ v: Val) -> Int {
        switch v {
        case .empty, .num: return 0
        case .str: return 1
        case .bool: return 2
        default: return 3
        }
    }

    /// -1, 0, 1 theo thứ tự của Excel: số < chữ < logic.
    func compare(_ a: Val, _ b: Val) -> Int {
        let ra = rank(a), rb = rank(b)
        if ra != rb {
            if a.isEmptyVal, case .str(let s) = b { return s.isEmpty ? 0 : -1 }
            if b.isEmptyVal, case .str(let s) = a { return s.isEmpty ? 0 : 1 }
            return ra < rb ? -1 : 1
        }
        switch (a, b) {
        case (.str(let x), .str(let y)):
            let r = x.compare(y, options: [.caseInsensitive, .diacriticInsensitive])
            return r == .orderedSame ? 0 : (r == .orderedAscending ? -1 : 1)
        case (.bool(let x), .bool(let y)): return x == y ? 0 : (!x ? -1 : 1)
        default:
            let x = toNum(a) ?? 0, y = toNum(b) ?? 0
            return x == y ? 0 : (x < y ? -1 : 1)
        }
    }

    // MARK: Gom đối số

    /// Duỗi các vùng thành danh sách phẳng.
    private func flat(_ vals: [Val]) -> [Val] {
        var out: [Val] = []
        for v in vals {
            if case .arr(let a) = v { for row in a { out += row } } else { out.append(v) }
        }
        return out
    }

    /// Các số trong đối số: trong vùng chỉ lấy số; đối số trực tiếp thì ép kiểu.
    private func numbers(_ vals: [Val]) -> (nums: [Double], err: Val?) {
        var out: [Double] = []
        for v in vals {
            switch v {
            case .arr(let a):
                for row in a {
                    for x in row {
                        if case .err = x { return ([], x) }
                        if case .num(let d) = x { out.append(d) }
                    }
                }
            case .err: return ([], v)
            case .empty: break
            case .str(let s):
                if s.isEmpty { break }
                guard let d = toNum(v) else { return ([], .err("#VALUE!")) }
                out.append(d)
            default:
                if let d = toNum(v) { out.append(d) }
            }
        }
        return (out, nil)
    }

    private func matrix(_ v: Val) -> [[Val]] {
        if case .arr(let a) = v { return a }
        return [[v]]
    }

    // MARK: Tiêu chí (COUNTIF/SUMIF...)

    private func criterion(_ c: Val) -> (Val) -> Bool {
        var op = "="
        var operand: Val = c
        if case .str(let s) = c {
            for o in [">=", "<=", "<>", ">", "<", "="] where s.hasPrefix(o) {
                op = o
                let rest = String(s.dropFirst(o.count))
                operand = SheetCalc.literal(rest)
                if case .str(let t) = operand, t.isEmpty, !rest.isEmpty { operand = .str(rest) }
                break
            }
        }
        let wild: String? = {
            if case .str(let t) = operand, op == "=" || op == "<>", t.contains("*") || t.contains("?") { return t }
            return nil
        }()
        return { [self] v in
            if let w = wild {
                let text = toText(v)
                var pattern = NSRegularExpression.escapedPattern(for: w)
                pattern = pattern.replacingOccurrences(of: "\\*", with: ".*").replacingOccurrences(of: "\\?", with: ".")
                let m = text.range(of: "^" + pattern + "$", options: [.regularExpression, .caseInsensitive]) != nil
                return op == "=" ? m : !m
            }
            if case .empty = v, case .num = operand { return op == "<>" }
            var same = false
            switch (v, operand) {
            case (.num, .num), (.str, .str), (.bool, .bool), (.empty, .str): same = true
            default: same = false
            }
            if !same { return op == "<>" }
            let cmp = compare(v, operand)
            switch op {
            case "=": return cmp == 0
            case "<>": return cmp != 0
            case ">": return cmp > 0
            case "<": return cmp < 0
            case ">=": return cmp >= 0
            default: return cmp <= 0
            }
        }
    }

    // MARK: Hàm

    private func arg(_ args: [FNode], _ i: Int, _ ctx: CalcCtx) -> Val {
        i < args.count ? eval(args[i], ctx) : .empty
    }

    private func call(_ name: String, _ args: [FNode], _ ctx: CalcCtx) -> Val {
        // Hàm có đánh giá lười
        switch name {
        case "IF":
            let c = scalar(arg(args, 0, ctx))
            if c.isErr { return c }
            guard let b = toBool(c) else { return .err("#VALUE!") }
            if b { return args.count > 1 ? eval(args[1], ctx) : .bool(true) }
            return args.count > 2 ? eval(args[2], ctx) : .bool(false)
        case "IFERROR":
            let v = scalar(arg(args, 0, ctx))
            if v.isErr { return arg(args, 1, ctx) }
            return v
        case "IFNA":
            let v = scalar(arg(args, 0, ctx))
            if case .err(let e) = v, e == "#N/A" { return arg(args, 1, ctx) }
            return v
        case "IFS":
            var k = 0
            while k + 1 < args.count {
                let c = scalar(eval(args[k], ctx))
                if c.isErr { return c }
                if toBool(c) == true { return eval(args[k + 1], ctx) }
                k += 2
            }
            return .err("#N/A")
        case "SWITCH":
            let v = scalar(arg(args, 0, ctx))
            var k = 1
            while k + 1 < args.count {
                if compare(v, scalar(eval(args[k], ctx))) == 0 { return eval(args[k + 1], ctx) }
                k += 2
            }
            if k < args.count { return eval(args[k], ctx) }
            return .err("#N/A")
        case "CHOOSE":
            let i = scalar(arg(args, 0, ctx))
            if i.isErr { return i }
            guard let d = toNum(i), Int(d) >= 1, Int(d) < args.count else { return .err("#VALUE!") }
            return eval(args[Int(d)], ctx)
        case "ROW":
            if args.isEmpty { return .num(Double(ctx.r + 1)) }
            if case .ref(_, let r) = args[0] { return .num(Double(r.r + 1)) }
            if case .range(_, let a, _) = args[0] { return .num(Double(a.r + 1)) }
            return .err("#VALUE!")
        case "COLUMN":
            if args.isEmpty { return .num(Double(ctx.c + 1)) }
            if case .ref(_, let r) = args[0] { return .num(Double(r.c + 1)) }
            if case .range(_, let a, _) = args[0] { return .num(Double(a.c + 1)) }
            return .err("#VALUE!")
        case "TODAY": return .num(SheetCalc.nowSerial().rounded(.down))
        case "NOW": return .num(SheetCalc.nowSerial())
        case "RAND": return .num(Double.random(in: 0..<1))
        case "PI": return .num(Double.pi)
        default: break
        }
        let v = args.map { eval($0, ctx) }
        return callEager(name, v, ctx)
    }

    private func callEager(_ name: String, _ a: [Val], _ ctx: CalcCtx) -> Val {
        func s(_ i: Int) -> Val { i < a.count ? scalar(a[i]) : .empty }
        func num(_ i: Int) -> Double? { toNum(s(i)) }
        func text(_ i: Int) -> String { toText(s(i)) }
        func bad() -> Val { .err("#VALUE!") }
        // lỗi ở đối số vô hướng
        let scalarNames: Set<String> = ["ABS", "ROUND", "ROUNDUP", "ROUNDDOWN", "INT", "MOD", "POWER", "SQRT", "EXP", "LN", "LOG", "LOG10", "SIN", "COS", "TAN", "ASIN", "ACOS", "ATAN", "ATAN2", "SIGN", "TRUNC", "FLOOR", "CEILING", "LEFT", "RIGHT", "MID", "LEN", "UPPER", "LOWER", "PROPER", "TRIM", "SUBSTITUTE", "REPLACE", "FIND", "SEARCH", "VALUE", "REPT", "DATE", "YEAR", "MONTH", "DAY", "WEEKDAY", "EDATE", "EOMONTH"]
        if scalarNames.contains(name) {
            for x in a { if case .err = scalar(x) { return scalar(x) } }
        }

        switch name {
        // ---- Toán học
        case "SUM", "AVERAGE", "MIN", "MAX", "PRODUCT", "MEDIAN", "STDEV", "STDEVP", "STDEV.S", "STDEV.P", "VAR", "VARP", "VAR.S", "VAR.P", "COUNT", "GEOMEAN", "SUMSQ", "AVEDEV", "MODE", "MODE.SNGL", "RANGE":
            let (ns, err) = numbers(a)
            if let e = err { return e }
            return aggregate(name, ns)
        case "COUNTA":
            var n = 0
            for v in flat(a) { if !v.isEmptyVal { if case .str(let t) = v, t.isEmpty { continue }; n += 1 } }
            return .num(Double(n))
        case "COUNTBLANK":
            var n = 0
            for v in flat(a) { if v.isEmptyVal { n += 1 } else if case .str(let t) = v, t.isEmpty { n += 1 } }
            return .num(Double(n))
        case "COUNTUNIQUE":
            var seen = Set<String>()
            for v in flat(a) where !v.isEmptyVal { seen.insert(toText(v).lowercased()) }
            return .num(Double(seen.count))
        case "ABS": guard let x = num(0) else { return bad() }; return .num(abs(x))
        case "SIGN": guard let x = num(0) else { return bad() }; return .num(x > 0 ? 1 : (x < 0 ? -1 : 0))
        case "SQRT": guard let x = num(0) else { return bad() }; return x < 0 ? .err("#NUM!") : .num(x.squareRoot())
        case "EXP": guard let x = num(0) else { return bad() }; return .num(Foundation.exp(x))
        case "LN": guard let x = num(0) else { return bad() }; return x <= 0 ? .err("#NUM!") : .num(Foundation.log(x))
        case "LOG10": guard let x = num(0) else { return bad() }; return x <= 0 ? .err("#NUM!") : .num(Foundation.log10(x))
        case "LOG":
            guard let x = num(0) else { return bad() }
            let b = a.count > 1 ? (num(1) ?? 10) : 10
            return x <= 0 || b <= 0 || b == 1 ? .err("#NUM!") : .num(Foundation.log(x) / Foundation.log(b))
        case "SIN": guard let x = num(0) else { return bad() }; return .num(Foundation.sin(x))
        case "COS": guard let x = num(0) else { return bad() }; return .num(Foundation.cos(x))
        case "TAN": guard let x = num(0) else { return bad() }; return .num(Foundation.tan(x))
        case "ASIN": guard let x = num(0) else { return bad() }; return abs(x) > 1 ? .err("#NUM!") : .num(Foundation.asin(x))
        case "ACOS": guard let x = num(0) else { return bad() }; return abs(x) > 1 ? .err("#NUM!") : .num(Foundation.acos(x))
        case "ATAN": guard let x = num(0) else { return bad() }; return .num(Foundation.atan(x))
        case "ATAN2": guard let x = num(0), let y = num(1) else { return bad() }; return .num(Foundation.atan2(y, x))
        case "DEGREES": guard let x = num(0) else { return bad() }; return .num(x * 180 / Double.pi)
        case "RADIANS": guard let x = num(0) else { return bad() }; return .num(x * Double.pi / 180)
        case "INT": guard let x = num(0) else { return bad() }; return .num(x.rounded(.down))
        case "TRUNC":
            guard let x = num(0) else { return bad() }
            let d = Int(num(1) ?? 0)
            let m = Foundation.pow(10.0, Double(d))
            return .num((x * m).rounded(.towardZero) / m)
        case "ROUND", "ROUNDUP", "ROUNDDOWN":
            guard let x = num(0) else { return bad() }
            let d = Int(num(1) ?? 0)
            let m = Foundation.pow(10.0, Double(d))
            let y = x * m
            let r: Double
            if name == "ROUND" { r = y.rounded(.toNearestOrAwayFromZero) }
            else if name == "ROUNDUP" { r = y < 0 ? y.rounded(.down) : y.rounded(.up) }
            else { r = y.rounded(.towardZero) }
            return .num(r / m)
        case "FLOOR": guard let x = num(0), let sgn = num(1), sgn != 0 else { return a.count > 1 ? .err("#DIV/0!") : bad() }; return .num((x / sgn).rounded(.down) * sgn)
        case "CEILING": guard let x = num(0), let sgn = num(1), sgn != 0 else { return a.count > 1 ? .err("#DIV/0!") : bad() }; return .num((x / sgn).rounded(.up) * sgn)
        case "MOD":
            guard let x = num(0), let y = num(1) else { return bad() }
            if y == 0 { return .err("#DIV/0!") }
            return .num(x - y * (x / y).rounded(.down))
        case "POWER", "POW":
            guard let x = num(0), let y = num(1) else { return bad() }
            let p = Foundation.pow(x, y)
            return p.isNaN || p.isInfinite ? .err("#NUM!") : .num(p)
        case "QUOTIENT":
            guard let x = num(0), let y = num(1) else { return bad() }
            return y == 0 ? .err("#DIV/0!") : .num((x / y).rounded(.towardZero))
        case "FACT":
            guard let x = num(0), x >= 0, x <= 170 else { return .err("#NUM!") }
            var f = 1.0
            if x >= 2 { for k in 2...Int(x) { f *= Double(k) } }
            return .num(f)
        case "GCD", "LCM":
            let (ns, err) = numbers(a)
            if let e = err { return e }
            func gcd(_ p: Int, _ q: Int) -> Int { q == 0 ? abs(p) : gcd(q, p % q) }
            var acc = Int(ns.first ?? 0)
            for n in ns.dropFirst() {
                let k = Int(n)
                acc = name == "GCD" ? gcd(acc, k) : (acc == 0 || k == 0 ? 0 : abs(acc * k) / gcd(acc, k))
            }
            return .num(Double(acc))
        case "RANDBETWEEN":
            guard let lo = num(0), let hi = num(1), hi >= lo else { return bad() }
            return .num(Double(Int.random(in: Int(lo)...Int(hi))))
        case "ISEVEN": guard let x = num(0) else { return bad() }; return .bool(Int(x) % 2 == 0)
        case "ISODD": guard let x = num(0) else { return bad() }; return .bool(Int(x) % 2 != 0)
        case "SUMPRODUCT":
            let ms = a.map { matrix($0) }
            guard let first = ms.first else { return bad() }
            var total = 0.0
            for r in 0..<first.count {
                for c in 0..<(first.first?.count ?? 0) {
                    var p = 1.0
                    for m in ms {
                        guard r < m.count, c < m[r].count else { return .err("#VALUE!") }
                        if case .num(let d) = m[r][c] { p *= d } else if case .err = m[r][c] { return m[r][c] } else { p = 0 }
                    }
                    total += p
                }
            }
            return .num(total)
        case "LARGE", "SMALL":
            let (ns, err) = numbers([a.first ?? .empty])
            if let e = err { return e }
            guard let k = num(1), Int(k) >= 1, Int(k) <= ns.count else { return .err("#NUM!") }
            let sorted = ns.sorted()
            return .num(name == "LARGE" ? sorted[sorted.count - Int(k)] : sorted[Int(k) - 1])
        case "RANK":
            guard let x = num(0) else { return bad() }
            let (ns, err) = numbers([a.count > 1 ? a[1] : .empty])
            if let e = err { return e }
            let asc = (num(2) ?? 0) != 0
            let better = ns.filter { asc ? $0 < x : $0 > x }.count
            return ns.contains(x) ? .num(Double(better + 1)) : .err("#N/A")
        case "PERCENTILE", "QUARTILE", "PERCENTILE.INC", "QUARTILE.INC":
            let (ns, err) = numbers([a.first ?? .empty])
            if let e = err { return e }
            guard !ns.isEmpty, var p = num(1) else { return .err("#NUM!") }
            if name.hasPrefix("QUARTILE") { p /= 4 }
            guard p >= 0 && p <= 1 else { return .err("#NUM!") }
            let sorted = ns.sorted()
            let pos = p * Double(sorted.count - 1)
            let lo = Int(pos.rounded(.down)), hi = Int(pos.rounded(.up))
            return .num(sorted[lo] + (sorted[hi] - sorted[lo]) * (pos - Double(lo)))
        case "CORREL", "SLOPE", "INTERCEPT", "RSQ", "FORECAST":
            return regression(name, a)
        case "COUNTIF":
            let rows = flat([a.first ?? .empty])
            let f = criterion(s(1))
            return .num(Double(rows.filter { f($0) }.count))
        case "SUMIF", "AVERAGEIF":
            let rng = flat([a.first ?? .empty])
            let f = criterion(s(1))
            let sumRng = a.count > 2 ? flat([a[2]]) : rng
            var total = 0.0, n = 0
            for (k, v) in rng.enumerated() where f(v) && k < sumRng.count {
                if case .num(let d) = sumRng[k] { total += d; n += 1 }
            }
            if name == "AVERAGEIF" { return n == 0 ? .err("#DIV/0!") : .num(total / Double(n)) }
            return .num(total)
        case "COUNTIFS", "SUMIFS", "AVERAGEIFS", "MAXIFS", "MINIFS":
            let isCount = name == "COUNTIFS"
            let start = isCount ? 0 : 1
            let target = isCount ? [] : flat([a.first ?? .empty])
            var masks: [Bool] = []
            var k = start
            var first = true
            while k + 1 < a.count {
                let rng = flat([a[k]])
                let f = criterion(scalar(a[k + 1]))
                if first { masks = rng.map { f($0) }; first = false }
                else { for j in 0..<min(masks.count, rng.count) { masks[j] = masks[j] && f(rng[j]) } }
                k += 2
            }
            if isCount { return .num(Double(masks.filter { $0 }.count)) }
            var vals: [Double] = []
            for (j, m) in masks.enumerated() where m && j < target.count {
                if case .num(let d) = target[j] { vals.append(d) }
            }
            switch name {
            case "SUMIFS": return .num(vals.reduce(0, +))
            case "AVERAGEIFS": return vals.isEmpty ? .err("#DIV/0!") : .num(vals.reduce(0, +) / Double(vals.count))
            case "MAXIFS": return .num(vals.max() ?? 0)
            default: return .num(vals.min() ?? 0)
            }

        // ---- Logic
        case "AND", "OR", "XOR":
            var bools: [Bool] = []
            for v in flat(a) {
                if case .err = v { return v }
                if v.isEmptyVal { continue }
                if case .str = v { continue }
                if let b = toBool(v) { bools.append(b) }
            }
            if bools.isEmpty { return bad() }
            if name == "AND" { return .bool(!bools.contains(false)) }
            if name == "OR" { return .bool(bools.contains(true)) }
            return .bool(bools.filter { $0 }.count % 2 == 1)
        case "NOT":
            guard let b = toBool(s(0)) else { return bad() }
            return .bool(!b)
        case "TRUE": return .bool(true)
        case "FALSE": return .bool(false)
        case "ISNUMBER": if case .num = s(0) { return .bool(true) }; return .bool(false)
        case "ISTEXT": if case .str = s(0) { return .bool(true) }; return .bool(false)
        case "ISBLANK": return .bool(s(0).isEmptyVal)
        case "ISERROR": return .bool(s(0).isErr)
        case "ISERR": if case .err(let e) = s(0) { return .bool(e != "#N/A") }; return .bool(false)
        case "ISNA": if case .err(let e) = s(0), e == "#N/A" { return .bool(true) }; return .bool(false)
        case "ISLOGICAL": if case .bool = s(0) { return .bool(true) }; return .bool(false)
        case "N": return .num(toNum(s(0)) ?? 0)
        case "NA": return .err("#N/A")

        // ---- Văn bản
        case "CONCAT", "CONCATENATE":
            return .str(flat(a).map { toText($0) }.joined())
        case "TEXTJOIN":
            let sep = text(0)
            let skip = toBool(s(1)) ?? true
            var parts: [String] = []
            for v in flat(Array(a.dropFirst(2))) {
                let t = toText(v)
                if skip && t.isEmpty { continue }
                parts.append(t)
            }
            return .str(parts.joined(separator: sep))
        case "LEFT":
            let n = Int(num(1) ?? 1)
            return n < 0 ? bad() : .str(String(text(0).prefix(n)))
        case "RIGHT":
            let n = Int(num(1) ?? 1)
            return n < 0 ? bad() : .str(String(text(0).suffix(n)))
        case "MID":
            guard let st = num(1), let n = num(2), st >= 1, n >= 0 else { return bad() }
            let chars = Array(text(0))
            let from = Int(st) - 1
            if from >= chars.count { return .str("") }
            return .str(String(chars[from..<min(chars.count, from + Int(n))]))
        case "LEN": return .num(Double(text(0).count))
        case "UPPER": return .str(text(0).uppercased())
        case "LOWER": return .str(text(0).lowercased())
        case "PROPER": return .str(text(0).capitalized)
        case "TRIM":
            let parts = text(0).split(separator: " ", omittingEmptySubsequences: true)
            return .str(parts.joined(separator: " "))
        case "CLEAN": return .str(text(0).filter { !$0.isNewline && $0.asciiValue != 9 })
        case "SUBSTITUTE":
            let src = text(0), old = text(1), new = text(2)
            if old.isEmpty { return .str(src) }
            if a.count > 3, let k = num(3) {
                var count = 0
                var out = ""
                var rest = Substring(src)
                while let r = rest.range(of: old) {
                    count += 1
                    out += String(rest[rest.startIndex..<r.lowerBound])
                    out += count == Int(k) ? new : old
                    rest = rest[r.upperBound...]
                }
                return .str(out + String(rest))
            }
            return .str(src.replacingOccurrences(of: old, with: new))
        case "REPLACE":
            guard let st = num(1), let n = num(2), st >= 1, n >= 0 else { return bad() }
            var chars = Array(text(0))
            let from = min(Int(st) - 1, chars.count)
            let to = min(chars.count, from + Int(n))
            chars.replaceSubrange(from..<to, with: Array(text(3)))
            return .str(String(chars))
        case "FIND", "SEARCH":
            let needle = text(0), hay = text(1)
            let start = Int(num(2) ?? 1) - 1
            guard start >= 0, start <= hay.count else { return bad() }
            let sub = String(hay.dropFirst(start))
            let opts: String.CompareOptions = name == "SEARCH" ? [.caseInsensitive] : []
            guard let r = sub.range(of: needle, options: opts) else { return bad() }
            return .num(Double(sub.distance(from: sub.startIndex, to: r.lowerBound) + start + 1))
        case "VALUE":
            guard let d = toNum(s(0)) else { return bad() }
            return .num(d)
        case "REPT":
            guard let n = num(1), n >= 0, n < 10000 else { return bad() }
            return .str(String(repeating: text(0), count: Int(n)))
        case "CHAR":
            guard let n = num(0), n >= 1, n < 1114112, let u = UnicodeScalar(UInt32(n)) else { return bad() }
            return .str(String(Character(u)))
        case "CODE", "UNICODE":
            guard let u = text(0).unicodeScalars.first else { return bad() }
            return .num(Double(u.value))
        case "EXACT": return .bool(text(0) == text(1))
        case "TEXT":
            guard let d = num(0) else { return .str(text(0)) }
            return .str(SheetFormat.excelText(d, text(1)))
        case "T": if case .str = s(0) { return s(0) }; return .str("")
        case "SPLIT_PART":
            let parts = text(0).components(separatedBy: text(1))
            guard let k = num(2), Int(k) >= 1, Int(k) <= parts.count else { return .str("") }
            return .str(parts[Int(k) - 1])

        // ---- Ngày giờ
        case "DATE":
            guard let y = num(0), let m = num(1), let d = num(2) else { return bad() }
            guard let v = SheetCalc.serial(Int(y), Int(m), Int(d)) else { return .err("#NUM!") }
            return .num(v)
        case "TIME":
            guard let h = num(0), let m = num(1), let sec = num(2) else { return bad() }
            return .num((h * 3600 + m * 60 + sec) / 86400)
        case "YEAR", "MONTH", "DAY", "WEEKDAY", "HOUR", "MINUTE", "SECOND":
            guard let d = num(0) else { return bad() }
            let c = SheetCalc.comps(d)
            switch name {
            case "YEAR": return .num(Double(c.year ?? 0))
            case "MONTH": return .num(Double(c.month ?? 0))
            case "DAY": return .num(Double(c.day ?? 0))
            case "HOUR": return .num(Double(c.hour ?? 0))
            case "MINUTE": return .num(Double(c.minute ?? 0))
            case "SECOND": return .num(Double(c.second ?? 0))
            default:
                let type = Int(num(1) ?? 1)
                let wd = (c.weekday ?? 1)   // 1 = Chủ nhật
                if type == 2 { return .num(Double((wd + 5) % 7 + 1)) }
                return .num(Double(wd))
            }
        case "EDATE", "EOMONTH":
            guard let d = num(0), let m = num(1) else { return bad() }
            let base = SheetCalc.date(fromSerial: d)
            guard var dt = SheetCalc.utcCal.date(byAdding: .month, value: Int(m), to: base) else { return .err("#NUM!") }
            if name == "EOMONTH" {
                var comp = SheetCalc.utcCal.dateComponents([.year, .month], from: dt)
                comp.month = (comp.month ?? 1) + 1
                comp.day = 0
                dt = SheetCalc.utcCal.date(from: comp) ?? dt
            }
            return .num((dt.timeIntervalSince1970 / 86400.0).rounded(.down) + 25569.0)
        case "DAYS": guard let x = num(0), let y = num(1) else { return bad() }; return .num(x - y)
        case "DATEDIF":
            guard let x = num(0), let y = num(1), y >= x else { return .err("#NUM!") }
            let c1 = SheetCalc.comps(x), c2 = SheetCalc.comps(y)
            let totalMonths = ((c2.year ?? 0) - (c1.year ?? 0)) * 12 + (c2.month ?? 0) - (c1.month ?? 0) - ((c2.day ?? 0) < (c1.day ?? 0) ? 1 : 0)
            switch text(2).uppercased() {
            case "D": return .num(y - x)
            case "M": return .num(Double(totalMonths))
            case "Y": return .num(Double(totalMonths / 12))
            default: return bad()
            }
        case "NETWORKDAYS":
            guard let x = num(0), let y = num(1) else { return bad() }
            var n = 0
            var d = min(x, y)
            while d <= max(x, y) {
                let wd = SheetCalc.comps(d).weekday ?? 1
                if wd != 1 && wd != 7 { n += 1 }
                d += 1
            }
            return .num(Double(n))

        // ---- Tra cứu
        case "VLOOKUP", "HLOOKUP":
            let key = s(0)
            if key.isErr { return key }
            let m = matrix(a.count > 1 ? a[1] : .empty)
            guard let idx = num(2), idx >= 1 else { return bad() }
            let exact = a.count > 3 ? !(toBool(s(3)) ?? true) : false
            let vertical = name == "VLOOKUP"
            let n = vertical ? m.count : (m.first?.count ?? 0)
            let width = vertical ? (m.first?.count ?? 0) : m.count
            if Int(idx) > width { return .err("#REF!") }
            func at(_ k: Int, _ j: Int) -> Val { vertical ? m[k][j] : m[j][k] }
            var found = -1
            if exact {
                for k in 0..<n where compare(at(k, 0), key) == 0 { found = k; break }
            } else {
                for k in 0..<n {
                    if compare(at(k, 0), key) <= 0 { found = k } else { break }
                }
            }
            if found < 0 { return .err("#N/A") }
            return at(found, Int(idx) - 1)
        case "XLOOKUP":
            let key = s(0)
            let look = flat([a.count > 1 ? a[1] : .empty])
            let ret = matrix(a.count > 2 ? a[2] : .empty)
            let retFlat = flat([a.count > 2 ? a[2] : .empty])
            for (k, v) in look.enumerated() where compare(v, key) == 0 {
                if ret.count > 1 && (ret.first?.count ?? 0) > 1 { return .err("#VALUE!") }
                return k < retFlat.count ? retFlat[k] : .err("#N/A")
            }
            return a.count > 3 ? s(3) : .err("#N/A")
        case "MATCH":
            let key = s(0)
            let look = flat([a.count > 1 ? a[1] : .empty])
            let type = Int(num(2) ?? 1)
            if type == 0 {
                for (k, v) in look.enumerated() where compare(v, key) == 0 { return .num(Double(k + 1)) }
                return .err("#N/A")
            }
            var found = -1
            for (k, v) in look.enumerated() {
                let c = compare(v, key)
                if type > 0 { if c <= 0 { found = k } else { break } }
                else { if c >= 0 { found = k } else { break } }
            }
            return found < 0 ? .err("#N/A") : .num(Double(found + 1))
        case "INDEX":
            let m = matrix(a.first ?? .empty)
            var r = Int(num(1) ?? 1), c = Int(num(2) ?? 1)
            if m.count == 1 && a.count == 2 { c = r; r = 1 }
            if r == 0 && m.count == 1 { r = 1 }
            guard r >= 1, r <= m.count, c >= 1, c <= (m.first?.count ?? 0) else { return .err("#REF!") }
            return m[r - 1][c - 1]
        case "LOOKUP":
            let key = s(0)
            let look = flat([a.count > 1 ? a[1] : .empty])
            let res = a.count > 2 ? flat([a[2]]) : look
            var found = -1
            for (k, v) in look.enumerated() { if compare(v, key) <= 0 { found = k } else { break } }
            return found < 0 || found >= res.count ? .err("#N/A") : res[found]
        case "ROWS": return .num(Double(matrix(a.first ?? .empty).count))
        case "COLUMNS": return .num(Double(matrix(a.first ?? .empty).first?.count ?? 0))
        case "TRANSPOSE":
            let m = matrix(a.first ?? .empty)
            guard let w = m.first?.count else { return .empty }
            var out: [[Val]] = []
            for c in 0..<w { out.append(m.map { $0[c] }) }
            return .arr(out)

        // ---- Tài chính
        case "PMT":
            guard let rate = num(0), let n = num(1), let pv = num(2) else { return bad() }
            let fv = num(3) ?? 0, type = num(4) ?? 0
            if rate == 0 { return .num(-(pv + fv) / n) }
            let f = Foundation.pow(1 + rate, n)
            return .num(-(pv * f + fv) * rate / ((f - 1) * (1 + rate * type)))
        case "FV":
            guard let rate = num(0), let n = num(1), let pmt = num(2) else { return bad() }
            let pv = num(3) ?? 0, type = num(4) ?? 0
            if rate == 0 { return .num(-(pv + pmt * n)) }
            let f = Foundation.pow(1 + rate, n)
            return .num(-(pv * f + pmt * (1 + rate * type) * (f - 1) / rate))
        case "PV":
            guard let rate = num(0), let n = num(1), let pmt = num(2) else { return bad() }
            let fv = num(3) ?? 0, type = num(4) ?? 0
            if rate == 0 { return .num(-(fv + pmt * n)) }
            let f = Foundation.pow(1 + rate, n)
            return .num(-(fv + pmt * (1 + rate * type) * (f - 1) / rate) / f)
        case "NPER":
            guard let rate = num(0), let pmt = num(1), let pv = num(2) else { return bad() }
            let fv = num(3) ?? 0
            if rate == 0 { return pmt == 0 ? .err("#NUM!") : .num(-(pv + fv) / pmt) }
            let x = (pmt - fv * rate) / (pmt + pv * rate)
            return x <= 0 ? .err("#NUM!") : .num(Foundation.log(x) / Foundation.log(1 + rate))
        case "NPV":
            guard let rate = num(0) else { return bad() }
            let (ns, err) = numbers(Array(a.dropFirst()))
            if let e = err { return e }
            var total = 0.0
            for (k, v) in ns.enumerated() { total += v / Foundation.pow(1 + rate, Double(k + 1)) }
            return .num(total)
        case "IRR":
            let (ns, err) = numbers([a.first ?? .empty])
            if let e = err { return e }
            guard ns.contains(where: { $0 > 0 }) && ns.contains(where: { $0 < 0 }) else { return .err("#NUM!") }
            var r = num(1) ?? 0.1
            for _ in 0..<100 {
                var f = 0.0, df = 0.0
                for (k, v) in ns.enumerated() {
                    f += v / Foundation.pow(1 + r, Double(k))
                    df -= Double(k) * v / Foundation.pow(1 + r, Double(k + 1))
                }
                if df == 0 { break }
                let nr = r - f / df
                if abs(nr - r) < 1e-9 { return .num(nr) }
                r = nr
            }
            return .err("#NUM!")
        default:
            return .err("#NAME?")
        }
    }

    private func aggregate(_ name: String, _ ns: [Double]) -> Val {
        let n = Double(ns.count)
        func mean() -> Double { ns.reduce(0, +) / n }
        func variance(_ sample: Bool) -> Double? {
            let d = sample ? n - 1 : n
            if d <= 0 { return nil }
            let m = mean()
            return ns.reduce(0) { $0 + ($1 - m) * ($1 - m) } / d
        }
        switch name {
        case "SUM": return .num(ns.reduce(0, +))
        case "COUNT": return .num(n)
        case "PRODUCT": return .num(ns.isEmpty ? 0 : ns.reduce(1, *))
        case "SUMSQ": return .num(ns.reduce(0) { $0 + $1 * $1 })
        case "MIN": return .num(ns.min() ?? 0)
        case "MAX": return .num(ns.max() ?? 0)
        case "RANGE": return .num((ns.max() ?? 0) - (ns.min() ?? 0))
        case "AVERAGE": return ns.isEmpty ? .err("#DIV/0!") : .num(mean())
        case "GEOMEAN":
            if ns.isEmpty || ns.contains(where: { $0 <= 0 }) { return .err("#NUM!") }
            return .num(Foundation.exp(ns.reduce(0) { $0 + Foundation.log($1) } / n))
        case "AVEDEV":
            if ns.isEmpty { return .err("#NUM!") }
            let m = mean()
            return .num(ns.reduce(0) { $0 + abs($1 - m) } / n)
        case "MEDIAN":
            if ns.isEmpty { return .err("#NUM!") }
            let s = ns.sorted()
            let k = s.count
            return .num(k % 2 == 1 ? s[k / 2] : (s[k / 2 - 1] + s[k / 2]) / 2)
        case "MODE", "MODE.SNGL":
            var counts: [Double: Int] = [:]
            for v in ns { counts[v, default: 0] += 1 }
            var best: Double?
            var bestN = 1
            for v in ns { if let c = counts[v], c > bestN { best = v; bestN = c } }
            return best.map { Val.num($0) } ?? .err("#N/A")
        case "STDEV", "STDEV.S": return variance(true).map { Val.num($0.squareRoot()) } ?? .err("#DIV/0!")
        case "STDEVP", "STDEV.P": return variance(false).map { Val.num($0.squareRoot()) } ?? .err("#DIV/0!")
        case "VAR", "VAR.S": return variance(true).map { Val.num($0) } ?? .err("#DIV/0!")
        default: return variance(false).map { Val.num($0) } ?? .err("#DIV/0!")
        }
    }

    private func regression(_ name: String, _ a: [Val]) -> Val {
        var xs: [Double] = [], ys: [Double] = []
        var xIn: Double = 0
        let off = name == "FORECAST" ? 1 : 0
        guard a.count >= 2 + off else { return .err("#VALUE!") }
        if name == "FORECAST" { guard let d = toNum(scalar(a[0])) else { return .err("#VALUE!") }; xIn = d }
        let yv = flat([a[off]]), xv = flat([a[off + 1]])   // (known_y, known_x)
        let n = min(yv.count, xv.count)
        for k in 0..<n {
            if case .num(let y) = yv[k], case .num(let x) = xv[k] { xs.append(x); ys.append(y) }
        }
        guard xs.count >= 2 else { return .err("#DIV/0!") }
        let m = Double(xs.count)
        let mx = xs.reduce(0, +) / m, my = ys.reduce(0, +) / m
        var sxx = 0.0, syy = 0.0, sxy = 0.0
        for k in 0..<xs.count {
            sxx += (xs[k] - mx) * (xs[k] - mx)
            syy += (ys[k] - my) * (ys[k] - my)
            sxy += (xs[k] - mx) * (ys[k] - my)
        }
        if sxx == 0 { return .err("#DIV/0!") }
        let slope = sxy / sxx
        let inter = my - slope * mx
        switch name {
        case "SLOPE": return .num(slope)
        case "INTERCEPT": return .num(inter)
        case "FORECAST": return .num(inter + slope * xIn)
        case "CORREL": return syy == 0 ? .err("#DIV/0!") : .num(sxy / (sxx * syy).squareRoot())
        default: return syy == 0 ? .err("#DIV/0!") : .num(sxy * sxy / (sxx * syy))
        }
    }
}

// MARK: - Định dạng hiển thị

enum SheetFormat {
    private static let posix = Locale(identifier: "en_US_POSIX")

    static func general(_ d: Double) -> String {
        if d.isNaN { return "#NUM!" }
        if d.isInfinite { return "#NUM!" }
        if d == d.rounded() && abs(d) < 1e15 { return String(Int64(d)) }
        var t = String(format: "%.10g", d)
        if t.contains("e") {
            // 1e+20 → 1E+20
            t = t.replacingOccurrences(of: "e", with: "E")
        }
        return t
    }

    private static var groupedCache: [Int: NumberFormatter] = [:]
    private static func grouped(_ d: Double, decimals: Int) -> String {
        let f: NumberFormatter
        if let c = groupedCache[decimals] { f = c } else {
            f = NumberFormatter()
            f.locale = posix
            f.numberStyle = .decimal
            f.usesGroupingSeparator = true
            f.groupingSeparator = ","
            f.minimumFractionDigits = decimals
            f.maximumFractionDigits = decimals
            groupedCache[decimals] = f
        }
        return f.string(from: NSNumber(value: d)) ?? String(d)
    }

    static func number(_ d: Double, _ fmt: CellFormat) -> String {
        let nf = fmt.nf ?? "general"
        let dec = fmt.dec
        switch nf {
        case "number": return grouped(d, decimals: dec ?? 2)
        case "fixed": return String(format: "%.\(max(0, dec ?? 2))f", d)
        case "percent": return String(format: "%.\(max(0, dec ?? 0))f", d * 100) + "%"
        case "usd": return (d < 0 ? "-$" : "$") + grouped(abs(d), decimals: dec ?? 2)
        case "eur": return (d < 0 ? "-€" : "€") + grouped(abs(d), decimals: dec ?? 2)
        case "vnd": return grouped(d, decimals: dec ?? 0) + " ₫"
        case "sci": return String(format: "%.\(max(0, dec ?? 2))E", d)
        case "date": return excelText(d, "dd/mm/yyyy")
        case "datetime": return excelText(d, "dd/mm/yyyy hh:mm")
        case "time": return excelText(d, "hh:mm:ss")
        case "text": return general(d)
        default:
            if let k = dec { return String(format: "%.\(max(0, k))f", d) }
            return general(d)
        }
    }

    static func text(_ v: Val, fmt: CellFormat, raw: String) -> String {
        switch v {
        case .num(let d):
            if (fmt.nf == nil || fmt.nf == "general") && fmt.dec == nil && !raw.hasPrefix("=") && !raw.hasPrefix("'") {
                // chữ gõ vào (số, %, ngày): giữ nguyên như đã gõ
                if SheetCalc.parseNumber(raw.trimmingCharacters(in: .whitespaces)) == nil { return raw }
            }
            if fmt.nf == "text" { return raw }
            return number(d, fmt)
        case .str(let s): return raw.hasPrefix("'") ? String(raw.dropFirst()) : s
        case .bool(let b): return b ? "TRUE" : "FALSE"
        case .err(let e): return e
        case .empty: return ""
        case .arr(let a): return a.first?.first.map { text($0, fmt: fmt, raw: raw) } ?? ""
        }
    }

    /// Hàm TEXT(): hỗ trợ 0, 0.00, #,##0, #,##0.00, 0%, 0.0%, ngày/giờ (dd mm yyyy hh ss), tiền tệ ($, ₫).
    static func excelText(_ d: Double, _ pattern: String) -> String {
        let p = pattern
        let low = p.lowercased()
        let isDate = low.contains("yy") || low.contains("dd") || (low.contains("mm") && !low.contains("0")) || low.contains("hh") || low.contains("ss")
        if isDate {
            var f = ""
            let chars = Array(low)
            var k = 0
            var lastWasHour = false
            while k < chars.count {
                let c = chars[k]
                var run = 1
                while k + run < chars.count && chars[k + run] == c { run += 1 }
                switch c {
                case "y": f += run >= 3 ? "yyyy" : "yy"; lastWasHour = false
                case "d": f += run >= 3 ? "EEE" : (run == 2 ? "dd" : "d"); lastWasHour = false
                case "h": f += run >= 2 ? "HH" : "H"; lastWasHour = true
                case "s": f += run >= 2 ? "ss" : "s"; lastWasHour = false
                case "m":
                    // "mm" sau giờ = phút, còn lại = tháng
                    var minute = lastWasHour
                    if !minute, k + run < chars.count, chars[k + run] == ":" { minute = true }
                    if minute { f += run >= 2 ? "mm" : "m" }
                    else { f += run >= 4 ? "MMMM" : (run == 3 ? "MMM" : (run == 2 ? "MM" : "M")) }
                default:
                    if c == "'" { f += "''" } else if c.isLetter { f += "'\(c)'" } else { f.append(c) }
                    if c != ":" { lastWasHour = false }
                }
                k += run
            }
            let df = DateFormatter()
            df.locale = Locale(identifier: "vi_VN")
            df.timeZone = TimeZone(secondsFromGMT: 0)
            df.dateFormat = f
            return df.string(from: SheetCalc.date(fromSerial: d))
        }
        var prefix = "", suffix = ""
        var core = p
        if core.hasPrefix("$") { prefix = "$"; core.removeFirst() }
        if core.hasPrefix("€") { prefix = "€"; core.removeFirst() }
        if core.hasSuffix("₫") { suffix = " ₫"; core.removeLast(); core = core.trimmingCharacters(in: .whitespaces) }
        var value = d
        var pct = ""
        if core.hasSuffix("%") { pct = "%"; value = d * 100; core.removeLast() }
        var decimals = 0
        if let dot = core.firstIndex(of: ".") { decimals = core.distance(from: core.index(after: dot), to: core.endIndex) }
        let thousands = core.contains(",")
        let body = thousands ? grouped(value, decimals: decimals) : String(format: "%.\(decimals)f", value)
        return prefix + body + pct + suffix
    }
}

// MARK: - Dịch tham chiếu trong công thức

enum FormulaText {
    private static let refRegex = try! NSRegularExpression(pattern: #"(?<![A-Za-z0-9_.$'])(\$?)([A-Za-z]{1,3})(\$?)(\d{1,7})(?![A-Za-z0-9_(!])"#)
    /// Duyệt các đoạn ngoài dấu nháy kép và áp dụng `f` lên từng tham chiếu.
    private static func rewrite(_ formula: String, _ f: (_ absC: Bool, _ col: Int, _ absR: Bool, _ row: Int) -> String?) -> String {
        var out = ""
        var inStr = false
        var segment = ""
        func flush() {
            if segment.isEmpty { return }
            let ns = segment as NSString
            var result = ""
            var last = 0
            for m in refRegex.matches(in: segment, range: NSRange(location: 0, length: ns.length)) {
                result += ns.substring(with: NSRange(location: last, length: m.range.location - last))
                let absC = ns.substring(with: m.range(at: 1)) == "$"
                let colS = ns.substring(with: m.range(at: 2))
                let absR = ns.substring(with: m.range(at: 3)) == "$"
                let rowN = Int(ns.substring(with: m.range(at: 4))) ?? 1
                if let col = SheetRef.colIndex(colS), let rep = f(absC, col, absR, rowN - 1) { result += rep }
                else { result += ns.substring(with: m.range) }
                last = m.range.location + m.range.length
            }
            result += ns.substring(from: last)
            out += result
            segment = ""
        }
        for ch in formula {
            if ch == "\"" {
                if inStr { out.append(ch); inStr = false } else { flush(); out.append(ch); inStr = true }
            } else if inStr { out.append(ch) } else { segment.append(ch) }
        }
        flush()
        return out
    }

    /// Dán/điền: dịch các tham chiếu tương đối đi (dr, dc).
    static func shift(_ formula: String, dr: Int, dc: Int) -> String {
        guard formula.hasPrefix("=") else { return formula }
        return rewrite(formula) { absC, col, absR, row in
            let nc = absC ? col : col + dc
            let nr = absR ? row : row + dr
            if nc < 0 || nr < 0 { return "#REF!" }
            return (absC ? "$" : "") + SheetRef.colName(nc) + (absR ? "$" : "") + String(nr + 1)
        }
    }

    /// Chèn/xoá hàng cột: `mapRow`/`mapCol` trả vị trí mới (nil = ô bị xoá → #REF!).
    static func remap(_ formula: String, mapRow: (Int) -> Int?, mapCol: (Int) -> Int?) -> String {
        guard formula.hasPrefix("=") else { return formula }
        return rewrite(formula) { absC, col, absR, row in
            guard let nc = mapCol(col), let nr = mapRow(row) else { return "#REF!" }
            return (absC ? "$" : "") + SheetRef.colName(nc) + (absR ? "$" : "") + String(nr + 1)
        }
    }
}

/// Danh sách hàm để gợi ý trên thanh bàn phím và menu "Chèn hàm".
enum SheetFunctions {
    static let groups: [(title: String, names: [String])] = [
        ("Toán học", ["SUM", "AVERAGE", "MIN", "MAX", "COUNT", "COUNTA", "COUNTBLANK", "COUNTUNIQUE", "PRODUCT", "SUMPRODUCT", "SUMSQ", "ABS", "ROUND", "ROUNDUP", "ROUNDDOWN", "INT", "TRUNC", "MOD", "POWER", "SQRT", "EXP", "LN", "LOG", "LOG10", "FLOOR", "CEILING", "SIGN", "FACT", "GCD", "LCM", "QUOTIENT", "RAND", "RANDBETWEEN", "PI", "SIN", "COS", "TAN", "ASIN", "ACOS", "ATAN", "ATAN2", "DEGREES", "RADIANS"]),
        ("Điều kiện", ["IF", "IFS", "IFERROR", "IFNA", "SWITCH", "CHOOSE", "AND", "OR", "NOT", "XOR", "COUNTIF", "COUNTIFS", "SUMIF", "SUMIFS", "AVERAGEIF", "AVERAGEIFS", "MAXIFS", "MINIFS"]),
        ("Thống kê", ["MEDIAN", "MODE", "STDEV", "STDEVP", "VAR", "VARP", "LARGE", "SMALL", "RANK", "PERCENTILE", "QUARTILE", "CORREL", "SLOPE", "INTERCEPT", "RSQ", "FORECAST", "GEOMEAN", "AVEDEV", "RANGE"]),
        ("Văn bản", ["CONCAT", "CONCATENATE", "TEXTJOIN", "LEFT", "RIGHT", "MID", "LEN", "UPPER", "LOWER", "PROPER", "TRIM", "CLEAN", "SUBSTITUTE", "REPLACE", "FIND", "SEARCH", "VALUE", "REPT", "CHAR", "CODE", "EXACT", "TEXT", "T", "SPLIT_PART"]),
        ("Ngày giờ", ["TODAY", "NOW", "DATE", "TIME", "YEAR", "MONTH", "DAY", "WEEKDAY", "HOUR", "MINUTE", "SECOND", "EDATE", "EOMONTH", "DAYS", "DATEDIF", "NETWORKDAYS"]),
        ("Tra cứu", ["VLOOKUP", "HLOOKUP", "XLOOKUP", "INDEX", "MATCH", "LOOKUP", "ROW", "COLUMN", "ROWS", "COLUMNS", "TRANSPOSE"]),
        ("Thông tin", ["ISNUMBER", "ISTEXT", "ISBLANK", "ISERROR", "ISERR", "ISNA", "ISLOGICAL", "ISEVEN", "ISODD", "N", "NA"]),
        ("Tài chính", ["PMT", "FV", "PV", "NPER", "NPV", "IRR"]),
    ]
    static let all: [String] = groups.flatMap { $0.names }.sorted()

    /// Chữ ký gợi ý cho một số hàm hay dùng.
    static let signatures: [String: String] = [
        "SUM": "SUM(số1, [số2], …)", "AVERAGE": "AVERAGE(số1, [số2], …)", "IF": "IF(điều_kiện, nếu_đúng, [nếu_sai])",
        "VLOOKUP": "VLOOKUP(khoá, vùng, cột, [chính_xác])", "COUNTIF": "COUNTIF(vùng, tiêu_chí)", "SUMIF": "SUMIF(vùng, tiêu_chí, [vùng_tổng])",
        "ROUND": "ROUND(số, chữ_số)", "INDEX": "INDEX(vùng, hàng, [cột])", "MATCH": "MATCH(khoá, vùng, [kiểu])",
        "IFERROR": "IFERROR(giá_trị, nếu_lỗi)", "TEXT": "TEXT(số, \"định_dạng\")", "DATE": "DATE(năm, tháng, ngày)",
        "XLOOKUP": "XLOOKUP(khoá, vùng_tìm, vùng_trả, [nếu_không_thấy])", "CONCAT": "CONCAT(chữ1, [chữ2], …)",
        "SUMIFS": "SUMIFS(vùng_tổng, vùng1, tiêu_chí1, …)", "COUNTIFS": "COUNTIFS(vùng1, tiêu_chí1, …)",
        "PMT": "PMT(lãi_suất, số_kỳ, hiện_giá, [tương_lai], [loại])", "LEFT": "LEFT(chữ, [số_ký_tự])", "RIGHT": "RIGHT(chữ, [số_ký_tự])",
        "MID": "MID(chữ, bắt_đầu, số_ký_tự)", "FORECAST": "FORECAST(x, y_đã_biết, x_đã_biết)", "RANK": "RANK(số, vùng, [tăng])",
    ]
}
