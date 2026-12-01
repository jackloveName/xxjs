import Foundation

struct AdministrativeRegionNode: Decodable {
    let code: String
    let name: String
    let children: [AdministrativeRegionNode]?
}

@MainActor
enum AdministrativeRegionCatalog {
    private static let roots: [AdministrativeRegionNode] = {
        guard let url = Bundle.main.url(forResource: "pca-code", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            return []
        }
        return (try? JSONDecoder().decode([AdministrativeRegionNode].self, from: data)) ?? []
    }()

    static func provinces() -> [Area] {
        roots.map { area(from: $0, level: 1) }
    }

    static func cities(provinceId: Int) -> [Area] {
        guard let province = node(code: provinceId) else { return [] }
        return (province.children ?? []).map {
            area(from: $0, level: 2, parentId: provinceId)
        }
    }

    static func districts(cityId: Int) -> [Area] {
        guard let city = node(code: cityId) else { return [] }
        return (city.children ?? []).map {
            area(from: $0, level: 3, parentId: cityId)
        }
    }

    /// 网络不可用时，将随包行政区代码转换成与服务端一致的树结构。
    static func fallbackTree() -> [AdministrativeRegion] {
        roots.map(administrativeRegion)
    }

    private static func node(code: Int) -> AdministrativeRegionNode? {
        for province in roots {
            if Int(province.code) == code { return province }
            for city in province.children ?? [] {
                if Int(city.code) == code { return city }
                for district in city.children ?? [] where Int(district.code) == code {
                    return district
                }
            }
        }
        return nil
    }

    private static func area(
        from node: AdministrativeRegionNode,
        level: Int,
        parentId: Int? = nil
    ) -> Area {
        Area(
            areaId: Int(node.code),
            name: node.name,
            parentId: parentId,
            level: level
        )
    }

    private static func administrativeRegion(
        from node: AdministrativeRegionNode
    ) -> AdministrativeRegion {
        AdministrativeRegion(
            areaId: Int(node.code) ?? 0,
            areaName: node.name,
            areas: node.children?.map(administrativeRegion)
        )
    }
}

actor AdministrativeRegionRepository {
    static let shared = AdministrativeRegionRepository()

    private var cachedRemoteTree: [AdministrativeRegion]?

    func load() async -> [AdministrativeRegion] {
        if let cachedRemoteTree {
            return cachedRemoteTree
        }
        if let remote = try? await MallAPI.administrativeRegionTree(),
           !remote.isEmpty {
            cachedRemoteTree = remote
            return remote
        }
        let fallback = await AdministrativeRegionCatalog.fallbackTree()
        return fallback.isEmpty ? [] : fallback
    }
}
