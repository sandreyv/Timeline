import Foundation
import Testing
import TimelineCore

struct TimelineCoreBehaviorTests {
    @Test func jsonRoundTripKeepsSeedStructure() throws {
        let document = TimelineSeed.make(now: fixedDate)
        let data = try TimelineStore.encoder.encode(document)
        let decoded = try TimelineStore.decoder.decode(TimelineDocument.self, from: data)

        #expect(decoded.areas.count == document.areas.count)
        #expect(decoded.projects.count == document.projects.count)
        #expect(decoded.tasks.count == document.tasks.count)
        #expect(!TimelineAnalyzer.tasks(in: .all, document: decoded).isEmpty)
    }

    @Test func decoderAcceptsFractionalSecondsAndDateOnlyISO8601() throws {
        let json = """
        {
          "schemaVersion": 1,
          "areas": [],
          "projects": [],
          "tasks": [
            {
              "id": "00000000-0000-0000-0000-000000000101",
              "projectID": "00000000-0000-0000-0000-000000000011",
              "title": "Fractional date task",
              "notes": "",
              "startDate": "2026-05-02",
              "dueDate": "2026-05-04T12:34:56.789Z",
              "isCompleted": false,
              "tags": [],
              "sortOrder": 0
            }
          ],
          "updatedAt": "2026-05-02T00:00:00.123Z"
        }
        """
        let decoded = try TimelineStore.decoder.decode(TimelineDocument.self, from: Data(json.utf8))
        let task = try #require(decoded.tasks.first)
        #expect(task.startDate != nil)
        #expect(task.dueDate != nil)
        #expect(task.effectiveStartDate! <= task.effectiveEndDate!)
    }

    @Test func invertedTaskDatesStillProduceValidEffectiveInterval() {
        let later = fixedDate.addingTimeInterval(86_400 * 5)
        let earlier = fixedDate
        let task = TimelineTask(
            projectID: UUID(),
            title: "Swapped",
            startDate: later,
            dueDate: earlier
        )

        #expect(task.effectiveStartDate == earlier)
        #expect(task.effectiveEndDate == later)
    }

    @Test func descendantCountHandlesCyclicReferencesWithoutOverflow() {
        let projectID = UUID()
        let idA = UUID()
        let idB = UUID()
        let tasks = [
            TimelineTask(id: idA, projectID: projectID, parentTaskID: idB, title: "A"),
            TimelineTask(id: idB, projectID: projectID, parentTaskID: idA, title: "B")
        ]

        #expect(TimelineAnalyzer.descendantCount(for: idA, tasks: tasks) == 1)
        #expect(TimelineAnalyzer.weight(for: idA, tasks: tasks).weight == 2)
    }

    @Test func completedFarFutureTaskDoesNotStretchActiveBounds() throws {
        var document = TimelineSeed.make(now: fixedDate)
        let projectID = try #require(document.projects.first?.id)
        let nearTask = TimelineTask(
            projectID: projectID,
            title: "Near",
            startDate: fixedDate,
            dueDate: fixedDate.addingTimeInterval(86_400)
        )
        var farTask = TimelineTask(
            projectID: projectID,
            title: "Far",
            startDate: fixedDate.addingTimeInterval(86_400 * 365),
            dueDate: fixedDate.addingTimeInterval(86_400 * 366)
        )
        document.tasks = [nearTask, farTask]

        let expanded = try #require(TimelineAnalyzer.activeBounds(for: document.tasks))
        farTask.isCompleted = true
        farTask.completedAt = fixedDate
        document.tasks = [nearTask, farTask]
        let shrunk = try #require(TimelineAnalyzer.activeBounds(for: document.tasks))

        #expect(shrunk.end < expanded.end)
    }

    @Test func undatedTasksAndEmptyAreasAppearInUndatedNodesAndSnapshot() throws {
        let emptyArea = TimelineArea(name: "Fresh Empty Area")
        let populatedArea = TimelineArea(name: "Populated Area")
        let project = TimelineProject(areaID: populatedArea.id, title: "Main")
        let document = TimelineDocument(
            areas: [emptyArea, populatedArea],
            projects: [project],
            tasks: [
                TimelineTask(projectID: project.id, title: "Dated", startDate: fixedDate, dueDate: fixedDate),
                TimelineTask(projectID: project.id, title: "Undated")
            ],
            updatedAt: fixedDate
        )

        let projection = TimelineAnalyzer.projection(in: .all, document: document, zoom: .all, now: fixedDate)
        #expect(projection.nodes.allSatisfy { $0.interval != nil })
        #expect(projection.undatedNodes.contains { $0.title == "Undated" })
        #expect(projection.undatedNodes.contains { $0.kind == .area && $0.sourceID == emptyArea.id })

        let snapshotAll = TimelineAssistantSnapshotBuilder.snapshot(
            document: document,
            scope: .all,
            displayLevel: .tasks,
            camera: TimelineCamera(centerDate: fixedDate, pixelsPerDay: 10),
            viewport: TimelineViewport(width: 1000, height: 600),
            generatedAt: fixedDate
        )
        #expect(snapshotAll.areas.contains { $0.id == emptyArea.id })

        let snapshotEmptyArea = TimelineAssistantSnapshotBuilder.snapshot(
            document: document,
            scope: .area(emptyArea.id),
            displayLevel: .tasks,
            camera: TimelineCamera(centerDate: fixedDate, pixelsPerDay: 10),
            viewport: TimelineViewport(width: 1000, height: 600),
            generatedAt: fixedDate
        )
        #expect(snapshotEmptyArea.areas.map(\.id) == [emptyArea.id])
    }

    @Test func cameraZoomPreservesCursorDateAndIgnoresNonFiniteInputs() {
        let viewport = TimelineViewport(width: 1200, height: 700)
        let camera = TimelineCamera(centerDate: fixedDate, pixelsPerDay: 8)
        let anchorX = 840.0
        let dateBefore = camera.date(atX: anchorX, in: viewport)
        let zoomed = camera.zoomed(by: 2.1, anchorX: anchorX, in: viewport)
        let dateAfter = zoomed.date(atX: anchorX, in: viewport)

        #expect(abs(dateAfter.timeIntervalSince(dateBefore)) < 0.001)
        #expect(camera.zoomed(by: .nan, anchorX: anchorX, in: viewport) == camera)
        #expect(camera.pannedBy(xDelta: .infinity, in: viewport) == camera)
    }

    @Test func layoutSortsByMidpointAndNeverDropsOverflowNodes() {
        let area = TimelineArea(name: "Span Area")
        let project = TimelineProject(areaID: area.id, title: "Long Span Project")
        var tasks: [TimelineTask] = [
            // Long span starting on day 0 whose midpoint is far to the right (day 60)
            TimelineTask(
                projectID: project.id,
                title: "Long Span",
                startDate: fixedDate,
                dueDate: fixedDate.addingTimeInterval(86_400 * 120)
            )
        ]
        // 10 short tasks clustered near day 2..3 (all starting after day 0, midpoints way left of day 60)
        for index in 0..<10 {
            tasks.append(
                TimelineTask(
                    projectID: project.id,
                    title: "Burst \(index)",
                    dueDate: fixedDate.addingTimeInterval(86_400 * 2 + Double(index) * 3_600)
                )
            )
        }
        let document = TimelineDocument(areas: [area], projects: [project], tasks: tasks, updatedAt: fixedDate)
        let projection = TimelineAnalyzer.projection(in: .all, document: document, zoom: .all, now: fixedDate)
        let camera = TimelineCamera(centerDate: fixedDate.addingTimeInterval(86_400 * 3), pixelsPerDay: 28)
        let viewport = TimelineViewport(width: 1200, height: 700)

        let layout = TimelineLayoutEngine.layout(
            projection: projection,
            camera: camera,
            viewport: viewport,
            displayLevel: .subtasks
        )

        let visibleInputCount = projection.nodes.filter { node in
            guard let interval = node.interval else { return false }
            return interval.intersects(layout.visibleInterval)
        }.count
        let renderedCount = layout.placedNodes.count + layout.clusters.reduce(0) { $0 + $1.nodeCount }

        #expect(renderedCount == visibleInputCount)
    }

    @Test func mutationApplicatorCascadesProjectMoveAndRejectsCyclesOrDeepNesting() throws {
        let area = TimelineArea(name: "Area")
        let project1 = TimelineProject(areaID: area.id, title: "P1")
        let project2 = TimelineProject(areaID: area.id, title: "P2")
        let parent = TimelineTask(projectID: project1.id, title: "Parent")
        let child = TimelineTask(projectID: project1.id, parentTaskID: parent.id, title: "Child")
        let other = TimelineTask(projectID: project1.id, title: "Other")
        let document = TimelineDocument(
            areas: [area],
            projects: [project1, project2],
            tasks: [parent, child, other],
            updatedAt: fixedDate
        )

        // Moving parent to project2 must also move its subtask to project2
        let moveOp = TimelineMutationOperation(kind: .updateTask, targetID: parent.id, projectID: project2.id)
        let moved = try TimelineMutationApplicator.applying(operations: [moveOp], to: document)
        let movedChild = try #require(moved.tasks.first { $0.id == child.id })
        #expect(movedChild.projectID == project2.id)

        // Self-parenting must be rejected
        let selfParent = TimelineMutationOperation(kind: .updateTask, targetID: parent.id, parentTaskID: parent.id)
        #expect(throws: TimelineMutationError.self) {
            _ = try TimelineMutationApplicator.applying(operations: [selfParent], to: document)
        }

        // Nesting a subtask under another subtask must be rejected
        let deepNest = TimelineMutationOperation(kind: .createTask, projectID: project1.id, parentTaskID: child.id, title: "Too Deep")
        #expect(throws: TimelineMutationError.self) {
            _ = try TimelineMutationApplicator.applying(operations: [deepNest], to: document)
        }

        // Turning a parent with existing subtasks into a subtask must be rejected
        let demoteParent = TimelineMutationOperation(kind: .updateTask, targetID: parent.id, parentTaskID: other.id)
        #expect(throws: TimelineMutationError.self) {
            _ = try TimelineMutationApplicator.applying(operations: [demoteParent], to: document)
        }
    }

    @Test func storeBackupsUnreadableFileBeforeRecovery() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TimelineStoreBackup-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let fileURL = dir.appendingPathComponent("timeline.json")
        try Data("{not valid json".utf8).write(to: fileURL)

        let store = TimelineStore(fileURL: fileURL)
        #expect(throws: Error.self) {
            _ = try store.loadOrCreate(seedDate: fixedDate)
        }

        let backupURL = try #require(store.backupUnreadableFile(now: fixedDate))
        #expect(FileManager.default.fileExists(atPath: backupURL.path))
        #expect(try String(contentsOf: backupURL, encoding: .utf8) == "{not valid json")
    }

    @Test func quarterAndMultiYearTicksStayAlignedAndReadable() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let viewport = TimelineViewport(width: 1200, height: 700)

        // Quarter span (~600 days)
        let quarterCamera = TimelineCamera(centerDate: fixedDate, pixelsPerDay: 2.0)
        let quarterLayout = TimelineLayoutEngine.layout(
            projection: TimelineProjection(
                scope: .all,
                activeBounds: nil,
                visibleInterval: quarterCamera.visibleInterval(in: viewport),
                nodes: [],
                undatedNodes: []
            ),
            camera: quarterCamera,
            viewport: viewport,
            calendar: calendar
        )
        let quarterMonths = quarterLayout.ticks.map { calendar.component(.month, from: $0.date) }
        #expect(!quarterMonths.isEmpty)
        #expect(quarterMonths.allSatisfy { [1, 4, 7, 10].contains($0) })

        // Extreme zoom-out (~60 years) should step by 5 years, avoiding tick pileup
        let farCamera = TimelineCamera(centerDate: fixedDate, pixelsPerDay: TimelineCamera.minPixelsPerDay)
        let farLayout = TimelineLayoutEngine.layout(
            projection: TimelineProjection(
                scope: .all,
                activeBounds: nil,
                visibleInterval: farCamera.visibleInterval(in: viewport),
                nodes: [],
                undatedNodes: []
            ),
            camera: farCamera,
            viewport: viewport,
            calendar: calendar
        )
        #expect(!farLayout.ticks.isEmpty)
        #expect(farLayout.ticks.count <= 20)
        let years = farLayout.ticks.map { calendar.component(.year, from: $0.date) }
        #expect(years.allSatisfy { $0 % 5 == 0 })
    }

    private var fixedDate: Date {
        Date(timeIntervalSince1970: 1_777_680_000)
    }
}
