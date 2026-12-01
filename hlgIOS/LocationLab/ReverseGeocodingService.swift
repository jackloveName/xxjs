//
//  ReverseGeocodingService.swift
//  hlgIOS
//
//  逆地理编码的调用层：把两个引擎的结果整理成统一的 GeocodeCandidate。
//
//  说明：CLGeocoder 在 iOS 26 上已被标记弃用（编译器会给出弃用警告），
//  这里仍然保留它，因为需求就是验证这套 CoreLocation 自带能力准不准；
//  MapKit 的实现放在旁边，用来做对照。
//

import Contacts
import CoreLocation
import Foundation
import MapKit
import OSLog

/// 逆地理编码的诊断日志：在 Xcode 控制台或「控制台」App 里搜索子系统
/// `devplaceholder.hlgIOS.LocationLab` 就能看到每次查询的原始结果，
/// 方便在真机上核对「系统到底返回了什么」。
enum LocationLabLog {
    nonisolated static let geocoding = Logger(
        subsystem: "devplaceholder.hlgIOS.LocationLab",
        category: "geocoding"
    )
    nonisolated static let location = Logger(
        subsystem: "devplaceholder.hlgIOS.LocationLab",
        category: "location"
    )
}

enum ReverseGeocodingService {
    /// 逆地理编码要求联网（结果由 Apple 服务端返回），失败原因大多和网络有关。
    static func candidates(
        engine: GeocodingEngine,
        at location: CLLocation,
        locale: Locale
    ) async throws -> [GeocodeCandidate] {
        switch engine {
        case .coreLocation:
            return try await coreLocationCandidates(at: location, locale: locale)
        case .mapKit:
            if #available(iOS 26.0, *) {
                return try await mapKitCandidates(at: location, locale: locale)
            }
            // MapKit's dedicated reverse-geocoding request was introduced in
            // iOS 26. iOS 18-25 use the system geocoder as a compatible
            // fallback so the feature remains available without an OS bump.
            return try await coreLocationCandidates(at: location, locale: locale)
        }
    }

    // MARK: - CoreLocation / CLGeocoder

    private static func coreLocationCandidates(
        at location: CLLocation,
        locale: Locale
    ) async throws -> [GeocodeCandidate] {
        let placemarks = try await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: locale)
        return placemarks.map { candidate(from: $0, query: location) }
    }

    private static func candidate(from placemark: CLPlacemark, query: CLLocation) -> GeocodeCandidate {
        let matched = placemark.location
        let granularity = granularity(of: placemark)

        var fields: [AddressField] = []
        func append(_ label: String, _ value: String?) {
            guard let value, !value.isEmpty else { return }
            fields.append(AddressField(label: label, value: value))
        }

        append("国家/地区", placemark.country)
        append("省/直辖市", placemark.administrativeArea)
        append("城市", placemark.locality)
        append("区/街道办", placemark.subLocality)
        append("街道", placemark.thoroughfare)
        append("门牌号", placemark.subThoroughfare)
        append("邮编", placemark.postalCode)
        append("ISO 代码", placemark.isoCountryCode)
        append("时区", placemark.timeZone?.identifier)
        if let interests = placemark.areasOfInterest, !interests.isEmpty {
            append("兴趣点", interests.joined(separator: "、"))
        }

        let formatted = formattedAddress(from: placemark)

        return GeocodeCandidate(
            headline: placemark.name ?? formatted,
            formattedAddress: formatted,
            fields: fields,
            coordinate: matched?.coordinate,
            offsetDistance: matched.map { $0.distance(from: query) },
            granularity: granularity,
            regionRadius: (placemark.region as? CLCircularRegion)?.radius
        )
    }

    /// 优先用 CNPostalAddressFormatter 生成符合当地习惯的地址串，失败时退回到手工拼接。
    private static func formattedAddress(from placemark: CLPlacemark) -> String {
        if let postal = placemark.postalAddress {
            let formatted = CNPostalAddressFormatter()
                .string(from: postal)
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !formatted.isEmpty { return formatted }
        }

        var parts: [String] = []
        if let country = placemark.country { parts.append(country) }
        if let area = placemark.administrativeArea { parts.append(area) }
        if let city = placemark.locality { parts.append(city) }
        if let district = placemark.subLocality { parts.append(district) }
        if let street = placemark.thoroughfare {
            parts.append(street + (placemark.subThoroughfare ?? ""))
        }
        if parts.isEmpty, let name = placemark.name { parts.append(name) }
        return parts.joined()
    }

    private static func granularity(of placemark: CLPlacemark) -> AddressGranularity {
        if placemark.subThoroughfare != nil, placemark.thoroughfare != nil { return .houseNumber }
        if placemark.thoroughfare != nil { return .street }
        if placemark.subLocality != nil { return .district }
        if placemark.locality != nil { return .city }
        if placemark.administrativeArea != nil { return .province }
        if placemark.country != nil { return .country }
        return .unknown
    }

    // MARK: - MapKit / MKReverseGeocodingRequest

    @available(iOS 26.0, *)
    private static func mapKitCandidates(
        at location: CLLocation,
        locale: Locale
    ) async throws -> [GeocodeCandidate] {
        guard let request = MKReverseGeocodingRequest(location: location) else {
            throw GeocodingFailure.engineUnavailable("MapKit 不接受这个坐标")
        }
        request.preferredLocale = locale
        let items = try await request.mapItems
        return items.map { candidate(from: $0, query: location) }
    }

    @available(iOS 26.0, *)
    private static func candidate(from item: MKMapItem, query: CLLocation) -> GeocodeCandidate {
        // MKMapItem 在 iOS 26 上提供了 location / address / addressRepresentations，
        // 旧的 placemark 属性已弃用，这里不使用它。
        let fullAddress = item.address?.fullAddress
            ?? item.addressRepresentations?.fullAddress(includingRegion: true, singleLine: true)
            ?? ""
        let matched = item.location

        var fields: [AddressField] = []
        func append(_ label: String, _ value: String?) {
            guard let value, !value.isEmpty else { return }
            fields.append(AddressField(label: label, value: value))
        }

        append("完整地址", fullAddress)
        append("简址", item.address?.shortAddress)
        append("城市", item.addressRepresentations?.cityName)
        append("城市（含上级）", item.addressRepresentations?.cityWithContext)
        append("国家/地区", item.addressRepresentations?.regionName)
        append("电话", item.phoneNumber)
        append("类别", item.pointOfInterestCategory?.rawValue)
        append("时区", item.timeZone?.identifier)

        return GeocodeCandidate(
            headline: item.name ?? fullAddress,
            formattedAddress: fullAddress,
            fields: fields,
            coordinate: matched.coordinate,
            offsetDistance: matched.distance(from: query),
            granularity: AddressTextParser.granularity(from: fullAddress),
            regionRadius: nil
        )
    }
}

// MARK: - 错误

enum GeocodingFailure: LocalizedError {
    case engineUnavailable(String)
    case noResult
    case transport(String)
    case underlying(String)

    var errorDescription: String? {
        switch self {
        case .engineUnavailable(let reason): reason
        case .noResult: "系统没有返回任何地址"
        case .transport(let reason): reason
        case .underlying(let reason): reason
        }
    }

    /// 把 CoreLocation / MapKit 的错误翻译成能直接指导排查的中文说明。
    static func describe(_ error: Error) -> GeocodingFailure {
        let nsError = error as NSError

        if nsError.domain == CLError.errorDomain, let code = CLError.Code(rawValue: nsError.code) {
            switch code {
            case .network:
                return .transport("网络请求失败：逆地理编码由 Apple 服务端完成，需要能访问 Apple 服务")
            case .geocodeFoundNoResult:
                return .noResult
            case .geocodeFoundPartialResult:
                return .underlying("系统只匹配到部分地址，精度有限")
            case .geocodeCanceled:
                return .underlying("请求被取消")
            default:
                break
            }
        }

        if nsError.domain == MKError.errorDomain,
           let code = MKError.Code(rawValue: UInt(nsError.code)) {
            switch code {
            case .loadingThrottled:
                return .transport("请求过于频繁，已被限流")
            case .serverFailure:
                return .transport("Apple 服务端返回失败")
            case .placemarkNotFound:
                return .noResult
            default:
                break
            }
        }

        return .underlying(nsError.localizedDescription)
    }
}
