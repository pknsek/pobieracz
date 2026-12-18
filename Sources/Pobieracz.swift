import SwiftUI
import AppKit

@main
struct PobieraczApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene {
        Window("Pobieracz", id: "main") { ContentView() }
            .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

// MARK: - Narzędzia (yt-dlp, ffmpeg, ffprobe, deno)

/// Narzędzia są w paczce aplikacji (Contents/Resources/bin). Przy pierwszym uruchomieniu
/// kopiujemy je do ~/Library/Application Support/Pobieracz/bin, żeby yt-dlp mógł się sam aktualizować.
enum Tools {
    static let dir: URL = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Pobieracz/bin", isDirectory: true)

    static var ytdlp: String? {
        [dir.appendingPathComponent("yt-dlp").path, "/opt/homebrew/bin/yt-dlp", "/usr/local/bin/yt-dlp"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static var usesBundled: Bool { ytdlp?.hasPrefix(dir.path) == true }

    static var environment: [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = dir.path + ":/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        return env
    }

    static func install() throws {
        let fm = FileManager.default
        guard let src = Bundle.main.resourceURL?.appendingPathComponent("bin"),
              fm.fileExists(atPath: src.path) else { return }
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "0"
        let marker = dir.appendingPathComponent(".version")
        let installed = try? String(contentsOf: marker, encoding: .utf8)
        for name in try fm.contentsOfDirectory(atPath: src.path) where !name.hasPrefix(".") {
            let target = dir.appendingPathComponent(name)
            if fm.fileExists(atPath: target.path) {
                // yt-dlp aktualizuje się sam — nie nadpisujemy go starszą wersją z paczki
                if installed == version || name == "yt-dlp" { continue }
                try fm.removeItem(at: target)
            }
            try fm.copyItem(at: src.appendingPathComponent(name), to: target)
        }
        unquarantine()
        try version.write(to: marker, atomically: true, encoding: .utf8)
    }

    /// Pliki pobrane z internetu macOS oznacza kwarantanną — zdejmujemy ją z naszych narzędzi.
    static func unquarantine() {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return }
        for name in names where !name.hasPrefix(".") {
            let p = dir.appendingPathComponent(name).path
            removexattr(p, "com.apple.quarantine", 0)
            chmod(p, 0o755)
        }
    }
}

// MARK: - Pobieranie

final class Downloader: ObservableObject {
    static let idle = "Wklej link i kliknij Pobierz"
    @Published var status = Downloader.idle
    @Published var progress: Double? = nil
    @Published var busy = false
    @Published var preparing = false
    @Published var lastFile: URL? = nil
    @Published var doneCount = 0
    var lastLink = ""

    private var process: Process?
    private var buffers = ["", ""]
    private var lastError: String?
    private var cancelled = false
    private var prepared = false

    static let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]

    func prepare() {
        guard !prepared else { return }
        prepared = true
        preparing = true
        status = "Przygotowuję aplikację…"
        DispatchQueue.global(qos: .userInitiated).async {
            var failure: String? = nil
            do { try Tools.install() } catch { failure = error.localizedDescription }
            DispatchQueue.main.async {
                self.preparing = false
                if let failure = failure {
                    self.status = "Nie udało się przygotować narzędzi: " + failure
                } else {
                    self.status = Downloader.idle
                    self.updateYtdlp(force: false)
                }
            }
        }
    }

    /// Raz dziennie (i po każdym błędzie) aktualizuje yt-dlp, bo YouTube często coś zmienia.
    func updateYtdlp(force: Bool, then message: String? = nil) {
        let key = "lastYtdlpUpdate"
        let now = Date().timeIntervalSince1970
        guard Tools.usesBundled, let bin = Tools.ytdlp, !preparing, !busy,
              force || now - UserDefaults.standard.double(forKey: key) > 86_400 else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: bin)
        p.arguments = ["-U"]
        p.environment = Tools.environment
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        let previous = status
        p.terminationHandler = { proc in
            Tools.unquarantine()
            DispatchQueue.main.async {
                self.preparing = false
                if proc.terminationStatus == 0 { UserDefaults.standard.set(now, forKey: key) }
                self.status = message ?? previous
            }
        }
        do { try p.run() } catch { return }
        preparing = true
        status = "Aktualizuję yt-dlp…"
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { if p.isRunning { p.terminate() } }
    }

    func start(url: String, format: String, folder: URL) {
        let link = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !link.isEmpty, !busy, !preparing else { return }
        guard let bin = Tools.ytdlp else {
            status = "Nie znaleziono yt-dlp — zainstaluj aplikację ponownie."
            return
        }
        Tools.unquarantine()

        let p = Process()
        p.executableURL = URL(fileURLWithPath: bin)
        p.arguments = [
            "-t", format, "--no-playlist", "--no-mtime",
            "--newline", "--progress", "--color", "never",
            "-P", folder.path,
            "-o", "%(title)s.%(ext)s",
            "--print", "after_move:filepath",
            link,
        ]
        p.environment = Tools.environment

        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        for (i, pipe) in [out, err].enumerated() {
            pipe.fileHandleForReading.readabilityHandler = { [weak self] h in
                let d = h.availableData
                guard !d.isEmpty, let s = String(data: d, encoding: .utf8) else { return }
                DispatchQueue.main.async { self?.consume(s, i) }
            }
        }
        p.terminationHandler = { [weak self] proc in
            let tails = [out, err].map { pipe -> String in
                pipe.fileHandleForReading.readabilityHandler = nil
                return String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            }
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.consume(tails[0], 0)
                self.consume(tails[1], 1)
                self.flush()
                self.finished(proc)
            }
        }

        buffers = ["", ""]
        lastError = nil
        lastFile = nil
        cancelled = false
        do {
            try p.run()
        } catch {
            status = "Nie udało się uruchomić yt-dlp: \(error.localizedDescription)"
            return
        }
        process = p
        lastLink = link
        busy = true
        progress = nil
        status = "Łączę…"
    }

    func cancel() {
        cancelled = true
        process?.terminate()
    }

    private func consume(_ chunk: String, _ i: Int) {
        buffers[i] += chunk
        var parts = buffers[i].components(separatedBy: CharacterSet(charactersIn: "\r\n"))
        buffers[i] = parts.removeLast()
        parts.forEach(handle)
    }

    private func flush() {
        buffers.forEach(handle)
        buffers = ["", ""]
    }

    private func handle(_ raw: String) {
        let line = raw.trimmingCharacters(in: .whitespaces)
        guard !line.isEmpty else { return }
        if line.hasPrefix("[download]"),
           let r = line.range(of: #"\d+(\.\d+)?%"#, options: .regularExpression),
           let pct = Double(line[r].dropLast()) {
            progress = pct / 100
            status = pct >= 100 ? "Kończę…" : "Pobieram… \(Int(pct))%"
        } else if line.hasPrefix("/") {
            lastFile = URL(fileURLWithPath: line)
        } else if line.hasPrefix("ERROR:") {
            lastError = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
        }
    }

    private func finished(_ proc: Process) {
        busy = false
        process = nil
        progress = nil
        if cancelled {
            status = "Anulowano"
        } else if proc.terminationStatus == 0 {
            status = "Gotowe: " + (lastFile?.lastPathComponent ?? "plik zapisany")
            doneCount += 1
            NSSound(named: "Glass")?.play()
        } else {
            lastFile = nil
            let msg = "Błąd: " + (lastError ?? "nieznany")
            status = msg
            updateYtdlp(force: true, then: msg + "\nSprawdziłem aktualizacje — spróbuj jeszcze raz.")
        }
    }
}

// MARK: - Aktualizacje aplikacji

/// Sprawdza na GitHubie, czy jest nowsza wersja aplikacji (numer builda w tagu v1.0.N).
final class UpdateChecker: ObservableObject {
    @Published var newVersion: String? = nil
    static let api = URL(string: "https://api.github.com/repos/pknsek/pobieracz/releases/latest")!
    static let download = URL(string: "https://github.com/pknsek/pobieracz/releases/latest/download/Pobieracz.dmg")!
    private var checked = false

    func check() {
        guard !checked else { return }
        checked = true
        let current = Int((Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "") ?? 0
        var req = URLRequest(url: UpdateChecker.api)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: req) { data, _, _ in
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String,
                  let last = tag.split(separator: ".").last,
                  let latest = Int(last), latest > current else { return }
            DispatchQueue.main.async { self.newVersion = String(tag.dropFirst()) }
        }.resume()
    }
}

// MARK: - Okno

struct ContentView: View {
    @StateObject private var dl = Downloader()
    @StateObject private var updater = UpdateChecker()
    @State private var url = ""
    @AppStorage("format") private var format = "mp3"
    @AppStorage("folder") private var folderPath = ""

    /// Wybrany folder docelowy (domyślnie Pobrane; jeśli wybrany folder zniknął — też Pobrane).
    private var folder: URL {
        var isDir: ObjCBool = false
        if !folderPath.isEmpty, FileManager.default.fileExists(atPath: folderPath, isDirectory: &isDir), isDir.boolValue {
            return URL(fileURLWithPath: folderPath)
        }
        return Downloader.downloads
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let v = updater.newVersion {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.blue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Dostępna nowa wersja \(v)").font(.headline)
                        Text("Pobierz, zamknij Pobieracz, otwórz pobrany plik i przeciągnij aplikację do Aplikacji (wybierz „Zastąp”).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Button("Pobierz aktualizację") { NSWorkspace.shared.open(UpdateChecker.download) }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.blue.opacity(0.12)))
            }
            HStack {
                TextField("Wklej link (YouTube, Instagram, TikTok…)", text: $url)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { dl.start(url: url, format: format, folder: folder) }
                Button { pasteFromClipboard(force: true) } label: {
                    Image(systemName: "doc.on.clipboard")
                }
                .help("Wklej ze schowka")
            }
            HStack(spacing: 10) {
                Picker("", selection: $format) {
                    Text("MP3").tag("mp3")
                    Text("MP4").tag("mp4")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Spacer()
                Menu {
                    Button("Otwórz w Finderze") { NSWorkspace.shared.open(folder) }
                    Button("Zmień folder…") { chooseFolder() }
                    if !folderPath.isEmpty {
                        Button("Przywróć Pobrane") { folderPath = "" }
                    }
                } label: {
                    Label(FileManager.default.displayName(atPath: folder.path), systemImage: "folder")
                }
                .fixedSize()
                .help("Folder, do którego trafiają pliki")
                if dl.busy {
                    Button("Anuluj") { dl.cancel() }
                } else {
                    Button("Pobierz") { dl.start(url: url, format: format, folder: folder) }
                        .keyboardShortcut(.defaultAction)
                        .disabled(dl.preparing || url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            if dl.busy || dl.preparing {
                if let p = dl.progress {
                    ProgressView(value: p)
                } else {
                    ProgressView().progressViewStyle(.linear)
                }
            }
            HStack(alignment: .top) {
                Text(dl.status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .textSelection(.enabled)
                Spacer()
                if let f = dl.lastFile, !dl.busy {
                    Button("Pokaż w Finderze") { NSWorkspace.shared.activateFileViewerSelecting([f]) }
                        .buttonStyle(.link)
                        .font(.caption)
                }
            }
        }
        .padding(16)
        .frame(width: 480)
        .onAppear {
            dl.prepare()
            updater.check()
            pasteFromClipboard(force: false)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            pasteFromClipboard(force: false)
        }
        .onChange(of: dl.doneCount) { _ in url = "" }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = folder
        panel.prompt = "Wybierz"
        panel.message = "Gdzie zapisywać pobrane pliki?"
        if panel.runModal() == .OK, let picked = panel.url { folderPath = picked.path }
    }

    /// Wkleja link ze schowka, jeśli pole jest puste i ten link nie był już pobierany.
    private func pasteFromClipboard(force: Bool) {
        guard let s = NSPasteboard.general.string(forType: .string)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              s.hasPrefix("http") else { return }
        if force || (url.isEmpty && !dl.busy && s != dl.lastLink) { url = s }
    }
}
