import Foundation
import UniformTypeIdentifiers

public enum LanguageDetector {
    private static let exactFileNames: [String: String] = [
        "dockerfile": "dockerfile",
        "containerfile": "dockerfile",
        "makefile": "makefile",
        "gnumakefile": "makefile",
        "bsdmakefile": "makefile",
        "justfile": "makefile",
        "cmakelists.txt": "cmake",
        "meson.build": "meson",
        "meson_options.txt": "meson",
        "build.ninja": "ninja",
        "gemfile": "ruby",
        "rakefile": "ruby",
        "guardfile": "ruby",
        "podfile": "ruby",
        "fastfile": "ruby",
        "appfile": "ruby",
        "matchfile": "ruby",
        "brewfile": "ruby",
        "vagrantfile": "ruby",
        "berksfile": "ruby",
        "thorfile": "ruby",
        "dangerfile": "ruby",
        "package.swift": "swift",
        "cargo.lock": "toml",
        "cargo.toml": "toml",
        "pyproject.toml": "toml",
        "uv.lock": "toml",
        "poetry.lock": "toml",
        "pipfile": "toml",
        "pipfile.lock": "json",
        "flake.lock": "json",
        "composer.lock": "json",
        "package-lock.json": "json",
        "tsconfig.json": "jsonc",
        "jsconfig.json": "jsonc",
        "devcontainer.json": "jsonc",
        "biome.json": "jsonc",
        "biome.jsonc": "jsonc",
        ".babelrc": "jsonc",
        ".swcrc": "jsonc",
        ".eslintrc": "jsonc",
        ".eslintrc.json": "jsonc",
        ".prettierrc": "jsonc",
        ".prettierrc.json": "jsonc",
        ".stylelintrc": "jsonc",
        ".hintrc": "jsonc",
        "podfile.lock": "yaml",
        "pnpm-lock.yaml": "yaml",
        "pnpm-workspace.yaml": "yaml",
        "docker-compose.yml": "yaml",
        "docker-compose.yaml": "yaml",
        "compose.yml": "yaml",
        "compose.yaml": "yaml",
        ".clang-format": "yaml",
        ".clang-tidy": "yaml",
        ".swiftlint.yml": "yaml",
        ".prettierrc.yml": "yaml",
        ".prettierrc.yaml": "yaml",
        ".eslintrc.yml": "yaml",
        ".eslintrc.yaml": "yaml",
        ".zshrc": "shellscript",
        ".zshenv": "shellscript",
        ".zprofile": "shellscript",
        ".zlogin": "shellscript",
        ".zlogout": "shellscript",
        ".bashrc": "shellscript",
        ".bash_profile": "shellscript",
        ".bash_login": "shellscript",
        ".bash_logout": "shellscript",
        ".bash_aliases": "shellscript",
        ".profile": "shellscript",
        ".shrc": "shellscript",
        ".kshrc": "shellscript",
        " PKGBUILD": "shellscript",
        "pkgbuild": "shellscript",
        "apkbuild": "shellscript",
        ".gitconfig": "ini",
        ".gitmodules": "ini",
        ".gitattributes": "ini",
        ".gitignore": "ini",
        ".dockerignore": "ini",
        ".npmignore": "ini",
        ".prettierignore": "ini",
        ".eslintignore": "ini",
        ".rgignore": "ini",
        ".ignore": "ini",
        ".editorconfig": "ini",
        ".npmrc": "ini",
        ".yarnrc": "ini",
        ".bowerrc": "jsonc",
        ".vimrc": "viml",
        "_vimrc": "viml",
        "init.vim": "viml",
        ".tmux.conf": "shellscript",
        "procfile": "yaml",
        "codeowners": "ini",
        "build": "starlark",
        "build.bazel": "starlark",
        "workspace": "starlark",
        "workspace.bazel": "starlark",
        "module.bazel": "starlark",
        "jenkinsfile": "groovy",
        "earthfile": "dockerfile",
        "caddyfile": "nginx"
    ]

    private static let compoundExtensions: [(suffix: String, lang: String)] = [
        (".d.ts", "typescript"),
        (".d.mts", "typescript"),
        (".d.cts", "typescript"),
        (".blade.php", "blade"),
        (".html.erb", "erb"),
        (".cmake.in", "cmake"),
        (".git/config", "ini")
    ]

    private static let extensionToLanguage: [String: String] = [
        // Apple / Swift / C-family
        "swift": "swift",
        "playground": "swift",
        "c": "c",
        "h": "c",
        "cc": "cpp",
        "cpp": "cpp",
        "cxx": "cpp",
        "c++": "cpp",
        "hh": "cpp",
        "hpp": "cpp",
        "hxx": "cpp",
        "h++": "cpp",
        "ipp": "cpp",
        "inl": "cpp",
        "tpp": "cpp",
        "m": "objective-c",
        "mm": "objective-cpp",
        "metal": "cpp",

        // Web & JS/TS
        "js": "javascript",
        "mjs": "javascript",
        "cjs": "javascript",
        "es6": "javascript",
        "pac": "javascript",
        "jsx": "jsx",
        "ts": "typescript",
        "mts": "typescript",
        "cts": "typescript",
        "tsx": "tsx",
        "vue": "vue",
        "svelte": "svelte",
        "astro": "astro",
        "html": "html",
        "htm": "html",
        "xhtml": "xml",
        "css": "css",
        "pcss": "postcss",
        "postcss": "postcss",
        "scss": "scss",
        "sass": "sass",
        "less": "less",
        "styl": "stylus",
        "stylus": "stylus",
        "coffee": "coffee",
        "mdx": "mdx",
        "marko": "marko",
        "hbs": "handlebars",
        "handlebars": "handlebars",
        "mustache": "handlebars",
        "pug": "pug",
        "jade": "pug",
        "twig": "twig",
        "liquid": "liquid",
        "njk": "jinja",
        "j2": "jinja",
        "jinja": "jinja",
        "jinja2": "jinja",
        "ejs": "html",
        "haml": "haml",

        // Systems & Compiled
        "rs": "rust",
        "go": "go",
        "zig": "zig",
        "zon": "zig",
        "nim": "nim",
        "odin": "odin",
        "gleam": "gleam",
        "v": "v",
        "cr": "crystal",
        "d": "d",
        "ada": "ada",
        "adb": "ada",
        "ads": "ada",
        "f": "fortran-free-form",
        "f90": "fortran-free-form",
        "f95": "fortran-free-form",
        "for": "fortran-fixed-form",
        "pas": "pascal",
        "dpr": "pascal",
        "cob": "cobol",
        "cbl": "cobol",
        "asm": "asm",
        "s": "asm",
        "nasm": "asm",
        "wat": "wasm",
        "wast": "wasm",

        // JVM & .NET & Mobile
        "java": "java",
        "jav": "java",
        "kt": "kotlin",
        "kts": "kotlin",
        "groovy": "groovy",
        "gradle": "groovy",
        "gvy": "groovy",
        "scala": "scala",
        "sc": "scala",
        " sbt": "scala",
        "sbt": "scala",
        "clj": "clojure",
        "cljs": "clojure",
        "cljc": "clojure",
        "edn": "clojure",
        "cs": "csharp",
        "csx": "csharp",
        "fs": "fsharp",
        "fsi": "fsharp",
        "fsx": "fsharp",
        "vb": "vb",
        "vbs": "vb",
        "xaml": "xml",
        "csproj": "xml",
        "fsproj": "xml",
        "vbproj": "xml",
        "props": "xml",
        "targets": "xml",
        "dart": "dart",

        // Scripting & Dynamic
        "py": "python",
        "pyi": "python",
        "pyw": "python",
        "rpy": "python",
        "cpy": "python",
        "rb": "ruby",
        "rbw": "ruby",
        "gemspec": "ruby",
        "podspec": "ruby",
        "thor": "ruby",
        "erb": "erb",
        "php": "php",
        "phtml": "php",
        "php8": "php",
        "lua": "lua",
        "luau": "luau",
        "pl": "perl",
        "pm": "perl",
        "t": "perl",
        "r": "r",
        "rmd": "rmd",
        "jl": "julia",
        "tcl": "tcl",
        "awk": "awk",

        // Functional
        "hs": "haskell",
        "lhs": "haskell",
        "elm": "elm",
        "purs": "purescript",
        "ex": "elixir",
        "exs": "elixir",
        "heex": "heex",
        "leex": "heex",
        "erl": "erlang",
        "hrl": "erlang",
        "ml": "ocaml",
        "mli": "ocaml",
        "res": "rescript",
        "resi": "rescript",
        "lisp": "common-lisp",
        "lsp": "common-lisp",
        "cl": "common-lisp",
        "el": "emacs-lisp",
        "scm": "scheme",
        "ss": "scheme",
        "rkt": "racket",
        "lean": "lean",

        // Shell & CLI
        "sh": "shellscript",
        "bash": "shellscript",
        "zsh": "shellscript",
        "ksh": "shellscript",
        "csh": "shellscript",
        "tcsh": "shellscript",
        "ash": "shellscript",
        "dash": "shellscript",
        "command": "shellscript",
        "tool": "shellscript",
        "fish": "fish",
        "nu": "nushell",
        "ps1": "powershell",
        "psm1": "powershell",
        "psd1": "powershell",
        "bat": "bat",
        "cmd": "bat",
        "vim": "viml",
        "applescript": "applescript",
        "scpt": "applescript",

        // Data, Config & Infra
        "json": "json",
        "webmanifest": "json",
        "har": "json",
        "ipynb": "json",
        "geojson": "json",
        "gltf": "json",
        "sarif": "json",
        "jsonc": "jsonc",
        "code-snippets": "jsonc",
        "code-workspace": "jsonc",
        "json5": "json5",
        "jsonl": "jsonl",
        "ndjson": "jsonl",
        "yaml": "yaml",
        "yml": "yaml",
        "cff": "yaml",
        "toml": "toml",
        "xml": "xml",
        "plist": "xml",
        "entitlements": "xml",
        "storyboard": "xml",
        "xib": "xml",
        "svg": "xml",
        "xsd": "xml",
        "xsl": "xml",
        "xslt": "xml",
        "wsdl": "xml",
        "rss": "xml",
        "atom": "xml",
        "iml": "xml",
        "mobileconfig": "xml",
        "ini": "ini",
        "cfg": "ini",
        "conf": "ini",
        "desktop": "ini",
        "service": "systemd",
        "socket": "systemd",
        "timer": "systemd",
        "properties": "properties",
        "xcconfig": "properties",
        "strings": "objective-c",
        "env": "dotenv",
        "csv": "csv",
        "tsv": "tsv",
        "tf": "terraform",
        "tfvars": "terraform",
        "hcl": "hcl",
        "nomad": "hcl",
        "nix": "nix",
        "dhall": "dhall",
        "cue": "cue",
        "jsonnet": "jsonnet",
        "libsonnet": "jsonnet",
        "bzl": "starlark",
        "bazel": "starlark",
        "star": "starlark",
        "dockerfile": "dockerfile",
        "mk": "makefile",
        "mak": "makefile",
        "make": "makefile",
        "cmake": "cmake",
        "nginx": "nginx",
        "Vagrantfile": "ruby",
        "reg": "reg",
        "log": "log",

        // Query, Schema & RPC
        "sql": "sql",
        "psql": "plsql",
        "plsql": "plsql",
        "prisma": "prisma",
        "graphql": "graphql",
        "gql": "graphql",
        "proto": "proto",
        "cql": "cypher",
        "cypher": "cypher",
        "sparql": "sparql",

        // Docs, Markup & Diagrams
        "md": "markdown",
        "markdown": "markdown",
        "mdown": "markdown",
        "mkd": "markdown",
        "rst": "rst",
        "adoc": "asciidoc",
        "asciidoc": "asciidoc",
        "tex": "latex",
        "ltx": "latex",
        "sty": "latex",
        "cls": "latex",
        "bib": "bibtex",
        "typ": "typst",
        "mermaid": "mermaid",
        "mmd": "mermaid",
        "diff": "diff",
        "patch": "diff",
        "http": "http",
        "rest": "http",

        // Shaders & Web3
        "wgsl": "wgsl",
        "glsl": "glsl",
        "vert": "glsl",
        "frag": "glsl",
        "tesc": "glsl",
        "tese": "glsl",
        "geom": "glsl",
        "comp": "glsl",
        "hlsl": "hlsl",
        "fx": "hlsl",
        "shader": "shaderlab",
        "sol": "solidity",
        "move": "move",
        "vy": "vyper",
        "cdc": "cadence"
    ]

    public static func detectLanguage(
        fileURL: URL,
        contentType: UTType? = nil,
        firstLinesSample: String? = nil,
        isConvertedBinaryPlist: Bool = false
    ) -> String {
        if isConvertedBinaryPlist {
            return "xml"
        }

        let fileName = fileURL.lastPathComponent
        let lowerName = fileName.lowercased()

        // 1. Exact filename match
        if let exact = exactFileNames[lowerName] {
            return exact
        }

        // 2. Prefix/pattern dotfiles & Dockerfiles (e.g. .env.local, Dockerfile.prod, .eslintrc.cjs)
        if lowerName == ".env" || lowerName.hasPrefix(".env.") {
            return "dotenv"
        }
        if lowerName.hasPrefix("dockerfile.") || lowerName.hasPrefix("containerfile.") {
            return "dockerfile"
        }

        // 3. Compound extensions (e.g. .d.ts, .blade.php)
        let lowerPath = fileURL.path.lowercased()
        for entry in compoundExtensions where lowerPath.hasSuffix(entry.suffix) {
            return entry.lang
        }

        // 4. Standard extension match
        let ext = fileURL.pathExtension.lowercased()
        if !ext.isEmpty, let mapped = extensionToLanguage[ext] {
            return mapped
        }

        // 5. Shebang line inspection (#!...)
        if let sample = firstLinesSample, let shebangLang = detectFromShebangOrHeader(sample) {
            return shebangLang
        }

        // 6. UTType fallback
        if let utType = contentType ?? (try? fileURL.resourceValues(forKeys: [.contentTypeKey]).contentType),
           let utLang = detectFromUTType(utType) {
            return utLang
        }

        return "text"
    }

    public static func detectFromShebangOrHeader(_ sample: String) -> String? {
        let trimmedLeading = sample.drop(while: { $0 == "\u{FEFF}" })
        guard let firstLineEnd = trimmedLeading.firstIndex(where: { $0 == "\n" || $0 == "\r" }) ?? Optional(trimmedLeading.endIndex) else {
            return nil
        }
        let firstLine = String(trimmedLeading[..<firstLineEnd]).trimmingCharacters(in: .whitespaces)

        if firstLine.hasPrefix("#!") {
            let shebang = firstLine.dropFirst(2).lowercased()
            let tokens = shebang
                .split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "/" })
                .map(String.init)

            let interpreters: [(match: Set<String>, lang: String)] = [
                (["python", "python2", "python3", "pypy", "pypy3", "uv"], "python"),
                (["ts-node", "tsx"], "typescript"),
                (["node", "nodejs", "deno", "bun", "qjs", "osascript"], "javascript"),
                (["fish"], "fish"),
                (["nu", "nushell"], "nushell"),
                (["pwsh", "powershell"], "powershell"),
                (["bash", "zsh", "sh", "ash", "dash", "ksh", "csh", "tcsh"], "shellscript"),
                (["ruby", "macruby", "jruby"], "ruby"),
                (["perl"], "perl"),
                (["php"], "php"),
                (["luajit", "lua"], "lua"),
                (["rscript"], "r"),
                (["julia"], "julia"),
                (["elixir"], "elixir"),
                (["swift"], "swift"),
                (["awk", "gawk", "mawk", "nawk"], "awk")
            ]

            for entry in interpreters {
                if tokens.contains(where: { token in
                    entry.match.contains(token) || (token.hasPrefix("python3.") && entry.lang == "python")
                }) {
                    return entry.lang
                }
            }
        }

        let lowerHeader = firstLine.lowercased()
        if lowerHeader.hasPrefix("<?xml") || lowerHeader.hasPrefix("<!doctype plist") {
            return "xml"
        }
        if lowerHeader.hasPrefix("<!doctype html") || lowerHeader.hasPrefix("<html") {
            return "html"
        }

        return nil
    }

    private static func detectFromUTType(_ type: UTType) -> String? {
        let id = type.identifier.lowercased()
        if id.contains("swift") { return "swift" }
        if id.contains("typescript") { return "typescript" }
        if id.contains("javascript") { return "javascript" }
        if id.contains("python") { return "python" }
        if id.contains("ruby") { return "ruby" }
        if id.contains("rust") { return "rust" }
        if id.contains("golang") || id.hasSuffix(".go-source") { return "go" }
        if id.contains("objective-c-plus-plus") { return "objective-cpp" }
        if id.contains("objective-c") { return "objective-c" }
        if id.contains("c-plus-plus") { return "cpp" }
        if id.contains("c-source") || id.contains("c-header") { return "c" }
        if id.contains("java") { return "java" }
        if id.contains("shell-script") { return "shellscript" }
        if id.contains("property-list") { return "xml" }
        if type.conforms(to: .json) { return "json" }
        if type.conforms(to: .yaml) { return "yaml" }
        if type.conforms(to: .xml) || type.conforms(to: .propertyList) { return "xml" }
        if type.conforms(to: .shellScript) { return "shellscript" }
        return nil
    }
}
