//
//  LocationLabView.swift
//  hlgIOS
//
//  「定位 + 逆地理编码」实验台界面。
//  设计目标是让「准不准」一眼可见：
//  上面是原始定位数据，中间是系统给出的地址和命中点偏差，下面是多引擎对比与历史记录。
//

import CoreLocation
import MapKit
import SwiftUI

struct LocationLabView: View {
    @State private var model = LocationLabModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PermissionCard(model: model)
                    LiveLocationCard(model: model)

                    if let coordinate = model.lastQueryCoordinate {
                        ResultMapCard(
                            query: coordinate,
                            accuracyRadius: model.currentLocation?.horizontalAccuracy,
                            points: model.mapPoints
                        )
                        // 每次输入坐标或候选点变化都重建地图，让视野重新框住所有点。
                        .id(model.mapContentKey)
                    }

                    if let comparison = model.engineComparisonNote {
                        LabCard(title: "两套引擎的差异", symbol: "arrow.left.arrow.right") {
                            Text(comparison)
                                .font(.callout)
                        }
                    }

                    ForEach(model.outcomes) { outcome in
                        OutcomeCard(model: model, outcome: outcome)
                    }

                    if model.isGeocoding, model.outcomes.isEmpty {
                        LabCard(title: "正在解析", symbol: "hourglass") {
                            ProgressView()
                        }
                    }

                    ManualCoordinateCard(model: model)
                    HistoryCard(model: model)
                }
                .padding(16)
            }
            .navigationTitle("定位与逆地理编码")
            .task {
                // 打开即开始定位，省去一次点击；随时可以用右上角按钮停止。
                model.startLocating()

                // 命令行批量核对入口，见 LocationLabModel.resolveBatch 的注释。
                if let points = ProcessInfo.processInfo.environment["LOCATIONLAB_POINTS"] {
                    await model.resolveBatch(
                        points: points,
                        engines: ProcessInfo.processInfo.environment["LOCATIONLAB_ENGINES"]
                    )
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(model.isLocating ? "停止定位" : "开始定位") {
                        model.toggleLocating()
                    }
                }
            }
        }
    }
}

// MARK: - 通用容器

private struct LabCard<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct GradeChip: View {
    let title: String
    let grade: AccuracyGrade
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(detail)
                .font(.callout.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(grade.title)
                .font(.caption2.weight(.bold))
                .foregroundStyle(grade.tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(grade.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
    }
}

private struct KeyValueRow: View {
    let label: String
    let value: String
    var mono = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 92, alignment: .leading)
            Text(value)
                .font(mono ? .caption.monospaced() : .callout)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - 授权状态

private struct PermissionCard: View {
    let model: LocationLabModel

    var body: some View {
        LabCard(title: "定位授权", symbol: "lock.shield") {
            KeyValueRow(label: "授权状态", value: model.authorizationDescription)
            KeyValueRow(
                label: "精度模式",
                value: model.isPreciseAccuracy ? "精确位置" : "模糊位置（城市级）"
            )
            KeyValueRow(label: "定位总开关", value: model.servicesEnabled ? "已开启" : "已关闭")
            if model.isSimulatedLocation {
                KeyValueRow(label: "位置来源", value: "模拟定位（非真实 GPS）")
            }

            HStack(spacing: 10) {
                Button("请求授权") { model.requestAuthorization() }
                    .buttonStyle(.bordered)
                if !model.isPreciseAccuracy {
                    Button("去设置里开启精确位置") { openSystemSettings() }
                        .buttonStyle(.bordered)
                }
            }
            .font(.callout)

            Text("提示：授权选「模糊位置」时，系统会先把坐标模糊到城市级，逆地理编码只能得到城市级地址，这时的偏差不是引擎的问题。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func openSystemSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
        #endif
    }
}

// MARK: - 当前定位

private struct LiveLocationCard: View {
    let model: LocationLabModel

    var body: some View {
        LabCard(title: "当前定位（CoreLocation）", symbol: "location.fill") {
            if let location = model.currentLocation {
                KeyValueRow(
                    label: "纬度 / 经度",
                    value: GeoFormat.coordinate(location.coordinate),
                    mono: true
                )
                KeyValueRow(label: "水平精度", value: GeoFormat.accuracy(location.horizontalAccuracy))
                KeyValueRow(label: "垂直精度", value: GeoFormat.accuracy(location.verticalAccuracy))
                KeyValueRow(label: "海拔", value: GeoFormat.meters(location.altitude))
                KeyValueRow(
                    label: "速度",
                    value: location.speed >= 0 ? String(format: "%.2f 米/秒", location.speed) : "—"
                )
                KeyValueRow(
                    label: "定位时间",
                    value: location.timestamp.formatted(date: .omitted, time: .standard)
                )
                HStack(spacing: 8) {
                    GradeChip(
                        title: "定位精度",
                        grade: model.grade(accuracy: location.horizontalAccuracy),
                        detail: GeoFormat.accuracy(location.horizontalAccuracy)
                    )
                }
            } else {
                Text(model.isLocating ? "正在等待第一个定位结果…" : "点右上角「开始定位」获取当前坐标。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if let note = model.locationNote {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if let error = model.locationErrorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Toggle("位置变化后自动重新解析地址", isOn: Binding(
                get: { model.autoRefresh },
                set: { model.autoRefresh = $0 }
            ))
            .font(.callout)

            HStack(spacing: 10) {
                ForEach(GeocodingEngine.allCases) { engine in
                    Toggle(engine.shortTitle, isOn: Binding(
                        get: { model.selectedEngines.contains(engine) },
                        set: { model.setEngine(engine, enabled: $0) }
                    ))
                    .toggleStyle(.button)
                    .font(.caption)
                }
                Spacer(minLength: 0)
            }

            Button("立即重新解析当前坐标") { model.resolveCurrentLocation() }
                .buttonStyle(.borderedProminent)
                .disabled(model.currentLocation == nil || model.isGeocoding)
        }
    }
}

// MARK: - 地图

private struct ResultMapCard: View {
    let query: CLLocationCoordinate2D
    let accuracyRadius: CLLocationDistance?
    let points: [MatchPoint]

    var body: some View {
        Map(initialPosition: .region(region)) {
            if let accuracyRadius, accuracyRadius > 0 {
                MapCircle(center: query, radius: max(accuracyRadius, 5))
                    .foregroundStyle(.blue.opacity(0.12))
                    .stroke(.blue.opacity(0.45), lineWidth: 1)
            }
            Annotation("输入坐标", coordinate: query) {
                Image(systemName: "location.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.blue)
            }
            ForEach(points) { point in
                Annotation(point.engine.shortTitle, coordinate: point.coordinate) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.red)
                }
            }
        }
        .mapControls {
            MapScaleView()
            MapCompass()
        }
        .frame(height: 210)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    /// 视野要同时包住输入点和所有命中点，方便直接看出偏差。
    private var region: MKCoordinateRegion {
        guard let first = ([query] + points.map(\.coordinate)).first else {
            return MKCoordinateRegion(
                center: query,
                span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
            )
        }
        var minLat = first.latitude, maxLat = first.latitude
        var minLon = first.longitude, maxLon = first.longitude
        for coordinate in ([query] + points.map(\.coordinate)).dropFirst() {
            minLat = min(minLat, coordinate.latitude)
            maxLat = max(maxLat, coordinate.latitude)
            minLon = min(minLon, coordinate.longitude)
            maxLon = max(maxLon, coordinate.longitude)
        }
        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((maxLat - minLat) * 2.2, 0.002),
            longitudeDelta: max((maxLon - minLon) * 2.2, 0.002)
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}

// MARK: - 单个引擎的结果

private struct OutcomeCard: View {
    let model: LocationLabModel
    let outcome: GeocodeOutcome
    @State private var showFields = false
    @State private var copied = false

    var body: some View {
        LabCard(title: outcome.engine.title, symbol: outcome.engine.symbolName) {
            Text(outcome.engine.note)
                .font(.caption)
                .foregroundStyle(.secondary)

            if let failure = outcome.failure {
                Text(failure)
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            if let best = outcome.best {
                let assessment = model.assessment(for: outcome)

                Text(best.headline)
                    .font(.title3.weight(.semibold))
                    .textSelection(.enabled)

                if !best.formattedAddress.isEmpty {
                    Text(best.formattedAddress)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                HStack(spacing: 8) {
                    GradeChip(
                        title: "定位精度",
                        grade: assessment.locationGrade,
                        detail: GeoFormat.accuracy(outcome.horizontalAccuracy)
                    )
                    GradeChip(
                        title: "地址层级",
                        grade: assessment.addressGrade,
                        detail: best.granularity.title
                    )
                    GradeChip(
                        title: "命中点偏差",
                        grade: assessment.offsetGrade,
                        detail: GeoFormat.distance(best.offsetDistance)
                    )
                }

                Text(assessment.summary)
                    .font(.callout)

                ForEach(assessment.notes, id: \.self) { note in
                    Label(note, systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let coordinate = best.coordinate {
                    KeyValueRow(
                        label: "命中点坐标",
                        value: GeoFormat.coordinate(coordinate),
                        mono: true
                    )
                }
                KeyValueRow(label: "解析耗时", value: GeoFormat.duration(outcome.elapsed))
                if let radius = best.regionRadius {
                    KeyValueRow(label: "地址范围", value: GeoFormat.distance(radius))
                }

                DisclosureGroup("系统识别出的字段", isExpanded: $showFields) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(best.fields) { field in
                            KeyValueRow(label: field.label, value: field.value)
                        }
                        if best.fields.isEmpty {
                            Text("这个引擎没有返回分字段信息")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 6)
                }
                .font(.callout)

                if outcome.candidates.count > 1 {
                    Divider()
                    Text("系统返回的 \(outcome.candidates.count) 条候选")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(Array(outcome.candidates.enumerated()), id: \.element.id) { index, candidate in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(index + 1). \(candidate.headline)")
                                .font(.callout.weight(index == 0 ? .semibold : .regular))
                                .lineLimit(2)
                            Text("\(candidate.formattedAddress) ｜ 偏差 \(GeoFormat.distance(candidate.offsetDistance)) ｜ 层级 \(candidate.granularity.title)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button(copied ? "已复制" : "复制地址") {
                        copy(best.formattedAddress.isEmpty ? best.headline : best.formattedAddress)
                    }
                    .buttonStyle(.bordered)

                    if let coordinate = best.coordinate {
                        Button("复制命中点坐标") {
                            copy(GeoFormat.coordinate(coordinate))
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .font(.callout)
            } else if outcome.failure == nil {
                Text("这个引擎没有返回结果")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
        copied = true
    }
}

// MARK: - 手动坐标

private struct ManualCoordinateCard: View {
    let model: LocationLabModel

    private static let presets: [(String, Double, Double)] = [
        ("天安门", 39.908722, 116.397499),
        ("上海外滩", 31.239700, 121.490700),
        ("深圳市民中心", 22.545500, 114.054900),
        ("香港中环", 22.281900, 114.158000),
        ("Apple Park", 37.334900, -122.009000),
    ]

    var body: some View {
        LabCard(title: "手动坐标测试", symbol: "keyboard") {
            Text("输入一个已知地点的坐标，直接看系统还出来的地址对不对（不依赖定位）。")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                TextField("纬度，例如 39.908722", text: Binding(
                    get: { model.manualLatitude },
                    set: { model.manualLatitude = $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.callout.monospaced())

                TextField("经度，例如 116.397499", text: Binding(
                    get: { model.manualLongitude },
                    set: { model.manualLongitude = $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.callout.monospaced())
            }

            if let error = model.manualErrorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.presets, id: \.0) { preset in
                        Button(preset.0) {
                            model.manualLatitude = String(format: "%.6f", preset.1)
                            model.manualLongitude = String(format: "%.6f", preset.2)
                        }
                        .buttonStyle(.bordered)
                        .font(.caption)
                    }
                }
                .padding(.vertical, 2)
            }

            Button("解析这个坐标") {
                Task { await model.resolveManualCoordinate() }
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.isGeocoding)
        }
    }
}

// MARK: - 历史记录

private struct HistoryCard: View {
    let model: LocationLabModel

    var body: some View {
        LabCard(title: "历史记录", symbol: "clock.arrow.circlepath") {
            if model.history.isEmpty {
                Text("还没有记录。多测几个点，可以横向比较偏差大小。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(model.history) { entry in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(entry.engine.shortTitle)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.quaternary, in: Capsule())
                            Text(entry.coordinateText)
                                .font(.caption.monospaced())
                            Spacer(minLength: 0)
                            Text(GeoFormat.distance(entry.offsetDistance))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(model.grade(offset: entry.offsetDistance).tint)
                        }
                        Text(entry.address)
                            .font(.callout)
                            .lineLimit(2)
                        Text("定位精度 \(GeoFormat.accuracy(entry.horizontalAccuracy)) ｜ \(entry.date.formatted(date: .omitted, time: .standard))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Divider()
                }

                Button("清空记录") { model.clearHistory() }
                    .buttonStyle(.bordered)
                    .font(.callout)
            }
        }
    }
}

// MARK: - 评级配色

extension AccuracyGrade {
    var tint: Color {
        switch self {
        case .excellent: .green
        case .good: .teal
        case .fair: .orange
        case .poor: .red
        case .unknown: .secondary
        }
    }
}

#Preview {
    LocationLabView()
}
