import Foundation

struct NotificationPage: Decodable {
    let list: [NotificationItem]
    let total: Int?
}

struct NotificationItem: Decodable, Identifiable {
    private let rawId: FlexInt?
    private let notifyId: FlexInt?
    private let messageId: FlexInt?
    private let title: String?
    private let notifyTitle: String?
    private let content: String?
    private let message: String?
    private let createTime: String?
    private let timeStr: String?

    private enum CodingKeys: String, CodingKey {
        case rawId = "id"
        case notifyId
        case messageId
        case title
        case notifyTitle
        case content
        case message
        case createTime
        case timeStr
    }

    var id: String {
        rawId?.description
            ?? notifyId?.description
            ?? messageId?.description
            ?? [displayTitle, timeText, displayContent].joined(separator: "|")
    }

    var displayTitle: String {
        if let title, !title.isEmpty { return title }
        if let notifyTitle, !notifyTitle.isEmpty { return notifyTitle }
        return "系统消息"
    }

    var displayContent: String {
        if let content, !content.isEmpty { return content }
        if let message, !message.isEmpty { return message }
        return "您有一条新的订单或售后提醒。"
    }

    var timeText: String {
        if let createTime, !createTime.isEmpty { return createTime }
        if let timeStr, !timeStr.isEmpty { return timeStr }
        return ""
    }
}
