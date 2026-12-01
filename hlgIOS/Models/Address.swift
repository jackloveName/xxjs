import Foundation

struct Address: Decodable, Identifiable, Hashable {
    let addrId: Int?
    let consignee: String?
    let mobile: String?
    let province: String?
    let city: String?
    let area: String?
    let provinceId: Int?
    let cityId: Int?
    let areaId: Int?
    let addr: String?
    let lat: FlexDouble?
    let lng: FlexDouble?
    let isDefault: FlexBool?

    var id: Int { addrId ?? 0 }
    var isDefaultValue: Bool { isDefault?.value ?? false }

    var fullAddress: String {
        [province, city, area, addr]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    var coordinate: (lat: Double, lng: Double)? {
        guard let lat = lat?.value, let lng = lng?.value, lat != 0, lng != 0 else { return nil }
        return (lat, lng)
    }
}

struct Area: Decodable, Identifiable, Hashable {
    let areaId: Int?
    let name: String?
    let parentId: Int?
    let level: Int?

    var id: Int { areaId ?? 0 }
}

/// `/mall_order/area/list` 返回的完整省市区树。
struct AdministrativeRegion: Identifiable, Hashable {
    let areaId: Int
    let areaName: String
    let areas: [AdministrativeRegion]?

    var id: Int { areaId }
}

extension AdministrativeRegion: Decodable {
    private enum CodingKeys: String, CodingKey {
        case areaId
        case areaName
        case areas
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let value = try? container.decode(Int.self, forKey: .areaId) {
            areaId = value
        } else if let value = try? container.decode(String.self, forKey: .areaId),
                  let parsed = Int(value) {
            areaId = parsed
        } else {
            throw DecodingError.dataCorruptedError(
                forKey: .areaId,
                in: container,
                debugDescription: "areaId 不是有效数字"
            )
        }
        areaName = (try? container.decode(String.self, forKey: .areaName)) ?? ""
        areas = try? container.decode([AdministrativeRegion].self, forKey: .areas)
    }
}
