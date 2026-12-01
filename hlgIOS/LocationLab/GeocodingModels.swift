//
//  GeocodingModels.swift
//  hlgIOS
//
//  「逆地理编码实验台」的数据模型。
//
//  这个功能的目的只有一个：判断 iOS 自带的「坐标 → 文字地址」到底准不准。
//  所以模型里刻意保留了所有能用于判断准确度的信息：
//  原始定位精度、逆地理编码耗时、返回的命中点坐标与原始坐标的偏差、地址解析到哪一级，
//  以及多个候选结果之间的距离关系。
//

import CoreLocation
import Foundation

// MARK: - 逆地理编码引擎

/// iOS 提供两套「坐标 → 地址」的实现。CLGeocoder 来自 CoreLocation，
/// 自 iOS 26 起被标记为弃用，官方替代方案是 MapKit 的 MKReverseGeocodingRequest。
/// 两套都接进来，可以直接对比同一坐标下谁更准。
enum GeocodingEngine: String, CaseIterable, Identifiable, Sendable {
    case coreLocation
    case mapKit

    var id: String { rawValue }

    /// 结果卡片上用的一行标题。
    nonisolated var title: String {
        switch self {
        case .coreLocation: "CoreLocation · CLGeocoder"
        case .mapKit:
            if #available(iOS 26.0, *) {
                "MapKit · MKReverseGeocodingRequest"
            } else {
                "MapKit · 兼容地址解析"
            }
        }
    }

    /// 窄空间（表格、图例）里用的短名。
    var shortTitle: String {
        switch self {
        case .coreLocation: "CLGeocoder"
        case .mapKit: "MapKit"
        }
    }

    /// 背景说明：可用版本 + 弃用状态。
    var note: String {
        switch self {
        case .coreLocation: "iOS 5 起可用 · iOS 26 起已弃用"
        case .mapKit:
            if #available(iOS 26.0, *) {
                "iOS 26 起的官方替代方案"
            } else {
                "iOS 18～25 使用系统逆地理编码兼容回退"
            }
        }
    }

    var symbolName: String {
        switch self {
        case .coreLocation: "location.viewfinder"
        case .mapKit: "map"
        }
    }
}

// MARK: - 地址解析深度

/// 系统把坐标还原到了哪一级行政区。解析层级越深，通常越有价值。
enum AddressGranularity: Int, Comparable, Sendable {
    case unknown = 0
    case country
    case province
    case city
    case district
    case street
    case houseNumber

    static func < (lhs: AddressGranularity, rhs: AddressGranularity) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    nonisolated var title: String {
        switch self {
        case .unknown: "无法判断"
        case .country: "国家/地区"
        case .province: "省/直辖市"
        case .city: "城市"
        case .district: "区/县"
        case .street: "街道"
        case .houseNumber: "门牌号"
        }
    }

    /// 层级本身说明的准确度水平。
    var grade: AccuracyGrade {
        switch self {
        case .unknown: .unknown
        case .country, .province: .poor
        case .city: .fair
        case .district: .good
        case .street, .houseNumber: .excellent
        }
    }
}

// MARK: - 准确度评级

/// 统一的好/中/差评级，界面用它决定颜色和文案。
enum AccuracyGrade: Sendable {
    case excellent
    case good
    case fair
    case poor
    case unknown

    var title: String {
        switch self {
        case .excellent: "很好"
        case .good: "良好"
        case .fair: "一般"
        case .poor: "偏差明显"
        case .unknown: "未知"
        }
    }
}

// MARK: - 地址字段

/// 地址的单个组成部分，用于「逐字段核对」系统到底识别出了什么。
struct AddressField: Identifiable, Hashable, Sendable {
    let id = UUID()
    let label: String
    let value: String
}

// MARK: - 候选结果

/// 一次逆地理编码返回的一条候选结果。
/// CLGeocoder 一次可能返回多条（按置信度从高到低），MapKit 同理。
struct GeocodeCandidate: Identifiable, Sendable {
    let id = UUID()
    /// 主行：POI 名称或最主要的地址行。
    let headline: String
    /// 完整地址。
    let formattedAddress: String
    /// 结构化字段，用于核对每一个行政区划。
    let fields: [AddressField]
    /// 系统给出的「命中点」坐标。注意它和输入坐标通常不完全重合。
    let coordinate: CLLocationCoordinate2D?
    /// 命中点与输入坐标之间的距离（米）。
    let offsetDistance: CLLocationDistance?
    /// 解析到的行政区划层级。
    let granularity: AddressGranularity
    /// 系统对该地址范围的置信半径（region 半径，单位米）。
    let regionRadius: CLLocationDistance?
}

// MARK: - 单个引擎的一次结果

/// 一个引擎对同一个坐标的一次完整回答，包含耗时与失败原因。
struct GeocodeOutcome: Identifiable, Sendable {
    let id = UUID()
    let engine: GeocodingEngine
    let coordinate: CLLocationCoordinate2D
    /// 输入坐标自身的水平精度（± 米），来自定位结果。
    let horizontalAccuracy: CLLocationDistance?
    /// 逆地理编码耗时。
    let elapsed: TimeInterval
    let candidates: [GeocodeCandidate]
    /// 非 nil 表示这次调用失败或没有结果。
    let failure: String?

    var best: GeocodeCandidate? { candidates.first }
}

// MARK: - 地图标注点

/// 地图上的一个点：原始定位点或某个引擎给出的命中点。
struct MatchPoint: Identifiable, Sendable {
    let id = UUID()
    let engine: GeocodingEngine
    let coordinate: CLLocationCoordinate2D
    let label: String
}

// MARK: - 准确性结论

/// 把「定位精度 / 地址层级 / 命中点偏差」三项合成一句人话结论。
struct AccuracyAssessment: Sendable {
    let locationGrade: AccuracyGrade
    let addressGrade: AccuracyGrade
    let offsetGrade: AccuracyGrade
    let summary: String
    let notes: [String]
}

extension AccuracyGrade {
    /// 用于比较的排序值，越大越好。
    var rank: Int {
        switch self {
        case .unknown: -1
        case .poor: 0
        case .fair: 1
        case .good: 2
        case .excellent: 3
        }
    }
}

// MARK: - 历史记录

/// 历史记录用于横向对比「同一个点重复查询是否稳定」「不同点的偏差有多大」。
struct HistoryEntry: Identifiable, Sendable {
    let id = UUID()
    let date: Date
    let coordinate: CLLocationCoordinate2D
    let horizontalAccuracy: CLLocationDistance?
    let engine: GeocodingEngine
    let address: String
    let offsetDistance: CLLocationDistance?

    var coordinateText: String {
        String(format: "%.6f, %.6f", coordinate.latitude, coordinate.longitude)
    }
}

// MARK: - 格式化辅助

enum GeoFormat {
    static func distance(_ value: CLLocationDistance?) -> String {
        guard let value, value.isFinite, value >= 0 else { return "—" }
        if value < 1 { return "小于 1 米" }
        if value < 1000 { return String(format: "%.1f 米", value) }
        return String(format: "%.2f 公里", value / 1000)
    }

    static func accuracy(_ value: CLLocationDistance?) -> String {
        guard let value, value.isFinite, value >= 0 else { return "—" }
        return String(format: "±%.0f 米", value)
    }

    /// 不带 ± 的普通米数，用于海拔这类没有「误差范围」含义的数值。
    static func meters(_ value: CLLocationDistance?) -> String {
        guard let value, value.isFinite else { return "—" }
        return String(format: "%.1f 米", value)
    }

    static func duration(_ value: TimeInterval) -> String {
        if value < 1 { return String(format: "%.0f 毫秒", value * 1000) }
        return String(format: "%.2f 秒", value)
    }

    static func coordinate(_ coordinate: CLLocationCoordinate2D) -> String {
        String(format: "%.6f, %.6f", coordinate.latitude, coordinate.longitude)
    }
}

// MARK: - 坐标解析

enum CoordinateParser {
    /// 解析手输坐标，兼容「39.9087, 116.3975」「39.9087 116.3975」两种写法。
    static func parse(latitude: String, longitude: String) -> CLLocationCoordinate2D? {
        let lat = latitude.trimmingCharacters(in: .whitespacesAndNewlines)
        let lon = longitude.trimmingCharacters(in: .whitespacesAndNewlines)

        if let latValue = Double(lat), let lonValue = Double(lon),
           CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: latValue, longitude: lonValue)) {
            return CLLocationCoordinate2D(latitude: latValue, longitude: lonValue)
        }

        // 支持把「纬度, 经度」整段粘贴进任一个输入框。
        for raw in [lat, lon] {
            let parts = raw.split(whereSeparator: { $0 == "," || $0 == " " || $0 == "，" })
            guard parts.count == 2,
                  let latValue = Double(parts[0]),
                  let lonValue = Double(parts[1]),
                  CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: latValue, longitude: lonValue))
            else { continue }
            return CLLocationCoordinate2D(latitude: latValue, longitude: lonValue)
        }
        return nil
    }
}

// MARK: - 文本地址的层级推断

/// MapKit 只提供整条地址字符串（MKAddress.fullAddress），没有分字段。
/// 这里用中文地址的常见后缀来推断解析深度，属于「按文本推断」，界面上会标注出来。
enum AddressTextParser {
    static func granularity(from text: String) -> AddressGranularity {
        guard !text.isEmpty else { return .unknown }
        if text.contains("号") || text.contains("弄") { return .houseNumber }
        if ["路", "街", "道", "巷", "大街", "大道"].contains(where: text.contains) { return .street }
        if text.contains("区") || text.contains("县") { return .district }
        if text.contains("市") { return .city }
        if text.contains("省") { return .province }
        return .country
    }
}
