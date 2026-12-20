import AppKit

@MainActor
final class Installer: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private enum State { case ready, installing, failed, complete }

    private let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 620, height: 425),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered,
        defer: false
    )
    private let heading = NSTextField(labelWithString: "Windows Steam Setup")
    private let summary = NSTextField(wrappingLabelWithString: "Install or repair Windows Steam on this Mac.")
    private let phase = NSTextField(wrappingLabelWithString: "Ready to start")
    private let spinner = NSProgressIndicator()
    private let downloadProgress = NSProgressIndicator()
    private let details = NSTextView()
    private let scroll = NSScrollView()
    private let quitItem = NSMenuItem(title: "Quit Windows Steam Setup", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    private lazy var primaryButton = button("Install or Repair", #selector(runPrimaryAction))
    private lazy var logButton = button("Show Log", #selector(showLog))
    private lazy var closeButton = button("Close", #selector(closeWindow))

    private var state = State.ready
    private var process: Process?
    private var logPoll: Timer?
    private var transcript: URL?
    private var transcriptReader: FileHandle?
    private var pendingOutput = Data()
    private var reportedFailure: String?

    private let userFolder = FileManager.default.homeDirectoryForCurrentUser
    private var installedApp: URL { userFolder.appendingPathComponent("Applications/Windows Steam.app") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMenu()
        configureWindow()
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        state == .installing ? .terminateCancel : .terminateNow
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        discardTranscript()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool { state != .installing }

    private func configureMenu() {
        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Windows Steam Setup")
        appMenu.autoenablesItems = false
        quitItem.target = NSApplication.shared
        appMenu.addItem(quitItem)
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu

        let menu = NSMenu()
        menu.addItem(appItem)
        menu.addItem(editItem)
        NSApplication.shared.mainMenu = menu
    }

    private func configureWindow() {
        window.title = "Windows Steam Setup"
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 510, height: 365)

        heading.font = .systemFont(ofSize: 25, weight: .semibold)
        summary.font = .systemFont(ofSize: 13)
        summary.textColor = .secondaryLabelColor
        phase.font = .systemFont(ofSize: 13, weight: .medium)
        phase.setContentCompressionResistancePriority(.required, for: .vertical)

        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        spinner.setAccessibilityLabel("Installation in progress")

        downloadProgress.style = .bar
        downloadProgress.controlSize = .small
        downloadProgress.isIndeterminate = false
        downloadProgress.minValue = 0
        downloadProgress.maxValue = 100
        downloadProgress.isHidden = true
        downloadProgress.setAccessibilityLabel("Download progress")

        details.isEditable = false
        details.isSelectable = true
        details.isHorizontallyResizable = false
        details.isVerticallyResizable = true
        details.autoresizingMask = [.width]
        details.textContainerInset = NSSize(width: 11, height: 8)
        details.textContainer?.widthTracksTextView = true
        details.setAccessibilityLabel("Installation details")
        scroll.borderType = .bezelBorder
        scroll.hasVerticalScroller = true
        scroll.documentView = details
        scroll.setContentHuggingPriority(.defaultLow, for: .vertical)

        let statusRow = NSStackView(views: [spinner, phase])
        statusRow.orientation = .horizontal
        statusRow.alignment = .centerY
        statusRow.spacing = 8
        spinner.widthAnchor.constraint(equalToConstant: 16).isActive = true
        spinner.heightAnchor.constraint(equalToConstant: 16).isActive = true

        primaryButton.keyEquivalent = "\r"
        logButton.isHidden = true
        let buttons = NSStackView(views: [closeButton, NSView(), logButton, primaryButton])
        buttons.orientation = .horizontal
        buttons.alignment = .centerY
        buttons.spacing = 8

        let stack = NSStackView(views: [heading, summary, statusRow, downloadProgress, scroll, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 11
        stack.setCustomSpacing(21, after: summary)
        stack.setCustomSpacing(17, after: scroll)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        window.contentView = content
        let detailsHeight = scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 140)
        detailsHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -28),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 25),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -23),
            summary.widthAnchor.constraint(equalTo: stack.widthAnchor),
            statusRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            downloadProgress.widthAnchor.constraint(equalTo: stack.widthAnchor),
            scroll.widthAnchor.constraint(equalTo: stack.widthAnchor),
            detailsHeight,
            buttons.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        appendDetails(["Setup activity will appear here."])
    }

    private func button(_ title: String, _ action: Selector) -> NSButton {
        NSButton(title: title, target: self, action: action)
    }

    @objc private func closeWindow() { window.performClose(nil) }

    @objc private func showLog() {
        guard let transcript else { return }
        if !NSWorkspace.shared.open(transcript) {
            NSWorkspace.shared.activateFileViewerSelecting([transcript])
        }
    }

    @objc private func runPrimaryAction() {
        switch state {
        case .ready, .failed: beginInstall()
        case .complete: openSteam()
        case .installing: break
        }
    }

    private func beginInstall() {
        discardTranscript()
        details.string = ""
        pendingOutput.removeAll(keepingCapacity: true)
        reportedFailure = nil

        do {
            let files = FileManager.default
            let directory = files.temporaryDirectory.appendingPathComponent("windows-steam-setup-\(UUID())", isDirectory: true)
            try files.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            let url = directory.appendingPathComponent("Setup.log")
            transcript = url
            try Data().write(to: url, options: .withoutOverwriting)
            transcriptReader = try FileHandle(forReadingFrom: url)
            guard let script = Bundle.main.url(forResource: "install", withExtension: "sh"),
                  let archive = Bundle.main.url(forResource: "Windows-Steam-Mac", withExtension: "zip") else {
                finishInstall(success: false, message: "This copy is missing setup files. Download the Windows Steam Installer again.")
                return
            }

            let worker = Process()
            worker.executableURL = URL(fileURLWithPath: "/bin/bash")
            worker.arguments = [script.path, "--archive", archive.path]
            worker.currentDirectoryURL = Bundle.main.resourceURL
            worker.standardInput = FileHandle.nullDevice
            let writer = try FileHandle(forWritingTo: url)
            defer { try? writer.close() }
            // A file lets us display the worker's exit without waiting for every Wine descendant to close stdout.
            worker.standardOutput = writer
            worker.standardError = writer
            worker.terminationHandler = { [weak self] finished in
                let success = finished.terminationReason == .exit && finished.terminationStatus == 0
                let code = finished.terminationStatus
                DispatchQueue.main.async { [weak self] in
                    self?.finishInstall(success: success, message: success ? nil : "Setup exited with code \(code). Open the log for this attempt and try again.")
                }
            }
            setInstalling()
            process = worker
            try worker.run()
            let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.readOutput() }
            }
            RunLoop.main.add(timer, forMode: .common)
            logPoll = timer
        } catch {
            finishInstall(success: false, message: "Couldn’t start setup. \(error.localizedDescription)")
        }
    }

    private func setInstalling() {
        state = .installing
        phase.stringValue = "Preparing setup…"
        spinner.startAnimation(nil)
        logButton.isHidden = true
        primaryButton.title = "Installing…"
        primaryButton.isEnabled = false
        closeButton.isEnabled = false
        quitItem.isEnabled = false
        window.standardWindowButton(.closeButton)?.isEnabled = false
    }

    private func finishInstall(success: Bool, message: String?) {
        logPoll?.invalidate()
        logPoll = nil
        readOutput(final: true)
        try? transcriptReader?.close()
        transcriptReader = nil
        process = nil
        spinner.stopAnimation(nil)
        downloadProgress.isHidden = true
        closeButton.isEnabled = true
        quitItem.isEnabled = true
        window.standardWindowButton(.closeButton)?.isEnabled = true
        primaryButton.isEnabled = true
        logButton.isHidden = !(transcript.map { FileManager.default.isReadableFile(atPath: $0.path) } ?? false)

        let appAvailable = FileManager.default.fileExists(atPath: installedApp.path)
        if success && appAvailable {
            state = .complete
            phase.stringValue = "Windows Steam is ready"
            primaryButton.title = "Open Windows Steam"
        } else {
            state = .failed
            primaryButton.title = "Try Again"
            if let reportedFailure {
                phase.stringValue = reportedFailure
            } else {
                let explanation = success ? "Windows Steam.app is missing from your Applications folder. Try setup again." :
                    (message ?? "Setup couldn’t finish. Open the log for this attempt and try again.")
                phase.stringValue = explanation
                appendDetails([explanation])
                if let transcript, let writer = try? FileHandle(forWritingTo: transcript) {
                    defer { try? writer.close() }
                    if (try? writer.seekToEnd()) != nil {
                        try? writer.write(contentsOf: Data(("\n" + explanation + "\n").utf8))
                    }
                }
            }
        }
    }

    private func readOutput(final: Bool = false) {
        guard let reader = transcriptReader else { return }
        while let data = try? reader.read(upToCount: 32_768), !data.isEmpty {
            pendingOutput.append(data)
            if !final { break }
        }

        var start = pendingOutput.startIndex
        var lines: [String] = []
        for index in pendingOutput.indices where pendingOutput[index] == 10 || pendingOutput[index] == 13 {
            lines.append(String(decoding: pendingOutput[start..<index], as: UTF8.self))
            start = pendingOutput.index(after: index)
        }
        if final && start < pendingOutput.endIndex {
            lines.append(String(decoding: pendingOutput[start...], as: UTF8.self))
            start = pendingOutput.endIndex
        }
        pendingOutput.removeSubrange(..<start)
        let failurePrefix = "Windows Steam setup: "
        let phasePrefixes = ["Opening ", "Downloading ", "Preparing ", "Installing ", "Copying ", "Building ", "Verifying ", "Extracting "]
        var activity: [String] = []
        for rawLine in lines {
            let line = rawLine.replacingOccurrences(of: "\u{001B}\\[[0-?]*[ -/]*[@-~]", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasSuffix("%"),
               let percentage = Double(line.dropLast().drop(while: { $0 == "#" || $0.isWhitespace })),
               (0...100).contains(percentage) {
                if phase.stringValue.hasPrefix("Downloading ") {
                    downloadProgress.doubleValue = percentage
                    downloadProgress.isHidden = false
                }
                continue
            }
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            if reportedFailure == nil, line.hasPrefix(failurePrefix) {
                reportedFailure = String(line.dropFirst(failurePrefix.count))
            }
            if phasePrefixes.contains(where: { line.hasPrefix($0) }) {
                phase.stringValue = line
                downloadProgress.isHidden = true
            }
            activity.append(line)
        }
        appendDetails(activity)
    }

    private func appendDetails(_ lines: [String]) {
        guard !lines.isEmpty, let storage = details.textStorage else { return }
        let followOutput = scroll.contentView.bounds.maxY >= details.bounds.maxY - 30
        storage.append(NSAttributedString(string: lines.joined(separator: "\n") + "\n", attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
            .foregroundColor: NSColor.labelColor,
        ]))
        if storage.length > 120_000 {
            let cutoff = (storage.string as NSString).range(of: "\n", options: [], range: NSRange(location: 10_000, length: 10_000))
            if cutoff.location != NSNotFound { storage.deleteCharacters(in: NSRange(location: 0, length: NSMaxRange(cutoff))) }
        }
        if followOutput { details.scrollRangeToVisible(NSRange(location: storage.length, length: 0)) }
    }

    private func discardTranscript() {
        try? transcriptReader?.close()
        transcriptReader = nil
        if let transcript { try? FileManager.default.removeItem(at: transcript.deletingLastPathComponent()) }
        transcript = nil
    }

    private func openSteam() {
        primaryButton.isEnabled = false
        NSWorkspace.shared.openApplication(at: installedApp, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, error in
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if let error {
                    self.primaryButton.isEnabled = true
                    self.phase.stringValue = "Windows Steam couldn’t open"
                    self.appendDetails([error.localizedDescription])
                } else {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let installer = Installer()
    app.setActivationPolicy(.regular)
    app.delegate = installer
    withExtendedLifetime(installer) { app.run() }
}
