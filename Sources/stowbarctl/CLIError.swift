import Foundation

enum CLIError: Error {
    case usage(String)
    case notFound(String)
    case runtime(String)

    var message: String {
        switch self {
        case .usage(let message), .notFound(let message), .runtime(let message):
            return message
        }
    }

    var exitCode: Int32 {
        switch self {
        case .usage:
            return 2
        case .notFound:
            return 3
        case .runtime:
            return 1
        }
    }
}
