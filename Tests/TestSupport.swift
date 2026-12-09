import Foundation

nonisolated(unsafe) var failureCount = 0
nonisolated(unsafe) var checkCount = 0

func expect(_ cond: @autoclosure () -> Bool, _ msg: String, file: StaticString = #file, line: UInt = #line) {
    checkCount += 1
    if !cond() {
        failureCount += 1
        print("FAIL \((String(describing: file) as NSString).lastPathComponent):\(line) \(msg)")
    }
}

func makeTempDir() -> URL {
    let u = FileManager.default.temporaryDirectory.appendingPathComponent("clipnest-test-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    return u
}
