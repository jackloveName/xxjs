import Combine
import CoreLocation
import Foundation

@MainActor
final class CurrentLocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var coordinate: CLLocationCoordinate2D?
    @Published private(set) var message: String?
    @Published private(set) var updateToken = 0

    private let manager = CLLocationManager()
    private var waitingForAuthorization = false
    private var timeoutTask: Task<Void, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 30
    }

    func requestCurrentLocation() {
        guard CLLocationManager.locationServicesEnabled() else {
            message = "系统定位服务未开启，可拖动地图手动选择位置"
            return
        }

        switch manager.authorizationStatus {
        case .notDetermined:
            waitingForAuthorization = true
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            if let cached = manager.location,
               cached.horizontalAccuracy >= 0,
               cached.horizontalAccuracy.isFinite {
                coordinate = cached.coordinate
                message = nil
                updateToken += 1
            }
            startLocationRequest()
        case .denied:
            message = "未获得定位权限，可拖动地图手动选择位置"
        case .restricted:
            message = "定位能力受限，可拖动地图手动选择位置"
        @unknown default:
            message = "无法获取当前位置，可拖动地图手动选择位置"
        }
    }

    private func startLocationRequest() {
        message = nil
        timeoutTask?.cancel()
        manager.startUpdatingLocation()
        timeoutTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            guard !Task.isCancelled, let self, coordinate == nil else { return }
            manager.stopUpdatingLocation()
            message = "暂时无法获取当前位置，可拖动地图手动选择位置"
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            switch status {
            case .authorizedAlways, .authorizedWhenInUse:
                if waitingForAuthorization {
                    waitingForAuthorization = false
                    requestCurrentLocation()
                }
            case .denied:
                waitingForAuthorization = false
                message = "未获得定位权限，可拖动地图手动选择位置"
            case .restricted:
                waitingForAuthorization = false
                message = "定位能力受限，可拖动地图手动选择位置"
            default:
                break
            }
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        guard let location = locations.last(where: {
            $0.horizontalAccuracy >= 0 && $0.horizontalAccuracy.isFinite
        }) else {
            return
        }
        let nextCoordinate = location.coordinate
        Task { @MainActor [weak self] in
            guard let self else { return }
            timeoutTask?.cancel()
            manager.stopUpdatingLocation()
            coordinate = nextCoordinate
            message = nil
            updateToken += 1
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {
        Task { @MainActor [weak self] in
            self?.timeoutTask?.cancel()
            self?.manager.stopUpdatingLocation()
            self?.message = "暂时无法获取当前位置，可拖动地图手动选择位置"
        }
    }
}
