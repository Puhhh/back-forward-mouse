// MIT License
// Copyright (c) 2021-2026 LinearMouse

import Foundation

private final class EventThreadResultBox<Value> {
    var value: Value?
}

/// Dedicated run loop for mouse events, matching LinearMouse's event path.
final class EventThread {
    private var thread: Thread?
    private var runLoop: RunLoop?
    private let runLoopReady = DispatchSemaphore(value: 0)

    var isCurrent: Bool {
        Thread.current === thread
    }

    func start() {
        guard thread == nil else {
            return
        }

        let thread = Thread { [weak self] in
            guard let self else {
                return
            }

            let runLoop = RunLoop.current
            runLoop.add(Port(), forMode: .common)
            self.runLoop = runLoop
            runLoopReady.signal()
            CFRunLoopRun()
        }
        thread.name = "com.backforwardmouse.event-thread"
        thread.qualityOfService = .userInteractive
        self.thread = thread
        thread.start()
        runLoopReady.wait()
    }

    func stop() {
        precondition(!isCurrent)
        guard let cfRunLoop = runLoop?.getCFRunLoop() else {
            return
        }

        let done = DispatchSemaphore(value: 0)
        CFRunLoopPerformBlock(cfRunLoop, CFRunLoopMode.commonModes.rawValue) { [weak self] in
            self?.thread?.cancel()
            self?.thread = nil
            self?.runLoop = nil
            CFRunLoopStop(cfRunLoop)
            done.signal()
        }
        CFRunLoopWakeUp(cfRunLoop)
        done.wait()
    }

    func performAndWait<T>(_ block: @escaping () -> T) -> T? {
        if isCurrent {
            return block()
        }

        guard let cfRunLoop = runLoop?.getCFRunLoop() else {
            return nil
        }

        let done = DispatchSemaphore(value: 0)
        let result = EventThreadResultBox<T>()
        CFRunLoopPerformBlock(cfRunLoop, CFRunLoopMode.commonModes.rawValue) {
            result.value = block()
            done.signal()
        }
        CFRunLoopWakeUp(cfRunLoop)
        done.wait()
        return result.value
    }
}
