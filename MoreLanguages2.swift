// MoreLanguages2.swift
// Bộ luật tô màu cho thêm nhiều ngôn ngữ: Kotlin, TypeScript, Scala, Groovy, Zig, Solidity, GLSL/HLSL, Haskell, Perl, R, MATLAB,
// Julia, Elixir, Erlang, OCaml, F#, Pascal, Visual Basic, PowerShell, Batch, Makefile, Dockerfile, CMake, GraphQL, Protobuf,
// Lisp/Scheme, Clojure, LaTeX, Diff, Verilog, VHDL, COBOL, Prolog, Tcl, Nim. Chưa build/kiểm chứng.

import UIKit

extension SyntaxHighlighter {

    private static let dq = #""(?:\\[\s\S]|[^\\"\n])*""#
    private static let sq = #"'(?:\\[\s\S]|[^\\'\n])*'"#

    static func extraRules(for language: Language) -> [HighlightRule] {
        switch language {
        case .kotlin:
            return cLike(keywords: "abstract|annotation|as|break|by|catch|class|companion|const|constructor|continue|crossinline|data|delegate|do|dynamic|else|enum|expect|external|actual|final|finally|for|fun|get|if|import|in|infix|init|inline|inner|interface|internal|is|lateinit|noinline|object|open|operator|out|override|package|private|protected|public|reified|return|sealed|set|super|suspend|tailrec|this|throw|try|typealias|val|var|vararg|when|where|while",
                         bools: "true|false|null",
                         types: "Int|Long|Short|Byte|Float|Double|Boolean|Char|String|Unit|Any|Nothing|List|MutableList|Map|MutableMap|Set|Array|Pair|Triple|Sequence",
                         preproc: nil, attr: #"@[A-Za-z_]\w*"#, rawStrings: true)
        case .typescript:
            return cLike(keywords: "abstract|as|async|await|break|case|catch|class|const|continue|debugger|declare|default|delete|do|else|enum|export|extends|finally|for|from|function|get|if|implements|import|in|instanceof|interface|is|keyof|let|module|namespace|new|of|override|private|protected|public|readonly|return|satisfies|set|static|super|switch|throw|try|type|typeof|var|void|while|with|yield",
                         bools: "true|false|null|undefined|NaN|Infinity",
                         types: "string|number|boolean|any|unknown|never|object|symbol|bigint|Array|Promise|Record|Partial|Required|Readonly|Pick|Omit|Map|Set|Date|Error|RegExp|JSON|Math|console|window|document",
                         preproc: nil, attr: #"@[A-Za-z_]\w*"#, rawStrings: true)
        case .scala:
            return cLike(keywords: "abstract|case|catch|class|def|do|else|enum|export|extends|extension|final|finally|for|forSome|given|if|implicit|import|lazy|match|new|object|override|package|private|protected|return|sealed|super|then|throw|trait|try|type|using|val|var|while|with|yield",
                         bools: "true|false|null",
                         types: "Int|Long|Short|Byte|Float|Double|Boolean|Char|String|Unit|Any|AnyRef|AnyVal|Nothing|Option|Some|None|List|Seq|Vector|Map|Set|Array|Future|Either|Left|Right|Try|Success|Failure",
                         preproc: nil, attr: #"@[A-Za-z_]\w*"#, rawStrings: true)
        case .groovy:
            return cLike(keywords: "abstract|as|assert|break|case|catch|class|const|continue|def|default|do|else|enum|extends|final|finally|for|goto|if|implements|import|in|instanceof|interface|native|new|package|private|protected|public|return|static|strictfp|super|switch|synchronized|this|threadsafe|throw|throws|trait|transient|try|var|volatile|while|plugins|dependencies|repositories|task",
                         bools: "true|false|null",
                         types: "String|Integer|Long|Double|Boolean|List|Map|Set|Object|Closure|Date|File|GString",
                         preproc: nil, attr: #"@[A-Za-z_]\w*"#, rawStrings: true)
        case .zig:
            return cLike(keywords: "addrspace|align|allowzero|and|anyframe|anytype|asm|async|await|break|callconv|catch|comptime|const|continue|defer|else|enum|errdefer|error|export|extern|fn|for|if|inline|linksection|noalias|nosuspend|opaque|or|orelse|packed|pub|resume|return|struct|suspend|switch|test|threadlocal|try|union|unreachable|usingnamespace|var|volatile|while",
                         bools: "true|false|null|undefined",
                         types: "u8|u16|u32|u64|u128|usize|i8|i16|i32|i64|i128|isize|f16|f32|f64|f128|bool|void|noreturn|type|anyerror|c_int|c_uint|c_long|c_char",
                         preproc: nil, attr: #"@[A-Za-z_]\w*"#, rawStrings: false)
        case .solidity:
            return cLike(keywords: "abstract|anonymous|as|assembly|break|calldata|catch|constant|constructor|continue|contract|delete|do|else|emit|enum|error|event|external|fallback|for|function|if|immutable|import|indexed|interface|internal|is|library|mapping|memory|modifier|new|override|payable|pragma|private|public|pure|receive|require|assert|revert|return|returns|storage|struct|try|type|unchecked|using|view|virtual|while",
                         bools: "true|false",
                         types: "address|bool|string|bytes|bytes32|uint|uint8|uint16|uint32|uint64|uint128|uint256|int|int8|int16|int32|int64|int128|int256|msg|block|tx|now|wei|gwei|ether",
                         preproc: nil, attr: nil, rawStrings: false)
        case .glsl:
            return cLike(keywords: "attribute|break|buffer|case|centroid|const|continue|default|discard|do|else|flat|for|highp|if|in|inout|invariant|layout|lowp|mediump|noperspective|out|patch|precision|return|sample|shared|smooth|struct|subroutine|switch|uniform|varying|volatile|while|cbuffer|tbuffer|register|groupshared|SV_Position|SV_Target|kernel|fragment|vertex|constant|device|threadgroup|texture2d|sampler",
                         bools: "true|false",
                         types: "void|bool|int|uint|float|double|vec2|vec3|vec4|ivec2|ivec3|ivec4|uvec2|uvec3|uvec4|bvec2|bvec3|bvec4|mat2|mat3|mat4|mat2x2|mat3x3|mat4x4|sampler2D|sampler3D|samplerCube|float2|float3|float4|float2x2|float3x3|float4x4|half|half2|half3|half4|int2|int3|int4|uint2|uint3|uint4|Texture2D|SamplerState|texture|normalize|dot|cross|mix|lerp|clamp|smoothstep|step|pow|length|distance|reflect|refract|fract|mod|min|max|abs|sin|cos|tan|sqrt|floor|ceil|saturate|mul|texture2D",
                         preproc: #"^[ \t]*#[ \t]*[a-z]+.*$"#, attr: nil, rawStrings: false)
        case .haskell:
            return generic(
                comment: #"--(?![!#$%&*+./<=>?@\\^|~:-])[^\n]*|\{-[\s\S]*?-\}"#,
                string: dq + "|" + #"'(?:\\.|[^\\'\n])'"#,
                extras: [HighlightRule(kind: .decorator, regex: re(#"\{-#[\s\S]*?#-\}"#))],
                keywords: "case|class|data|default|deriving|do|else|forall|foreign|if|import|in|infix|infixl|infixr|instance|let|module|newtype|of|qualified|then|type|where|as|hiding|mdo|proc|rec",
                bools: "True|False|Nothing",
                types: #"[A-Z][A-Za-z0-9_']*"#,
                funcPattern: #"^[a-z_][\w']*(?=\s+(?:[^=\n]*)=)|^[a-z_][\w']*(?=\s*::)"#)
        case .perl:
            return generic(
                comment: #"(?<![\$@%\w])#[^\n]*|^=\w+[\s\S]*?^=cut"#,
                string: dq + "|" + sq + #"|`[^`]*`"#,
                extras: [HighlightRule(kind: .attr, regex: re(#"[\$@%][A-Za-z_]\w*(?:::\w+)*|\$[0-9_@!/\\,;.&]"#)),
                         HighlightRule(kind: .string, regex: re(#"\b(?:m|qr|s|tr|y)/(?:\\.|[^/\\\n])*/(?:(?:\\.|[^/\\\n])*/)?[a-z]*"#))],
                keywords: "if|elsif|else|unless|while|until|for|foreach|do|last|next|redo|return|sub|my|our|local|use|no|package|require|BEGIN|END|and|or|not|xor|eq|ne|lt|gt|le|ge|cmp|print|printf|say|die|warn|eval|defined|undef|ref|bless|push|pop|shift|unshift|splice|keys|values|each|delete|exists|map|grep|sort|reverse|join|split|substr|index|length|lc|uc|sprintf|open|close|chomp|chop|wantarray|local",
                bools: "__PACKAGE__|__FILE__|__LINE__|__END__")
        case .rlang:
            return generic(
                comment: #"#[^\n]*"#,
                string: dq + "|" + sq,
                keywords: "if|else|repeat|while|for|in|function|return|break|next|library|require|source|switch|stop|warning|tryCatch|try|on\\.exit|local|invisible|suppressWarnings|suppressMessages",
                bools: "TRUE|FALSE|NULL|NA|NA_integer_|NA_real_|NA_character_|Inf|NaN|T|F",
                types: "c|list|vector|matrix|array|data\\.frame|factor|numeric|integer|character|logical|complex|print|cat|paste|paste0|length|names|nrow|ncol|sum|mean|median|sd|var|min|max|round|seq|rep|rev|sort|order|apply|lapply|sapply|vapply|mapply|Reduce|Filter|Map|head|tail|str|summary|plot|lines|points|hist|barplot|boxplot|ggplot|aes|geom_[a-z_]+|is\\.[a-z.]+|as\\.[a-z.]+")
        case .matlab:
            return generic(
                comment: #"%\{[\s\S]*?%\}|[%#][^\n]*"#,
                string: #""(?:""|[^"\n])*"|(?<![\w\)\]\}'.])'(?:''|[^'\n])*'"#,
                keywords: "break|case|catch|classdef|continue|else|elseif|end|endfor|endfunction|endif|endwhile|endswitch|for|function|global|if|otherwise|parfor|persistent|properties|methods|events|return|switch|try|while|do|until|unwind_protect|end_try_catch",
                bools: "true|false|pi|Inf|NaN|eps|i|j|NA",
                types: "zeros|ones|eye|rand|randn|linspace|logspace|size|length|numel|ndims|reshape|repmat|cat|horzcat|vertcat|sum|prod|cumsum|mean|median|std|var|min|max|sort|find|any|all|abs|sqrt|exp|log|sin|cos|tan|floor|ceil|round|mod|rem|disp|fprintf|printf|sprintf|input|plot|figure|hold|xlabel|ylabel|title|legend|axis|subplot|isempty|isnumeric|ischar|cell|struct|fieldnames|cellfun|arrayfun|inv|det|eig|svd|norm|transpose")
        case .julia:
            return generic(
                comment: #"#=[\s\S]*?=#|#[^\n]*"#,
                string: #""""[\s\S]*?"""|"(?:\\[\s\S]|[^\\"])*"|'(?:\\.|[^\\'\n])'"#,
                extras: [HighlightRule(kind: .decorator, regex: re(#"@[A-Za-z_]\w*"#)),
                         HighlightRule(kind: .attr, regex: re(#"(?<![\w)\]]):[A-Za-z_]\w*"#))],
                keywords: "abstract|baremodule|begin|break|catch|const|continue|do|else|elseif|end|export|finally|for|function|global|if|import|in|isa|let|local|macro|module|mutable|primitive|quote|return|struct|try|using|where|while",
                bools: "true|false|nothing|missing|NaN|Inf|pi|ℯ",
                types: "Int|Int8|Int16|Int32|Int64|Int128|UInt|UInt8|UInt16|UInt32|UInt64|Float16|Float32|Float64|Bool|Char|String|Symbol|Any|Nothing|Vector|Matrix|Array|Dict|Set|Tuple|NamedTuple|Union|Type|Number|Real|Complex|Rational|AbstractArray|AbstractString|Function|Range|UnitRange")
        case .elixir:
            return generic(
                comment: #"#[^\n]*"#,
                string: #""""[\s\S]*?"""|"(?:\\[\s\S]|[^\\"])*"|'(?:\\.|[^\\'\n])*'|~[a-zA-Z](?:\([^)\n]*\)|\[[^\]\n]*\]|\{[^}\n]*\}|/[^/\n]*/|\|[^|\n]*\|)[a-z]*"#,
                extras: [HighlightRule(kind: .attr, regex: re(#"(?<![:\w]):[A-Za-z_]\w*[?!]?|\b[A-Za-z_]\w*[?!]?:(?=\s)"#)),
                         HighlightRule(kind: .decorator, regex: re(#"@[a-z_]\w*"#))],
                keywords: "after|alias|and|case|catch|cond|def|defp|defmodule|defmacro|defmacrop|defstruct|defprotocol|defimpl|defdelegate|defexception|defguard|do|else|end|fn|for|if|import|in|not|or|quote|raise|receive|require|rescue|reraise|return|super|then|throw|try|unless|unquote|use|when|with",
                bools: "true|false|nil",
                types: "[A-Z][A-Za-z0-9_]*(?:\\.[A-Z][A-Za-z0-9_]*)*|IO|Enum|String|List|Map|Kernel|Agent|GenServer|Task|Process|Supervisor|Stream",
                funcPattern: #"\b[a-z_]\w*[?!]?(?=\()"#)
        case .erlang:
            return generic(
                comment: #"%[^\n]*"#,
                string: dq + "|" + #"\$(?:\\.|.)"#,
                extras: [HighlightRule(kind: .attr, regex: re(#"\b[A-Z_][A-Za-z0-9_@]*\b"#)),
                         HighlightRule(kind: .decorator, regex: re(#"^-[a-z_]+"#))],
                keywords: "after|and|andalso|band|begin|bnot|bor|bsl|bsr|bxor|case|catch|cond|div|end|fun|if|let|not|of|or|orelse|receive|rem|try|when|xor",
                bools: "true|false|undefined|ok|error",
                funcPattern: #"\b[a-z]\w*(?=\()"#)
        case .ocaml, .fsharp:
            let fs = language == .fsharp
            return generic(
                comment: fs ? #"//[^\n]*|\(\*[\s\S]*?\*\)"# : #"\(\*[\s\S]*?\*\)"#,
                string: fs ? #""""[\s\S]*?"""|@?"(?:\\[\s\S]|[^\\"])*"|'(?:\\.|[^\\'\n])'"# : #""(?:\\[\s\S]|[^\\"])*"|'(?:\\.|[^\\'\n])'"#,
                extras: fs ? [HighlightRule(kind: .decorator, regex: re(#"\[<[^\]\n]*>\]|^[ \t]*#\w+"#))] : [],
                keywords: "and|as|assert|begin|class|constraint|do|done|downto|else|end|exception|external|for|fun|function|functor|if|in|include|inherit|initializer|lazy|let|match|method|module|mutable|new|nonrec|object|of|open|or|private|rec|sig|struct|then|to|try|type|val|virtual|when|while|with|abstract|async|await|base|default|delegate|elif|extern|finally|fixed|global|inline|interface|internal|namespace|override|select|static|upcast|use|void|yield|not|mod|land|lor|lxor|lsl|lsr|asr",
                bools: "true|false|None|Some|Ok|Error|null",
                types: "int|float|string|bool|char|unit|list|array|option|ref|exn|bytes|int32|int64|byte|sbyte|uint32|uint64|decimal|obj|seq|map|set|result|Printf|List|Array|String|Map|Set|Seq")
        case .pascal:
            return generic(
                comment: #"//[^\n]*|\{[^}]*\}|\(\*[\s\S]*?\*\)"#,
                string: #"'(?:''|[^'\n])*'|#\d+"#,
                extras: [HighlightRule(kind: .decorator, regex: re(#"\{\$[^}]*\}"#))],
                keywords: "absolute|and|array|as|asm|begin|case|class|const|constructor|destructor|div|do|downto|else|end|except|exports|file|finalization|finally|for|function|goto|if|implementation|in|inherited|initialization|inline|interface|is|label|library|mod|nil|not|object|of|on|operator|or|out|packed|private|procedure|program|property|protected|public|published|raise|record|repeat|resourcestring|set|shl|shr|string|then|threadvar|to|try|type|unit|until|uses|var|virtual|override|overload|while|with|xor",
                bools: "true|false|nil",
                types: "Integer|Cardinal|Byte|Word|LongInt|LongWord|Int64|UInt64|Single|Double|Extended|Real|Boolean|Char|String|AnsiString|WideString|Pointer|TObject|TStringList|Variant|writeln|write|readln|read|length|inc|dec|chr|ord|sqr|sqrt|abs|round|trunc|new|dispose|setlength|copy|pos|format",
                ci: true)
        case .vb:
            return generic(
                comment: #"(?:'|(?i:\bREM\b))[^\n]*"#,
                string: #""(?:""|[^"\n])*""#,
                extras: [HighlightRule(kind: .decorator, regex: re(#"^[ \t]*#(?:If|Else|ElseIf|End If|Region|End Region|Const)\b[^\n]*"#))],
                keywords: "AddHandler|AddressOf|Alias|And|AndAlso|As|ByRef|ByVal|Call|Case|Catch|Class|Const|Continue|Declare|Default|Delegate|Dim|DirectCast|Do|Each|Else|ElseIf|End|EndIf|Enum|Erase|Error|Event|Exit|Finally|For|Friend|Function|Get|GoTo|Handles|If|Implements|Imports|In|Inherits|Interface|Is|IsNot|Let|Lib|Like|Loop|Me|Mod|Module|MustInherit|MustOverride|MyBase|Namespace|Narrowing|New|Next|Not|NotInheritable|NotOverridable|Of|On|Operator|Option|Optional|Or|OrElse|Overloads|Overridable|Overrides|ParamArray|Partial|Private|Property|Protected|Public|RaiseEvent|ReadOnly|ReDim|Resume|Return|Select|Set|Shadows|Shared|Static|Step|Stop|Structure|Sub|SyncLock|Then|Throw|To|Try|TryCast|TypeOf|Using|Wend|When|While|With|WithEvents|WriteOnly|Xor",
                bools: "True|False|Nothing|Null",
                types: "Boolean|Byte|Char|Date|Decimal|Double|Integer|Long|Object|SByte|Short|Single|String|UInteger|ULong|UShort|Variant|MsgBox|InputBox|Console|Math|Array|List|Dictionary",
                ci: true)
        case .powershell:
            return generic(
                comment: #"<#[\s\S]*?#>|#[^\n]*"#,
                string: #"@"[\s\S]*?"@|@'[\s\S]*?'@|"(?:`[\s\S]|[^`"])*"|'(?:''|[^'])*'"#,
                extras: [HighlightRule(kind: .attr, regex: re(#"\$(?:\{[^}\n]*\}|[A-Za-z_?^$]\w*(?::\w+)?)"#)),
                         HighlightRule(kind: .decorator, regex: re(#"(?<![\w])-[A-Za-z][A-Za-z0-9]*"#))],
                keywords: "begin|break|catch|class|continue|data|define|do|dynamicparam|else|elseif|end|enum|exit|filter|finally|for|foreach|from|function|hidden|if|in|param|process|return|static|switch|throw|trap|try|until|using|var|while|workflow|parallel|sequence|inlinescript",
                bools: "true|false|null",
                types: "Write-Host|Write-Output|Write-Error|Write-Warning|Get-[A-Za-z]+|Set-[A-Za-z]+|New-[A-Za-z]+|Remove-[A-Za-z]+|Invoke-[A-Za-z]+|Import-[A-Za-z]+|Export-[A-Za-z]+|Select-Object|Where-Object|ForEach-Object|Sort-Object|Out-[A-Za-z]+|Test-Path|Start-[A-Za-z]+|Stop-[A-Za-z]+|Add-[A-Za-z]+",
                ci: true,
                funcPattern: #"(?<=\bfunction )[A-Za-z_][\w-]*"#)
        case .batch:
            return generic(
                comment: #"(?i)^[ \t]*(?:rem\b|::)[^\n]*"#,
                string: #""[^"\n]*""#,
                extras: [HighlightRule(kind: .attr, regex: re(#"%(?:~?[0-9*]|[A-Za-z_][\w]*%|%[A-Za-z_]\w*)|![A-Za-z_]\w*!"#)),
                         HighlightRule(kind: .function, regex: re(#"^[ \t]*:[A-Za-z_][\w.-]*"#))],
                keywords: "assoc|break|call|cd|chdir|choice|cls|cmd|color|copy|date|del|dir|do|echo|else|endlocal|erase|exist|exit|for|ftype|goto|if|in|md|mkdir|mklink|more|move|not|path|pause|popd|prompt|pushd|rd|rem|ren|rename|rmdir|set|setlocal|shift|start|time|title|type|ver|verify|vol|xcopy|robocopy|findstr|find|timeout|taskkill|tasklist|defined|errorlevel|equ|neq|lss|leq|gtr|geq",
                bools: "on|off|nul",
                ci: true)
        case .makefile:
            return [
                HighlightRule(kind: .comment, regex: re(#"(?<!\\)#[^\n]*"#)),
                HighlightRule(kind: .string,  regex: re(dq + "|" + sq)),
                HighlightRule(kind: .attr,    regex: re(#"\$\([^)\n]*\)|\$\{[^}\n]*\}|\$[@<^?*%+|]|\$\$"#)),
                HighlightRule(kind: .function,regex: re(#"^[^\s:#=\t][^:#=\n]*(?=:(?!=))"#)),
                HighlightRule(kind: .keyword, regex: re(#"^(?:ifeq|ifneq|ifdef|ifndef|else|endif|include|-include|sinclude|define|endef|export|unexport|override|vpath|private)\b|\.PHONY|\.DEFAULT|\.SUFFIXES|\.PRECIOUS|\.SILENT|\.DEFAULT_GOAL|\b(?:subst|patsubst|strip|findstring|filter|filter-out|sort|word|wordlist|words|firstword|lastword|dir|notdir|suffix|basename|addsuffix|addprefix|join|wildcard|realpath|abspath|if|or|and|foreach|call|value|eval|origin|flavor|shell|error|warning|info)(?=[ \t]+)"#)),
                HighlightRule(kind: .type,    regex: re(#"^[ \t]*[A-Za-z_][A-Za-z0-9_.]*(?=[ \t]*(?:[:+?!]?=))"#)),
                HighlightRule(kind: .op,      regex: re(#"[:+?!]?=|::|[|]"#))
            ]
        case .dockerfile:
            return [
                HighlightRule(kind: .comment, regex: re(#"^[ \t]*#[^\n]*"#)),
                HighlightRule(kind: .string,  regex: re(dq + "|" + sq)),
                HighlightRule(kind: .keyword, regex: re(#"(?i)^[ \t]*(?:FROM|RUN|CMD|LABEL|MAINTAINER|EXPOSE|ENV|ADD|COPY|ENTRYPOINT|VOLUME|USER|WORKDIR|ARG|ONBUILD|STOPSIGNAL|HEALTHCHECK|SHELL)\b"#)),
                HighlightRule(kind: .keyword, regex: re(#"(?i)\b(?:AS)\b(?=\s+[\w.-]+\s*$)"#)),
                HighlightRule(kind: .attr,    regex: re(#"\$\{[^}\n]*\}|\$[A-Za-z_]\w*"#)),
                HighlightRule(kind: .decorator, regex: re(#"(?<=\s)--[a-z-]+(?==|\b)"#)),
                HighlightRule(kind: .number,  regex: re(#"\b\d+(?:/(?:tcp|udp))?\b"#)),
                HighlightRule(kind: .op,      regex: re(#"&&|\|\||[|;\\]"#))
            ]
        case .cmake:
            return generic(
                comment: #"#\[(=*)\[[\s\S]*?\]\1\]|#[^\n]*"#,
                string: dq,
                extras: [HighlightRule(kind: .attr, regex: re(#"\$\{[^}\n]*\}|\$ENV\{[^}\n]*\}|\$<[^>\n]*>"#))],
                keywords: "if|elseif|else|endif|foreach|endforeach|while|endwhile|function|endfunction|macro|endmacro|return|break|continue|block|endblock|AND|OR|NOT|STREQUAL|EQUAL|MATCHES|DEFINED|EXISTS|IN_LIST|VERSION_LESS|VERSION_GREATER|PUBLIC|PRIVATE|INTERFACE|STATIC|SHARED|OBJECT|REQUIRED|COMPONENTS|QUIET|CACHE|INTERNAL|FORCE|PARENT_SCOPE|ON|OFF",
                bools: "TRUE|FALSE|YES|NO",
                types: "cmake_minimum_required|project|add_executable|add_library|add_subdirectory|add_definitions|add_compile_options|add_custom_command|add_custom_target|add_test|target_link_libraries|target_include_directories|target_compile_definitions|target_compile_options|target_sources|find_package|find_library|find_path|find_program|include|include_directories|link_directories|link_libraries|set|unset|option|message|file|string|list|math|install|configure_file|set_target_properties|set_property|get_property|execute_process|enable_testing|include_guard|option|set_source_files_properties",
                ci: true,
                funcPattern: #"\b[A-Za-z_]\w*(?=\s*\()"#)
        case .graphql:
            return generic(
                comment: #"#[^\n]*"#,
                string: #""""[\s\S]*?"""|"(?:\\.|[^\\"\n])*""#,
                extras: [HighlightRule(kind: .attr, regex: re(#"\$[A-Za-z_]\w*"#)),
                         HighlightRule(kind: .decorator, regex: re(#"@[A-Za-z_]\w*"#))],
                keywords: "query|mutation|subscription|fragment|on|type|interface|union|enum|input|scalar|schema|extend|directive|implements|repeatable",
                bools: "true|false|null",
                types: "Int|Float|String|Boolean|ID|[A-Z][A-Za-z0-9_]*")
        case .protobuf:
            return cLike(keywords: "syntax|package|import|option|message|enum|service|rpc|returns|stream|extend|extensions|reserved|oneof|map|repeated|optional|required|group|public|weak|to|max|stream",
                         bools: "true|false",
                         types: "double|float|int32|int64|uint32|uint64|sint32|sint64|fixed32|fixed64|sfixed32|sfixed64|bool|string|bytes",
                         preproc: nil, attr: nil, rawStrings: false)
        case .lisp, .clojure:
            let clj = language == .clojure
            return generic(
                comment: clj ? #";[^\n]*|#_[^\n]*"# : #";[^\n]*|#\|[\s\S]*?\|#"#,
                string: dq,
                extras: [HighlightRule(kind: .attr, regex: re(#"(?<![\w-]):[A-Za-z_*+!?<>=/.-][\w*+!?<>=/.-]*|'[A-Za-z_*+!?<>=/.-][\w*+!?<>=/.-]*"#)),
                         HighlightRule(kind: .decorator, regex: re(#"#'|`|,@?|@|\^[A-Za-z_]\w*"#))],
                keywords: clj
                    ? #"def|defn|defn-|defmacro|defmulti|defmethod|defprotocol|defrecord|deftype|defonce|fn|let|letfn|loop|recur|if|if-let|if-not|when|when-let|when-not|cond|condp|case|do|doseq|dotimes|for|while|try|catch|finally|throw|ns|require|use|import|refer|quote|var|binding|with-open|doto|->|->>|and|or|not|set!|new"#
                    : #"defun|defmacro|defvar|defparameter|defconstant|defstruct|defclass|defmethod|defgeneric|define|define-syntax|define-record-type|lambda|let|let\*|letrec|labels|flet|if|cond|case|when|unless|do|dolist|dotimes|loop|progn|begin|set!|setq|setf|and|or|not|quote|quasiquote|unquote|declare|in-package|use-package|require|provide|import|export|module|else|values|call/cc|apply|funcall"#,
                bools: "t|nil|true|false|#t|#f",
                funcPattern: #"(?<=\()[^\s()\[\]{}";'`,@]+"#)
        case .latex:
            return [
                HighlightRule(kind: .comment, regex: re(#"(?<!\\)%[^\n]*"#)),
                HighlightRule(kind: .string,  regex: re(#"\$\$[\s\S]*?\$\$|\$(?:\\.|[^$\\\n])+\$|\\\[[\s\S]*?\\\]|\\\([\s\S]*?\\\)"#)),
                HighlightRule(kind: .keyword, regex: re(#"\\(?:begin|end|documentclass|usepackage|input|include|newcommand|renewcommand|def|let|label|ref|cite|section|subsection|subsubsection|chapter|part|paragraph|title|author|date|maketitle|tableofcontents|item|caption|footnote|textbf|textit|emph|texttt|textsc|underline|frac|sqrt|sum|int|prod|lim|left|right|hline|includegraphics|centering|newline|par|vspace|hspace)\b"#)),
                HighlightRule(kind: .function,regex: re(#"\\[A-Za-z@]+\*?|\\[^A-Za-z\s]"#)),
                HighlightRule(kind: .attr,    regex: re(#"(?<=\\(?:begin|end|usepackage|documentclass)\{)[^}\n]+(?=\})"#)),
                HighlightRule(kind: .number,  regex: re(#"(?<![\w\\])-?\d+(?:\.\d+)?(?:pt|em|ex|cm|mm|in|bp|sp)?\b"#)),
                HighlightRule(kind: .punct,   regex: re(#"[{}\[\]&^_~]"#))
            ]
        case .diff:
            return [
                HighlightRule(kind: .heading, regex: re(#"^(?:diff |index |---|\+\+\+|@@).*$"#)),
                HighlightRule(kind: .bool,    regex: re(#"^\+(?!\+\+).*$"#)),
                HighlightRule(kind: .keyword, regex: re(#"^-(?!--).*$"#)),
                HighlightRule(kind: .comment, regex: re(#"^(?:\\ No newline.*|Binary files.*|new file mode.*|deleted file mode.*|similarity index.*|rename (?:from|to).*)$"#))
            ]
        case .verilog:
            return cLike(keywords: "always|always_comb|always_ff|always_latch|and|assign|automatic|begin|buf|case|casex|casez|class|clocking|const|constraint|deassign|default|defparam|disable|do|edge|else|end|endcase|endclass|endclocking|endfunction|endgenerate|endinterface|endmodule|endpackage|endprimitive|endprogram|endtask|enum|event|final|for|force|foreach|forever|fork|function|generate|genvar|if|iff|import|initial|inout|input|interface|join|local|localparam|logic|module|modport|nand|negedge|new|nor|not|or|output|package|parameter|posedge|primitive|priority|program|property|pure|rand|randc|ref|reg|release|repeat|return|sequence|signed|static|string|struct|supply0|supply1|task|timeprecision|timeunit|tri|typedef|union|unique|unsigned|var|virtual|void|wait|wand|while|wire|wor|xnor|xor",
                         bools: "true|false",
                         types: "bit|byte|int|integer|longint|shortint|real|realtime|time|\\$[a-z_]+",
                         preproc: #"`[A-Za-z_]\w*"#, attr: nil, rawStrings: false)
        case .vhdl:
            return generic(
                comment: #"--[^\n]*"#,
                string: #""(?:""|[^"\n])*"|'.'"#,
                keywords: "abs|access|after|alias|all|and|architecture|array|assert|attribute|begin|block|body|buffer|bus|case|component|configuration|constant|disconnect|downto|else|elsif|end|entity|exit|file|for|function|generate|generic|group|guarded|if|impure|in|inertial|inout|is|label|library|linkage|literal|loop|map|mod|nand|new|next|nor|not|null|of|on|open|or|others|out|package|port|postponed|procedure|process|pure|range|record|register|reject|rem|report|return|rol|ror|select|severity|shared|signal|sla|sll|sra|srl|subtype|then|to|transport|type|unaffected|units|until|use|variable|wait|when|while|with|xnor|xor",
                bools: "true|false|null",
                types: "std_logic|std_logic_vector|std_ulogic|std_ulogic_vector|bit|bit_vector|boolean|character|integer|natural|positive|real|string|time|unsigned|signed|rising_edge|falling_edge|to_integer|to_unsigned|to_signed|resize|ieee|std_logic_1164|numeric_std",
                ci: true)
        case .cobol:
            return generic(
                comment: #"(?m)^.{6}\*[^\n]*|\*>[^\n]*"#,
                string: #""(?:""|[^"\n])*"|'(?:''|[^'\n])*'"#,
                keywords: "accept|add|address|advancing|after|all|alphabetic|also|alter|and|any|are|area|ascending|assign|at|before|binary|blank|block|by|call|cancel|cd|character|class|close|code|collating|column|comma|compute|configuration|contains|continue|copy|corresponding|count|currency|data|date|decimal-point|delete|delimited|delimiter|depending|descending|display|divide|division|down|duplicates|else|end|end-if|end-perform|end-read|end-evaluate|environment|equal|error|evaluate|exit|extend|external|false|fd|file|file-control|filler|first|for|from|function|giving|global|go|goback|greater|identification|if|in|index|indexed|initialize|input|input-output|inspect|into|invalid|is|just|justified|key|label|leading|left|length|less|linkage|local-storage|lock|move|multiply|next|no|not|numeric|occurs|of|off|omitted|on|open|optional|or|order|organization|other|output|packed-decimal|padding|page|perform|pic|picture|pointer|positive|procedure|program|program-id|read|record|recording|redefines|reference|release|remainder|replacing|report|rerun|reserve|return|reverse|rewrite|right|rounded|run|same|search|section|select|sentence|separate|sequence|sequential|set|sign|size|sort|source|space|spaces|standard|start|status|stop|string|subtract|sum|synchronized|table|tally|tallying|test|than|then|through|thru|times|to|top|trailing|unstring|until|up|upon|usage|use|using|value|values|varying|when|with|working-storage|write|zero|zeroes|zeros",
                bools: "true|false",
                ci: true)
        case .prolog:
            return generic(
                comment: #"%[^\n]*|/\*[\s\S]*?\*/"#,
                string: dq + "|" + sq + #"|`[^`]*`"#,
                extras: [HighlightRule(kind: .attr, regex: re(#"\b[A-Z_][A-Za-z0-9_]*\b"#))],
                keywords: "is|mod|rem|div|xor|dynamic|discontiguous|initialization|module|use_module|ensure_loaded|include|assert|asserta|assertz|retract|retractall|findall|bagof|setof|forall|between|length|append|member|memberchk|reverse|nth0|nth1|msort|sort|write|writeln|print|nl|format|read|halt|atom|number|var|nonvar|is_list|atom_codes|atom_chars|atom_length|functor|arg|copy_term|catch|throw",
                bools: "true|false|fail|otherwise",
                funcPattern: #"\b[a-z]\w*(?=\()"#)
        case .tcl:
            return generic(
                comment: #"(?:^|;)[ \t]*#[^\n]*"#,
                string: dq,
                extras: [HighlightRule(kind: .attr, regex: re(#"\$(?:\{[^}\n]*\}|[A-Za-z_][\w:]*)"#))],
                keywords: "after|append|apply|array|break|catch|class|close|concat|continue|dict|else|elseif|error|eval|exec|exit|expr|file|flush|for|foreach|format|gets|glob|global|if|incr|info|interp|join|lappend|lassign|lindex|linsert|list|llength|lmap|lrange|lrepeat|lreplace|lreverse|lsearch|lset|lsort|namespace|open|package|proc|puts|read|regexp|regsub|rename|return|scan|seek|set|source|split|string|subst|switch|tell|throw|time|trace|try|unset|update|uplevel|upvar|variable|vwait|while",
                bools: "true|false")
        case .nim:
            return generic(
                comment: #"#\[[\s\S]*?\]#|#[^\n]*"#,
                string: #""""[\s\S]*?"""|"(?:\\.|[^\\"\n])*"|'(?:\\.|[^\\'\n])'"#,
                extras: [HighlightRule(kind: .decorator, regex: re(#"\{\.[^}\n]*\.\}"#))],
                keywords: "addr|and|as|asm|bind|block|break|case|cast|concept|const|continue|converter|defer|discard|distinct|div|do|elif|else|end|enum|except|export|finally|for|from|func|if|import|in|include|interface|is|isnot|iterator|let|macro|method|mixin|mod|nil|not|notin|object|of|or|out|proc|ptr|raise|ref|return|shl|shr|static|template|try|tuple|type|using|var|when|while|xor|yield",
                bools: "true|false|nil",
                types: "int|int8|int16|int32|int64|uint|uint8|uint16|uint32|uint64|float|float32|float64|bool|char|string|cstring|seq|array|set|openArray|Table|HashSet|Option|echo|len|add|inc|dec|high|low|newSeq|repr|assert|quit")
        default:
            return []
        }
    }
}
