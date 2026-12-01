import CoreLocation
import Foundation

struct TiandituPlace: Decodable {
    let name: String
    let address: String?
    let lonlat: String?
    let distance: String?
}

enum TiandituPOIService {
    private struct SearchResponse: Decodable {
        let pois: [TiandituPlace]?
    }

    static func nearestPlace(
        near coordinate: CLLocationCoordinate2D
    ) async -> TiandituPlace? {
        if let residential = await search(
            keyword: "小区",
            coordinate: coordinate,
            radius: 1_200
        ).first {
            return residential
        }
        if let workplace = await search(
            keyword: "写字楼",
            coordinate: coordinate,
            radius: 900
        ).first {
            return workplace
        }
        return await search(
            keyword: "产业园",
            coordinate: coordinate,
            radius: 1_500
        ).first
    }

    private static func search(
        keyword: String,
        coordinate: CLLocationCoordinate2D,
        radius: Int
    ) async -> [TiandituPlace] {
        let payload: [String: Any] = [
            "keyWord": keyword,
            "queryRadius": radius,
            "pointLonlat": "\(coordinate.longitude),\(coordinate.latitude)",
            "queryType": 3,
            "start": 0,
            "count": 10,
            "show": 2
        ]
        guard let payloadData = try? JSONSerialization.data(withJSONObject: payload),
              let payloadText = String(data: payloadData, encoding: .utf8),
              var components = URLComponents(string: "https://api.tianditu.gov.cn/v2/search") else {
            return []
        }
        components.queryItems = [
            URLQueryItem(name: "postStr", value: payloadText),
            URLQueryItem(name: "type", value: "query"),
            URLQueryItem(name: "tk", value: MapConfig.tiandituKey)
        ]
        guard let url = components.url else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue(MapConfig.tiandituReferer, forHTTPHeaderField: "Referer")
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 Version/17.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              http.statusCode == 200 else {
            return []
        }
        return (try? JSONDecoder().decode(SearchResponse.self, from: data))?.pois ?? []
    }
}
