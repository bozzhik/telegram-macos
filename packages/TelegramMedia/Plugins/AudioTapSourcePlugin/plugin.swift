import Foundation
import PackagePlugin

@main struct AudioTapSourcePlugin: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) throws -> [Command] {
        let name = "MediaPlayerAudioFeatureTap.swift"
        let package = context.package.directory.string.split(whereSeparator: { "\\/".contains($0) }).map(String.init)
        let source = Path((package.dropLast(2) + ["submodules", "telegram-ios", "submodules", "MediaPlayer", "Sources", name]).joined(separator: "\\"))
        guard FileManager.default.fileExists(atPath: source.string) else {
            Diagnostics.error("\(source.string) is missing. tools/engine/README.md tells how to get submodules/telegram-ios.")
            return []
        }
        let output = context.pluginWorkDirectory.appending(name)
        return [.buildCommand(displayName: "Copying \(name) from telegram-ios", executable: try context.tool(named: "AudioTapSourceCopy").path,
                              arguments: [source.string, output.string], inputFiles: [source], outputFiles: [output])]
    }
}
