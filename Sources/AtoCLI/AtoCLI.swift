import Darwin
import Foundation

@main
enum AtoCLIMain {
    static func main() async {
        let result = await UsageCLI.run(arguments: Array(CommandLine.arguments.dropFirst()))
        print(result.output)
        exit(result.exitCode)
    }
}
