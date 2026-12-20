// Pizza: many real shells in one native window, shown one at a time or all together.
import AppKit
import SwiftTerm
import UserNotifications

// MARK: - Style (colors, font, cursor), saved between launches

struct Style: Codable {
    var bg = "#17110e", fg = "#f3e9dc", accent = "#ff6b35"
    var font = Style.systemMono, size = 13.0, cursor = "block"
    var ansi: [String]? = nil // the 16 ANSI colors programs use (ls, git, agents); nil = classic xterm

    static let systemMono = "System Mono"
    static let xterm = "#000000 #cd0000 #00cd00 #cdcd00 #0000ee #cd00cd #00cdcd #e5e5e5 #7f7f7f #ff0000 #00ff00 #ffff00 #5c5cff #ff00ff #00ffff #ffffff"
    private static func theme(_ bg: String, _ fg: String, _ accent: String, _ ansi: String? = nil) -> Style {
        Style(bg: bg, fg: fg, accent: accent, ansi: ansi?.split(separator: " ").map(String.init))
    }
    static let themes: [(String, Style)] = [
        ("Pizza", Style()),
        ("Midnight", theme("#0b0f14", "#c9d1d9", "#58a6ff")),
        ("Matrix", theme("#000000", "#33ff66", "#33ff66")),
        ("Paper", theme("#fbf8f1", "#2b2b2b", "#c0392b")),
        ("Dracula", theme("#282a36", "#f8f8f2", "#bd93f9", "#21222c #ff5555 #50fa7b #f1fa8c #bd93f9 #ff79c6 #8be9fd #f8f8f2 #6272a4 #ff6e6e #69ff94 #ffffa5 #d6acff #ff92df #a4ffff #ffffff")),
        ("Nord", theme("#2e3440", "#d8dee9", "#88c0d0", "#3b4252 #bf616a #a3be8c #ebcb8b #81a1c1 #b48ead #88c0d0 #e5e9f0 #4c566a #bf616a #a3be8c #ebcb8b #81a1c1 #b48ead #8fbcbb #eceff4")),
        ("Gruvbox", theme("#282828", "#ebdbb2", "#fe8019", "#282828 #cc241d #98971a #d79921 #458588 #b16286 #689d6a #a89984 #928374 #fb4934 #b8bb26 #fabd2f #83a598 #d3869b #8ec07c #ebdbb2")),
        ("Tokyo Night", theme("#1a1b26", "#c0caf5", "#7aa2f7", "#15161e #f7768e #9ece6a #e0af68 #7aa2f7 #bb9af7 #7dcfff #a9b1d6 #414868 #f7768e #9ece6a #e0af68 #7aa2f7 #bb9af7 #7dcfff #c0caf5")),
        ("Catppuccin", theme("#1e1e2e", "#cdd6f4", "#cba6f7", "#45475a #f38ba8 #a6e3a1 #f9e2af #89b4fa #f5c2e7 #94e2d5 #bac2de #585b70 #f38ba8 #a6e3a1 #f9e2af #89b4fa #f5c2e7 #94e2d5 #a6adc8")),
        ("One Dark", theme("#282c34", "#abb2bf", "#61afef", "#282c34 #e06c75 #98c379 #e5c07b #61afef #c678dd #56b6c2 #abb2bf #5c6370 #e06c75 #98c379 #e5c07b #61afef #c678dd #56b6c2 #ffffff")),
        ("Monokai", theme("#272822", "#f8f8f2", "#a6e22e", "#272822 #f92672 #a6e22e #f4bf75 #66d9ef #ae81ff #a1efe4 #f8f8f2 #75715e #f92672 #a6e22e #f4bf75 #66d9ef #ae81ff #a1efe4 #f9f8f5")),
        ("Solarized Dark", theme("#002b36", "#839496", "#268bd2", "#073642 #dc322f #859900 #b58900 #268bd2 #d33682 #2aa198 #eee8d5 #002b36 #cb4b16 #586e75 #657b83 #839496 #6c71c4 #93a1a1 #fdf6e3")),
        ("Solarized Light", theme("#fdf6e3", "#657b83", "#268bd2", "#073642 #dc322f #859900 #b58900 #268bd2 #d33682 #2aa198 #eee8d5 #002b36 #cb4b16 #586e75 #657b83 #839496 #6c71c4 #93a1a1 #fdf6e3")),
    ]
    var palette: [SwiftTerm.Color] {
        (ansi ?? Style.xterm.split(separator: " ").map(String.init)).map { h in
            let v = Int(h.dropFirst(), radix: 16) ?? 0
            return SwiftTerm.Color(red8: UInt16((v >> 16) & 255), green8: UInt16((v >> 8) & 255), blue8: UInt16(v & 255))
        }
    }
    static let cursors = ["block", "bar", "underline"]

    static func load() -> Style {
        UserDefaults.standard.data(forKey: "style").flatMap { try? JSONDecoder().decode(Style.self, from: $0) } ?? Style()
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "style") }

    var nsFont: NSFont {
        let fallback = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        if font == Style.systemMono { return fallback }
        return NSFontManager.shared.font(withFamily: font, traits: [], weight: 5, size: size) ?? fallback
    }
    var cursorStyle: CursorStyle { cursor == "bar" ? .blinkBar : cursor == "underline" ? .blinkUnderline : .blinkBlock }

    // only fixed-width families: it stays a terminal
    static var monoFamilies: [String] {
        let names = NSFontManager.shared.availableFontNames(with: .fixedPitchFontMask) ?? []
        let families = Set(names.compactMap { NSFont(name: $0, size: 12)?.familyName }.filter { !$0.hasPrefix(".") })
        return [systemMono] + families.sorted()
    }
}

extension NSColor {
    convenience init(hex: String) {
        let v = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    var hex: String {
        let c = usingColorSpace(.sRGB) ?? self
        return String(format: "#%02x%02x%02x", Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
    }
    var isDark: Bool {
        let c = usingColorSpace(.sRGB) ?? self
        return 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent < 0.5
    }
}

let selfTesting = CommandLine.arguments.contains("--selftest")

extension Pizza: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse,
                                            withCompletionHandler done: @escaping () -> Void) {
        let id = r.notification.request.content.userInfo["tab"] as? String
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                NSApp.activate(ignoringOtherApps: true)
                if let tab = self.tabs.first(where: { $0.id == id }) { self.select(tab) }
            }
        }
        done()
    }
    // show the banner even while Pizza is in front: the slice that finished isn't the one you're looking at
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification,
                                            withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .sound])
    }
}
let tabColors = ["#ff6b35", "#ffd166", "#06d6a0", "#4cc9f0", "#b388ff", "#ff5d8f"].map(NSColor.init(hex:))

// MARK: - One terminal

final class PizzaTerminal: LocalProcessTerminalView {
    var dead = false
    /// What you typed since the last Enter; nil once arrows, history or shell completion make it unknowable.
    // shortcut: guessed from keystrokes, so it gives up after arrow/history edits; shell integration (OSC 133) would be exact
    private(set) var line: String? = ""

    /// Follows typed text (from key events, or `type`) to keep `line` current.
    func track(_ text: String) {
        for s in text.unicodeScalars {
            switch s.value {
            case 10, 13, 3, 21: line = "" // Enter, ^C, ^U
            case 8, 127: if line?.isEmpty == false { line!.removeLast() }
            case 0xF700...0xF8FF: line = nil // arrow and function keys
            case 32...: line?.unicodeScalars.append(s)
            default: line = nil // Tab completion, Esc, other control keys
            }
        }
    }
    /// Types text into the shell as if from the keyboard.
    func type(_ text: String) {
        track(text)
        send(txt: text)
    }

    /// The shell, not a program it started (an agent, vim), is reading the keyboard.
    var shellInForeground: Bool {
        let fd = process.childfd
        return fd >= 0 && tcgetpgrp(fd) == process.shellPid
    }
}

/// Folder suggestions for `cd`.
enum Folders {
    /// For a typed line like `cd src/ap`: the folders it could go on to, and how many typed characters a pick replaces.
    static func suggest(line: String, cwd: String) -> (delete: Int, names: [String])? {
        guard line.hasPrefix("cd ") else { return nil }
        let arg = String(line.dropFirst(3).drop { $0 == " " })
        guard !arg.contains("'"), !arg.contains("\"") else { return nil }
        let lastSlash = arg.lastIndex(of: "/")
        let typedRaw = lastSlash.map { String(arg[arg.index(after: $0)...]) } ?? arg
        let dir = unescape(lastSlash.map { String(arg[...$0]) } ?? "")
        let typed = unescape(typedRaw).lowercased()
        var base = dir.hasPrefix("~") ? NSHomeDirectory() + dir.dropFirst() : dir
        if !base.hasPrefix("/") { base = cwd + "/" + base }
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: base)) ?? []).filter { n in
            var isDir: ObjCBool = false
            return isSafe(n) && (typed.hasPrefix(".") || !n.hasPrefix(".")) && n.lowercased().hasPrefix(typed)
                && FileManager.default.fileExists(atPath: base + "/" + n, isDirectory: &isDir) && isDir.boolValue
        }
        return (typedRaw.count, names.sorted { $0.localizedStandardCompare($1) == .orderedAscending })
    }

    /// Names Pizza may type into a shell. A newline or other control character in a folder name would act
    /// like a keypress (Enter, ^C, an escape sequence) and could run whatever follows it, so such names are never typed.
    static func isSafe(_ s: String) -> Bool {
        !s.unicodeScalars.contains { $0.value < 32 || $0.value == 127 || (0x80...0x9F).contains($0.value) }
    }
    /// Backslash-escapes shell-special characters, the way you'd type a name by hand. Only for `isSafe` names.
    static func escape(_ s: String) -> String {
        String(s.flatMap { " '\"\\$`!&*()[]{};<>?|#~^=".contains($0) ? ["\\", $0] : [$0] })
    }
    /// Single-quotes a whole path for the shell: nothing inside is special. Only for `isSafe` paths.
    static func quote(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
    static func unescape(_ s: String) -> String {
        var out = "", esc = false
        for c in s { if !esc && c == "\\" { esc = true } else { out.append(c); esc = false } }
        return out
    }

    /// The current folder of a process, straight from the kernel.
    static func cwd(of pid: pid_t) -> String? {
        guard pid > 0 else { return nil }
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        return withUnsafeBytes(of: &info.pvi_cdir.vip_path) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) }
    }
}

/// A tab: its button in the bar, its pane (title strip + terminal) and the shell.
final class Tab: NSObject, LocalProcessTerminalViewDelegate {
    let term = PizzaTerminal(frame: NSRect(x: 0, y: 0, width: 640, height: 400))
    let button = TabButton()
    let pane = Pane()
    var name: String { didSet { button.label.stringValue = name; pane.title.stringValue = name; button.setAccessibilityLabel(name) } }
    var color: NSColor { didSet { button.color = color; pane.color = color } }
    var activity = false { didSet { button.activity = activity } }
    let id = UUID().uuidString
    /// Finished (or asking for you) while you were elsewhere: a ✓ on the tab until you look at it.
    var done = false { didSet { button.done = done; if done != oldValue { onDoneChange() } } }
    var onDoneChange: () -> Void = {}
    /// Something in the slice wants you: the bell, or a desktop notification the program sent (OSC 9/777).
    var onAttention: (String) -> Void = { _ in }

    // "done" = it printed for a while, then went quiet
    static let quietAfter: TimeInterval = 3, minWork: TimeInterval = 5
    private(set) var busySince: Date?
    private(set) var lastOutput = Date.distantPast
    func noteOutput(at now: Date = Date()) {
        if busySince == nil { busySince = now }
        lastOutput = now
    }
    /// True once, when a slice that worked at least `minWork` seconds has been quiet for `quietAfter`.
    func checkQuiet(now: Date = Date()) -> Bool {
        guard let start = busySince, now.timeIntervalSince(lastOutput) >= Tab.quietAfter else { return false }
        busySince = nil
        return lastOutput.timeIntervalSince(start) >= Tab.minWork
    }

    init(name: String, color: NSColor) {
        self.name = name
        self.color = color
        super.init()
        button.label.stringValue = name
        button.setAccessibilityLabel(name)
        button.color = color
        pane.title.stringValue = name
        pane.color = color
        pane.setTerminal(term)
        term.processDelegate = self
        term.optionAsMetaKey = true
        pane.suggest.onPick = { [weak self] i in self?.acceptSuggestion(i, run: true) } // a click goes there
    }

    func start(in folder: String? = nil) {
        let env = ProcessInfo.processInfo.environment
        let shell = env["SHELL"] ?? "/bin/zsh"
        var vars = env
        vars["TERM"] = "xterm-256color"
        vars["COLORTERM"] = "truecolor"
        vars["TERM_PROGRAM"] = "Pizza"
        if vars["LANG"] == nil { vars["LANG"] = "en_US.UTF-8" } // apps opened from Finder get no locale
        // "-zsh" as argv[0] makes a login shell, so PATH matches Terminal.app
        term.startProcess(executable: shell, args: [], environment: vars.map { "\($0.key)=\($0.value)" },
                          execName: "-" + (shell as NSString).lastPathComponent, currentDirectory: folder.flatMap { FileManager.default.fileExists(atPath: $0) ? $0 : nil } ?? NSHomeDirectory())
    }

    func apply(_ s: Style) {
        term.nativeBackgroundColor = NSColor(hex: s.bg)
        term.nativeForegroundColor = NSColor(hex: s.fg)
        term.caretColor = NSColor(hex: s.accent)
        term.selectedTextBackgroundColor = NSColor(hex: s.accent).withAlphaComponent(0.35)
        term.font = s.nsFont
        term.setCursorStyle(s.cursorStyle)
        term.installColors(s.palette)
        pane.apply(s)
        button.apply(s)
    }

    // MARK: cd suggestions

    private var suggestion: (delete: Int, names: [String])?
    private var dismissedLine: String?

    var cwd: String? { Folders.cwd(of: term.process.shellPid) }

    func refreshSuggestions() {
        guard let line = term.line, line != dismissedLine, line.hasPrefix("cd "), term.shellInForeground,
              let cwd, let s = Folders.suggest(line: line, cwd: cwd), !s.names.isEmpty
        else { suggestion = nil; pane.suggest.hide(); return }
        suggestion = s
        // after the shell has echoed the key, so the list sits under the cursor
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [self] in
            if suggestion != nil { pane.showSuggestions(s.names, preselect: s.delete > 0, caret: term.caretFrame, in: term) }
        }
    }
    func dismissSuggestions() { dismissedLine = term.line; suggestion = nil; pane.suggest.hide() }

    /// Completes the typed folder name; `run` also presses Enter.
    func acceptSuggestion(_ i: Int, run: Bool) {
        guard let s = suggestion, s.names.indices.contains(i) else { return }
        term.type(String(repeating: "\u{7f}", count: s.delete) + Folders.escape(s.names[i]) + "/" + (run ? "\r" : ""))
        refreshSuggestions()
    }

    func processTerminated(source: TerminalView, exitCode: Int32?) {
        DispatchQueue.main.async { [self] in
            term.dead = true
            let code = exitCode.map { $0 == 0 ? "" : " with \($0)" } ?? ""
            term.feed(text: "\r\n\u{1b}[2m[shell exited\(code) · press any key to close]\u{1b}[0m")
        }
    }
    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
    func bellRang(source: LocalProcessTerminalView, style: BellStyle) {
        DispatchQueue.main.async { self.onAttention("rang the bell — it may need you") }
    }
    func notificationPosted(source: LocalProcessTerminalView, title: String, body: String) {
        let text = [title, body].filter { !$0.isEmpty }.joined(separator: ": ")
        DispatchQueue.main.async { self.onAttention(text.isEmpty ? "wants your attention" : String(text.prefix(200))) }
    }
}

// MARK: - Views

/// A tab in the bar: color dot, name, close. Click selects, double-click renames, right-click for more.
final class TabButton: NSView {
    let dot = NSView()
    let label = NSTextField(labelWithString: "")
    let close = NSButton(title: "×", target: nil, action: nil)
    var onSelect: () -> Void = {}, onRename: () -> Void = {}, onRecolor: () -> Void = {}, onClose: () -> Void = {}
    var color = NSColor.orange { didSet { dot.layer?.backgroundColor = color.cgColor; updateLook() } }
    var active = false { didSet { updateLook() } }
    var activity = false { didSet { updateActivity() } }
    var done = false { didSet { check.isHidden = !done; setAccessibilityHelp(done ? "finished" : nil) } }
    private let check = NSTextField(labelWithString: "✓")
    private let underline = NSView()
    private var soft = NSColor.gray

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 6
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        for v in [dot, underline] { v.wantsLayer = true }
        dot.layer?.cornerRadius = 4.5
        label.lineBreakMode = .byTruncatingTail
        close.isBordered = false
        close.target = self
        close.action = #selector(closeClicked)
        close.setAccessibilityLabel("Close tab")
        check.isHidden = true
        check.toolTip = "Finished while you were away"
        let row = NSStackView(views: [dot, label, check, close])
        row.spacing = 6
        row.edgeInsets = NSEdgeInsets(top: 0, left: 8, bottom: 0, right: 4)
        for v in [row, underline] { v.translatesAutoresizingMaskIntoConstraints = false; addSubview(v) }
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 9), dot.heightAnchor.constraint(equalToConstant: 9),
            label.widthAnchor.constraint(lessThanOrEqualToConstant: 160),
            row.leadingAnchor.constraint(equalTo: leadingAnchor), row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.topAnchor.constraint(equalTo: topAnchor), row.bottomAnchor.constraint(equalTo: bottomAnchor),
            heightAnchor.constraint(equalToConstant: 26),
            underline.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6), underline.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            underline.bottomAnchor.constraint(equalTo: bottomAnchor), underline.heightAnchor.constraint(equalToConstant: 2),
        ])
        let menu = NSMenu()
        menu.addItem(withTitle: "Rename…", action: #selector(renameClicked), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Tab Color…", action: #selector(recolorClicked), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Close Tab", action: #selector(closeClicked), keyEquivalent: "").target = self
        self.menu = menu
    }
    required init?(coder: NSCoder) { fatalError() }

    func apply(_ s: Style) {
        label.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        label.textColor = NSColor(hex: s.fg)
        close.contentTintColor = NSColor(hex: s.fg)
        check.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .bold)
        check.textColor = NSColor(hex: s.accent)
        close.attributedTitle = NSAttributedString(string: "×", attributes: [.foregroundColor: NSColor(hex: s.fg), .font: NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)])
        soft = NSColor(hex: s.fg).withAlphaComponent(0.08)
        updateLook()
    }
    private func updateLook() {
        layer?.backgroundColor = active ? soft.cgColor : .clear
        underline.layer?.backgroundColor = active ? color.cgColor : .clear
        alphaValue = active ? 1 : 0.6
        setAccessibilityValue(active ? "selected" : nil)
    }
    // output in a tab you are not looking at: an agent did something
    private func updateActivity() {
        let on = activity && !active
        dot.layer?.borderWidth = on ? 3 : 0
        dot.layer?.borderColor = color.withAlphaComponent(0.4).cgColor
        dot.layer?.removeAnimation(forKey: "pulse")
        if on && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let a = CABasicAnimation(keyPath: "opacity")
            a.fromValue = 1; a.toValue = 0.35; a.duration = 0.6; a.autoreverses = true; a.repeatCount = .infinity
            dot.layer?.add(a, forKey: "pulse")
        }
    }

    override func mouseDown(with e: NSEvent) { e.clickCount == 2 ? onRename() : onSelect() }
    override func accessibilityPerformPress() -> Bool { onSelect(); return true }
    @objc private func closeClicked() { onClose() }
    @objc private func renameClicked() { onRename() }
    @objc private func recolorClicked() { onRecolor() }
}

/// A terminal with a title strip in its tab color; the strip shows only in "all together" view.
final class Pane: NSView {
    let title = NSTextField(labelWithString: "")
    private let header = NSView()
    private let stripe = NSView()
    private var term: NSView?
    var showsHeader = false { didSet { header.isHidden = !showsHeader; needsLayout = true } }
    var color = NSColor.orange { didSet { stripe.layer?.backgroundColor = color.cgColor; updateBorder() } }
    var active = false { didSet { updateBorder(); title.alphaValue = active ? 1 : 0.65 } }
    var onFocus: () -> Void = {}
    var broadcasting = false { didSet { updateBorder() } }
    private var line = NSColor.gray, accent = NSColor.orange

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.masksToBounds = true
        for v in [header, stripe] { v.wantsLayer = true }
        header.addSubview(stripe)
        header.addSubview(title)
        header.isHidden = true
        addSubview(header)
        title.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
    }
    required init?(coder: NSCoder) { fatalError() }

    func setTerminal(_ t: NSView) { term = t; addSubview(t); addSubview(suggest) } // the list floats above the terminal

    let suggest = SuggestionView()
    /// Shows folder names just under the terminal's cursor (above it when there is no room below).
    func showSuggestions(_ names: [String], preselect: Bool, caret: CGRect, in termView: NSView) {
        suggest.show(names, preselect: preselect)
        let size = suggest.frame.size
        var c = caret == .zero ? NSRect(x: 8, y: size.height + 8, width: 0, height: 0) : convert(caret, from: termView)
        c.origin.x = min(max(4, c.minX), bounds.width - size.width - 4)
        let y = c.minY - size.height - 2 >= 0 ? c.minY - size.height - 2 : c.maxY + 2
        suggest.setFrameOrigin(NSPoint(x: c.minX, y: min(y, bounds.height - size.height)))
    }

    func apply(_ s: Style) {
        suggest.apply(s)
        title.textColor = NSColor(hex: s.fg)
        header.layer?.backgroundColor = NSColor(hex: s.fg).withAlphaComponent(0.06).cgColor
        line = NSColor(hex: s.fg).withAlphaComponent(0.14)
        accent = NSColor(hex: s.accent)
        updateBorder()
    }
    private func updateBorder() {
        // while typing goes to every slice, every slice says so
        layer?.borderWidth = broadcasting ? 2 : showsHeader ? 1 : 0
        layer?.borderColor = (broadcasting ? accent : active ? color : line).cgColor
    }

    override func layout() {
        super.layout()
        let h: CGFloat = showsHeader ? 22 : 0
        header.frame = NSRect(x: 0, y: bounds.height - h, width: bounds.width, height: h)
        stripe.frame = NSRect(x: 0, y: h - 2, width: bounds.width, height: 2)
        title.frame = NSRect(x: 8, y: 3, width: bounds.width - 16, height: 15)
        term?.frame = NSRect(x: 6, y: 0, width: max(0, bounds.width - 6), height: max(0, bounds.height - h - 4))
        updateBorder()
    }
    override func mouseDown(with e: NSEvent) { onFocus() } // clicks on the title strip
}

/// The folder list under the cursor while typing `cd`. ↑↓ choose, Tab fills in the name (to go deeper),
/// Return or a click goes into the highlighted folder, Esc hides. With nothing highlighted, Return runs the line as typed.
final class SuggestionView: NSView {
    private let stack = NSStackView()
    private(set) var names: [String] = []
    var selected = -1 { didSet { restyle() } }
    var onPick: (Int) -> Void = { _ in }
    private var fg = NSColor.white, accent = NSColor.orange
    static let maxRows = 8

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.borderWidth = 1
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 0
        stack.edgeInsets = NSEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)
        addSubview(stack)
        isHidden = true
        setAccessibilityRole(.list)
        setAccessibilityLabel("Folders")
    }
    required init?(coder: NSCoder) { fatalError() }

    func apply(_ s: Style) {
        fg = NSColor(hex: s.fg)
        accent = NSColor(hex: s.accent)
        layer?.backgroundColor = NSColor(hex: s.bg).blended(withFraction: 0.08, of: fg)?.cgColor
        layer?.borderColor = fg.withAlphaComponent(0.2).cgColor
        restyle()
    }

    /// `preselect` highlights the top match, so Return goes there (used once part of a name is typed).
    func show(_ all: [String], preselect: Bool) {
        names = Array(all.prefix(Self.maxRows))
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for n in names { stack.addArrangedSubview(row("▸ " + n + "/")) }
        if all.count > names.count { stack.addArrangedSubview(row("  +\(all.count - names.count) more — keep typing")) }
        selected = preselect && !names.isEmpty ? 0 : -1
        stack.frame.size = stack.fittingSize
        setFrameSize(stack.fittingSize)
        isHidden = false
    }
    func hide() { isHidden = true; names = [] }

    private func row(_ text: String) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        l.wantsLayer = true
        l.layer?.cornerRadius = 4
        return l
    }
    private func restyle() {
        for (i, v) in stack.arrangedSubviews.enumerated() {
            guard let l = v as? NSTextField else { continue }
            let on = i == selected
            l.textColor = i < names.count ? (on ? NSColor(hex: "#ffffff") : fg) : fg.withAlphaComponent(0.5)
            l.layer?.backgroundColor = on ? accent.cgColor : .clear
            l.drawsBackground = false
        }
    }

    override func hitTest(_ p: NSPoint) -> NSView? { frame.contains(p) ? self : nil }
    override func mouseDown(with e: NSEvent) {
        let p = stack.convert(e.locationInWindow, from: nil)
        if let i = stack.arrangedSubviews.firstIndex(where: { $0.frame.contains(p) }), i < names.count { onPick(i) }
    }
}

enum Layout: Int, CaseIterable {
    case single, grid, columns, rows
    var title: String { ["One at a Time", "Grid", "Side by Side", "Stacked"][rawValue] }
}

/// Holds the panes: one at a time, or all of them as a grid, side by side or stacked.
/// Drag a gap between panes to resize them; double-click a gap to make them equal again.
final class PanesView: NSView {
    var panes: [Pane] = [] { didSet { needsLayout = true } }
    var active: Pane? { didSet { needsLayout = true } }
    var mode = Layout.single { didSet { needsLayout = true } }
    let gap: CGFloat = 6
    var colWeights: [CGFloat] = [], rowWeights: [CGFloat] = [] // relative sizes; kept while the pane count fits
    private var colGaps: [CGFloat] = [], rowGaps: [CGFloat] = [] // centers of the draggable gaps
    private var drag: (vertical: Bool, index: Int, last: CGFloat)?

    var shape: (cols: Int, rows: Int) {
        let n = panes.count
        switch mode {
        case .columns: return (n, 1)
        case .rows: return (1, n)
        default:
            let c = Int(Double(n).squareRoot().rounded(.up))
            return (c, (n + c - 1) / c)
        }
    }
    func equalize() { colWeights = []; rowWeights = []; needsLayout = true }

    /// Splits `length` into cells sized by `weights`, with gaps between: (start offset, size) for each.
    private func cells(_ weights: [CGFloat], _ length: CGFloat) -> [(CGFloat, CGFloat)] {
        let unit = (length - gap * CGFloat(weights.count - 1)) / weights.reduce(0, +)
        var at: CGFloat = 0
        return weights.map { w in defer { at += w * unit + gap }; return (at, w * unit) }
    }

    override func layout() {
        super.layout()
        let area = bounds.insetBy(dx: gap, dy: gap)
        colGaps = []; rowGaps = []
        defer { window?.invalidateCursorRects(for: self) }
        guard mode != .single, panes.count > 1 else {
            for p in panes { p.isHidden = p !== active; p.showsHeader = false; p.frame = area }
            return
        }
        let (cols, rows) = shape
        if colWeights.count != cols { colWeights = Array(repeating: 1, count: cols) }
        if rowWeights.count != rows { rowWeights = Array(repeating: 1, count: rows) }
        let xs = cells(colWeights, area.width), ys = cells(rowWeights, area.height)
        colGaps = xs.dropLast().map { area.minX + $0.0 + $0.1 + gap / 2 }
        rowGaps = ys.dropLast().map { area.maxY - $0.0 - $0.1 - gap / 2 } // rows run top to bottom
        for (i, p) in panes.enumerated() {
            let (c, r) = (i % cols, i / cols)
            var f = NSRect(x: area.minX + xs[c].0, y: area.maxY - ys[r].0 - ys[r].1, width: xs[c].1, height: ys[r].1)
            if i == panes.count - 1 { f.size.width = area.maxX - f.minX } // last pane fills the rest of its row
            p.isHidden = false
            p.showsHeader = true
            p.frame = f.integral
        }
    }

    /// Moves the gap after column (or row) `i` by `delta` points, keeping every pane at least 80 points.
    @discardableResult
    func resize(column: Bool, _ i: Int, by delta: CGFloat) -> Bool {
        var w = column ? colWeights : rowWeights
        guard w.indices.contains(i + 1) else { return false }
        let length = (column ? bounds.width : bounds.height) - 2 * gap - gap * CGFloat(w.count - 1)
        let unit = length / w.reduce(0, +), d = delta / unit, minimum = 80 / unit
        guard w[i] + d >= minimum, w[i + 1] - d >= minimum else { return false }
        w[i] += d
        w[i + 1] -= d
        if column { colWeights = w } else { rowWeights = w }
        needsLayout = true
        return true
    }

    // the gaps are the only part of this view not covered by panes, so these events are gap drags
    override func mouseDown(with e: NSEvent) {
        let p = convert(e.locationInWindow, from: nil)
        if let i = colGaps.firstIndex(where: { abs($0 - p.x) <= gap }) { drag = (true, i, p.x) }
        else if let i = rowGaps.firstIndex(where: { abs($0 - p.y) <= gap }) { drag = (false, i, p.y) }
        if e.clickCount == 2, drag != nil { equalize(); drag = nil }
    }
    override func mouseDragged(with e: NSEvent) {
        guard let d = drag else { return }
        let p = convert(e.locationInWindow, from: nil)
        let now = d.vertical ? p.x : p.y
        // dragging a row gap down makes the row above it taller
        if resize(column: d.vertical, d.index, by: d.vertical ? now - d.last : d.last - now) { drag?.last = now }
    }
    override func mouseUp(with e: NSEvent) { drag = nil }
    override func resetCursorRects() {
        for x in colGaps { addCursorRect(NSRect(x: x - gap, y: 0, width: gap * 2, height: bounds.height), cursor: .resizeLeftRight) }
        for y in rowGaps { addCursorRect(NSRect(x: 0, y: y - gap, width: bounds.width, height: gap * 2), cursor: .resizeUpDown) }
    }
}

/// What reopens at the next launch: tabs (name, color, folder), layout, pane sizes, active tab.
/// Running programs can't survive a quit, so each tab comes back as a fresh shell in its folder.
struct Session: Codable {
    struct TabState: Codable, Equatable { var name: String; var color: String; var cwd: String? }
    var tabs: [TabState]
    var active = 0, layout = 0, lastMulti = Layout.grid.rawValue
    var cols: [CGFloat] = [], rows: [CGFloat] = []

    static func load() -> Session? {
        UserDefaults.standard.data(forKey: "session").flatMap { try? JSONDecoder().decode(Session.self, from: $0) }
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "session") }
}

/// The top bar doubles as the window's title bar, so it drags the window.
final class BarView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }
}

// MARK: - The window

@MainActor
final class Pizza: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    var window: NSWindow!
    let panes = PanesView()
    let bar = BarView()
    let tabStack = NSStackView()
    let gridButton = NSButton(title: "▦ layout", target: nil, action: nil)
    let folderButton = NSButton(title: "↳ folder", target: nil, action: nil)
    let broadcastButton = NSButton(title: "⇶ all", target: nil, action: nil)
    var broadcast = false
    let styleButton = NSButton(title: "◐ style", target: nil, action: nil)
    let addButton = NSButton(title: "+", target: nil, action: nil)
    var tabs: [Tab] = []
    var active: Tab?
    var style = Style.load()
    var seq = 0
    var lastMulti = Layout.grid

    func applicationDidFinishLaunching(_ n: Notification) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "Pizza"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.minSize = NSSize(width: 480, height: 300)
        window.delegate = self
        window.setFrameAutosaveName("PizzaWindow")
        if !window.setFrameUsingName("PizzaWindow") { window.center() }

        let root = NSView()
        let barHeight: CGFloat = 38
        bar.frame = NSRect(x: 0, y: 780 - barHeight, width: 1200, height: barHeight)
        bar.autoresizingMask = [.width, .minYMargin]
        panes.frame = NSRect(x: 0, y: 0, width: 1200, height: 780 - barHeight)
        panes.autoresizingMask = [.width, .height]
        root.frame = NSRect(x: 0, y: 0, width: 1200, height: 780)
        root.addSubview(bar)
        root.addSubview(panes)
        window.contentView = root

        barButton(addButton, #selector(newTab), "New tab (⌘T)")
        barButton(gridButton, #selector(showLayoutMenu), "Layout and sizes: all together, side by side, stacked (⌘G toggles)")
        barButton(folderButton, #selector(goToFolder), "Pick a folder to cd into (⌘O)")
        barButton(broadcastButton, #selector(toggleBroadcast), "Type into all slices at once (⇧⌘B)")
        barButton(styleButton, #selector(showStyleMenu), "Colors & font")
        tabStack.spacing = 2
        tabStack.setHuggingPriority(.defaultHigh, for: .horizontal)
        tabStack.setClippingResistancePriority(.defaultLow, for: .horizontal) // shortcut: extra tabs clip off the bar; add scrolling if people run 15+ tabs
        let spacer = BarView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let row = NSStackView(views: [tabStack, addButton, spacer, broadcastButton, folderButton, gridButton, styleButton])
        row.spacing = 4
        row.edgeInsets = NSEdgeInsets(top: 0, left: 78, bottom: 0, right: 8) // room for the window buttons
        row.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: bar.leadingAnchor), row.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            row.topAnchor.constraint(equalTo: bar.topAnchor), row.bottomAnchor.constraint(equalTo: bar.bottomAnchor),
        ])

        NSApp.mainMenu = buildMenu()
        watchInput()
        watchForDone()
        applyStyle()
        if selfTesting || !restore(Session.load()) { newTab() } // the test never touches your saved session
        if selfTesting {
            window.orderFront(nil) // stays in the background, so your real typing can't reach the test
            return selfTest()
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func barButton(_ button: NSButton, _ action: Selector, _ tip: String) {
        button.target = self
        button.action = action
        button.bezelStyle = .recessed
        button.isBordered = false
        button.toolTip = tip
    }

    // MARK: tabs

    /// ⌘T: a new slice in the folder you're working in.
    @objc func newTab() { addTab(folder: active?.cwd) }

    @discardableResult
    func addTab(name: String? = nil, color: NSColor? = nil, folder: String? = nil) -> Tab {
        seq += 1
        let tab = Tab(name: name ?? "shell \(seq)", color: color ?? tabColors[(seq - 1) % tabColors.count])
        tab.button.onSelect = { [weak self, weak tab] in tab.map { self?.select($0) } }
        tab.button.onRename = { [weak self, weak tab] in tab.map { self?.rename($0) } }
        tab.button.onRecolor = { [weak self, weak tab] in tab.map { self?.pickColor(.tab($0)) } }
        tab.button.onClose = { [weak self, weak tab] in tab.map { self?.close($0) } }
        tab.pane.onFocus = tab.button.onSelect
        tab.term.setProcessOutputHandler { [weak self, weak tab] in
            DispatchQueue.main.async {
                guard let tab else { return }
                tab.noteOutput()
                if tab !== self?.active, !tab.activity { tab.activity = true }
            }
        }
        tab.onAttention = { [weak self, weak tab] text in tab.map { self?.attention($0, text) } }
        tab.onDoneChange = { [weak self] in self?.updateBadge() }
        tab.apply(style)
        tabs.append(tab)
        tabStack.addArrangedSubview(tab.button)
        panes.addSubview(tab.pane)
        panes.panes = tabs.map(\.pane)
        select(tab)
        panes.layoutSubtreeIfNeeded()
        tab.start(in: folder)
        return tab
    }

    func select(_ tab: Tab) {
        active = tab
        for t in tabs {
            t.button.active = t === tab
            t.pane.active = t === tab
        }
        tab.activity = false
        tab.done = false
        tab.pane.broadcasting = broadcast
        panes.active = tab.pane
        window.makeFirstResponder(tab.term)
    }

    func close(_ tab: Tab) {
        guard let i = tabs.firstIndex(of: tab) else { return }
        tab.term.terminate()
        tab.button.removeFromSuperview()
        tab.pane.removeFromSuperview()
        tabs.remove(at: i)
        panes.panes = tabs.map(\.pane)
        if tabs.isEmpty { return newTab() } // never an empty window
        if active === tab { select(tabs[min(i, tabs.count - 1)]) }
    }

    func rename(_ tab: Tab) {
        let alert = NSAlert()
        alert.messageText = "Rename tab"
        let field = NSTextField(string: tab.name)
        field.frame = NSRect(x: 0, y: 0, width: 240, height: 24)
        alert.accessoryView = field
        alert.addButton(withTitle: "Rename")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { [weak self] r in
            let name = field.stringValue.trimmingCharacters(in: .whitespaces)
            if r == .alertFirstButtonReturn, !name.isEmpty { tab.name = String(name.prefix(40)) }
            self?.window.makeFirstResponder(tab.term)
        }
    }

    // MARK: layout

    @objc func toggleGrid() { setLayout(panes.mode == .single ? lastMulti : .single) }
    func setLayout(_ m: Layout) {
        if m != .single { lastMulti = m }
        panes.mode = m
        applyStyle()
    }
    @objc func chooseLayout(_ item: NSMenuItem) { Layout(rawValue: item.tag).map(setLayout) }
    @objc func equalSizes() { panes.equalize() }
    @objc func showLayoutMenu() {
        layoutMenu().popUp(positioning: nil, at: NSPoint(x: 0, y: gridButton.bounds.height + 4), in: gridButton)
    }
    func layoutMenu() -> NSMenu {
        let m = NSMenu(title: "Layout")
        for l in Layout.allCases { m.addItem(withTitle: l.title, action: #selector(chooseLayout(_:)), keyEquivalent: "").tag = l.rawValue }
        m.addItem(.separator())
        m.addItem(withTitle: "Equal Sizes", action: #selector(equalSizes), keyEquivalent: "")
        m.addItem(withTitle: "Tip: drag the gap between panes to resize", action: nil, keyEquivalent: "").isEnabled = false
        for i in m.items where i.action != nil { i.target = self }
        return m
    }

    // MARK: folders

    /// Pick a folder in the standard Mac dialog; the active shell cds there.
    @objc func goToFolder() {
        guard let tab = active else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "cd Here"
        panel.directoryURL = tab.cwd.map { URL(fileURLWithPath: $0) }
        panel.beginSheetModal(for: window) { [weak self] r in
            guard r == .OK, let url = panel.url else { return }
            guard Folders.isSafe(url.path) else {
                let a = NSAlert()
                a.messageText = "Pizza won't cd into this folder"
                a.informativeText = "Its path contains a control character (like a line break), which a shell would treat as a keypress."
                a.runModal()
                return
            }
            tab.term.type("\u{15}cd " + Folders.quote(url.path) + "\r") // ^U first clears anything half-typed
            self?.select(tab)
        }
    }

    /// Every key for the active terminal passes here first (SwiftTerm sends keys straight to the shell):
    /// it closes a finished tab, drives the open folder list (↑ ↓ Tab Return Esc), and follows the typed line.
    func watchInput() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            nonisolated(unsafe) let e = event // local monitors run on the main thread
            let handled = MainActor.assumeIsolated { self?.handleKey(e) == true }
            return handled ? nil : event
        }
        // a click inside a terminal (not just its title strip) makes that tab the active one
        NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            nonisolated(unsafe) let e = event
            MainActor.assumeIsolated { self?.focusClickedPane(e) }
            return event
        }
    }
    private func focusClickedPane(_ e: NSEvent) {
        guard e.window === window, let hit = window.contentView?.hitTest(e.locationInWindow),
              let tab = tabs.first(where: { hit.isDescendant(of: $0.pane) }), tab !== active else { return }
        select(tab)
    }
    /// True when the key was used here and must not reach the terminal.
    private func handleKey(_ e: NSEvent) -> Bool {
        if selfTesting && e.timestamp != 0 { return true } // during the test only its own (timestamp 0) keys count
        guard let tab = active, window.firstResponder === tab.term else { return false }
        let mods = e.modifierFlags.intersection([.command, .control, .option])
        if tab.term.dead, !mods.contains(.command) { close(tab); return true }
        let list = tab.pane.suggest
        if !list.isHidden, mods.isEmpty {
            switch e.keyCode {
            case 125: list.selected = min(list.names.count - 1, list.selected + 1); return true
            case 126: list.selected = max(0, list.selected - 1); return true
            case 48: tab.acceptSuggestion(max(0, list.selected), run: false); return true
            case 36 where list.selected >= 0: tab.acceptSuggestion(list.selected, run: true); return true
            case 53: tab.dismissSuggestions(); return true
            default: break
            }
        }
        if broadcast {
            // the active slice gets the key as usual; every other live slice gets the same key
            for t in tabs where t !== tab && !t.term.dead {
                if !mods.contains(.command) { t.term.keyDown(with: e) }
                else if e.charactersIgnoringModifiers == "v" { t.term.paste(self) }
            }
        }
        if mods.contains(.command) {
            if e.charactersIgnoringModifiers == "v" { tab.term.track("\u{1b}") } // pasted text is unknown: stop guessing
        } else if let chars = e.characters {
            tab.term.track(chars)
            DispatchQueue.main.async { tab.refreshSuggestions() }
        }
        return false
    }
    // MARK: type into all slices

    @objc func toggleBroadcast() {
        broadcast.toggle()
        for t in tabs { t.pane.broadcasting = broadcast }
        applyStyle()
    }

    // MARK: done alerts

    /// Every second: a slice that worked and then went quiet is probably an agent that finished or is waiting.
    func watchForDone() {
        if Bundle.main.bundleIdentifier != nil, !selfTesting { UNUserNotificationCenter.current().delegate = self }
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                for t in self.tabs where t.checkQuiet() { self.attention(t, "finished — it went quiet after working") }
            }
        }
    }

    /// Only for slices you aren't looking at (or when Pizza is in the background).
    func attention(_ tab: Tab, _ text: String) {
        guard tab !== active || !NSApp.isActive, tabs.contains(tab) else { return }
        tab.done = true
        if !NSApp.isActive { NSApp.requestUserAttention(.informationalRequest) } // bounces the Dock icon once
        // macOS notifications need the app bundle (not a bare `swift run` binary); the test never posts real ones
        guard Bundle.main.bundleIdentifier != nil, !selfTesting else { return }
        let center = UNUserNotificationCenter.current()
        let id = tab.id, title = "🍕 " + tab.name
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let c = UNMutableNotificationContent()
            c.title = title
            c.body = text
            c.sound = .default
            c.userInfo = ["tab": id]
            center.add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
        }
    }

    func updateBadge() {
        let n = tabs.filter(\.done).count
        NSApp.dockTile.badgeLabel = n > 0 ? "\(n)" : nil
    }

    @objc func closeActive() { active.map(close) }
    @objc func renameActive() { active.map(rename) }
    @objc func recolorActive() { active.map { pickColor(.tab($0)) } }
    @objc func nextTab() { step(1) }
    @objc func prevTab() { step(-1) }
    @objc func goToTab(_ item: NSMenuItem) { if item.tag < tabs.count { select(tabs[item.tag]) } }
    private func step(_ d: Int) {
        guard let a = active, let i = tabs.firstIndex(of: a) else { return }
        select(tabs[(i + d + tabs.count) % tabs.count])
    }

    // MARK: style

    func applyStyle() {
        style.save()
        let bg = NSColor(hex: style.bg), fg = NSColor(hex: style.fg)
        window.backgroundColor = bg
        window.appearance = NSAppearance(named: bg.isDark ? .darkAqua : .aqua)
        broadcastButton.title = broadcast ? "⇶ typing into all" : "⇶ all"
        for b in [addButton, broadcastButton, folderButton, gridButton, styleButton] {
            let lit = (b === gridButton && panes.mode != .single) || (b === broadcastButton && broadcast)
            b.attributedTitle = NSAttributedString(string: b.title, attributes: [
                .foregroundColor: lit ? NSColor(hex: style.accent) : fg,
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)])
        }
        for t in tabs { t.apply(style) }
        if let a = active { select(a) }
    }

    enum ColorTarget { case tab(Tab), bg, fg, accent }
    var colorTarget: ColorTarget?

    func pickColor(_ target: ColorTarget) {
        let p = NSColorPanel.shared
        p.setTarget(nil)
        switch target {
        case .tab(let t): p.color = t.color
        case .bg: p.color = NSColor(hex: style.bg)
        case .fg: p.color = NSColor(hex: style.fg)
        case .accent: p.color = NSColor(hex: style.accent)
        }
        colorTarget = target
        p.showsAlpha = false
        p.isContinuous = true
        p.setTarget(self)
        p.setAction(#selector(colorPicked(_:)))
        p.orderFront(nil)
    }
    @objc func colorPicked(_ p: NSColorPanel) {
        switch colorTarget {
        case .tab(let t): t.color = p.color
        case .bg: style.bg = p.color.hex; applyStyle()
        case .fg: style.fg = p.color.hex; applyStyle()
        case .accent: style.accent = p.color.hex; applyStyle()
        case nil: break
        }
    }
    @objc func pickBackground() { pickColor(.bg) }
    @objc func pickText() { pickColor(.fg) }
    @objc func pickAccent() { pickColor(.accent) }
    @objc func usePreset(_ item: NSMenuItem) {
        let p = Style.themes[item.tag].1
        style.bg = p.bg; style.fg = p.fg; style.accent = p.accent; style.ansi = p.ansi
        applyStyle()
    }
    @objc func useFont(_ item: NSMenuItem) { style.font = item.title; applyStyle() }
    @objc func useCursor(_ item: NSMenuItem) { style.cursor = item.title; applyStyle() }
    @objc func bigger() { style.size = min(28, style.size + 1); applyStyle() }
    @objc func smaller() { style.size = max(9, style.size - 1); applyStyle() }
    @objc func showStyleMenu() {
        styleMenu.popUp(positioning: nil, at: NSPoint(x: 0, y: styleButton.bounds.height + 4), in: styleButton)
    }

    // MARK: menus

    lazy var styleMenu: NSMenu = {
        let m = NSMenu(title: "Style")
        let themes = NSMenu()
        for (i, (name, _)) in Style.themes.enumerated() {
            themes.addItem(withTitle: name, action: #selector(usePreset(_:)), keyEquivalent: "").tag = i
        }
        m.addItem(withTitle: "Theme", action: nil, keyEquivalent: "").submenu = themes
        m.addItem(.separator())
        m.addItem(withTitle: "Background Color…", action: #selector(pickBackground), keyEquivalent: "")
        m.addItem(withTitle: "Text Color…", action: #selector(pickText), keyEquivalent: "")
        m.addItem(withTitle: "Accent Color…", action: #selector(pickAccent), keyEquivalent: "")
        m.addItem(withTitle: "Tab Color…", action: #selector(recolorActive), keyEquivalent: "")
        m.addItem(.separator())
        let fonts = NSMenu()
        for f in Style.monoFamilies { fonts.addItem(withTitle: f, action: #selector(useFont(_:)), keyEquivalent: "") }
        m.addItem(withTitle: "Font", action: nil, keyEquivalent: "").submenu = fonts
        m.addItem(withTitle: "Bigger", action: #selector(bigger), keyEquivalent: "+")
        m.addItem(withTitle: "Smaller", action: #selector(smaller), keyEquivalent: "-")
        let cursors = NSMenu()
        for c in Style.cursors { cursors.addItem(withTitle: c, action: #selector(useCursor(_:)), keyEquivalent: "") }
        m.addItem(withTitle: "Cursor", action: nil, keyEquivalent: "").submenu = cursors
        for item in m.items + themes.items + fonts.items + cursors.items where item.action != nil { item.target = self }
        return m
    }()

    func buildMenu() -> NSMenu {
        let main = NSMenu()
        @discardableResult func top(_ title: String, _ items: [NSMenuItem]) -> NSMenu {
            let m = NSMenu(title: title)
            items.forEach(m.addItem)
            main.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = m
            return m
        }
        func item(_ t: String, _ a: Selector?, _ k: String = "", _ mods: NSEvent.ModifierFlags = .command, target: AnyObject? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: t, action: a, keyEquivalent: k)
            i.keyEquivalentModifierMask = mods
            i.target = target
            return i
        }
        // the terminal itself handles these (its find bar), through the responder chain
        func finder(_ t: String, _ a: NSTextFinder.Action, _ k: String, _ mods: NSEvent.ModifierFlags) -> NSMenuItem {
            let i = item(t, #selector(NSResponder.performTextFinderAction(_:)), k, mods)
            i.tag = a.rawValue
            return i
        }
        top("Pizza", [
            item("About Pizza", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            .separator(),
            item("Hide Pizza", #selector(NSApplication.hide(_:)), "h"),
            item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            .separator(),
            item("Quit Pizza", #selector(NSApplication.terminate(_:)), "q"),
        ])
        top("Edit", [
            item("Copy", #selector(NSText.copy(_:)), "c"),
            item("Paste", #selector(NSText.paste(_:)), "v"),
            item("Select All", #selector(NSText.selectAll(_:)), "a"),
            .separator(),
            finder("Find…", .showFindInterface, "f", .command),
            finder("Find Next", .nextMatch, "g", [.command, .option]),
            finder("Find Previous", .previousMatch, "g", [.command, .option, .shift]),
        ])
        let goTo = NSMenu()
        for n in 1...9 { let i = item("Tab \(n)", #selector(goToTab(_:)), "\(n)", target: self); i.tag = n - 1; goTo.addItem(i) }
        let goItem = NSMenuItem(title: "Go to Tab", action: nil, keyEquivalent: "")
        goItem.submenu = goTo
        let layoutItem = NSMenuItem(title: "Layout", action: nil, keyEquivalent: "")
        layoutItem.submenu = layoutMenu()
        top("Shell", [
            item("New Tab", #selector(newTab), "t", target: self),
            item("Close Tab", #selector(closeActive), "w", target: self),
            item("Rename Tab…", #selector(renameActive), "r", [.command, .shift], target: self),
            .separator(),
            item("Show All Together", #selector(toggleGrid), "g", target: self),
            layoutItem,
            item("Go to Folder…", #selector(goToFolder), "o", target: self),
            item("Type into All Slices", #selector(toggleBroadcast), "b", [.command, .shift], target: self),
            item("Next Tab", #selector(nextTab), "]", target: self),
            item("Previous Tab", #selector(prevTab), "[", target: self),
            goItem,
        ])
        main.addItem(withTitle: "Style", action: nil, keyEquivalent: "").submenu = styleMenu
        let win = top("Window", [
            item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Zoom", #selector(NSWindow.performZoom(_:))),
            item("Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
        ])
        NSApp.windowsMenu = win
        return main
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(toggleGrid): item.state = panes.mode != .single ? .on : .off
        case #selector(toggleBroadcast): item.state = broadcast ? .on : .off
        case #selector(chooseLayout(_:)): item.state = item.tag == panes.mode.rawValue ? .on : .off
        case #selector(usePreset(_:)): let p = Style.themes[item.tag].1; item.state = p.bg == style.bg && p.fg == style.fg && p.accent == style.accent ? .on : .off
        case #selector(useFont(_:)): item.state = item.title == style.font ? .on : .off
        case #selector(useCursor(_:)): item.state = item.title == style.cursor ? .on : .off
        case #selector(goToTab(_:)): return item.tag < tabs.count
        default: break
        }
        return true
    }

    // MARK: quitting

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }

    // closing kills every shell (and any agent running in it), so ask first
    func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply {
        confirmCloseAll() ? .terminateNow : .terminateCancel
    }
    func windowShouldClose(_ w: NSWindow) -> Bool { confirmCloseAll() }
    // also saved whenever you switch to another app, so a crash or force-quit loses little
    func applicationDidResignActive(_ n: Notification) { saveSession() }

    private var closeConfirmed = false // closing the window then quits the app: ask once, not twice
    private func confirmCloseAll() -> Bool {
        if closeConfirmed { return true }
        saveSession() // before the shells stop, while their folders can still be read
        let live = tabs.filter { !$0.term.dead }.count
        guard live > 1, !selfTesting else { closeConfirmed = true; return true }
        let a = NSAlert()
        a.messageText = "Close \(live) terminals?"
        a.informativeText = "Everything running in them will be stopped."
        a.addButton(withTitle: "Close All")
        a.addButton(withTitle: "Cancel")
        closeConfirmed = a.runModal() == .alertFirstButtonReturn
        return closeConfirmed
    }

    // MARK: session

    func currentSession() -> Session {
        let live = tabs.filter { !$0.term.dead }
        var s = Session(tabs: live.map { .init(name: $0.name, color: $0.color.hex, cwd: $0.cwd) })
        s.active = active.flatMap { live.firstIndex(of: $0) } ?? 0
        s.layout = panes.mode.rawValue
        s.lastMulti = lastMulti.rawValue
        s.cols = panes.colWeights
        s.rows = panes.rowWeights
        return s
    }
    func saveSession() { if !selfTesting { currentSession().save() } }

    /// Reopens the saved tabs; false when there is nothing to reopen.
    @discardableResult
    func restore(_ saved: Session?) -> Bool {
        guard let s = saved, !s.tabs.isEmpty else { return false }
        let first = tabs.count
        for t in s.tabs { addTab(name: t.name, color: NSColor(hex: t.color), folder: t.cwd) }
        lastMulti = Layout(rawValue: s.lastMulti) ?? .grid
        setLayout(Layout(rawValue: s.layout) ?? .single)
        panes.colWeights = s.cols
        panes.rowWeights = s.rows
        select(tabs[first + min(max(0, s.active), s.tabs.count - 1)])
        return true
    }

    // MARK: self-test (`Pizza --selftest`): drives the real window end to end, then quits

    func selfTest() {
        func fail(_ m: String) -> Never { print("SELFTEST FAIL: \(m)"); exit(1) }
        if NSColor(hex: "#ff6b35").hex != "#ff6b35" { fail("hex round trip") }
        if Style.themes.contains(where: { $0.1.palette.count != 16 }) { fail("theme palette") }

        // cd suggestions: folders only, prefix match, hidden ones only when asked, escaping
        let tmp = NSTemporaryDirectory() + "pizza-test-\(getpid())"
        for d in ["alpha", "Alpha Two", "beta", ".hidden", "alpha/inner"] { try? FileManager.default.createDirectory(atPath: tmp + "/" + d, withIntermediateDirectories: true) }
        FileManager.default.createFile(atPath: tmp + "/alpha.txt", contents: nil)
        defer { try? FileManager.default.removeItem(atPath: tmp) }
        func names(_ line: String) -> [String] { Folders.suggest(line: line, cwd: tmp)?.names ?? ["<nil>"] }
        if names("cd al") != ["alpha", "Alpha Two"] { fail("suggest al: \(names("cd al"))") }
        if names("cd ") != ["alpha", "Alpha Two", "beta"] { fail("suggest empty: \(names("cd "))") }
        if names("cd .h") != [".hidden"] { fail("suggest hidden") }
        if names("cd alpha/") != ["inner"] || names("cd Alpha\\ T") != ["Alpha Two"] { fail("suggest nested/escaped") }
        if Folders.suggest(line: "cd Alpha\\ T", cwd: tmp)?.delete != 8 { fail("delete count") }
        if names("ls al") != ["<nil>"] { fail("non-cd line") }
        if Folders.escape("Alpha Two") != "Alpha\\ Two" || Folders.escape("a^b=c") != "a\\^b\\=c" { fail("escape") }
        if Folders.quote("it's here") != "'it'\\''s here'" { fail("quote") }
        // a folder name with a line break must never be offered: typing it would run what follows the break
        let evil = "alpha\ntouch \(tmp)/PWNED"
        if (try? FileManager.default.createDirectory(atPath: tmp + "/" + evil, withIntermediateDirectories: false)) != nil,
           names("cd al").contains(evil) { fail("unsafe folder name offered") }
        if Folders.isSafe("ok name") == false || Folders.isSafe("bad\u{1b}[31m") || Folders.isSafe("bad\u{9b}x") { fail("isSafe") }
        if Folders.cwd(of: getpid()) != FileManager.default.currentDirectoryPath { fail("cwd of pid") }

        // resizing: side by side, drag the first gap 100pt right
        newTab(); newTab()
        setLayout(.columns)
        panes.layoutSubtreeIfNeeded()
        let before = tabs.map(\.pane.frame.width)
        if !panes.resize(column: true, 0, by: 100) { fail("resize refused") }
        panes.layoutSubtreeIfNeeded()
        let after = tabs.map(\.pane.frame.width)
        if abs(after[0] - before[0] - 100) > 2 || abs(before[1] - after[1] - 100) > 2 || abs(after[2] - before[2]) > 1 { fail("resize \(before) -> \(after)") }
        if panes.resize(column: true, 0, by: 5000) { fail("resize past minimum") }

        // grid: every pane visible, none overlapping
        setLayout(.grid)
        panes.layoutSubtreeIfNeeded()
        let frames = tabs.map(\.pane.frame)
        if frames.contains(where: { $0.isEmpty }) || tabs.contains(where: { $0.pane.isHidden }) { fail("grid layout \(frames)") }
        for i in 0..<frames.count { for j in i + 1..<frames.count where frames[i].intersects(frames[j]) { fail("panes overlap") } }

        // done detection: a long burst then quiet fires once; a short blip never does
        let probe = Tab(name: "probe", color: .red), t0 = Date()
        probe.noteOutput(at: t0); probe.noteOutput(at: t0 + 6)
        if probe.checkQuiet(now: t0 + 7) { fail("done before it went quiet") }
        if !probe.checkQuiet(now: t0 + 9.5) || probe.checkQuiet(now: t0 + 20) { fail("done should fire exactly once") }
        probe.noteOutput(at: t0 + 30); probe.noteOutput(at: t0 + 31)
        if probe.checkQuiet(now: t0 + 40) { fail("a short burst is not work") }
        // a background slice wanting attention: ✓ + Dock badge, cleared by looking at it
        select(tabs[0])
        attention(tabs[1], "test")
        if !tabs[1].done || NSApp.dockTile.badgeLabel != "1" { fail("attention mark") }
        attention(tabs[0], "test")
        if tabs[0].done && NSApp.isActive { fail("the slice you're looking at got marked") }
        select(tabs[1])
        if tabs[1].done || NSApp.dockTile.badgeLabel != (tabs[0].done ? "1" : nil) { fail("looking at a slice should clear its mark") }
        select(tabs[0])
        if tabs[0].done || NSApp.dockTile.badgeLabel != nil { fail("badge should clear") }
        tabs[2].bellRang(source: tabs[2].term, style: BellStyle.allCases.first!)

        // find: ⌘F's command opens the terminal's find bar
        let findItem = NSMenuItem(title: "Find", action: #selector(NSResponder.performTextFinderAction(_:)), keyEquivalent: "")
        findItem.tag = NSTextFinder.Action.showFindInterface.rawValue
        let hasFindBar = { self.tabs[0].term.subviews.contains { !$0.isHidden && String(describing: type(of: $0)).contains("Find") } }
        tabs[0].term.performTextFinderAction(findItem)
        if !hasFindBar() { fail("find bar did not open") }
        findItem.tag = NSTextFinder.Action.hideFindInterface.rawValue
        tabs[0].term.performTextFinderAction(findItem)
        if hasFindBar() { fail("find bar did not close") }
        if !(NSApp.mainMenu?.items.contains { $0.submenu?.items.contains { $0.title == "Find…" && $0.keyEquivalent == "f" } == true } ?? false) { fail("no ⌘F menu item") }

        // session: saved state comes back, and a restored tab starts in its saved folder
        tabs[1].name = "agent"
        tabs[1].color = NSColor(hex: "#123456")
        let saved = currentSession()
        let decoded = try? JSONDecoder().decode(Session.self, from: JSONEncoder().encode(saved))
        if decoded?.tabs != saved.tabs || decoded?.cols != saved.cols || decoded?.layout != Layout.grid.rawValue { fail("session round trip") }
        if saved.tabs.count != tabs.count || saved.tabs[0].cwd != NSHomeDirectory() { fail("session contents \(saved.tabs)") }
        let count = tabs.count
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath().path
        var withFolder = saved
        withFolder.tabs[0].cwd = folder
        restore(withFolder)
        if tabs.count != count * 2 || tabs[count + 1].name != "agent" || tabs[count + 1].color.hex != "#123456" || panes.mode != .grid { fail("restore") }
        if restore(Session(tabs: [])) { fail("empty session restored") }
        let restoredTab = tabs[count]
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if restoredTab.cwd.map({ URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }) != folder { fail("restored folder: \(restoredTab.cwd ?? "nil") != \(folder)") }
        }

        // typed-line tracking, then a real command through the real shell
        select(tabs[0])
        let term = tabs[0].term
        term.type("cd x\u{7f}y")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            if term.line != "cd y" { fail("line tracking: \(term.line ?? "nil")") }
            // real input events, through the same monitors as your keyboard and mouse
            let target = tabs[1].term
            let mid = target.convert(NSPoint(x: target.bounds.midX, y: target.bounds.midY), to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                NSApp.postEvent(NSEvent.mouseEvent(with: type, location: mid, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                                                   context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!, atStart: false)
            }
            let windowNumber = window.windowNumber
            func key(_ c: String, _ code: UInt16) {
                NSApp.postEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: windowNumber,
                                                 context: nil, characters: c, charactersIgnoringModifiers: c, isARepeat: false, keyCode: code)!, atStart: false)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [self] in
                if active !== tabs[1] { fail("click inside a terminal did not make it active") }
                select(tabs[0])
                term.type("\u{15}")
                key("c", 8); key("d", 2); key(" ", 49)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
                    let list = tabs[0].pane.suggest
                    if term.line != "cd " || list.isHidden || list.names.isEmpty { fail("typing 'cd ' -> line \(term.line ?? "nil"), list hidden \(list.isHidden)") }
                    let first = list.names[0]
                    if !NSRect(origin: .zero, size: tabs[0].pane.bounds.size).contains(list.frame) { fail("list outside its pane \(list.frame)") }
                    key("\u{F701}", 125) // ↓
                    key("\t", 48) // Tab completes
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
                        if list.selected > 0 { fail("↓ moved past the first folder") }
                        if term.line != "cd " + Folders.escape(first) + "/" { fail("Tab gave \(term.line ?? "nil")") }
                        // part of a name + Return: goes into the top match
                        term.type("\u{15}")
                        for c in "cd " + first.prefix(2) { key(String(c), 0) }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
                            if list.isHidden || list.selected != 0 { fail("partial name should highlight the top match") }
                            key("\r", 36)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in
                                let want = URL(fileURLWithPath: NSHomeDirectory() + "/" + first).resolvingSymlinksInPath().path
                                let got = tabs[0].cwd.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }
                                if got != want { term.selectAll(); fail("Return should cd into \(want), shell is in \(got ?? "nil")\nSCREEN:\n\((term.getSelection() ?? "").suffix(600))") }
                                if !list.isHidden { fail("list still open after cd") }
                                if !tabs[2].done { fail("the bell did not mark its slice") }
                                // ⌘T from a slice in ~/<first> opens the new slice there too
                                newTab()
                                let fresh = tabs.last!
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in
                                    let freshDir = fresh.cwd.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }
                                    if freshDir != want { fail("new tab opened in \(freshDir ?? "nil"), not \(want)") }
                                    // type into all slices: `cd /` + Return, typed once, lands in every shell
                                    select(tabs[0])
                                    toggleBroadcast()
                                    if tabs.contains(where: { !$0.pane.broadcasting }) { fail("broadcast border missing") }
                                    for (c, code) in [("c", UInt16(0)), ("d", 0), (" ", 0), ("/", 0), ("\r", 36)] { key(c, code) }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [self] in
                                        let missed = tabs.filter { $0.cwd != "/" }.map(\.name)
                                        if !missed.isEmpty { fail("broadcast missed: \(missed)") }
                                        toggleBroadcast()
                                        if tabs.contains(where: { $0.pane.broadcasting }) { fail("broadcast did not turn off") }
                                        term.type("\u{15}echo pizza-$((6*7))\r")
                                        waitForEcho()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func waitForEcho() {
        func fail(_ m: String) -> Never { print("SELFTEST FAIL: \(m)"); exit(1) }
        let started = Date()
        Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [self] _ in MainActor.assumeIsolated {
            let t = tabs[0].term
            t.selectAll()
            let text = t.getSelection() ?? ""
            t.selectNone()
            if text.contains("pizza-42") {
                if let path = ProcessInfo.processInfo.environment["PIZZA_SHOT"] {
                    let shot = Process.launchedProcess(launchPath: "/usr/sbin/screencapture", arguments: ["-x", "-o", "-l\(window.windowNumber)", path])
                    shot.waitUntilExit()
                }
                print("SELFTEST OK"); exit(0)
            }
            if Date().timeIntervalSince(started) > 15 { fail("no shell output: \(text.suffix(200))") }
        } }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = Pizza()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    app.run()
}
