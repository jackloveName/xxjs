import CoreLocation
import MapKit
import SwiftUI

struct MapPickerView: View {
    let initial: CLLocationCoordinate2D
    var onPick: (CLLocationCoordinate2D, CLPlacemark?, String?, String?) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var center: CLLocationCoordinate2D
    @State private var mapSpan = 0.01
    @State private var recenterToken = 0
    @State private var placemark: CLPlacemark?
    @State private var preferredLocationName: String?
    @State private var preferredLocationAddress: String?
    @State private var selectedPlaceName = "地图选点"
    @State private var addressText = "拖动地图选择位置"
    @State private var isResolving = false
    @State private var showsSearch = false
    @State private var geocodeTask: Task<Void, Never>?
    @StateObject private var locationProvider = CurrentLocationProvider()
    @State private var provinces: [MapRegionOption] = []
    @State private var cities: [MapRegionOption] = []
    @State private var districts: [MapRegionOption] = []
    @State private var selectedProvince: MapRegionOption?
    @State private var selectedCity: MapRegionOption?
    @State private var selectedDistrict: MapRegionOption?
    @State private var regionMessage: String?
    @State private var preferResidentialLocationName = false

    init(
        initial: CLLocationCoordinate2D,
        onPick: @escaping (CLLocationCoordinate2D, CLPlacemark?, String?, String?) -> Void
    ) {
        self.initial = initial
        self.onPick = onPick
        _center = State(initialValue: initial)
    }

    var body: some View {
        ZStack(alignment: .top) {
            TiandituMapView(
                center: center,
                span: mapSpan,
                recenterToken: recenterToken,
                onCenterChanged: { coordinate in
                    center = coordinate
                    scheduleGeocode(coordinate)
                }
            )
            .ignoresSafeArea()
            .background(NavigationPopGestureDisabler())

            VStack {
                HStack(spacing: 10) {
                    searchBar
                    currentLocationButton
                }
                regionSelector
                if let message = locationProvider.message ?? regionMessage {
                    Text(message)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.ink2)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .padding(.top, 8)
                }
                Spacer()
                bottomCard
            }
            .padding(16)
        }
        .onAppear {
            scheduleGeocode(initial, immediate: true)
            locationProvider.requestCurrentLocation()
        }
        .task {
            await loadRegionData()
        }
        .onChange(of: locationProvider.updateToken) {
            guard let coordinate = locationProvider.coordinate else { return }
            preferResidentialLocationName = true
            recenter(to: coordinate, span: 0.006)
            scheduleGeocode(coordinate, immediate: true)
        }
        .sheet(isPresented: $showsSearch) {
            PlaceSearchSheet(near: center) { item in
                let gcjCoordinate: CLLocationCoordinate2D
                if #available(iOS 26.0, *) {
                    gcjCoordinate = item.location.coordinate
                } else {
                    gcjCoordinate = item.placemark.coordinate
                }
                recenter(
                    to: ChinaCoordinateTransform.gcj02ToWgs84(gcjCoordinate)
                )
                apply(item.placemark)
            }
        }
        .navigationTitle("选择收货位置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TiandituAttribution()
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Color.white)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Theme.line)
                        .frame(height: 1)
                }
        }
    }

    private var searchBar: some View {
        Button {
            showsSearch = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.ink3)
                Text("搜索小区 / 写字楼 / 地址")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.ink3)
                Spacer()
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(AppPressableButtonStyle())
    }

    private var currentLocationButton: some View {
        Button {
            selectedPlaceName = "定位当前位置"
            addressText = "正在获取当前位置…"
            locationProvider.requestCurrentLocation()
        } label: {
            Image(systemName: "location.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(.regularMaterial)
                .clipShape(Circle())
        }
        .buttonStyle(AppPressableButtonStyle())
        .accessibilityLabel("定位到当前位置")
    }

    private var regionSelector: some View {
        HStack(spacing: 8) {
            regionMenu(
                placeholder: "省",
                value: selectedProvince?.name,
                items: provinces,
                enabled: !provinces.isEmpty,
                action: selectProvince
            )
            regionMenu(
                placeholder: "市",
                value: selectedCity?.name,
                items: cities,
                enabled: !cities.isEmpty,
                action: selectCity
            )
            regionMenu(
                placeholder: "区 / 县",
                value: selectedDistrict?.name,
                items: districts,
                enabled: !districts.isEmpty,
                action: selectDistrict
            )
        }
        .padding(.top, 8)
    }

    private func regionMenu(
        placeholder: String,
        value: String?,
        items: [MapRegionOption],
        enabled: Bool,
        action: @escaping (MapRegionOption) -> Void
    ) -> some View {
        Menu {
            ForEach(items) { item in
                Button(item.name) {
                    action(item)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(value?.isEmpty == false ? value! : placeholder)
                    .font(.system(size: 12.5, weight: value == nil ? .regular : .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
            }
            .foregroundStyle(enabled ? Theme.ink : Theme.ink3)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .disabled(!enabled)
    }

    private var bottomCard: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "location.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedPlaceName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Text(addressText)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.ink2)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if isResolving {
                    ProgressView().controlSize(.small)
                }
            }

            HStack(spacing: 12) {
                Button("取消") { dismiss() }
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 76, height: 46)
                    .background(Color(white: 0.95))
                    .clipShape(Capsule())

                Button {
                    onPick(
                        center,
                        placemark,
                        preferredLocationName,
                        preferredLocationAddress
                    )
                    dismiss()
                } label: {
                    Text("使用该位置")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Theme.accent)
                        .clipShape(Capsule())
                }
                .buttonStyle(AppPressableButtonStyle())
            }

        }
        .padding(16)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func recenter(
        to coordinate: CLLocationCoordinate2D,
        span: Double = 0.01
    ) {
        mapSpan = span
        center = coordinate
        recenterToken += 1
    }

    private func loadRegionData() async {
        regionMessage = nil
        provinces = (await AdministrativeRegionRepository.shared.load())
            .map(regionOption)
        if provinces.isEmpty {
            regionMessage = "省市区数据加载失败，可直接拖动地图选择位置"
        }
    }

    private func selectProvince(_ province: MapRegionOption) {
        selectedProvince = province
        selectedCity = nil
        selectedDistrict = nil
        cities = []
        districts = []
        loadCities(for: province)
    }

    private func loadCities(for province: MapRegionOption) {
        regionMessage = nil
        guard let provinceNode = provinces.first(where: { $0.id == province.id }) else { return }
        cities = (provinceNode.children ?? [])
            .map(regionOption)
    }

    private func selectCity(_ city: MapRegionOption) {
        selectedCity = city
        selectedDistrict = nil
        districts = []
        loadDistricts(for: city)
        Task {
            await locateSelectedRegion(span: 0.06)
        }
    }

    private func loadDistricts(for city: MapRegionOption) {
        regionMessage = nil
        guard let cityNode = cities.first(where: { $0.id == city.id }) else { return }
        districts = (cityNode.children ?? [])
            .map(regionOption)
    }

    private func selectDistrict(_ district: MapRegionOption) {
        selectedDistrict = district
        Task { await locateSelectedRegion(span: 0.02) }
    }

    private func locateSelectedRegion(span: Double) async {
        let query = [
            selectedProvince?.name,
            selectedCity?.name,
            selectedDistrict?.name
        ]
        .compactMap { $0 }
        .filter { !$0.isEmpty }
        .joined(separator: " ")
        guard !query.isEmpty else { return }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        do {
            let response = try await MKLocalSearch(request: request).start()
            guard let item = response.mapItems.first else {
                regionMessage = "暂未找到该地区，可继续拖动地图选择"
                return
            }
            let coordinate: CLLocationCoordinate2D
            if #available(iOS 26.0, *) {
                coordinate = ChinaCoordinateTransform.gcj02ToWgs84(
                    item.location.coordinate
                )
            } else {
                coordinate = ChinaCoordinateTransform.gcj02ToWgs84(
                    item.placemark.coordinate
                )
            }
            regionMessage = nil
            recenter(to: coordinate, span: span)
            scheduleGeocode(coordinate, immediate: true)
        } catch {
            regionMessage = "地区定位失败，可继续拖动地图选择"
        }
    }

    private func regionOption(_ area: AdministrativeRegion) -> MapRegionOption {
        MapRegionOption(
            id: String(area.areaId),
            name: area.areaName,
            children: area.areas
        )
    }

    /// 拖动停下后再逆地理编码，避免频繁请求
    private func scheduleGeocode(_ coordinate: CLLocationCoordinate2D, immediate: Bool = false) {
        geocodeTask?.cancel()
        geocodeTask = Task {
            if !immediate {
                try? await Task.sleep(nanoseconds: 900_000_000)
            }
            guard !Task.isCancelled else { return }
            await geocode(coordinate)
        }
    }

    private func geocode(_ coordinate: CLLocationCoordinate2D) async {
        await MainActor.run { isResolving = true }
        let gcjCoordinate = ChinaCoordinateTransform.wgs84ToGcj02(coordinate)
        let location = CLLocation(
            latitude: gcjCoordinate.latitude,
            longitude: gcjCoordinate.longitude
        )
        async let marksResult = CLGeocoder().reverseGeocodeLocation(
            location,
            preferredLocale: Locale(identifier: "zh_CN")
        )
        async let tdtPlaceResult = TiandituPOIService.nearestPlace(near: coordinate)
        let marks = try? await marksResult
        let tdtPlace = await tdtPlaceResult
        let requiresResidentialName = preferResidentialLocationName
        guard !Task.isCancelled else { return }
        await MainActor.run {
            isResolving = false
            if let mark = marks?.first {
                apply(
                    mark,
                    preferredPOI: tdtPlace?.name,
                    preferredAddress: tdtPlace?.address,
                    suppressCommercialFallback: requiresResidentialName
                )
            } else {
                preferredLocationName = tdtPlace?.name
                preferredLocationAddress = tdtPlace?.address
                selectedPlaceName = tdtPlace?.name ?? "已选位置"
                addressText = tdtPlace?.address?.isEmpty == false
                    ? tdtPlace!.address!
                    : String(format: "%.5f, %.5f", coordinate.latitude, coordinate.longitude)
            }
            preferResidentialLocationName = false
        }
    }

    private func apply(
        _ mark: CLPlacemark,
        preferredPOI: String? = nil,
        preferredAddress: String? = nil,
        suppressCommercialFallback: Bool = false
    ) {
        placemark = mark
        let commercialName = mark.name.map(isCommercialPlaceName) ?? false
        let preferredName = [
            preferredPOI,
            mark.areasOfInterest?.first,
            suppressCommercialFallback && commercialName ? nil : mark.name,
            mark.subLocality,
            mark.locality
        ]
        .compactMap { $0 }
        .first { !$0.isEmpty }
        preferredLocationName = preferredName
        preferredLocationAddress = preferredAddress
        selectedPlaceName = preferredName ?? "已选位置"

        let detailParts = [
            mark.administrativeArea,
            mark.locality,
            mark.subLocality,
            preferredAddress?.isEmpty == false ? preferredAddress : mark.thoroughfare,
            preferredAddress?.isEmpty == false ? nil : mark.subThoroughfare
        ].compactMap { $0 }.filter { !$0.isEmpty }
        addressText = detailParts.isEmpty
            ? String(format: "%.5f, %.5f", center.latitude, center.longitude)
            : detailParts.joined(separator: " ")
    }

    private func isCommercialPlaceName(_ name: String) -> Bool {
        ["有限公司", "公司", "集团", "经营部", "营业厅", "服务中心"]
            .contains(where: name.contains)
    }

}

private struct MapRegionOption: Identifiable, Hashable {
    let id: String
    let name: String
    let children: [AdministrativeRegion]?
}

/// 用 MapKit 做 POI 搜索（天地图的搜索接口只认服务端 key）
private struct PlaceSearchSheet: View {
    let near: CLLocationCoordinate2D
    var onSelect: (MKMapItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [MKMapItem] = []
    @State private var isSearching = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.ink3)
                    TextField("输入小区、写字楼或街道", text: $query)
                        .font(.system(size: 14.5))
                        .focused($focused)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Theme.ink3)
                        }
                        .buttonStyle(AppPressableButtonStyle())
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(Color(white: 0.95))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(16)

                if isSearching {
                    ProgressView().padding(.top, 30)
                }

                List(results, id: \.self) { item in
                    Button {
                        onSelect(item)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.name ?? "未命名地点")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            if let address = item.placemark.title, address != item.name {
                                Text(address)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.ink3)
                                    .lineLimit(2)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(AppPressableButtonStyle())
                }
                .listStyle(.plain)
            }
            .navigationTitle("搜索地点")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(Theme.ink2)
                }
            }
            .task { focused = true }
            .task(id: query) { await search() }
        }
    }

    private func search() async {
        let keyword = query.trimmingCharacters(in: .whitespaces)
        guard !keyword.isEmpty else {
            results = []
            return
        }
        try? await Task.sleep(nanoseconds: 350_000_000)
        guard !Task.isCancelled else { return }

        isSearching = true
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = keyword
        request.region = MKCoordinateRegion(
            center: ChinaCoordinateTransform.wgs84ToGcj02(near),
            latitudinalMeters: 30_000,
            longitudinalMeters: 30_000
        )
        let response = try? await MKLocalSearch(request: request).start()
        results = response?.mapItems ?? []
        isSearching = false
    }
}
