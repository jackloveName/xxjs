//
//  LocationLabModel.swift
//  hlgIOS
//
//  实验台的状态与逻辑：
//  取当前定位（CoreLocation）→ 逆地理编码（CLGeocoder / MapKit）→ 量化准确度。
//

import CoreLocation
import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class LocationLabModel: NSObject, CLLocationManagerDelegate {

    // MARK: - 可调选项

    /// 参与查询的引擎，默认是需求里的 CoreLocation + CLGeocoder。
    var selectedEngines: Set<GeocodingEngine> = [.coreLocation]

    /// 自动模式：定位更新时自动重新解析地址（移动超过阈值才触发，避免刷接口）。
    var autoRefresh = true

    /// 至少要保留一个引擎，否则界面上不会显示任何结果。
    func setEngine(_ engine: GeocodingEngine, enabled: Bool) {
        if enabled {
            selectedEngines.insert(engine)
        } else if selectedEngines.count > 1 {
            selectedEngines.remove(engine)
        }
    }

    // MARK: - 授权状态

    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    private(set) var accuracyAuthorization: CLAccuracyAuthorization = .reducedAccuracy
    private(set) var servicesEnabled = CLLocationManager.locationServicesEnabled()

    // MARK: - 定位状态

    private(set) var currentLocation: CLLocation?
    private(set) var isLocating = false
    private(set) var isSimulatedLocation = false
    private(set) var locationNote: String?
    private(set) var locationErrorMessage: String?

    // MARK: - 逆地理编码状态

    private(set) var outcomes: [GeocodeOutcome] = []
    private(set) var isGeocoding = false
    private(set) var lastQueryCoordinate: CLLocationCoordinate2D?
    private(set) var history: [HistoryEntry] = []

    // MARK: - 手动坐标输入

    var manualLatitude = ""
    var manualLongitude = ""
    private(set) var manualErrorMessage: String?

    // MARK: - 内部状态

    private let manager = CLLocationManager()
    private let locale = Locale(identifier: "zh_CN")
    private var streamTask: Task<Void, Never>?
    private var lastResolvedLocation: CLLocation?
    private var lastResolvedAt: Date?
    private var resolveTask: Task<Void, Never>?

    /// 自动刷新阈值：位置移动超过这个距离才重新解析地址。
    private let autoRefreshDistance: CLLocationDistance = 30
    /// 自动刷新最小间隔。
    private let autoRefreshInterval: TimeInterval = 15

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        syncAuthorization()
    }

    // MARK: - 授权

    func requestAuthorization() {
        guard servicesEnabled else {
            locationErrorMessage = "系统「定位服务」总开关是关的，需要先去设置里打开"
            return
        }
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    private func syncAuthorization() {
        authorization = manager.authorizationStatus
        accuracyAuthorization = manager.accuracyAuthorization
        servicesEnabled = CLLocationManager.locationServicesEnabled()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.syncAuthorization()
        }
    }

    var isPreciseAccuracy: Bool { accuracyAuthorization == .fullAccuracy }

    var authorizationDescription: String {
        switch authorization {
        case .notDetermined: "尚未询问"
        case .restricted: "被系统限制（家长控制 / MDM）"
        case .denied: "已拒绝，需要去设置里手动打开"
        case .authorizedWhenInUse: "使用期间允许"
        case .authorizedAlways: "始终允许"
        @unknown default: "未知状态"
        }
    }

    // MARK: - 实时定位

    func startLocating() {
        guard streamTask == nil else { return }
        locationErrorMessage = nil
        locationNote = nil
        isLocating = true
        requestAuthorization()

        streamTask = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates() {
                    guard let self else { return }
                    self.handle(update)
                }
            } catch {
                guard let self else { return }
                self.locationErrorMessage = "定位中断：\(error.localizedDescription)"
            }
            guard let self else { return }
            self.isLocating = false
            self.streamTask = nil
        }
    }

    func stopLocating() {
        streamTask?.cancel()
        streamTask = nil
        isLocating = false
    }

    func toggleLocating() {
        isLocating ? stopLocating() : startLocating()
    }

    private func handle(_ update: CLLocationUpdate) {
        locationNote = statusNote(for: update)

        guard let location = update.location, location.horizontalAccuracy >= 0 else { return }
        if currentLocation == nil {
            LocationLabLog.location.log(
                """
                首个定位结果 \(String(format: "%.6f, %.6f", location.coordinate.latitude, location.coordinate.longitude), privacy: .public) \
                水平精度 \(location.horizontalAccuracy, privacy: .public) 米 \
                模拟定位 \(location.sourceInformation?.isSimulatedBySoftware == true, privacy: .public)
                """
            )
        }
        currentLocation = location
        isSimulatedLocation = location.sourceInformation?.isSimulatedBySoftware == true
            || location.sourceInformation?.isProducedByAccessory == true

        guard autoRefresh else { return }
        guard shouldResolve(for: location) else { return }
        resolve(location: location, accuracy: location.horizontalAccuracy)
    }

    private func statusNote(for update: CLLocationUpdate) -> String? {
        if #available(iOS 18.0, *) {
            if update.authorizationDenied { return "定位授权被拒绝，没有收到位置" }
            if update.authorizationDeniedGlobally { return "系统定位服务总开关已关闭" }
            if update.authorizationRestricted { return "定位能力被系统限制" }
            if update.locationUnavailable { return "暂时无法确定位置（可能在室内/地下）" }
            if update.accuracyLimited { return "当前处于「模糊定位」，只会返回城市级结果" }
            if update.stationary { return "设备静止，系统暂停了位置更新" }
            if update.insufficientlyInUse { return "App 不在使用中，系统暂停了位置更新" }
        } else {
            if !servicesEnabled { return "系统定位服务总开关已关闭" }
            switch authorization {
            case .denied:
                return "定位授权被拒绝，没有收到位置"
            case .restricted:
                return "定位能力被系统限制"
            default:
                break
            }
            if !isPreciseAccuracy { return "当前处于「模糊定位」，只会返回城市级结果" }
        }
        return nil
    }

    private func shouldResolve(for location: CLLocation) -> Bool {
        guard !isGeocoding else { return false }
        guard let last = lastResolvedLocation, let at = lastResolvedAt else { return true }
        if location.distance(from: last) >= autoRefreshDistance { return true }
        // 上一次没解析出地址时，隔一小段时间重试；已经有结果就不反复刷接口。
        let lastFailed = outcomes.isEmpty || outcomes.contains { $0.failure != nil }
        return lastFailed && Date().timeIntervalSince(at) >= autoRefreshInterval
    }

    // MARK: - 逆地理编码

    /// 手动触发一次解析（用当前定位）。
    func resolveCurrentLocation() {
        guard let location = currentLocation else {
            locationErrorMessage = "还没有定位结果，先点「开始定位」"
            return
        }
        resolve(location: location, accuracy: location.horizontalAccuracy, force: true)
    }

    /// 用当前定位发起解析。
    func resolve(
        location: CLLocation,
        accuracy: CLLocationDistance?,
        force: Bool = false
    ) {
        guard force || !isGeocoding else { return }
        lastResolvedLocation = location
        lastResolvedAt = Date()
        lastQueryCoordinate = location.coordinate

        resolveTask?.cancel()
        resolveTask = Task { [weak self] in
            await self?.runEngines(for: location, accuracy: accuracy)
        }
    }

    /// 手动坐标：输入任意经纬度做解析，用来验证已知地点的准确度。
    func resolveManualCoordinate() async {
        guard let coordinate = CoordinateParser.parse(
            latitude: manualLatitude,
            longitude: manualLongitude
        ) else {
            manualErrorMessage = "坐标格式不对，示例：39.9087, 116.3975"
            return
        }
        manualErrorMessage = nil
        manualLatitude = String(format: "%.6f", coordinate.latitude)
        manualLongitude = String(format: "%.6f", coordinate.longitude)

        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        lastQueryCoordinate = coordinate
        // 手输坐标没有真实定位精度，标记为未知，避免误读成「无限精确」。
        await runEngines(for: location, accuracy: nil)
    }

    /// 批量核对：一次性解析一串已知坐标，结果会写进日志和历史记录。
    /// 这是给「想知道到底准不准」准备的口子，可以在不改代码的情况下拿几十个点做统计。
    ///
    /// 用法（模拟器）：
    ///   SIMCTL_CHILD_LOCATIONLAB_POINTS="39.9087,116.3975;31.2397,121.4907" \
    ///   SIMCTL_CHILD_LOCATIONLAB_ENGINES="coreLocation,mapKit" \
    ///   xcrun simctl launch --console-pty <设备> <bundle id>
    func resolveBatch(points rawPoints: String, engines rawEngines: String?) async {
        if let rawEngines {
            let parsed = Set(
                rawEngines
                    .split(separator: ",")
                    .compactMap { GeocodingEngine(rawValue: $0.trimmingCharacters(in: .whitespaces)) }
            )
            if !parsed.isEmpty { selectedEngines = parsed }
        }
        // 批量核对时关掉自动刷新，避免实时定位的结果穿插进来。
        autoRefresh = false

        for raw in rawPoints.split(separator: ";") {
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let coordinate = CoordinateParser.parse(latitude: text, longitude: "") else {
                LocationLabLog.geocoding.error("批量核对：坐标无法解析「\(text, privacy: .public)」")
                continue
            }
            let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            lastQueryCoordinate = coordinate
            // 手输坐标没有真实定位精度，标记为未知。
            await runEngines(for: location, accuracy: nil)
        }
    }

    private func runEngines(for location: CLLocation, accuracy: CLLocationDistance?) async {
        let engines = GeocodingEngine.allCases.filter { selectedEngines.contains($0) }
        guard !engines.isEmpty else { return }
        // 一次只跑一批，避免多个来源（自动刷新 / 手动 / 批量测试）互相覆盖结果。
        guard !isGeocoding else { return }

        isGeocoding = true
        defer { isGeocoding = false }

        let collected = await withTaskGroup(of: GeocodeOutcome.self) { group in
            for engine in engines {
                group.addTask { [locale] in
                    await Self.run(engine: engine, location: location, accuracy: accuracy, locale: locale)
                }
            }
            var results: [GeocodeOutcome] = []
            for await outcome in group {
                results.append(outcome)
            }
            return results
        }

        outcomes = engines.compactMap { engine in
            collected.first { $0.engine == engine }
        }
        recordHistory()
    }

    /// 单个引擎的一次调用：计时 + 归类错误，不抛错，失败信息放进 outcome。
    private nonisolated static func run(
        engine: GeocodingEngine,
        location: CLLocation,
        accuracy: CLLocationDistance?,
        locale: Locale
    ) async -> GeocodeOutcome {
        let started = Date()
        let query = String(
            format: "%.6f, %.6f",
            location.coordinate.latitude,
            location.coordinate.longitude
        )
        do {
            let candidates = try await ReverseGeocodingService.candidates(
                engine: engine,
                at: location,
                locale: locale
            )
            let elapsed = Date().timeIntervalSince(started)
            LocationLabLog.geocoding.log(
                """
                \(engine.rawValue, privacy: .public) 查询 \(query, privacy: .public) \
                耗时 \(elapsed, privacy: .public)s 候选 \(candidates.count, privacy: .public) 条 \
                首选「\(candidates.first?.headline ?? "无", privacy: .public)」 \
                地址「\(candidates.first?.formattedAddress ?? "无", privacy: .public)」 \
                偏差 \(candidates.first?.offsetDistance ?? -1, privacy: .public) 米 \
                层级 \(candidates.first?.granularity.title ?? "无", privacy: .public)
                """
            )
            if candidates.isEmpty {
                return GeocodeOutcome(
                    engine: engine,
                    coordinate: location.coordinate,
                    horizontalAccuracy: accuracy,
                    elapsed: elapsed,
                    candidates: [],
                    failure: GeocodingFailure.noResult.localizedDescription
                )
            }
            return GeocodeOutcome(
                engine: engine,
                coordinate: location.coordinate,
                horizontalAccuracy: accuracy,
                elapsed: elapsed,
                candidates: candidates,
                failure: nil
            )
        } catch {
            LocationLabLog.geocoding.error(
                "\(engine.rawValue, privacy: .public) 查询 \(query, privacy: .public) 失败：\(error.localizedDescription, privacy: .public)"
            )
            return GeocodeOutcome(
                engine: engine,
                coordinate: location.coordinate,
                horizontalAccuracy: accuracy,
                elapsed: Date().timeIntervalSince(started),
                candidates: [],
                failure: GeocodingFailure.describe(error).localizedDescription
            )
        }
    }

    // MARK: - 结论

    /// 针对某一条结果给出准确度评级与结论。
    func assessment(for outcome: GeocodeOutcome) -> AccuracyAssessment {
        guard let best = outcome.best else {
            return AccuracyAssessment(
                locationGrade: grade(accuracy: outcome.horizontalAccuracy),
                addressGrade: .unknown,
                offsetGrade: .unknown,
                summary: outcome.failure ?? "没有拿到结果",
                notes: []
            )
        }

        let locationGrade = grade(accuracy: outcome.horizontalAccuracy)
        let addressGrade = best.granularity.grade

        // 有些引擎会把输入坐标原样回显成「命中点」，这时偏差恒为 0，
        // 看着完美但没有信息量，需要单独说明，否则会误判成「非常准」。
        let isEchoedCoordinate = (best.offsetDistance ?? .greatestFiniteMagnitude) < 0.5
        let offsetGrade = isEchoedCoordinate ? .unknown : grade(offset: best.offsetDistance)

        var notes: [String] = []
        if isEchoedCoordinate {
            notes.append("命中点与输入坐标完全重合，说明这个引擎只是把输入坐标回显了，偏差指标在这里没有参考价值；判断准确度要看地址文字本身对不对")
        }
        if accuracyAuthorization == .reducedAccuracy {
            notes.append("当前是「模糊定位」授权：系统会把位置先模糊到城市级，逆地理编码自然只能给出城市级地址")
        }
        if isSimulatedLocation {
            notes.append("当前坐标来自模拟定位（软件模拟或外接设备），精度数值不代表真实 GPS 表现")
        }
        if let radius = best.regionRadius {
            notes.append("系统认为该地址的范围半径约 \(GeoFormat.distance(radius))，命中点偏差小于这个半径都算「落在同一个地址范围内」")
        }
        if outcome.candidates.count > 1,
           let first = outcome.candidates.first?.coordinate,
           let second = outcome.candidates[1].coordinate {
            let gap = CLLocation(latitude: first.latitude, longitude: first.longitude)
                .distance(from: CLLocation(latitude: second.latitude, longitude: second.longitude))
            notes.append("第 2 候选与第 1 候选相距 \(GeoFormat.distance(gap))，候选越分散说明系统对该位置越不确定")
        }

        let offsetText = isEchoedCoordinate
            ? "命中点回显了输入坐标"
            : "命中点与输入坐标相差 \(GeoFormat.distance(best.offsetDistance))"
        let summary = "定位精度 \(GeoFormat.accuracy(outcome.horizontalAccuracy))，地址解析到「\(best.granularity.title)」，"
            + offsetText
            + "，耗时 \(GeoFormat.duration(outcome.elapsed))。综合评级：\(overallGrade(location: locationGrade, address: addressGrade, offset: offsetGrade).title)。"

        return AccuracyAssessment(
            locationGrade: locationGrade,
            addressGrade: addressGrade,
            offsetGrade: offsetGrade,
            summary: summary,
            notes: notes
        )
    }

    private func overallGrade(
        location: AccuracyGrade,
        address: AccuracyGrade,
        offset: AccuracyGrade
    ) -> AccuracyGrade {
        [location, address, offset].filter { $0 != .unknown }.min { $0.rank < $1.rank } ?? .unknown
    }

    func grade(accuracy: CLLocationDistance?) -> AccuracyGrade {
        guard let accuracy, accuracy >= 0 else { return .unknown }
        if accuracy <= 10 { return .excellent }
        if accuracy <= 30 { return .good }
        if accuracy <= 65 { return .fair }
        return .poor
    }

    func grade(offset: CLLocationDistance?) -> AccuracyGrade {
        guard let offset, offset.isFinite, offset >= 0 else { return .unknown }
        if offset <= 25 { return .excellent }
        if offset <= 100 { return .good }
        if offset <= 500 { return .fair }
        return .poor
    }

    /// 两个引擎的横向对比结论。
    var engineComparisonNote: String? {
        let withPoints = outcomes.compactMap { outcome -> (GeocodingEngine, CLLocationCoordinate2D, String)? in
            guard let best = outcome.best, let coordinate = best.coordinate else { return nil }
            return (outcome.engine, coordinate, best.formattedAddress)
        }
        guard withPoints.count >= 2 else { return nil }

        let (firstEngine, firstCoordinate, firstAddress) = withPoints[0]
        let (secondEngine, secondCoordinate, secondAddress) = withPoints[1]
        let gap = CLLocation(latitude: firstCoordinate.latitude, longitude: firstCoordinate.longitude)
            .distance(from: CLLocation(latitude: secondCoordinate.latitude, longitude: secondCoordinate.longitude))

        let head = "\(firstEngine.shortTitle) 与 \(secondEngine.shortTitle) 的命中点相距 \(GeoFormat.distance(gap))"
        if firstAddress == secondAddress {
            return head + "，给出的地址完全一致，可以认为这个坐标的地址是明确的。"
        }
        if gap <= 100 {
            return head + "，地址文字不同但范围一致，属于同一地点的不同表述。"
        }
        return head + "，且地址不一致。这通常说明该坐标正好落在两个地址范围的边界上，结果会随引擎而变。"
    }

    /// 地图上要画的点：原始坐标 + 各引擎命中点。
    var mapPoints: [MatchPoint] {
        var points: [MatchPoint] = []
        for outcome in outcomes {
            guard let best = outcome.best, let coordinate = best.coordinate else { continue }
            points.append(MatchPoint(engine: outcome.engine, coordinate: coordinate, label: best.headline))
        }
        return points
    }

    /// 地图内容的指纹：输入坐标或命中点变化时用它重建地图，让视野重新框住所有点。
    var mapContentKey: String {
        guard let query = lastQueryCoordinate else { return "empty" }
        let queryKey = String(format: "%.5f,%.5f", query.latitude, query.longitude)
        let pointKeys = mapPoints.map {
            String(format: "%.5f,%.5f", $0.coordinate.latitude, $0.coordinate.longitude)
        }
        return ([queryKey] + pointKeys).joined(separator: "|")
    }

    // MARK: - 历史记录

    private func recordHistory() {
        let entries = outcomes.compactMap { outcome -> HistoryEntry? in
            guard let best = outcome.best else { return nil }
            return HistoryEntry(
                date: Date(),
                coordinate: outcome.coordinate,
                horizontalAccuracy: outcome.horizontalAccuracy,
                engine: outcome.engine,
                address: best.formattedAddress.isEmpty ? best.headline : best.formattedAddress,
                offsetDistance: best.offsetDistance
            )
        }
        guard !entries.isEmpty else { return }
        history.insert(contentsOf: entries, at: 0)
        if history.count > 30 {
            history = Array(history.prefix(30))
        }
    }

    func clearHistory() {
        history.removeAll()
    }
}
