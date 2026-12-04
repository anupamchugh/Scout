//
//  BackgroundRefresh.swift
//  Scout
//
//  Feeds refresh while Scout is closed: on iOS through BGAppRefreshTask (the system picks the moment, at most
//  about hourly), on the Mac with a timer while the app runs. Refresh only stores public feed posts; it ranks,
//  drafts and sends nothing.
//

import Foundation
#if os(iOS)
import BackgroundTasks
#endif

enum BackgroundRefresh {
    /// Listed under BGTaskSchedulerPermittedIdentifiers in project.yml.
    static let identifier = "com.anupamchugh.scout.refresh"
    /// The earliest the next refresh may run; feed caches last 15 minutes, Medium feeds change a few times an hour.
    static let interval: TimeInterval = 60 * 60

    #if os(iOS)
    /// Asks iOS for the next refresh. Called at launch and at the end of every refresh, so one is always pending.
    static func schedule(now: Date = .now) {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = now.addingTimeInterval(interval)
        try? BGTaskScheduler.shared.submit(request)
    }
    #endif

    /// The Mac's refresh loop: every `interval` while the window is open. Cancelled with the window's task.
    @MainActor
    static func runTimer(_ model: ScoutModel, interval: TimeInterval = interval) async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(interval))
            guard !Task.isCancelled else { return }
            await model.refreshFeeds()
        }
    }
}
