import SwiftUI

struct NotificationsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var filter: NotificationFilter = .all
    @State private var showClear = false

    private var notifications: [AppNotification] {
        switch filter {
        case .all:
            return store.notifications
        case .unread:
            return store.notifications.filter { !$0.isRead }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                title: "Notifications",
                subtitle: store.unreadNotificationCount == 0
                    ? "All caught up"
                    : "\(store.unreadNotificationCount) unread",
                showBack: true
            ) {
                Menu {
                    Button("Mark all as read", systemImage: "checkmark.circle") {
                        store.markAllNotificationsRead()
                    }
                    Button("Clear all", systemImage: "trash", role: .destructive) {
                        showClear = true
                    }
                } label: {
                    ZStack {
                        Circle().fill(RobloxColor.field)
                        RobloxIcon(icon: .more, size: 16, color: RobloxColor.text)
                    }
                    .frame(width: 38, height: 38)
                }
                .accessibilityLabel("Notification actions")
            }

            ChipPicker(
                items: NotificationFilter.allCases,
                selection: $filter,
                title: { $0.title },
                icon: { $0.icon }
            )
            .padding(.top, Spacing.sm)
            .padding(.bottom, Spacing.sm)

            if store.notifications.isEmpty {
                ScrollView {
                    EmptyStateView(
                        icon: .bell,
                        title: "No notifications",
                        message: "Importing profiles, saving looks, and local purchases will show up here.",
                        actionTitle: "Import a profile",
                        action: { router.sheet = .importProfile }
                    )
                    .padding(.top, Spacing.xl)
                }
            } else if notifications.isEmpty {
                ScrollView {
                    EmptyStateView(
                        icon: .check,
                        title: "You're all caught up",
                        message: "There are no unread notifications.",
                        actionTitle: "Show all",
                        action: { filter = .all }
                    )
                    .padding(.top, Spacing.xl)
                }
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(notifications) { notification in
                            NotificationRow(notification: notification) {
                                markRead(notification)
                            }
                            .contextMenu {
                                if !notification.isRead {
                                    Button("Mark as read") {
                                        markRead(notification)
                                    }
                                }
                                Button("Remove", role: .destructive) {
                                    store.removeNotification(notification)
                                }
                            }
                            if notification.id != notifications.last?.id {
                                DividerLine().padding(.leading, 65)
                            }
                        }
                    }
                    .background(RobloxColor.surface)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                            .strokeBorder(RobloxColor.border, lineWidth: 1)
                    )
                    .padding(.horizontal, Spacing.md)
                    .padding(.bottom, Spacing.xxl)
                }
            }
        }
        .screenBackground()
        .confirmationDialog(
            "Clear all notifications?",
            isPresented: $showClear,
            titleVisibility: .visible
        ) {
            Button("Clear all", role: .destructive) {
                store.clearNotifications()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This only clears the activity feed on this device.")
        }
    }

    private func markRead(_ notification: AppNotification) {
        guard let index = store.notifications.firstIndex(where: { $0.id == notification.id }) else {
            return
        }
        store.notifications[index].isRead = true
    }
}

private enum NotificationFilter: String, CaseIterable, Hashable {
    case all
    case unread

    var title: String {
        switch self {
        case .all: return "All"
        case .unread: return "Unread"
        }
    }

    var icon: BuilderIcon {
        switch self {
        case .all: return .list
        case .unread: return .bell
        }
    }
}
