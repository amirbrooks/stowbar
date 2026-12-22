import Foundation

@main
struct StowbarCLI {
    static func main() {
        do {
            try Runner(arguments: Array(CommandLine.arguments.dropFirst())).run()
        } catch let error as CLIError {
            CLIOutput.write(error.message, to: .standardError)
            Foundation.exit(error.exitCode)
        } catch {
            CLIOutput.write("Unexpected error: \(error.localizedDescription)", to: .standardError)
            Foundation.exit(1)
        }
    }
}
