import Foundation

public struct TimelineTaskWeight: Equatable {
    public var taskID: UUID
    public var descendantCount: Int
    public var weight: Int

    public init(taskID: UUID, descendantCount: Int, weight: Int) {
        self.taskID = taskID
        self.descendantCount = descendantCount
        self.weight = weight
    }
}

public enum TimelineAnalyzer {
    public static func projects(in scope: TimelineScope, document: TimelineDocument) -> [TimelineProject] {
        let projects: [TimelineProject]
        switch scope {
        case .all:
            projects = document.projects
        case .area(let areaID):
            projects = document.projects.filter { $0.areaID == areaID }
        case .project(let projectID):
            projects = document.projects.filter { $0.id == projectID }
        }

        return projects.sorted {
            if $0.sortOrder == $1.sortOrder {
                return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
            return $0.sortOrder < $1.sortOrder
        }
    }

    public static func tasks(
        in scope: TimelineScope,
        document: TimelineDocument,
        includeCompleted: Bool = true
    ) -> [TimelineTask] {
        let projectIDs = Set(projects(in: scope, document: document).map(\.id))
        return document.tasks
            .filter { projectIDs.contains($0.projectID) }
            .filter { includeCompleted || !$0.isCompleted }
            .sorted(by: taskSort)
    }

    public static func children(of taskID: UUID, tasks: [TimelineTask]) -> [TimelineTask] {
        tasks.filter { $0.parentTaskID == taskID }.sorted(by: taskSort)
    }

    public static func topLevelTasks(in tasks: [TimelineTask]) -> [TimelineTask] {
        tasks.filter { $0.parentTaskID == nil }.sorted(by: taskSort)
    }

    public static func descendantCount(for taskID: UUID, tasks: [TimelineTask]) -> Int {
        var visited: Set<UUID> = [taskID]
        return descendantCount(for: taskID, tasks: tasks, visited: &visited)
    }

    private static func descendantCount(for taskID: UUID, tasks: [TimelineTask], visited: inout Set<UUID>) -> Int {
        let directChildren = children(of: taskID, tasks: tasks)
        var total = 0
        for child in directChildren {
            guard visited.insert(child.id).inserted else { continue }
            total += 1 + descendantCount(for: child.id, tasks: tasks, visited: &visited)
        }
        return total
    }

    public static func weight(for taskID: UUID, tasks: [TimelineTask]) -> TimelineTaskWeight {
        let descendants = descendantCount(for: taskID, tasks: tasks)
        return TimelineTaskWeight(taskID: taskID, descendantCount: descendants, weight: 1 + descendants)
    }

    public static func projectWeight(projectID: UUID, tasks: [TimelineTask]) -> Int {
        tasks.filter { $0.projectID == projectID && !$0.isCompleted }.count
    }

    public static func activeBounds(for tasks: [TimelineTask]) -> DateInterval? {
        let datedOpenTasks = tasks.filter { !$0.isCompleted && $0.hasDateRange }
        let starts = datedOpenTasks.compactMap(\.effectiveStartDate)
        let ends = datedOpenTasks.compactMap(\.effectiveEndDate)
        guard let minStart = starts.min(), let maxEnd = ends.max() else {
            return nil
        }
        let end = max(maxEnd, minStart.addingTimeInterval(60 * 60 * 24))
        return DateInterval(start: minStart, end: end)
    }

    public static func visibleInterval(
        zoom: TimelineZoom,
        activeBounds: DateInterval?,
        now: Date,
        calendar: Calendar = .current
    ) -> DateInterval {
        let startOfToday = calendar.startOfDay(for: now)

        guard let dayCount = zoom.dayCount else {
            let fallbackEnd = calendar.date(byAdding: .day, value: 30, to: startOfToday) ?? startOfToday.addingTimeInterval(60 * 60 * 24 * 30)
            guard let activeBounds else {
                return DateInterval(start: startOfToday, end: fallbackEnd)
            }

            let paddedStart = calendar.date(byAdding: .day, value: -2, to: calendar.startOfDay(for: activeBounds.start)) ?? activeBounds.start
            let paddedEnd = calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: activeBounds.end)) ?? activeBounds.end
            return DateInterval(start: paddedStart, end: max(paddedEnd, paddedStart.addingTimeInterval(60 * 60 * 24)))
        }

        let end = calendar.date(byAdding: .day, value: dayCount, to: startOfToday) ?? startOfToday.addingTimeInterval(TimeInterval(dayCount) * 60 * 60 * 24)
        return DateInterval(start: startOfToday, end: end)
    }

    public static func clampedPosition(for date: Date, in interval: DateInterval) -> Double {
        let duration = max(interval.duration, 1)
        let raw = date.timeIntervalSince(interval.start) / duration
        return min(max(raw, 0), 1)
    }

    private static func taskSort(_ lhs: TimelineTask, _ rhs: TimelineTask) -> Bool {
        switch (lhs.effectiveEndDate, rhs.effectiveEndDate) {
        case let (left?, right?) where left != right:
            return left < right
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            if lhs.sortOrder == rhs.sortOrder {
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return lhs.sortOrder < rhs.sortOrder
        }
    }
}
