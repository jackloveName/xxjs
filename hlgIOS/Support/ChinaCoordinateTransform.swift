import CoreLocation
import Foundation

/// Converts between the WGS-84 coordinates used by the Tianditu map and the
/// GCJ-02 coordinates used by Apple location services in mainland China.
enum ChinaCoordinateTransform {
    private static let semiMajorAxis = 6_378_245.0
    private static let eccentricitySquared = 0.00669342162296594323

    static func wgs84ToGcj02(
        _ coordinate: CLLocationCoordinate2D
    ) -> CLLocationCoordinate2D {
        guard !isOutsideChina(coordinate) else { return coordinate }

        var latitudeDelta = transformLatitude(
            coordinate.longitude - 105,
            coordinate.latitude - 35
        )
        var longitudeDelta = transformLongitude(
            coordinate.longitude - 105,
            coordinate.latitude - 35
        )
        let radianLatitude = coordinate.latitude / 180 * .pi
        var magic = sin(radianLatitude)
        magic = 1 - eccentricitySquared * magic * magic
        let squareRootMagic = sqrt(magic)

        latitudeDelta = latitudeDelta * 180
            / ((semiMajorAxis * (1 - eccentricitySquared))
                / (magic * squareRootMagic) * .pi)
        longitudeDelta = longitudeDelta * 180
            / (semiMajorAxis / squareRootMagic * cos(radianLatitude) * .pi)

        return CLLocationCoordinate2D(
            latitude: coordinate.latitude + latitudeDelta,
            longitude: coordinate.longitude + longitudeDelta
        )
    }

    static func gcj02ToWgs84(
        _ coordinate: CLLocationCoordinate2D
    ) -> CLLocationCoordinate2D {
        guard !isOutsideChina(coordinate) else { return coordinate }

        let projected = wgs84ToGcj02(coordinate)
        return CLLocationCoordinate2D(
            latitude: coordinate.latitude * 2 - projected.latitude,
            longitude: coordinate.longitude * 2 - projected.longitude
        )
    }

    private static func isOutsideChina(_ coordinate: CLLocationCoordinate2D) -> Bool {
        coordinate.longitude < 72.004
            || coordinate.longitude > 137.8347
            || coordinate.latitude < 0.8293
            || coordinate.latitude > 55.8271
    }

    private static func transformLatitude(_ x: Double, _ y: Double) -> Double {
        var result = -100 + 2 * x + 3 * y + 0.2 * y * y
            + 0.1 * x * y + 0.2 * sqrt(abs(x))
        result += (20 * sin(6 * x * .pi) + 20 * sin(2 * x * .pi)) * 2 / 3
        result += (20 * sin(y * .pi) + 40 * sin(y / 3 * .pi)) * 2 / 3
        result += (160 * sin(y / 12 * .pi) + 320 * sin(y * .pi / 30)) * 2 / 3
        return result
    }

    private static func transformLongitude(_ x: Double, _ y: Double) -> Double {
        var result = 300 + x + 2 * y + 0.1 * x * x
            + 0.1 * x * y + 0.1 * sqrt(abs(x))
        result += (20 * sin(6 * x * .pi) + 20 * sin(2 * x * .pi)) * 2 / 3
        result += (20 * sin(x * .pi) + 40 * sin(x / 3 * .pi)) * 2 / 3
        result += (150 * sin(x / 12 * .pi) + 300 * sin(x / 30 * .pi)) * 2 / 3
        return result
    }
}
