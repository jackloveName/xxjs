import Foundation

struct Category: Decodable, Identifiable, Hashable {
    let categoryId: Int
    let shopId: Int?
    let parentId: Int?
    let name: String
    let parentName: String?
    let icon: String?
    let imgUrl: String?
    let level: Int?
    let categories: [Category]?
    let status: Int?
    let seq: Int?

    var id: Int { categoryId }

    /// status == 1 才是启用状态
    var isEnabled: Bool { (status ?? 1) == 1 }
}
