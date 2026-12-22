import Foundation

extension Runner {
    func readTextInput(
        commandName: String,
        arguments: [String],
        useStdin: Bool
    ) throws -> String {
        if useStdin {
            guard arguments.isEmpty else {
                throw CLIError.usage("Use either --stdin or a text argument, not both.")
            }

            guard let stdinText = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) else {
                throw CLIError.runtime("Unable to decode stdin as UTF-8.")
            }
            return stdinText
        }

        guard !arguments.isEmpty else {
            throw CLIError.usage("\(commandName) requires text or --stdin.")
        }

        return arguments.joined(separator: " ")
    }
}
