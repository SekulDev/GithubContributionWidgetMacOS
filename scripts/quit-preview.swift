import AppKit

guard let appPath = CommandLine.arguments.dropFirst().first,
    let bundleID = Bundle(path: appPath)?.bundleIdentifier,
    bundleID.hasSuffix(".dev")
else {
    FileHandle.standardError.write(Data("Expected a Debug app bundle.\n".utf8))
    exit(EXIT_FAILURE)
}

let runningApps = NSRunningApplication.runningApplications(
    withBundleIdentifier: bundleID)
for app in runningApps {
    app.terminate()
}

let deadline = Date().addingTimeInterval(10)
while runningApps.contains(where: { !$0.isTerminated }) {
    guard Date() < deadline else {
        FileHandle.standardError.write(
            Data("The Debug app did not quit within 10 seconds.\n".utf8))
        exit(EXIT_FAILURE)
    }
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
}
