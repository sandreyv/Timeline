import Foundation

public enum TimelineAssistantRole: String, Codable, Equatable {
    case user
    case assistant
    case system
}

public struct TimelineAssistantMessage: Identifiable, Codable, Equatable {
    public var id: UUID
    public var role: TimelineAssistantRole
    public var text: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        role: TimelineAssistantRole,
        text: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.createdAt = createdAt
    }
}

public enum TimelineAssistantScopeKind: String, Codable, Equatable {
    case all
    case area
    case project
}

public struct TimelineAssistantScopeSnapshot: Codable, Equatable {
    public var kind: TimelineAssistantScopeKind
    public var id: UUID?
    public var title: String

    public init(kind: TimelineAssistantScopeKind, id: UUID?, title: String) {
        self.kind = kind
        self.id = id
        self.title = title
    }
}

public struct TimelineAssistantAreaSnapshot: Identifiable, Codable, Equatable {
    public var id: UUID
    public var name: String
    public var symbolName: String
    public var colorHex: String
    public var projectCount: Int
    public var openTaskCount: Int

    public init(id: UUID, name: String, symbolName: String, colorHex: String, projectCount: Int, openTaskCount: Int) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.colorHex = colorHex
        self.projectCount = projectCount
        self.openTaskCount = openTaskCount
    }
}

public struct TimelineAssistantProjectSnapshot: Identifiable, Codable, Equatable {
    public var id: UUID
    public var areaID: UUID
    public var title: String
    public var status: ProjectStatus
    public var notes: String
    public var colorHex: String
    public var openTaskCount: Int

    public init(id: UUID, areaID: UUID, title: String, status: ProjectStatus, notes: String, colorHex: String, openTaskCount: Int) {
        self.id = id
        self.areaID = areaID
        self.title = title
        self.status = status
        self.notes = notes
        self.colorHex = colorHex
        self.openTaskCount = openTaskCount
    }
}

public struct TimelineAssistantTaskSnapshot: Identifiable, Codable, Equatable {
    public var id: UUID
    public var projectID: UUID
    public var parentTaskID: UUID?
    public var title: String
    public var notes: String
    public var startDate: Date?
    public var dueDate: Date?
    public var isCompleted: Bool
    public var tags: [String]
    public var descendantCount: Int

    public init(
        id: UUID,
        projectID: UUID,
        parentTaskID: UUID?,
        title: String,
        notes: String,
        startDate: Date?,
        dueDate: Date?,
        isCompleted: Bool,
        tags: [String],
        descendantCount: Int
    ) {
        self.id = id
        self.projectID = projectID
        self.parentTaskID = parentTaskID
        self.title = title
        self.notes = notes
        self.startDate = startDate
        self.dueDate = dueDate
        self.isCompleted = isCompleted
        self.tags = tags
        self.descendantCount = descendantCount
    }
}

public struct TimelineAssistantSnapshot: Codable, Equatable {
    public var generatedAt: Date
    public var scope: TimelineAssistantScopeSnapshot
    public var displayLevel: TimelineDisplayLevel
    public var visibleStartDate: Date
    public var visibleEndDate: Date
    public var activeStartDate: Date?
    public var activeEndDate: Date?
    public var areas: [TimelineAssistantAreaSnapshot]
    public var projects: [TimelineAssistantProjectSnapshot]
    public var tasks: [TimelineAssistantTaskSnapshot]

    public init(
        generatedAt: Date = Date(),
        scope: TimelineAssistantScopeSnapshot,
        displayLevel: TimelineDisplayLevel,
        visibleStartDate: Date,
        visibleEndDate: Date,
        activeStartDate: Date?,
        activeEndDate: Date?,
        areas: [TimelineAssistantAreaSnapshot],
        projects: [TimelineAssistantProjectSnapshot],
        tasks: [TimelineAssistantTaskSnapshot]
    ) {
        self.generatedAt = generatedAt
        self.scope = scope
        self.displayLevel = displayLevel
        self.visibleStartDate = visibleStartDate
        self.visibleEndDate = visibleEndDate
        self.activeStartDate = activeStartDate
        self.activeEndDate = activeEndDate
        self.areas = areas
        self.projects = projects
        self.tasks = tasks
    }
}

public struct TimelineAssistantRequest: Codable, Equatable {
    public var threadID: UUID
    public var message: String
    public var history: [TimelineAssistantMessage]
    public var snapshot: TimelineAssistantSnapshot

    public init(threadID: UUID, message: String, history: [TimelineAssistantMessage], snapshot: TimelineAssistantSnapshot) {
        self.threadID = threadID
        self.message = message
        self.history = history
        self.snapshot = snapshot
    }
}

public struct TimelineAssistantResponse: Codable, Equatable {
    public var message: TimelineAssistantMessage
    public var proposals: [TimelineMutationProposal]
    public var warnings: [String]

    public init(message: TimelineAssistantMessage, proposals: [TimelineMutationProposal] = [], warnings: [String] = []) {
        self.message = message
        self.proposals = proposals
        self.warnings = warnings
    }
}

public struct TimelineMutationProposal: Identifiable, Codable, Equatable {
    public var id: String
    public var title: String
    public var summary: String
    public var operations: [TimelineMutationOperation]

    public init(
        id: String = UUID().uuidString,
        title: String,
        summary: String = "",
        operations: [TimelineMutationOperation]
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.operations = operations
    }
}

public enum TimelineMutationOperationKind: String, Codable, Equatable {
    case createArea
    case createProject
    case createTask
    case updateTask
}

public struct TimelineMutationOperation: Identifiable, Codable, Equatable {
    public var id: String
    public var kind: TimelineMutationOperationKind
    public var targetID: UUID?
    public var tempID: String?
    public var areaID: UUID?
    public var areaTempID: String?
    public var projectID: UUID?
    public var projectTempID: String?
    public var parentTaskID: UUID?
    public var parentTaskTempID: String?
    public var name: String?
    public var title: String?
    public var notes: String?
    public var symbolName: String?
    public var colorHex: String?
    public var startDate: Date?
    public var dueDate: Date?
    public var tags: [String]?

    public init(
        id: String = UUID().uuidString,
        kind: TimelineMutationOperationKind,
        targetID: UUID? = nil,
        tempID: String? = nil,
        areaID: UUID? = nil,
        areaTempID: String? = nil,
        projectID: UUID? = nil,
        projectTempID: String? = nil,
        parentTaskID: UUID? = nil,
        parentTaskTempID: String? = nil,
        name: String? = nil,
        title: String? = nil,
        notes: String? = nil,
        symbolName: String? = nil,
        colorHex: String? = nil,
        startDate: Date? = nil,
        dueDate: Date? = nil,
        tags: [String]? = nil
    ) {
        self.id = id
        self.kind = kind
        self.targetID = targetID
        self.tempID = tempID
        self.areaID = areaID
        self.areaTempID = areaTempID
        self.projectID = projectID
        self.projectTempID = projectTempID
        self.parentTaskID = parentTaskID
        self.parentTaskTempID = parentTaskTempID
        self.name = name
        self.title = title
        self.notes = notes
        self.symbolName = symbolName
        self.colorHex = colorHex
        self.startDate = startDate
        self.dueDate = dueDate
        self.tags = tags
    }
}

public enum TimelineMutationError: Error, LocalizedError, Equatable {
    case invalid(String)

    public var errorDescription: String? {
        switch self {
        case .invalid(let message):
            return message
        }
    }
}

public enum TimelineMutationApplicator {
    public static func applying(
        proposal: TimelineMutationProposal,
        selectedOperationIDs: Set<String>? = nil,
        to document: TimelineDocument
    ) throws -> TimelineDocument {
        let operations = proposal.operations.filter { operation in
            selectedOperationIDs?.contains(operation.id) ?? true
        }
        return try applying(operations: operations, to: document)
    }

    public static func applying(
        operations: [TimelineMutationOperation],
        to document: TimelineDocument
    ) throws -> TimelineDocument {
        var draft = document
        var areaTempIDs: [String: UUID] = [:]
        var projectTempIDs: [String: UUID] = [:]
        var taskTempIDs: [String: UUID] = [:]

        for operation in operations {
            try validateDateRange(startDate: operation.startDate, dueDate: operation.dueDate)

            switch operation.kind {
            case .createArea:
                let name = try requiredText(operation.name ?? operation.title, field: "Area name")
                let area = TimelineArea(
                    name: name,
                    symbolName: cleanText(operation.symbolName).isEmpty ? "rectangle.3.group" : cleanText(operation.symbolName),
                    colorHex: cleanColor(operation.colorHex),
                    sortOrder: draft.areas.count
                )
                draft.areas.append(area)
                if let tempID = cleanOptionalText(operation.tempID) {
                    areaTempIDs[tempID] = area.id
                }

            case .createProject:
                let title = try requiredText(operation.title ?? operation.name, field: "Project title")
                let areaID = try resolveAreaID(operation: operation, document: draft, tempIDs: areaTempIDs)
                let areaColor = draft.areas.first(where: { $0.id == areaID })?.colorHex ?? "#4D8BFF"
                let project = TimelineProject(
                    areaID: areaID,
                    title: title,
                    notes: cleanText(operation.notes),
                    colorHex: cleanOptionalText(operation.colorHex) ?? areaColor,
                    sortOrder: draft.projects.count
                )
                draft.projects.append(project)
                if let tempID = cleanOptionalText(operation.tempID) {
                    projectTempIDs[tempID] = project.id
                }

            case .createTask:
                let title = try requiredText(operation.title ?? operation.name, field: "Task title")
                let projectID = try resolveProjectID(operation: operation, document: draft, tempIDs: projectTempIDs)
                let parentTaskID = try resolveOptionalParentTaskID(operation: operation, document: draft, tempIDs: taskTempIDs)
                try validateParent(for: nil, parentTaskID: parentTaskID, projectID: projectID, document: draft)
                let task = TimelineTask(
                    projectID: projectID,
                    parentTaskID: parentTaskID,
                    title: title,
                    notes: cleanText(operation.notes),
                    startDate: operation.startDate,
                    dueDate: operation.dueDate,
                    tags: cleanTags(operation.tags),
                    sortOrder: draft.tasks.count
                )
                draft.tasks.append(task)
                if let tempID = cleanOptionalText(operation.tempID) {
                    taskTempIDs[tempID] = task.id
                }

            case .updateTask:
                guard let targetID = operation.targetID else {
                    throw TimelineMutationError.invalid("Update task operation is missing targetID.")
                }
                guard let index = draft.tasks.firstIndex(where: { $0.id == targetID }) else {
                    throw TimelineMutationError.invalid("Task \(targetID.uuidString) does not exist.")
                }

                var task = draft.tasks[index]
                let previousProjectID = task.projectID
                if let title = operation.title ?? operation.name {
                    task.title = try requiredText(title, field: "Task title")
                }
                if let notes = operation.notes {
                    task.notes = notes
                }
                if operation.projectID != nil || operation.projectTempID != nil {
                    task.projectID = try resolveProjectID(operation: operation, document: draft, tempIDs: projectTempIDs)
                }
                if operation.parentTaskID != nil || operation.parentTaskTempID != nil {
                    task.parentTaskID = try resolveOptionalParentTaskID(operation: operation, document: draft, tempIDs: taskTempIDs)
                }
                if operation.startDate != nil {
                    task.startDate = operation.startDate
                }
                if operation.dueDate != nil {
                    task.dueDate = operation.dueDate
                }
                if let tags = operation.tags {
                    task.tags = cleanTags(tags)
                }
                try validateDateRange(startDate: task.startDate, dueDate: task.dueDate)
                try validateParent(for: task.id, parentTaskID: task.parentTaskID, projectID: task.projectID, document: draft)
                draft.tasks[index] = task

                if task.projectID != previousProjectID {
                    cascadeProjectID(task.projectID, fromParentID: task.id, in: &draft.tasks)
                }
            }
        }

        draft.updatedAt = Date()
        return draft
    }

    private static func resolveAreaID(
        operation: TimelineMutationOperation,
        document: TimelineDocument,
        tempIDs: [String: UUID]
    ) throws -> UUID {
        if let areaID = operation.areaID, document.areas.contains(where: { $0.id == areaID }) {
            return areaID
        }
        if let tempID = cleanOptionalText(operation.areaTempID), let areaID = tempIDs[tempID] {
            return areaID
        }
        throw TimelineMutationError.invalid("Project operation references an unknown area.")
    }

    private static func resolveProjectID(
        operation: TimelineMutationOperation,
        document: TimelineDocument,
        tempIDs: [String: UUID]
    ) throws -> UUID {
        if let projectID = operation.projectID, document.projects.contains(where: { $0.id == projectID }) {
            return projectID
        }
        if let tempID = cleanOptionalText(operation.projectTempID), let projectID = tempIDs[tempID] {
            return projectID
        }
        throw TimelineMutationError.invalid("Task operation references an unknown project.")
    }

    private static func resolveOptionalParentTaskID(
        operation: TimelineMutationOperation,
        document: TimelineDocument,
        tempIDs: [String: UUID]
    ) throws -> UUID? {
        if let parentTaskID = operation.parentTaskID {
            guard document.tasks.contains(where: { $0.id == parentTaskID }) else {
                throw TimelineMutationError.invalid("Task operation references an unknown parent task.")
            }
            return parentTaskID
        }
        if let tempID = cleanOptionalText(operation.parentTaskTempID) {
            guard let parentTaskID = tempIDs[tempID] else {
                throw TimelineMutationError.invalid("Task operation references an unknown parent task.")
            }
            return parentTaskID
        }
        return nil
    }

    private static func validateParent(
        for taskID: UUID?,
        parentTaskID: UUID?,
        projectID: UUID,
        document: TimelineDocument
    ) throws {
        guard let parentTaskID else { return }
        if let taskID, taskID == parentTaskID {
            throw TimelineMutationError.invalid("A task cannot be its own parent.")
        }
        guard let parent = document.tasks.first(where: { $0.id == parentTaskID }) else {
            throw TimelineMutationError.invalid("Parent task does not exist.")
        }
        guard parent.projectID == projectID else {
            throw TimelineMutationError.invalid("A subtask must stay inside the same project as its parent task.")
        }
        guard parent.parentTaskID == nil else {
            throw TimelineMutationError.invalid("Subtasks only support one nesting level.")
        }
        if let taskID, document.tasks.contains(where: { $0.parentTaskID == taskID }) {
            throw TimelineMutationError.invalid("A task that already has subtasks cannot become a subtask.")
        }
    }

    private static func cascadeProjectID(_ projectID: UUID, fromParentID parentID: UUID, in tasks: inout [TimelineTask]) {
        var queue = [parentID]
        var visited: Set<UUID> = [parentID]
        while !queue.isEmpty {
            let current = queue.removeFirst()
            for index in tasks.indices where tasks[index].parentTaskID == current {
                let childID = tasks[index].id
                guard visited.insert(childID).inserted else { continue }
                tasks[index].projectID = projectID
                queue.append(childID)
            }
        }
    }

    private static func validateDateRange(startDate: Date?, dueDate: Date?) throws {
        if let startDate, let dueDate, startDate > dueDate {
            throw TimelineMutationError.invalid("Start date must be earlier than or equal to due date.")
        }
    }

    private static func requiredText(_ value: String?, field: String) throws -> String {
        let text = cleanText(value)
        if text.isEmpty {
            throw TimelineMutationError.invalid("\(field) cannot be empty.")
        }
        return text
    }

    private static func cleanText(_ value: String?) -> String {
        value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private static func cleanOptionalText(_ value: String?) -> String? {
        let text = cleanText(value)
        return text.isEmpty ? nil : text
    }

    private static func cleanColor(_ value: String?) -> String {
        cleanOptionalText(value) ?? "#4D8BFF"
    }

    private static func cleanTags(_ tags: [String]?) -> [String] {
        (tags ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

public enum TimelineAssistantSnapshotBuilder {
    public static func snapshot(
        document: TimelineDocument,
        scope: TimelineScope,
        displayLevel: TimelineDisplayLevel,
        camera: TimelineCamera,
        viewport: TimelineViewport,
        generatedAt: Date = Date()
    ) -> TimelineAssistantSnapshot {
        let scopedProjects = TimelineAnalyzer.projects(in: scope, document: document)
        let scopedProjectIDs = Set(scopedProjects.map(\.id))
        let scopedTasks = document.tasks
            .filter { scopedProjectIDs.contains($0.projectID) }
            .sorted { left, right in
                if left.sortOrder == right.sortOrder {
                    return left.title.localizedCaseInsensitiveCompare(right.title) == .orderedAscending
                }
                return left.sortOrder < right.sortOrder
            }
        let scopedAreas: [TimelineArea]
        switch scope {
        case .all:
            scopedAreas = document.areas
                .sorted {
                    if $0.sortOrder == $1.sortOrder {
                        return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                    }
                    return $0.sortOrder < $1.sortOrder
                }
        case .area(let areaID):
            scopedAreas = document.areas.filter { $0.id == areaID }
        case .project(let projectID):
            if let project = document.projects.first(where: { $0.id == projectID }) {
                scopedAreas = document.areas.filter { $0.id == project.areaID }
            } else {
                scopedAreas = []
            }
        }
        let bounds = TimelineAnalyzer.activeBounds(for: scopedTasks)
        let visibleInterval = camera.visibleInterval(in: viewport)

        return TimelineAssistantSnapshot(
            generatedAt: generatedAt,
            scope: scopeSnapshot(scope, document: document),
            displayLevel: displayLevel,
            visibleStartDate: visibleInterval.start,
            visibleEndDate: visibleInterval.end,
            activeStartDate: bounds?.start,
            activeEndDate: bounds?.end,
            areas: scopedAreas.map { area in
                let projectIDs = Set(scopedProjects.filter { $0.areaID == area.id }.map(\.id))
                return TimelineAssistantAreaSnapshot(
                    id: area.id,
                    name: area.name,
                    symbolName: area.symbolName,
                    colorHex: area.colorHex,
                    projectCount: projectIDs.count,
                    openTaskCount: scopedTasks.filter { projectIDs.contains($0.projectID) && !$0.isCompleted }.count
                )
            },
            projects: scopedProjects.map { project in
                TimelineAssistantProjectSnapshot(
                    id: project.id,
                    areaID: project.areaID,
                    title: project.title,
                    status: project.status,
                    notes: project.notes,
                    colorHex: project.colorHex,
                    openTaskCount: scopedTasks.filter { $0.projectID == project.id && !$0.isCompleted }.count
                )
            },
            tasks: scopedTasks.map { task in
                TimelineAssistantTaskSnapshot(
                    id: task.id,
                    projectID: task.projectID,
                    parentTaskID: task.parentTaskID,
                    title: task.title,
                    notes: task.notes,
                    startDate: task.startDate,
                    dueDate: task.dueDate,
                    isCompleted: task.isCompleted,
                    tags: task.tags,
                    descendantCount: TimelineAnalyzer.descendantCount(for: task.id, tasks: scopedTasks)
                )
            }
        )
    }

    private static func scopeSnapshot(_ scope: TimelineScope, document: TimelineDocument) -> TimelineAssistantScopeSnapshot {
        switch scope {
        case .all:
            return TimelineAssistantScopeSnapshot(kind: .all, id: nil, title: "All Timeline")
        case .area(let id):
            return TimelineAssistantScopeSnapshot(
                kind: .area,
                id: id,
                title: document.areas.first(where: { $0.id == id })?.name ?? "Area"
            )
        case .project(let id):
            return TimelineAssistantScopeSnapshot(
                kind: .project,
                id: id,
                title: document.projects.first(where: { $0.id == id })?.title ?? "Project"
            )
        }
    }
}
