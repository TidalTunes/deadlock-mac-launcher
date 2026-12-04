import AppKit
import Darwin

let files = FileManager.default
let runtime = files.homeDirectoryForCurrentUser.appendingPathComponent(
    "Library/Application Support/Deadlock Launcher", isDirectory: true
)
let drive = runtime.appendingPathComponent("prefix/drive_c", isDirectory: true)
let steamDirectories = ["Program Files (x86)", "Program Files"].map {
    drive.appendingPathComponent("\($0)/Steam", isDirectory: true)
}

func showLaunchError(_ message: String) -> Never {
    let app = NSApplication.shared
    app.activate()

    let alert = NSAlert()
    alert.alertStyle = .warning
    alert.messageText = "Deadlock couldn’t start"
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    alert.runModal()
    exit(EXIT_FAILURE)
}

guard let runner = Bundle.main.url(forResource: "run-wine", withExtension: "sh"),
      let idleMonitor = Bundle.main.url(forResource: "stop-idle-steam", withExtension: "sh"),
      files.isExecutableFile(atPath: runner.path)
else {
    showLaunchError("A component of the Deadlock launcher is missing. Rebuild the application from the workspace.")
}
guard let steamDirectory = steamDirectories.first(where: {
    files.isReadableFile(atPath: $0.appendingPathComponent("steam.exe").path)
}) else {
    showLaunchError("The Windows Steam client is missing from the local Deadlock setup.")
}

let steam = "C:\\" + steamDirectory.deletingLastPathComponent().lastPathComponent + "\\Steam\\steam.exe"
let steamExecutable = steamDirectory.appendingPathComponent("steam.exe")
let game = steamDirectory.appendingPathComponent("steamapps/common/Deadlock/game/bin/win64/deadlock.exe")
let gameInstalled = files.isReadableFile(atPath: game.path)
let steamArguments = gameInstalled
    ? ["-applaunch", "1422450", "-dx11"]
    : ["steam://install/1422450"]

let logURL = runtime.appendingPathComponent("launcher.log")
let logDescriptor = open(logURL.path, O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW, 0o600)
guard logDescriptor >= 0 else {
    showLaunchError("Couldn’t open the launch log at \(logURL.path).")
}
let log = FileHandle(fileDescriptor: logDescriptor, closeOnDealloc: true)

let launcher = Process()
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
    showLaunchError("Couldn’t open the local Wine runtime. \(error.localizedDescription)")
}

// Catch immediate failures without waiting for the Steam session to end.
if finished.wait(timeout: .now() + 2) == .success {
    guard launcher.terminationReason == .exit, launcher.terminationStatus == 0 else {
        showLaunchError("Wine exited with code \(launcher.terminationStatus). Check \(logURL.path) for details.")
    }
}

if gameInstalled {
    let monitor = Process()
    monitor.executableURL = URL(fileURLWithPath: "/usr/bin/lockf")
    monitor.arguments = [
        "-s", "-k", "-t", "0", runtime.appendingPathComponent("steam-idle.lock").path,
        "/bin/sh", idleMonitor.path,
        runner.path, steam, steamExecutable.path, game.path,
    ]
    monitor.standardInput = FileHandle.nullDevice
    monitor.standardOutput = log
    monitor.standardError = log

    do {
        try monitor.run()
    } catch {
        let message = "Couldn’t monitor Deadlock’s Steam session. \(error.localizedDescription)\n"
        try? log.write(contentsOf: Data(message.utf8))
    }
}
