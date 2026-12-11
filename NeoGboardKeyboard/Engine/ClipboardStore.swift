import Foundation
import UIKit

struct ClipboardItem: Codable, Equatable {
    let id: UUID
    let text: String
    let date: Date
    var isPinned: Bool
}

final class ClipboardStore {
    static let shared = ClipboardStore()

    private let storageKey = "neogboard.clipboard.items.v1"
    private let maxItems = 25
    private let defaults = UserDefaults.standard

    private(set) var items: [ClipboardItem] = []

    private init() {
        if let raw = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([ClipboardItem].self, from: raw) {
            items = decoded
        }
    }

    @discardableResult
    func captureSystemClipboardIfNeeded(hasFullAccess: Bool) -> Bool {
        guard hasFullAccess else { return false }
        guard let str = UIPasteboard.general.string?.trimmingCharacters(in: .newlines),
              !str.isEmpty,
              !str.hasPrefix("NEOGBOARD_BG:") else { return false }
        return add(text: str)
    }

    @discardableResult
    func add(text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        if let existingIndex = items.firstIndex(where: { $0.text == text }) {
            let existing = items.remove(at: existingIndex)
            let updated = ClipboardItem(id: existing.id, text: existing.text, date: Date(), isPinned: existing.isPinned)
            insertSorted(updated)
            save()
            return false
        }

        let item = ClipboardItem(id: UUID(), text: text, date: Date(), isPinned: false)
        insertSorted(item)
        trimIfNeeded()
        save()
        return true
    }

    func togglePin(id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items.remove(at: idx)
        item.isPinned.toggle()
        insertSorted(item)
        save()
    }

    func delete(id: UUID) {
        items.removeAll { $0.id == id }
        save()
    }

    func clearUnpinned() {
        items.removeAll { !$0.isPinned }
        save()
    }

    private func insertSorted(_ item: ClipboardItem) {
        items.append(item)
        items.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.date > rhs.date
        }
    }

    private func trimIfNeeded() {
        while items.count > maxItems {
            if let lastUnpinned = items.lastIndex(where: { !$0.isPinned }) {
                items.remove(at: lastUnpinned)
            } else {
                break
            }
        }
    }

    private func save() {
        if let encoded = try? JSONEncoder().encode(items) {
            defaults.set(encoded, forKey: storageKey)
        }
    }
}
