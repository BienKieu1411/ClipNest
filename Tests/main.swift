import Foundation

runCaptureFilterTests()
runClipboardStoreTests()

print(failureCount == 0 ? "ALL PASSED (\(checkCount) checks)" : "\(failureCount) FAILED of \(checkCount) checks")
exit(failureCount == 0 ? 0 : 1)
