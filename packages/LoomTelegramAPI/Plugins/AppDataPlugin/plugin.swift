import Foundation
import PackagePlugin

@main
struct AppDataPlugin: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) throws -> [Command] {
        let packages = parent(context.package.directory)
        let tools = parent(packages).appending("tools")
        let bindings = tools.appending("loom-bindings")
        let catalog = packages.appending("LoomTelegram", "Sources", "LoomTelegram", "Resources", "TelegramLibraries.json")
        let output = context.pluginWorkDirectory.appending("AppData.swift")
        let python = try python()
        return [.buildCommand(displayName: "Generating typed Loom app data bindings", executable: python.executable,
                              arguments: python.options + ["-B", bindings.string, "--app-data", catalog.string, output.string],
                              inputFiles: [bindings, tools.appending("loom_app_data.py"), tools.appending("l10n_generate.py"), catalog], outputFiles: [output])]
    }

    #if os(Windows)
    private func parent(_ path: Path) -> Path {
        guard let end = path.string.lastIndex(where: { $0 == "\\" || $0 == "/" }) else { return path }
        return Path(String(path.string[..<end]))
    }

    private func python() throws -> (executable: Path, options: [String]) {
        let search = ProcessInfo.processInfo.environment.first { $0.key.uppercased() == "PATH" }?.value ?? ""
        let folders = search.split(separator: ";").filter { !$0.contains("WindowsApps") }
        guard let executable = folders.map({ "\($0)\\python.exe" }).first(where: FileManager.default.isExecutableFile) else { throw MissingPython() }
        return (Path(executable), ["-X", "utf8"])
    }

    private struct MissingPython: Error, CustomStringConvertible {
        var description: String { "AppDataPlugin found no python.exe in PATH" }
    }
    #else
    private func parent(_ path: Path) -> Path { path.removingLastComponent() }

    private func python() throws -> (executable: Path, options: [String]) { (Path("/usr/bin/python3"), []) }
    #endif
}
