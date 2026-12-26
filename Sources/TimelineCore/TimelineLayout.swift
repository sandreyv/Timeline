import Foundation

public struct TimelineViewport: Equatable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width.isFinite ? max(1, width) : 1
        self.height = height.isFinite ? max(1, height) : 1
    }
}

public struct TimelineCamera: Equatable {
    public static let secondsPerDay: TimeInterval = 60 * 60 * 24
    public static let minPixelsPerDay = 0.055
    public static let maxPixelsPerDay = 140.0

    public var centerDate: Date
    public var pixelsPerDay: Double

    public init(centerDate: Date, pixelsPerDay: Double = 10) {
        self.centerDate = centerDate
        self.pixelsPerDay = Self.clampedScale(pixelsPerDay)
    }

    public func x(for date: Date, in viewport: TimelineViewport) -> Double {
        viewport.width / 2 + date.timeIntervalSince(centerDate) / Self.secondsPerDay * pixelsPerDay
    }

    public func date(atX x: Double, in viewport: TimelineViewport) -> Date {
        let dayDelta = (x - viewport.width / 2) / pixelsPerDay
        return centerDate.addingTimeInterval(dayDelta * Self.secondsPerDay)
    }

    public func visibleInterval(in viewport: TimelineViewport) -> DateInterval {
        let start = date(atX: 0, in: viewport)
        let end = date(atX: viewport.width, in: viewport)
        return DateInterval(start: min(start, end), end: max(start, end))
    }

    public func pannedBy(xDelta: Double, in viewport: TimelineViewport) -> TimelineCamera {
        guard xDelta.isFinite else { return self }
        let dayDelta = -xDelta / pixelsPerDay
        return TimelineCamera(
            centerDate: centerDate.addingTimeInterval(dayDelta * Self.secondsPerDay),
            pixelsPerDay: pixelsPerDay
        )
    }

    public func zoomed(by factor: Double, anchorX: Double, in viewport: TimelineViewport) -> TimelineCamera {
        guard factor.isFinite, factor > 0, anchorX.isFinite else { return self }
        let safeFactor = min(max(factor, 0.08), 12)
        let anchorDate = date(atX: anchorX, in: viewport)
        let newScale = Self.clampedScale(pixelsPerDay * safeFactor)
        let dayDeltaFromCenter = (anchorX - viewport.width / 2) / newScale
        let newCenter = anchorDate.addingTimeInterval(-dayDeltaFromCenter * Self.secondsPerDay)
        return TimelineCamera(centerDate: newCenter, pixelsPerDay: newScale)
    }

    public var depth: Double {
        let minLog = log(Self.minPixelsPerDay)
        let maxLog = log(Self.maxPixelsPerDay)
        let value = (log(pixelsPerDay) - minLog) / (maxLog - minLog)
        return min(max(value, 0), 1)
    }

    public static func fitting(interval: DateInterval, viewport: TimelineViewport, paddingRatio: Double = 0.18) -> TimelineCamera {
        let paddedWidth = max(120, viewport.width * (1 - paddingRatio * 2))
        let days = max(1, interval.duration / secondsPerDay)
        let scale = clampedScale(paddedWidth / days)
        return TimelineCamera(centerDate: interval.start.addingTimeInterval(interval.duration / 2), pixelsPerDay: scale)
    }

    private static func clampedScale(_ value: Double) -> Double {
        guard value.isFinite else { return 10 }
        return min(max(value, minPixelsPerDay), maxPixelsPerDay)
    }
}

public enum TimelineDetailLevel: String, Equatable {
    case far
    case medium
    case close
    case detail

    public static func level(for pixelsPerDay: Double) -> TimelineDetailLevel {
        if pixelsPerDay < 0.8 {
            return .far
        }
        if pixelsPerDay < 6.0 {
            return .medium
        }
        if pixelsPerDay < 24.0 {
            return .close
        }
        return .detail
    }
}

public enum TimelineDisplayLevel: String, CaseIterable, Identifiable, Codable, Equatable {
    case areas
    case projects
    case tasks
    case subtasks

    public var id: String { rawValue }

    public func includes(_ kind: TimelineNodeKind) -> Bool {
        switch self {
        case .areas:
            return kind == .area
        case .projects:
            return kind == .area || kind == .project
        case .tasks:
            return kind == .area || kind == .project || kind == .task
        case .subtasks:
            return true
        }
    }
}

public struct TimelinePlacedNode: Identifiable, Equatable {
    public var id: String { node.id }
    public var node: TimelineNode
    public var x: Double
    public var y: Double
    public var lane: Int
    public var width: Double
    public var height: Double
    public var isCompact: Bool
    public var scale: Double

    public init(node: TimelineNode, x: Double, y: Double, lane: Int, width: Double, height: Double, isCompact: Bool, scale: Double) {
        self.node = node
        self.x = x
        self.y = y
        self.lane = lane
        self.width = width
        self.height = height
        self.isCompact = isCompact
        self.scale = scale
    }
}

public struct TimelineCluster: Identifiable, Equatable {
    public var id: String
    public var x: Double
    public var y: Double
    public var lane: Int
    public var nodeCount: Int
    public var nodeKinds: [TimelineNodeKind]
    public var scale: Double
    public var interval: DateInterval
    public var title: String
    public var colorHex: String

    public init(
        id: String,
        x: Double,
        y: Double,
        lane: Int,
        nodeCount: Int,
        nodeKinds: [TimelineNodeKind],
        scale: Double,
        interval: DateInterval,
        title: String,
        colorHex: String
    ) {
        self.id = id
        self.x = x
        self.y = y
        self.lane = lane
        self.nodeCount = nodeCount
        self.nodeKinds = nodeKinds
        self.scale = scale
        self.interval = interval
        self.title = title
        self.colorHex = colorHex
    }
}

public struct TimelineTick: Identifiable, Equatable {
    public var id: String
    public var date: Date
    public var x: Double
    public var label: String
    public var isMajor: Bool

    public init(date: Date, x: Double, label: String, isMajor: Bool) {
        self.id = "\(date.timeIntervalSince1970)-\(label)-\(isMajor)"
        self.date = date
        self.x = x
        self.label = label
        self.isMajor = isMajor
    }
}

public struct TimelineAxisLayout: Equatable {
    public var visibleInterval: DateInterval
    public var detailLevel: TimelineDetailLevel
    public var placedNodes: [TimelinePlacedNode]
    public var clusters: [TimelineCluster]
    public var ticks: [TimelineTick]

    public init(
        visibleInterval: DateInterval,
        detailLevel: TimelineDetailLevel,
        placedNodes: [TimelinePlacedNode],
        clusters: [TimelineCluster],
        ticks: [TimelineTick]
    ) {
        self.visibleInterval = visibleInterval
        self.detailLevel = detailLevel
        self.placedNodes = placedNodes
        self.clusters = clusters
        self.ticks = ticks
    }
}

public enum TimelineLayoutEngine {
    public static let axisYRatio = 0.52
    public static let maxLanesPerSide = 3
    public static let laneGap = 82.0
    public static let cardHeight = 58.0
    public static let clusterWidth = 128.0

    public static func layout(
        projection: TimelineProjection,
        camera: TimelineCamera,
        viewport: TimelineViewport,
        displayLevel: TimelineDisplayLevel = .subtasks,
        calendar: Calendar = .current
    ) -> TimelineAxisLayout {
        let visibleInterval = camera.visibleInterval(in: viewport)
        let detailLevel = TimelineDetailLevel.level(for: camera.pixelsPerDay)
        let axisY = viewport.height * axisYRatio
        let depthScale = cardScale(for: detailLevel)
        let laneGap = laneGap(for: detailLevel)
        let visibleNodes = projection.nodes
            .filter { node in
                guard let interval = node.interval else { return false }
                return interval.intersects(visibleInterval)
            }
            .filter { displayLevel.includes($0.kind) }
            .filter { isVisible($0, at: detailLevel) }
            .sorted(by: sortNodesByMidpoint)

        let cardWidth = width(for: detailLevel)
        let clusterThreshold = clusterDistance(for: detailLevel)
        let groups = grouped(nodes: visibleNodes, camera: camera, viewport: viewport, threshold: clusterThreshold)

        var placedNodes: [TimelinePlacedNode] = []
        var clusters: [TimelineCluster] = []
        var laneEnds = Array(repeating: -Double.greatestFiniteMagnitude, count: maxLanesPerSide * 2)

        for group in groups {
            if shouldCluster(group: group, detailLevel: detailLevel) {
                placeOrMergeCluster(
                    group: group,
                    camera: camera,
                    viewport: viewport,
                    axisY: axisY,
                    laneGap: laneGap,
                    detailLevel: detailLevel,
                    laneEnds: &laneEnds,
                    clusters: &clusters
                )
                continue
            }

            for node in group {
                guard let interval = node.interval else { continue }
                let midpoint = interval.start.addingTimeInterval(interval.duration / 2)
                let x = camera.x(for: midpoint, in: viewport)
                let width = cardWidth
                guard let lane = reserveLane(x: x, width: width * depthScale, laneEnds: &laneEnds) else {
                    placeOrMergeCluster(
                        group: [node],
                        camera: camera,
                        viewport: viewport,
                        axisY: axisY,
                        laneGap: laneGap,
                        detailLevel: detailLevel,
                        laneEnds: &laneEnds,
                        clusters: &clusters
                    )
                    continue
                }

                placedNodes.append(TimelinePlacedNode(
                    node: node,
                    x: x,
                    y: y(forLane: lane, axisY: axisY, laneGap: laneGap),
                    lane: lane,
                    width: width,
                    height: height(for: node, detailLevel: detailLevel),
                    isCompact: isCompact(node, detailLevel: detailLevel),
                    scale: depthScale
                ))
            }
        }

        return TimelineAxisLayout(
            visibleInterval: visibleInterval,
            detailLevel: detailLevel,
            placedNodes: placedNodes,
            clusters: clusters,
            ticks: ticks(for: visibleInterval, camera: camera, viewport: viewport, calendar: calendar)
        )
    }

    public static func activeFitInterval(for projection: TimelineProjection) -> DateInterval? {
        let intervals = projection.nodes
            .filter { !$0.nodeIsCompleted }
            .compactMap(\.interval)
        guard let start = intervals.map(\.start).min(), let end = intervals.map(\.end).max() else {
            return nil
        }
        return DateInterval(start: start, end: max(end, start.addingTimeInterval(TimelineCamera.secondsPerDay)))
    }

    private static func isVisible(_ node: TimelineNode, at level: TimelineDetailLevel) -> Bool {
        switch level {
        case .far:
            return node.kind == .area || node.kind == .project
        case .medium:
            return node.kind == .area || node.kind == .project || node.kind == .task
        case .close, .detail:
            return true
        }
    }

    private static func width(for level: TimelineDetailLevel) -> Double {
        switch level {
        case .far:
            return 116
        case .medium:
            return 150
        case .close:
            return 184
        case .detail:
            return 238
        }
    }

    private static func height(for node: TimelineNode, detailLevel: TimelineDetailLevel) -> Double {
        if node.kind == .area && detailLevel != .far {
            return 82
        }
        if node.kind == .project && detailLevel == .detail {
            return 78
        }
        if detailLevel == .detail && node.kind != .subtask {
            return 88
        }
        if detailLevel == .close {
            return 66
        }
        return node.kind == .subtask ? 46 : cardHeight
    }

    private static func isCompact(_ node: TimelineNode, detailLevel: TimelineDetailLevel) -> Bool {
        switch node.kind {
        case .area:
            return detailLevel == .far
        case .project:
            return detailLevel == .far || detailLevel == .medium
        case .task:
            return detailLevel != .detail
        case .subtask:
            return true
        }
    }

    private static func cardScale(for level: TimelineDetailLevel) -> Double {
        switch level {
        case .far:
            return 0.58
        case .medium:
            return 0.72
        case .close:
            return 0.88
        case .detail:
            return 1.0
        }
    }

    private static func clusterScale(for level: TimelineDetailLevel) -> Double {
        switch level {
        case .far:
            return 0.70
        case .medium:
            return 0.82
        case .close:
            return 0.94
        case .detail:
            return 1.0
        }
    }

    private static func laneGap(for level: TimelineDetailLevel) -> Double {
        switch level {
        case .far:
            return 52
        case .medium:
            return 74
        case .close:
            return 84
        case .detail:
            return 94
        }
    }

    private static func clusterDistance(for level: TimelineDetailLevel) -> Double {
        switch level {
        case .far:
            return 58
        case .medium:
            return 42
        case .close:
            return 28
        case .detail:
            return 18
        }
    }

    private static func shouldCluster(group: [TimelineNode], detailLevel: TimelineDetailLevel) -> Bool {
        switch detailLevel {
        case .far:
            return group.count >= 2
        case .medium:
            return group.count >= 4
        case .close:
            return group.count >= 6
        case .detail:
            return group.count >= 8
        }
    }

    private static func grouped(
        nodes: [TimelineNode],
        camera: TimelineCamera,
        viewport: TimelineViewport,
        threshold: Double
    ) -> [[TimelineNode]] {
        var groups: [[TimelineNode]] = []
        var current: [TimelineNode] = []
        var lastX: Double?

        for node in nodes {
            guard let interval = node.interval else { continue }
            let x = camera.x(for: interval.start.addingTimeInterval(interval.duration / 2), in: viewport)
            if let lastX, abs(x - lastX) <= threshold {
                current.append(node)
            } else {
                if !current.isEmpty {
                    groups.append(current)
                }
                current = [node]
            }
            lastX = x
        }

        if !current.isEmpty {
            groups.append(current)
        }
        return groups
    }

    private static func placeOrMergeCluster(
        group: [TimelineNode],
        camera: TimelineCamera,
        viewport: TimelineViewport,
        axisY: Double,
        laneGap: Double,
        detailLevel: TimelineDetailLevel,
        laneEnds: inout [Double],
        clusters: inout [TimelineCluster]
    ) {
        let intervals = group.compactMap(\.interval)
        guard let start = intervals.map(\.start).min(), let end = intervals.map(\.end).max() else {
            return
        }
        let interval = DateInterval(start: start, end: max(end, start.addingTimeInterval(TimelineCamera.secondsPerDay)))
        let midpoint = interval.start.addingTimeInterval(interval.duration / 2)
        let x = camera.x(for: midpoint, in: viewport)
        let scale = clusterScale(for: detailLevel)
        let scaledClusterWidth = clusterWidth * scale

        if let lane = reserveLane(x: x, width: scaledClusterWidth, laneEnds: &laneEnds) {
            let title = group.first?.title ?? "Tasks"
            let colorHex = group.first?.colorHex ?? "#4D8BFF"
            let id = group.map(\.id).joined(separator: "|")
            clusters.append(TimelineCluster(
                id: "cluster-\(id)",
                x: x,
                y: y(forLane: lane, axisY: axisY, laneGap: laneGap),
                lane: lane,
                nodeCount: group.count,
                nodeKinds: group.map(\.kind),
                scale: scale,
                interval: interval,
                title: title,
                colorHex: colorHex
            ))
            return
        }

        // All lanes are occupied at x: merge into the nearest existing cluster so no visible node is ever silently dropped.
        if let nearestIndex = clusters.indices.min(by: { abs(clusters[$0].x - x) < abs(clusters[$1].x - x) }) {
            let existing = clusters[nearestIndex]
            let mergedStart = min(existing.interval.start, interval.start)
            let mergedEnd = max(existing.interval.end, interval.end)
            let mergedInterval = DateInterval(
                start: mergedStart,
                end: max(mergedEnd, mergedStart.addingTimeInterval(TimelineCamera.secondsPerDay))
            )
            clusters[nearestIndex] = TimelineCluster(
                id: existing.id + "|" + group.map(\.id).joined(separator: "|"),
                x: existing.x,
                y: existing.y,
                lane: existing.lane,
                nodeCount: existing.nodeCount + group.count,
                nodeKinds: existing.nodeKinds + group.map(\.kind),
                scale: existing.scale,
                interval: mergedInterval,
                title: existing.title,
                colorHex: existing.colorHex
            )
            return
        }

        // No cluster exists yet to merge into; place in the least-crowded lane without overlapping prior items where possible.
        let fallbackLane = laneEnds.indices.min(by: { laneEnds[$0] < laneEnds[$1] }) ?? 0
        let placedX = max(x, laneEnds[fallbackLane] + scaledClusterWidth / 2 + 12)
        laneEnds[fallbackLane] = placedX + scaledClusterWidth / 2 + 12
        let title = group.first?.title ?? "Tasks"
        let colorHex = group.first?.colorHex ?? "#4D8BFF"
        let id = group.map(\.id).joined(separator: "|")
        clusters.append(TimelineCluster(
            id: "cluster-\(id)",
            x: placedX,
            y: y(forLane: fallbackLane, axisY: axisY, laneGap: laneGap),
            lane: fallbackLane,
            nodeCount: group.count,
            nodeKinds: group.map(\.kind),
            scale: scale,
            interval: interval,
            title: title,
            colorHex: colorHex
        ))
    }

    private static func reserveLane(x: Double, width: Double, laneEnds: inout [Double]) -> Int? {
        let left = x - width / 2
        let right = x + width / 2 + 12
        let laneOrder = [0, 1, 2, 3, 4, 5]
        for lane in laneOrder where left > laneEnds[lane] {
            laneEnds[lane] = right
            return lane
        }
        return nil
    }

    private static func y(forLane lane: Int, axisY: Double, laneGap: Double) -> Double {
        let laneIndex = lane / 2 + 1
        let direction = lane % 2 == 0 ? -1.0 : 1.0
        return axisY + direction * Double(laneIndex) * laneGap
    }

    private static func sortNodesByMidpoint(_ lhs: TimelineNode, _ rhs: TimelineNode) -> Bool {
        let lhsMid = lhs.interval.map { $0.start.addingTimeInterval($0.duration / 2) } ?? .distantFuture
        let rhsMid = rhs.interval.map { $0.start.addingTimeInterval($0.duration / 2) } ?? .distantFuture
        if lhsMid != rhsMid {
            return lhsMid < rhsMid
        }
        let lhsStart = lhs.interval?.start ?? .distantFuture
        let rhsStart = rhs.interval?.start ?? .distantFuture
        if lhsStart != rhsStart {
            return lhsStart < rhsStart
        }
        if lhs.depth != rhs.depth {
            return lhs.depth < rhs.depth
        }
        return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
    }

    private static func ticks(
        for visibleInterval: DateInterval,
        camera: TimelineCamera,
        viewport: TimelineViewport,
        calendar: Calendar
    ) -> [TimelineTick] {
        let spanDays = max(1, visibleInterval.duration / TimelineCamera.secondsPerDay)
        let component: Calendar.Component
        let step: Int
        let dateFormat: String
        let majorDateFormat: String?

        if spanDays > 365 * 24 {
            component = .year
            step = 5
            dateFormat = "yyyy"
            majorDateFormat = nil
        } else if spanDays > 365 * 10 {
            component = .year
            step = 2
            dateFormat = "yyyy"
            majorDateFormat = nil
        } else if spanDays > 365 * 3 {
            component = .year
            step = 1
            dateFormat = "yyyy"
            majorDateFormat = nil
        } else if spanDays > 420 {
            component = .month
            step = 3
            dateFormat = "MMM yyyy"
            majorDateFormat = nil
        } else if spanDays > 100 {
            component = .month
            step = 1
            dateFormat = "MMM"
            majorDateFormat = "MMM yyyy"
        } else if spanDays > 28 {
            component = .weekOfYear
            step = 1
            dateFormat = "d MMM"
            majorDateFormat = nil
        } else {
            component = .day
            step = 1
            dateFormat = "d MMM"
            majorDateFormat = nil
        }

        let formatter = tickFormatter(format: dateFormat, calendar: calendar)
        let majorFormatter = majorDateFormat.map { tickFormatter(format: $0, calendar: calendar) }

        var ticks: [TimelineTick] = []
        var current = alignedStart(for: visibleInterval.start, component: component, step: step, calendar: calendar)
        let end = visibleInterval.end
        var guardCount = 0
        while current <= end && guardCount < 600 {
            let x = camera.x(for: current, in: viewport)
            let isMajor = isMajorTick(current, component: component, calendar: calendar)
            let label = (isMajor ? majorFormatter ?? formatter : formatter).string(from: current)
            ticks.append(TimelineTick(
                date: current,
                x: x,
                label: label,
                isMajor: isMajor
            ))
            guard let next = calendar.date(byAdding: component, value: step, to: current), next > current else {
                break
            }
            current = next
            guardCount += 1
        }
        return ticks
    }

    private static func tickFormatter(format: String, calendar: Calendar) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = format
        return formatter
    }

    private static func alignedStart(for date: Date, component: Calendar.Component, step: Int, calendar: Calendar) -> Date {
        switch component {
        case .year:
            let year = calendar.component(.year, from: date)
            let alignedYear = step > 1 ? year - ((year % step + step) % step) : year
            return calendar.date(from: DateComponents(year: alignedYear, month: 1, day: 1)) ?? date
        case .month:
            let components = calendar.dateComponents([.year, .month], from: date)
            if step == 3, let year = components.year, let month = components.month {
                let quarterMonth = ((month - 1) / 3) * 3 + 1
                return calendar.date(from: DateComponents(year: year, month: quarterMonth, day: 1)) ?? date
            }
            return calendar.date(from: components) ?? date
        case .weekOfYear:
            return calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        default:
            return calendar.startOfDay(for: date)
        }
    }

    private static func isMajorTick(_ date: Date, component: Calendar.Component, calendar: Calendar) -> Bool {
        switch component {
        case .day:
            return calendar.component(.day, from: date) == 1
        case .weekOfYear:
            return calendar.component(.day, from: date) <= 7
        case .month:
            return calendar.component(.month, from: date) == 1
        default:
            return true
        }
    }
}

private extension TimelineNode {
    var nodeIsCompleted: Bool {
        isCompleted
    }
}
