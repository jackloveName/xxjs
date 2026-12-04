import CoreLocation
import Contacts
import SwiftUI

struct AddressEditView: View {
    let address: Address?

    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var consignee = ""
    @State private var mobile = ""
    @State private var detail = ""
    @State private var isDefault = false
    @State private var lat = 0.0
    @State private var lng = 0.0

    @State private var provinceId = 0
    @State private var cityId = 0
    @State private var areaId = 0
    @State private var provinceName = ""
    @State private var cityName = ""
    @State private var areaName = ""

    @State private var provinces: [AdministrativeRegion] = []
    @State private var cities: [AdministrativeRegion] = []
    @State private var areas: [AdministrativeRegion] = []
    @State private var isLoadingRegions = true
    @State private var isSaving = false
    @State private var errorText: String?
    @State private var showsMap = false
    @State private var showsContactPicker = false

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: lat == 0 ? 39.9042 : lat,
            longitude: lng == 0 ? 116.4074 : lng
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                VStack(spacing: 0) {
                    inputRow("收货人", text: $consignee, placeholder: "姓名")
                    divider
                    inputRow("手机号", text: $mobile, placeholder: "11 位手机号", keyboard: .numberPad)
                    if address == nil {
                        divider
                        contactImportRow
                    }
                    divider
                    regionRow
                    divider
                    inputRow("详细地址", text: $detail, placeholder: "楼栋、单元、门牌号")
                }
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Toggle(isOn: $isDefault) {
                    Text("设为默认地址")
                        .font(.system(size: 14.5))
                        .foregroundStyle(Theme.ink)
                }
                .tint(Theme.accent)
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                if let errorText {
                    Text(errorText)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16)
        }
        .background(Theme.canvas)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(address == nil ? "新增地址" : "编辑地址")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await save() }
                } label: {
                    if isSaving { ProgressView() } else { Text("保存") }
                }
                .foregroundStyle(Theme.accent)
                .disabled(isSaving || isLoadingRegions)
        }
    }
        .task { await bootstrap() }
        .onChange(of: consignee) { _, newValue in
            if newValue.count > 20 {
                consignee = String(newValue.prefix(20))
            }
        }
        .onChange(of: mobile) { _, newValue in
            var digits = String(newValue.filter(\.isNumber))
            if digits.hasPrefix("86"), digits.count > 11 {
                digits.removeFirst(2)
            }
            digits = String(digits.prefix(11))
            if digits != newValue {
                mobile = digits
            }
        }
        .onChange(of: detail) { _, newValue in
            if newValue.count > 50 {
                detail = String(newValue.prefix(50))
            }
        }
        .sheet(isPresented: $showsContactPicker) {
            ContactPickerView(
                onSelect: { contact in
                    showsContactPicker = false
                    applyContact(contact)
                },
                onCancel: {
                    showsContactPicker = false
                }
            )
        }
        .navigationDestination(isPresented: $showsMap) {
            MapPickerView(initial: coordinate) { coord, placemark, preferredName, preferredAddress in
                Task {
                    await applyPicked(
                        coord,
                        placemark: placemark,
                        preferredName: preferredName,
                        preferredAddress: preferredAddress
                    )
                }
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 76)
    }

    private func inputRow(
        _ title: String,
        text: Binding<String>,
        placeholder: String,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink2)
                .frame(width: 64, alignment: .leading)
            TextField(placeholder, text: text)
                .font(.system(size: 14.5))
                .keyboardType(keyboard)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
    }

    private var contactImportRow: some View {
        Button {
            errorText = nil
            showsContactPicker = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "person.text.rectangle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 34, height: 34)
                    .background(Theme.accent.opacity(0.09))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("从通讯录选择")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Text("自动填写收货人和手机号")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.ink3)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(white: 0.8))
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(AppPressableButtonStyle())
        .accessibilityLabel("从通讯录选择收货人和手机号")
    }

    private func applyContact(_ contact: CNContact) {
        let contactName = [
            CNContactFormatter.string(from: contact, style: .fullName),
            contact.organizationName,
            contact.nickname
        ]
        .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        .first { !$0.isEmpty }

        let phoneNumber = contact.phoneNumbers
            .lazy
            .map(\.value.stringValue)
            .compactMap(normalizedMobile)
            .first

        guard let phoneNumber else {
            errorText = "所选联系人没有可用的 11 位手机号，请手动填写"
            return
        }

        mobile = phoneNumber
        if let contactName {
            consignee = String(contactName.prefix(20))
            errorText = nil
        } else {
            errorText = "已读取手机号，请手动填写收货人"
        }
    }

    private func normalizedMobile(_ value: String) -> String? {
        var digits = value.filter { $0.isASCII && $0.isNumber }
        if digits.hasPrefix("0086"), digits.count > 11 {
            digits.removeFirst(4)
        } else if digits.hasPrefix("86"), digits.count > 11 {
            digits.removeFirst(2)
        }
        guard digits.range(
            of: "^1\\d{10}$",
            options: .regularExpression
        ) != nil else {
            return nil
        }
        return digits
    }

    private var regionRow: some View {
        HStack(spacing: 10) {
            Text("地区")
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink2)
                .frame(width: 64, alignment: .leading)

            regionMenu(provinceName.isEmpty ? "省份" : provinceName) {
                ForEach(provinces) { item in
                    Button(item.areaName) {
                        provinceId = item.areaId
                        provinceName = item.areaName
                        cityId = 0; cityName = ""; areaId = 0; areaName = ""
                        cities = item.areas ?? []
                        areas = []
                    }
                }
            }

            regionMenu(cityName.isEmpty ? "城市" : cityName) {
                ForEach(cities) { item in
                    Button(item.areaName) {
                        cityId = item.areaId
                        cityName = item.areaName
                        areaId = 0; areaName = ""
                        areas = item.areas ?? []
                    }
                }
            }

            regionMenu(areaName.isEmpty ? "区县" : areaName) {
                ForEach(areas) { item in
                    Button(item.areaName) {
                        areaId = item.areaId
                        areaName = item.areaName
                    }
                }
            }

            Button {
                showsMap = true
            } label: {
                Image(systemName: "map")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .background(Theme.accent.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(AppPressableButtonStyle())
            .accessibilityLabel("在地图上选择位置")

            if isLoadingRegions {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
    }

    private func regionMenu<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Menu {
            content()
        } label: {
            Text(title)
                .font(.system(size: 13.5))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 10)
                .frame(height: 44)
                .frame(maxWidth: .infinity)
                .background(Color(white: 0.96))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func bootstrap() async {
        guard let address else {
            await loadRegions()
            return
        }
        consignee = address.consignee ?? ""
        mobile = address.mobile ?? ""
        detail = address.addr ?? ""
        isDefault = address.isDefaultValue
        lat = address.coordinate?.lat ?? 0
        lng = address.coordinate?.lng ?? 0
        provinceId = address.provinceId ?? 0
        cityId = address.cityId ?? 0
        areaId = address.areaId ?? 0
        provinceName = address.province ?? ""
        cityName = address.city ?? ""
        areaName = address.area ?? ""

        await loadRegions()
    }

    private func loadRegions() async {
        isLoadingRegions = true
        provinces = await AdministrativeRegionRepository.shared.load()
        selectExistingRegionsIfPossible()
        isLoadingRegions = false
    }

    private func selectExistingRegionsIfPossible() {
        guard let province = provinces.first(where: {
            $0.areaId == provinceId || sameName($0.areaName, provinceName)
        }) else { return }

        cities = province.areas ?? []
        guard let city = cities.first(where: {
            $0.areaId == cityId || sameName($0.areaName, cityName)
        }) else { return }

        areas = city.areas ?? []
    }

    /// 地图选点后只回填街道和地点名，省市区由上方选择器单独维护。
    private func applyPicked(
        _ coordinate: CLLocationCoordinate2D,
        placemark: CLPlacemark?,
        preferredName: String?,
        preferredAddress: String?
    ) async {
        lat = coordinate.latitude
        lng = coordinate.longitude

        if let placemark {
            if let admin = placemark.administrativeArea, !admin.isEmpty {
                provinceName = admin
            }
            if let locality = placemark.locality, !locality.isEmpty {
                cityName = locality
            }
            if let sub = placemark.subLocality, !sub.isEmpty {
                areaName = sub
            }
        }

        detail = pickedDetail(
            placemark: placemark,
            preferredName: preferredName,
            preferredAddress: preferredAddress
        )
        guard placemark != nil else { return }
        await matchRegionIDs()
    }

    private func pickedDetail(
        placemark: CLPlacemark?,
        preferredName: String?,
        preferredAddress: String?
    ) -> String {
        var detail = preferredAddress?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if detail?.isEmpty != false {
            detail = [
                placemark?.administrativeArea,
                placemark?.locality,
                placemark?.subAdministrativeArea,
                placemark?.subLocality,
                placemark?.thoroughfare,
                placemark?.subThoroughfare
            ]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        }

        let administrativeNames = [
            provinceName,
            cityName,
            areaName,
            placemark?.administrativeArea,
            placemark?.locality,
            placemark?.subAdministrativeArea,
            placemark?.subLocality
        ]
        .compactMap { $0 }
        .filter { !$0.isEmpty }
        .sorted { $0.count > $1.count }

        for region in administrativeNames {
            detail = detail?.replacingOccurrences(of: region, with: " ")
        }
        detail = detail?
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let street = placemark?.thoroughfare?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !street.isEmpty,
           detail?.localizedCaseInsensitiveContains(street) != true {
            detail = [street, detail]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        }

        let placeName = [
            preferredName,
            placemark?.areasOfInterest?.first,
            placemark?.name
        ]
        .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        .first { name in
            !name.isEmpty
                && !sameName(name, provinceName)
                && !sameName(name, cityName)
                && !sameName(name, areaName)
        }

        if let placeName,
           detail?.localizedCaseInsensitiveContains(placeName) != true {
            detail = [detail, placeName]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        }
        return detail?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func matchRegionIDs() async {
        if provinces.isEmpty {
            provinces = await AdministrativeRegionRepository.shared.load()
        }
        guard let province = provinces.first(where: {
            sameName($0.areaName, provinceName)
        }) else { return }
        provinceId = province.areaId
        provinceName = province.areaName

        cities = province.areas ?? []
        let isMunicipality = ["北京市", "天津市", "上海市", "重庆市"].contains {
            sameName(province.areaName, $0)
        }
        guard let city = cities.first(where: {
            sameName($0.areaName, cityName)
                || (isMunicipality && sameName($0.areaName, "市辖区"))
        }) else { return }
        cityId = city.areaId
        cityName = city.areaName

        areas = city.areas ?? []
        if let area = areas.first(where: { sameName($0.areaName, areaName) }) {
            areaId = area.areaId
            areaName = area.areaName
        }
    }

    private func sameName(_ lhs: String?, _ rhs: String) -> Bool {
        guard let lhs else { return false }
        let a = normalize(lhs)
        let b = normalize(rhs)
        guard !a.isEmpty, !b.isEmpty else { return false }
        return a == b || a.contains(b) || b.contains(a)
    }

    private func normalize(_ value: String) -> String {
        value
            .replacingOccurrences(of: "省", with: "")
            .replacingOccurrences(of: "市", with: "")
            .replacingOccurrences(of: "区", with: "")
            .replacingOccurrences(of: "县", with: "")
            .trimmingCharacters(in: .whitespaces)
    }

    private func save() async {
        let name = consignee.trimmingCharacters(in: .whitespaces)
        let phone = mobile.trimmingCharacters(in: .whitespaces)
        let street = detail.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return errorText = "请填写收货人" }
        guard name.count >= 2 else { return errorText = "收货人姓名至少 2 个字" }
        guard name.count <= 20 else { return errorText = "收货人姓名不能超过 20 个字" }
        guard phone.range(of: "^1\\d{10}$", options: .regularExpression) != nil else {
            return errorText = "手机号格式不正确"
        }
        guard provinceId != 0, cityId != 0, areaId != 0 else {
            return errorText = "请选择省市区"
        }
        guard !street.isEmpty else { return errorText = "请填写详细地址" }
        guard street.count >= 5 else { return errorText = "详细地址至少填写 5 个字" }
        guard street.count <= 50 else { return errorText = "详细地址不能超过 50 个字" }

        isSaving = true
        errorText = nil
        let body: [String: Any] = [
            "addrId": address?.addrId ?? 0,
            "consignee": name,
            "mobile": phone,
            "province": provinceName,
            "provinceId": provinceId,
            "city": cityName,
            "cityId": cityId,
            "area": areaName,
            "areaId": areaId,
            "addr": street,
            "lat": lat,
            "lng": lng,
            "isDefault": isDefault ? 1 : 0
        ]
        do {
            try await MallAPI.saveAddress(body, addrId: address?.addrId)
            isSaving = false
            dismiss()
        } catch {
            isSaving = false
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
