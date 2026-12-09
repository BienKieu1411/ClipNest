//
//  RecordingPause.swift
//  Temporarily stop recording, or skip just the next copy.
//

import Foundation

struct RecordingPause: Equatable {
    /// `.distantFuture` means "until resumed".
    var until: Date? = nil
    var ignoreNext = false

    func isPaused(now: Date = Date()) -> Bool {
        until.map { now < $0 } ?? false
    }

    /// True when the copy that just happened must not be recorded.
    /// A pause never consumes `ignoreNext`.
    mutating func consumeIfSkipping(now: Date = Date()) -> Bool {
        if isPaused(now: now) { return true }
        if ignoreNext {
            ignoreNext = false
            return true
        }
        return false
    }
}
