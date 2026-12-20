import AppKit
import Darwin

let files = FileManager.default
let opensLibrary = Bundle.main.bundleIdentifier == "local.deadlock.windows-steam"
let appName = opensLibrary ? "Windows Steam" : "Deadlock"
let runtime = files.homeDirectoryForCurrentUser.appendingPathComponent(
    "Library/Application Support/Deadlock Launcher", isDirectory: true
)
let drive = runtime.appendingPathComponent("prefix/drive_c", isDirectory: true)
let steamDirectories = ["Program Files (x86)", "Program Files"].map {
    drive.appendingPathComponent("\($0)/Steam", isDirectory: true)
}
let steamExecutables = steamDirectories.flatMap { directory in
    ["steam.exe", "Steam.exe"].map { directory.appendingPathComponent($0) }
}

func isWindowsExecutable(_ url: URL) -> Bool {
    guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
    defer { try? handle.close() }
    do {
        guard let header = try handle.read(upToCount: 64), header.count == 64,
              header.starts(with: [0x4d, 0x5a]) else { return false }
        let offset = header[60..<64].enumerated().reduce(UInt64(0)) { offset, byte in
            offset | (UInt64(byte.element) << (8 * byte.offset))
        }
        guard offset >= 64 else { return false }
        try handle.seek(toOffset: offset)
        return try handle.read(upToCount: 4) == Data([0x50, 0x45, 0, 0])
    } catch {
        return false
    }
}

func showLaunchError(_ message: String) -> Never {
    let app = NSApplication.shared
    app.activate()

    let alert = NSAlert()
    alert.alertStyle = .warning
    alert.messageText = "\(appName) couldn’t start"
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    alert.runModal()
    exit(EXIT_FAILURE)
}

guard let runner = Bundle.main.url(forResource: "run-wine", withExtension: "sh"),
      let idleMonitor = Bundle.main.url(forResource: "stop-idle-steam", withExtension: "sh"),
      files.isExecutableFile(atPath: runner.path)
else {
    showLaunchError("A launcher component is missing. Run the installer from the README to repair it.")
}
guard let steamExecutable = steamExecutables.first(where: isWindowsExecutable) else {
    showLaunchError("Windows Steam is missing from the local Wine setup. Run the installer from the README to repair it.")
}

let steamDirectory = steamExecutable.deletingLastPathComponent()
let steam = "C:\\" + steamDirectory.deletingLastPathComponent().lastPathComponent + "\\Steam\\" + steamExecutable.lastPathComponent
let game = steamDirectory.appendingPathComponent("steamapps/common/Deadlock/game/bin/win64/deadlock.exe")
let gameInstalled = files.isReadableFile(atPath: game.path)
let steamArguments: [String]
if opensLibrary {
    steamArguments = ["--", "steam://open/games"]
} else if gameInstalled {
    steamArguments = ["-applaunch", "1422450", "-dx11"]
} else {
    steamArguments = ["steam://install/1422450"]
}

let logURL = runtime.appendingPathComponent("launcher.log")
let logDescriptor = open(logURL.path, O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW, 0o600)
guard logDescriptor >= 0 else {
    showLaunchError("Couldn’t open the launch log at \(logURL.path).")
}
let log = FileHandle(fileDescriptor: logDescriptor, closeOnDealloc: true)

func steamIsRunning() -> Bool? {
    let probe = Process()
    probe.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
    probe.arguments = ["-w", "-t", "-a", "-d", "txt", "--", steamExecutable.path]
    probe.standardOutput = FileHandle.nullDevice
    let errors = Pipe()
    probe.standardError = errors
    do {
        try probe.run()
    } catch {
        return nil
    }
    let diagnostics = errors.fileHandleForReading.readDataToEndOfFile()
    probe.waitUntilExit()
    guard probe.terminationReason == .exit else { return nil }
    if probe.terminationStatus == 0 { return true }
    return probe.terminationStatus == 1 && diagnostics.isEmpty ? false : nil
}

let launchLockURL = runtime.appendingPathComponent("steam-launch.lock")
let launchLock = open(launchLockURL.path, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0o600)
guard launchLock >= 0 else {
    showLaunchError("Couldn’t coordinate access to the Windows Steam session.")
}

func showSessionError(_ message: String) -> Never {
    close(launchLock)
    showLaunchError(message)
}

defer { close(launchLock) }
let lockDeadline = ProcessInfo.processInfo.systemUptime + 8
while flock(launchLock, LOCK_EX | LOCK_NB) != 0 {
    guard errno == EWOULDBLOCK || errno == EINTR,
          ProcessInfo.processInfo.systemUptime < lockDeadline else {
        showSessionError("Windows Steam is busy starting or stopping. Try opening the app again in a moment.")
    }
    Thread.sleep(forTimeInterval: 0.1)
}
guard futimens(launchLock, nil) == 0 else {
    showSessionError("Couldn’t record the Windows Steam launch request.")
}

let keepOpen = runtime.appendingPathComponent("steam-keep-open")
var monitorSteam = opensLibrary
if opensLibrary {
    do {
        try Data().write(to: keepOpen, options: .atomic)
    } catch {
        showSessionError("Couldn’t keep the Windows Steam Library open. \(error.localizedDescription)")
    }
} else if gameInstalled && steamIsRunning() == false {
    // A recent Library request may still be starting the Steam process.
    if let marker = try? keepOpen.resourceValues(forKeys: [.contentModificationDateKey]),
       let modified = marker.contentModificationDate,
       Date().timeIntervalSince(modified) >= 30 {
        try? files.removeItem(at: keepOpen)
    }
    monitorSteam = !files.fileExists(atPath: keepOpen.path)
}

let launcher = Process()
var wineEnvironment = ProcessInfo.processInfo.environment
wineEnvironment["WINDOWS_STEAM_RUNTIME"] = runtime.path
launcher.environment = wineEnvironment
launcher.executableURL = runner
launcher.arguments = [steam, "-cef-disable-gpu"] + steamArguments
launcher.currentDirectoryURL = steamDirectory
launcher.standardInput = FileHandle.nullDevice
launcher.standardOutput = log
launcher.standardError = log

let finished = DispatchSemaphore(value: 0)
launcher.terminationHandler = { _ in finished.signal() }

do {
    try launcher.run()
} catch {
    showSessionError("Couldn’t open the local Wine runtime. \(error.localizedDescription)")
}

// Catch immediate failures without waiting for the Steam session to end.
if finished.wait(timeout: .now() + 2) == .success {
    guard launcher.terminationReason == .exit, launcher.terminationStatus == 0 else {
        showSessionError("Wine exited with code \(launcher.terminationStatus). Check \(logURL.path) for details.")
    }
}

if monitorSteam {
    let wineServer = runtime.appendingPathComponent("engine-10/wswine.bundle/bin/wineserver")
    let monitorLock = opensLibrary ? "steam-library-watch.lock" : "steam-idle.lock"
    let monitor = Process()
    monitor.environment = wineEnvironment
    monitor.executableURL = URL(fileURLWithPath: "/usr/bin/lockf")
    monitor.arguments = [
        "-s", "-k", "-t", opensLibrary ? "10" : "0", runtime.appendingPathComponent(monitorLock).path,
        "/bin/sh", idleMonitor.path,
        opensLibrary ? "library" : "deadlock", "watch", runner.path, steam,
        steamExecutable.path, game.path, wineServer.path,
        launchLockURL.path, keepOpen.path,
    ]
    monitor.standardInput = FileHandle.nullDevice
    monitor.standardOutput = log
    monitor.standardError = log

    do {
        try monitor.run()
    } catch {
        let message = "Couldn’t monitor the Windows Steam session. \(error.localizedDescription)\n"
        try? log.write(contentsOf: Data(message.utf8))
    }
}
