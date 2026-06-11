import Foundation

extension Foundation.Bundle {
    static let module: Bundle = {
        let mainPath = Bundle.main.bundleURL.appendingPathComponent("ADHDKiller_ADHDKiller.bundle").path
        let buildPath = "/Users/dewanshshukla/Desktop/Personal/experiments/adhd-killer/.build/arm64-apple-macosx/debug/ADHDKiller_ADHDKiller.bundle"

        let preferredBundle = Bundle(path: mainPath)

        guard let bundle = preferredBundle ?? Bundle(path: buildPath) else {
            // Users can write a function called fatalError themselves, we should be resilient against that.
            Swift.fatalError("could not load resource bundle: from \(mainPath) or \(buildPath)")
        }

        return bundle
    }()
}