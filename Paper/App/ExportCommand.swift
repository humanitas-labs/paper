import AppKit

/// `paper export <file>`: the PDF that File ▸ Export as PDF… makes, from
/// the terminal. The launcher runs the app's executable with `--export`
/// and the rest of its arguments; the app answers here and exits before
/// any window opens, so it works beside a running copy and when none is
/// open. The file on disk is what exports; unsaved edits in a window are
/// not seen.
enum ExportCommand {
    static let flag = "--export"

    struct Request: Equatable {
        var source: URL
        var destination: URL
        /// Nil is the system's paper, as in the save panel.
        var paper: PDFExporter.Paper?
        /// The style's name as typed; nil is `print.style` in the config.
        var style: String? = nil
    }

    /// A mistake in the arguments: reported with the usage line, exit 2.
    struct UsageError: Error, Equatable {
        let message: String
    }

    static let usage = "usage: paper export <file> [-o <out.pdf>] [--paper letter|a4] [--style <name>]\n       paper export --styles"

    /// The flags that list the styles and export nothing.
    static let listFlags: Set<String> = ["--styles", "--list-styles"]

    /// Whether the process was started with the flag, from the launcher.
    static var requestedOnCommandLine: Bool {
        CommandLine.arguments.dropFirst().first == flag
    }

    /// The request in `arguments`, the ones after the flag. Paths resolve
    /// against `directory`. The PDF goes beside the source under its name
    /// unless `-o` says otherwise. `--pdf` names the only format there is.
    static func parse(_ arguments: [String], relativeTo directory: URL) throws -> Request {
        var source: String?
        var output: String?
        var paper: PDFExporter.Paper?
        var style: String?
        var optionsEnded = false
        var index = 0

        func value(for option: String) throws -> String {
            index += 1
            guard index < arguments.count else {
                throw UsageError(message: "\(option) needs a value")
            }
            return arguments[index]
        }

        while index < arguments.count {
            let argument = arguments[index]
            switch argument {
            case _ where optionsEnded || !argument.hasPrefix("-") || argument == "-":
                guard source == nil else {
                    throw UsageError(message: "one file at a time; got \(source!) and \(argument)")
                }
                source = argument
            case "--":
                optionsEnded = true
            case "--pdf":
                break
            case "-o", "--output":
                output = try value(for: argument)
            case "--paper":
                let name = try value(for: argument)
                guard let match = PDFExporter.Paper.allCases.first(where: { $0.rawValue.lowercased() == name.lowercased() }) else {
                    throw UsageError(message: "--paper takes letter or a4, not \(name)")
                }
                paper = match
            case "--style":
                let name = try value(for: argument).trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { throw UsageError(message: "--style needs a value") }
                style = name
            default:
                throw UsageError(message: "unknown option \(argument)")
            }
            index += 1
        }

        guard let source, !source.isEmpty else {
            throw UsageError(message: "no file to export")
        }
        if let output, output.isEmpty {
            throw UsageError(message: "-o needs a value")
        }
        let sourceURL = URL(fileURLWithPath: source, relativeTo: directory).standardizedFileURL
        let destination = output.map { URL(fileURLWithPath: $0, relativeTo: directory).standardizedFileURL }
            ?? sourceURL.deletingPathExtension().appendingPathExtension("pdf")
        guard destination != sourceURL else {
            throw UsageError(message: "the PDF would replace \(sourceURL.path); name another file with -o")
        }
        return Request(source: sourceURL, destination: destination, paper: paper, style: style)
    }

    /// The styles `--style` answers to, one to a line: each name, then
    /// where it comes from, a built-in or a file; then the folder a new
    /// one goes in, and which is the default.
    @MainActor
    static func styleListing(in store: ConfigurationStore = .shared) -> String {
        let folder = store.stylesDirectoryURL
        let files = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { !$0.hasPrefix(".") }
        let fileNamed = Dictionary(files.map { (PrintStyle.canonicalName($0), $0) }, uniquingKeysWith: { first, _ in first })
        let builtIn = Set(PrintStyle.builtIn.map(\.name))
        let chosen = store.defaultPrintStyle.name
        let styles = store.printStyles()
        let width = styles.map(\.name.count).max() ?? 0
        var lines = styles.map { style -> String in
            var source = "built-in"
            if let file = fileNamed[style.name] {
                source = folder.appendingPathComponent(file).path + (builtIn.contains(style.name) ? " (replaces the built-in)" : "")
            }
            let name = style.name.padding(toLength: width, withPad: " ", startingAt: 0)
            return "\(name)  \(source)\(style.name == chosen ? "  (default)" : "")"
        }
        lines.append("")
        lines.append("A new style is a file of key = value lines in \(folder.path)/, named as --style will call it.")
        return lines.joined(separator: "\n")
    }

    /// Loads the config file once, for the page's type, margins, theme,
    /// and styles; it is neither created nor watched, which is the first
    /// launch's work.
    @MainActor
    static func loadConfiguration() {
        ConfigurationStore.shared.reload()
        ConfigurationStore.shared.loadThemes()
    }

    /// The style a request names, or the configured default when it names
    /// none. A name nothing answers to is a usage error listing the styles
    /// there are.
    @MainActor
    static func style(for request: Request) throws -> PrintStyle {
        let store = ConfigurationStore.shared
        guard let name = request.style else { return store.defaultPrintStyle }
        guard let style = store.printStyle(named: name) else {
            let names = store.printStyles().map(\.name).joined(separator: ", ")
            throw UsageError(message: "no style named \(name); the styles are \(names)")
        }
        return style
    }

    /// Reads the source and writes its PDF in the request's style.
    @MainActor
    static func export(_ request: Request, style: PrintStyle) throws {
        let data = try Data(contentsOf: request.source)
        let text = try MarkdownDocument(data: data).text
        try PDFExporter.export(
            text: text, documentURL: request.source, to: request.destination,
            paper: request.paper ?? .default, style: style
        )
    }

    /// Exports, reports on the standard streams, and exits: 0 with the
    /// PDF's path, 1 when the export failed, 2 when the arguments were
    /// wrong. Called from the app's initialiser, before the application
    /// runs. The application object exists for the print operation and
    /// stays out of the Dock and out of the way of the frontmost app.
    @MainActor
    static func runFromCommandLine() -> Never {
        let arguments = Array(CommandLine.arguments.dropFirst().drop(while: { $0 != flag }).dropFirst())
        let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        if arguments.contains(where: listFlags.contains) {
            loadConfiguration()
            print(styleListing())
            exit(0)
        }
        let request: Request
        do {
            request = try parse(arguments, relativeTo: directory)
        } catch {
            let message = (error as? UsageError)?.message ?? error.localizedDescription
            fail("paper: \(message)\n\(usage)", status: 2)
        }
        loadConfiguration()
        let style: PrintStyle
        do {
            style = try Self.style(for: request)
        } catch {
            let message = (error as? UsageError)?.message ?? error.localizedDescription
            fail("paper: \(message)\n\(usage)", status: 2)
        }
        NSApplication.shared.setActivationPolicy(.prohibited)
        do {
            try export(request, style: style)
        } catch {
            fail("paper: \(request.source.lastPathComponent) was not exported: \(error.localizedDescription)", status: 1)
        }
        print(request.destination.path)
        exit(0)
    }

    private static func fail(_ message: String, status: Int32) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(status)
    }
}
