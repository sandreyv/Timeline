import Foundation

public enum TimelineNodeKind: String, Codable, CaseIterable, Identifiable {
    case area
    case project
    case task
    case subtask

    public var id: String { rawValue }
}

public struct TimelineNode: Identifiable, Equatable {
    public var id: String
    public var sourceID: UUID
    public var kind: TimelineNodeKind
    public var title: String
    public var subtitle: String
    public var areaID: UUID?
    public var projectID: UUID?
    public var taskID: UUID?
    public var parentTaskID: UUID?
    public var interval: DateInterval?
    public var weight: Int
    public var depth: Int
    public var colorHex: String
    public var isCompleted: Bool

    public init(
        sourceID: UUID,
        kind: TimelineNodeKind,
        title: String,
        subtitle: String = "",
        areaID: UUID? = nil,
        projectID: UUID? = nil,
        taskID: UUID? = nil,
        parentTaskID: UUID? = nil,
        interval: DateInterval? = nil,
        weight: Int = 1,
        depth: Int = 0,
        colorHex: String = "#4D8BFF",
        isCompleted: Bool = false
    ) {
        self.id = "\(kind.rawValue)-\(sourceID.uuidString)"
        self.sourceID = sourceID
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.areaID = areaID
        self.projectID = projectID
        self.taskID = taskID
        self.parentTaskID = parentTaskID
        self.interval = interval
        self.weight = max(1, weight)
        self.depth = depth
        self.colorHex = colorHex
        self.isCompleted = isCompleted
    }

    public var startDate: Date? {
        interval?.start
    }

    public var endDate: Date? {
        interval?.end
    }
}

public struct TimelineProjection: Equatable {
    public var scope: TimelineScope
    public var activeBounds: DateInterval?
    public var visibleInterval: DateInterval
    public var nodes: [TimelineNode]
    public var undatedNodes: [TimelineNode]

    public init(
        scope: TimelineScope,
        activeBounds: DateInterval?,
        visibleInterval: DateInterval,
        nodes: [TimelineNode],
        undatedNodes: [TimelineNode]
    ) {
        self.scope = scope
        self.activeBounds = activeBounds
        self.visibleInterval = visibleInterval
        self.nodes = nodes
        self.undatedNodes = undatedNodes
    }
}

public extension TimelineAnalyzer {
    static func projection(
        in scope: TimelineScope,
        document: TimelineDocument,
        zoom: TimelineZoom,
        now: Date,
        calendar: Calendar = .current,
        includeCompleted: Bool = true
    ) -> TimelineProjection {
        let scopedProjects = projects(in: scope, document: document)
        let projectIDs = Set(scopedProjects.map(\.id))
        let scopedTasks = document.tasks
            .filter { projectIDs.contains($0.projectID) }
            .filter { includeCompleted || !$0.isCompleted }

        let activeBounds = activeBounds(for: scopedTasks)
        let visibleInterval = visibleInterval(zoom: zoom, activeBounds: activeBounds, now: now, calendar: calendar)

        let areasByID = Dictionary(uniqueKeysWithValues: document.areas.map { ($0.id, $0) })
        let projectsByID = Dictionary(uniqueKeysWithValues: document.projects.map { ($0.id, $0) })

        var datedNodes: [TimelineNode] = []
        var undatedNodes: [TimelineNode] = []

        for area in visibleAreas(scope: scope, projects: scopedProjects, document: document) {
            let areaProjectIDs = scopedProjects.filter { $0.areaID == area.id }.map(\.id)
            let areaTasks = scopedTasks.filter { areaProjectIDs.contains($0.projectID) }
            let interval = derivedOpenInterval(for: areaTasks)
            let node = TimelineNode(
                sourceID: area.id,
                kind: .area,
                title: area.name,
                subtitle: "Area",
                areaID: area.id,
                interval: interval,
                weight: max(1, areaTasks.filter { !$0.isCompleted }.count),
                depth: 0,
                colorHex: area.colorHex
            )
            append(node, datedNodes: &datedNodes, undatedNodes: &undatedNodes)
        }

        for project in scopedProjects {
            let projectTasks = scopedTasks.filter { $0.projectID == project.id }
            let area = areasByID[project.areaID]
            let interval = derivedOpenInterval(for: projectTasks)
            let node = TimelineNode(
                sourceID: project.id,
                kind: .project,
                title: project.title,
                subtitle: area?.name ?? "Project",
                areaID: project.areaID,
                projectID: project.id,
                interval: interval,
                weight: max(1, projectTasks.filter { !$0.isCompleted }.count),
                depth: 1,
                colorHex: project.colorHex,
                isCompleted: project.status == .completed
            )
            append(node, datedNodes: &datedNodes, undatedNodes: &undatedNodes)
        }

        for task in scopedTasks {
            let project = projectsByID[task.projectID]
            let area = project.flatMap { areasByID[$0.areaID] }
            let interval = taskInterval(task)
            let isSubtask = task.parentTaskID != nil
            let weight = isSubtask ? 1 : self.weight(for: task.id, tasks: scopedTasks).weight
            let node = TimelineNode(
                sourceID: task.id,
                kind: isSubtask ? .subtask : .task,
                title: task.title,
                subtitle: project.map { "\(area?.name ?? "Area") / \($0.title)" } ?? "Task",
                areaID: project?.areaID,
                projectID: task.projectID,
                taskID: task.id,
                parentTaskID: task.parentTaskID,
                interval: interval,
                weight: weight,
                depth: isSubtask ? 3 : 2,
                colorHex: project?.colorHex ?? area?.colorHex ?? "#4D8BFF",
                isCompleted: task.isCompleted
            )
            append(node, datedNodes: &datedNodes, undatedNodes: &undatedNodes)
        }

        return TimelineProjection(
            scope: scope,
            activeBounds: activeBounds,
            visibleInterval: visibleInterval,
            nodes: datedNodes.sorted(by: nodeSort),
            undatedNodes: undatedNodes.sorted(by: nodeSort)
        )
    }

    private static func append(
        _ node: TimelineNode,
        datedNodes: inout [TimelineNode],
        undatedNodes: inout [TimelineNode]
    ) {
        if node.interval == nil {
            undatedNodes.append(node)
        } else {
            datedNodes.append(node)
        }
    }

    private static func visibleAreas(
        scope: TimelineScope,
        projects: [TimelineProject],
        document: TimelineDocument
    ) -> [TimelineArea] {
        switch scope {
        case .all:
            return document.areas
                .sorted {
                    if $0.sortOrder == $1.sortOrder {
                        return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                    }
                    return $0.sortOrder < $1.sortOrder
                }
        case .area(let areaID):
            return document.areas.filter { $0.id == areaID }
        case .project(let projectID):
            guard let project = document.projects.first(where: { $0.id == projectID }) else {
                return []
            }
            return document.areas.filter { $0.id == project.areaID }
        }
    }

    private static func derivedOpenInterval(for tasks: [TimelineTask]) -> DateInterval? {
        let datedOpenTasks = tasks.filter { !$0.isCompleted && $0.hasDateRange }
        let starts = datedOpenTasks.compactMap(\.effectiveStartDate)
        let ends = datedOpenTasks.compactMap(\.effectiveEndDate)
        guard let start = starts.min(), let end = ends.max() else {
            return nil
        }
        return DateInterval(start: start, end: max(end, start.addingTimeInterval(60 * 60 * 24)))
    }

    private static func taskInterval(_ task: TimelineTask) -> DateInterval? {
        guard let start = task.effectiveStartDate, let end = task.effectiveEndDate else {
            return nil
        }
        return DateInterval(start: start, end: max(end, start.addingTimeInterval(60 * 60 * 18)))
    }

    private static func nodeSort(_ lhs: TimelineNode, _ rhs: TimelineNode) -> Bool {
        switch (lhs.startDate, rhs.startDate) {
        case let (left?, right?) where left != right:
            return left < right
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            if lhs.depth != rhs.depth {
                return lhs.depth < rhs.depth
            }
            if lhs.kind != rhs.kind {
                return kindRank(lhs.kind) < kindRank(rhs.kind)
            }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
    }

    private static func kindRank(_ kind: TimelineNodeKind) -> Int {
        switch kind {
        case .area:
            return 0
        case .project:
            return 1
        case .task:
            return 2
        case .subtask:
            return 3
        }
    }
}
