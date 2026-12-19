import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/shuk_hero_panel.dart';
import '../../../core/ui/shuk_skeleton.dart';
import '../../../core/ui/states.dart';
import '../../auth/session.dart';
import '../notification_routes.dart';
import '../notification_settings.dart';
import '../notifications_controller.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsProvider);
    final notificationsEnabled = ref.watch(notificationSettingsProvider);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: const Text('Notifications'),
        actions: [
          if (state.unreadCount > 0)
            IconButton(
              tooltip: 'Mark all as read',
              icon: const Icon(Icons.done_all_rounded),
              onPressed: () =>
                  ref.read(notificationsProvider.notifier).markAllRead(),
            ),
          Tooltip(
            message: notificationsEnabled
                ? 'Turn off notifications'
                : 'Turn on notifications',
            child: Switch.adaptive(
              value: notificationsEnabled,
              activeTrackColor: scheme.primary,
              onChanged: (enabled) {
                ref
                    .read(notificationSettingsProvider.notifier)
                    .setEnabled(enabled);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      enabled
                          ? 'Notifications turned on'
                          : 'Notifications turned off',
                    ),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: const NotificationsView(),
    );
  }
}

/// The notification list without a page shell, so the inbox can host it as a
/// tab and the standalone screen can keep its own back button.
class NotificationsView extends ConsumerStatefulWidget {
  const NotificationsView({super.key});

  @override
  ConsumerState<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends ConsumerState<NotificationsView> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      if (ref.read(sessionProvider).isRegistered) {
        ref.read(notificationsProvider.notifier).refresh();
      }
    });
  }

  Future<void> _showDetailsSheet(
    BuildContext context,
    _NotificationView view,
    String createdAt,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: view.background,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(view.icon, size: 20, color: view.foreground),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        view.actor != null ? 'u/${view.actor} ${view.title}' : view.title,
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        createdAt.isEmpty ? 'Just now' : '$createdAt ago',
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (view.body != null && view.body!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                view.body!,
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    final controller = ref.read(notificationsProvider.notifier);

    if (state.loading && !state.initialized) {
      return ListView(
        padding: const EdgeInsets.only(top: 14, bottom: 32),
        children: const [
          ShukPanelSkeleton(height: 132),
          ShukPanelSkeleton(height: 96),
          ShukPanelSkeleton(height: 96),
          ShukPanelSkeleton(height: 96),
        ],
      );
    }
    if (state.error != null && state.items.isEmpty) {
      return ErrorView(
        message: state.error!,
        onRetry: () => controller.refresh(),
      );
    }

    final unread = state.items.where((n) => n['readAt'] == null).toList();
    final earlier = state.items.where((n) => n['readAt'] != null).toList();
    final allRead =
        state.unreadCount == 0 && unread.isEmpty && state.items.isNotEmpty;
    final notificationsEnabled = ref.watch(notificationSettingsProvider);

    Future<void> open(Map<String, dynamic> notification) async {
      final id = notification['id'] as String?;
      final type = notification['type'] as String? ?? '';
      final payload = asMap(notification['payload']) ?? const {};
      final route = routeForNotification(type, payload);
      if (id != null) await controller.markRead(id);
      if (!context.mounted) return;
      if (route == null) {
        final view = _NotificationTile._describe(type, payload);
        await _showDetailsSheet(
          context,
          view,
          relativeTime(notification['createdAt'] as String?),
        );
        return;
      }
      if (route.startsWith('/inbox')) {
        context.go(route);
      } else {
        context.push(route);
      }
    }

    void openActor(String actor) {
      if (context.mounted) context.push('/u/$actor');
    }

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(
        padding: const EdgeInsets.only(top: 14, bottom: 32),
        children: [
          ShukHeroPanel(
            eyebrow: 'Activity',
            title: 'Stay in the loop',
            subtitle: state.items.isEmpty && state.unreadCount == 0
                ? 'Replies, mentions and invites will collect here.'
                : allRead
                ? 'You are all caught up. Nothing needs your attention.'
                : 'You have ${state.unreadCount} unread '
                      '${state.unreadCount == 1 ? 'update' : 'updates'}.',
            icon: Icons.notifications_active_outlined,
            trailing: _CountBadge(
              count: state.unreadCount,
              total: state.items.length,
            ),
          ),
          if (!notificationsEnabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: ShukRadius.field,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.notifications_off_outlined,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Notifications are off. Turn them back on to receive push and live alerts.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => ref
                          .read(notificationSettingsProvider.notifier)
                          .setEnabled(true),
                      child: const Text('Turn on'),
                    ),
                  ],
                ),
              ),
            ),
          if (state.unreadCount > 0)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: TextButton.icon(
                  onPressed: controller.markAllRead,
                  icon: const Icon(Icons.done_all_rounded, size: 16),
                  label: const Text('Mark all as read'),
                ),
              ),
            ),
          if (state.items.isEmpty && state.unreadCount == 0)
            const Padding(
              padding: EdgeInsets.only(top: 34),
              child: EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'Nothing new',
                message:
                    'Replies and mentions on your posts will show up here.',
              ),
            )
          else ...[
            if (unread.isNotEmpty) ...[
              _SectionLabel(label: 'New', count: unread.length, accent: true),
              for (final notification in unread)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: _NotificationTile(
                    notification: notification,
                    unread: true,
                    onOpen: () => open(notification),
                    onMarkRead: () {
                      final id = notification['id'] as String?;
                      if (id != null) controller.markRead(id);
                    },
                    onActorTap: (actor) {
                      final id = notification['id'] as String?;
                      if (id != null) controller.markRead(id);
                      openActor(actor);
                    },
                  ),
                ),
            ],
            if (earlier.isNotEmpty) ...[
              _SectionLabel(label: 'Earlier', count: earlier.length),
              for (final notification in earlier)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: _NotificationTile(
                    notification: notification,
                    unread: false,
                    onOpen: () => open(notification),
                    onActorTap: (actor) {
                      final id = notification['id'] as String?;
                      if (id != null) controller.markRead(id);
                      openActor(actor);
                    },
                  ),
                ),
            ],
            if (state.nextCursor != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: OutlinedButton(
                  onPressed: state.loadingMore
                      ? null
                      : () => controller.loadMore(),
                  child: state.loadingMore
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Load older notifications'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.total});

  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: count > 0
            ? ShukColors.brand.withValues(alpha: 0.20)
            : Colors.white.withValues(alpha: 0.10),
        borderRadius: ShukRadius.pill,
        border: Border.all(
          color: count > 0
              ? ShukColors.brand.withValues(alpha: 0.36)
              : Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            count > 0
                ? Icons.mark_email_unread_rounded
                : Icons.done_all_rounded,
            size: 14,
            color: count > 0 ? ShukColors.brand : ShukColors.cream,
          ),
          const SizedBox(width: 5),
          Text(
            count > 0 ? '$count new' : '$total total',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: count > 0 ? ShukColors.cream : ShukColors.cream,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.label,
    required this.count,
    this.accent = false,
  });

  final String label;
  final int count;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: accent ? ShukColors.brand : ShukColors.inkMuted,
            ),
          ),
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: accent ? ShukColors.brandSoft : ShukColors.field,
              borderRadius: ShukRadius.pill,
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: accent ? ShukColors.brand : ShukColors.inkFaint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.unread,
    required this.onOpen,
    required this.onActorTap,
    this.onMarkRead,
  });

  final Map<String, dynamic> notification;
  final bool unread;
  final VoidCallback onOpen;
  final ValueChanged<String> onActorTap;
  final VoidCallback? onMarkRead;

  @override
  Widget build(BuildContext context) {
    final type = notification['type'] as String? ?? 'unknown';
    final payload = asMap(notification['payload']) ?? const {};
    final createdAt = relativeTime(notification['createdAt'] as String?);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final view = _describe(type, payload);
    final hasRoute = routeForNotification(type, payload) != null;

    return Material(
      color: unread
          ? scheme.primary.withValues(alpha: isDark ? 0.14 : 0.06)
          : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: BorderSide(
          color: unread
              ? scheme.primary.withValues(alpha: 0.28)
              : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: (hasRoute || unread) ? onOpen : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 13, 14, 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: view.background,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: view.foreground.withValues(alpha: 0.12),
                  ),
                ),
                child: Icon(view.icon, size: 20, color: view.foreground),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (view.actor != null) ...[
                          InkWell(
                            borderRadius: ShukRadius.pill,
                            onTap: () => onActorTap(view.actor!),
                            child: Text(
                              'u/${view.actor}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.35,
                                fontWeight: FontWeight.w800,
                                color: ShukColors.brand,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            view.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.35,
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: ShukColors.ink,
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 8),
                          if (onMarkRead != null)
                            InkWell(
                              borderRadius: ShukRadius.pill,
                              onTap: onMarkRead,
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 16,
                                  color: scheme.primary,
                                ),
                              ),
                            )
                          else
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(top: 4),
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ],
                    ),
                    if (view.body != null && view.body!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        view.body!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.42,
                          color: ShukColors.inkMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(view.icon, size: 12, color: ShukColors.inkFaint),
                        const SizedBox(width: 4),
                        Text(
                          createdAt.isEmpty ? 'Just now' : '$createdAt ago',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: ShukColors.inkFaint,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        if (hasRoute)
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: ShukColors.inkFaint,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Renders each notification type from the payload keys the API actually
  /// sets. `content_removed` carries two different shapes under one type —
  /// a `postId` for removals and a `commentId` for comment removals.
  static _NotificationView _describe(String type, Map<String, dynamic> p) {
    final actor = p['actorUsername'] as String?;
    switch (type) {
      case 'comment_reply':
        return _NotificationView(
          icon: Icons.reply_rounded,
          background: ShukColors.brandSoft,
          foreground: ShukColors.brand,
          title: actor == null
              ? 'Someone replied to your comment'
              : 'replied to your comment',
          body: p['snippet'] as String?,
          actor: actor,
        );
      case 'post_comment':
        return _NotificationView(
          icon: Icons.mode_comment_outlined,
          background: ShukColors.brandSoft,
          foreground: ShukColors.brand,
          title: actor == null
              ? 'New comment on your post'
              : 'commented on your post',
          body: p['postTitle'] as String?,
          actor: actor,
        );
      case 'content_removed':
        final isComment = p['commentId'] != null;
        return _NotificationView(
          icon: Icons.gavel_rounded,
          background: ShukColors.negativeSoft,
          foreground: ShukColors.negative,
          title: isComment
              ? 'Your comment was removed'
              : 'Your post was removed',
          body: p['reason'] as String?,
        );
      case 'ban_applied':
        return _NotificationView(
          icon: Icons.block_rounded,
          background: ShukColors.negativeSoft,
          foreground: ShukColors.negative,
          title: 'You were banned from a community',
          body: p['reason'] as String?,
        );
      case 'room_invite':
        final roomRequestAccepted =
            p['roomRequestAccepted'] == true ||
            p['roomRequestAccepted'] == 'true';
        if (roomRequestAccepted) {
          final roomName = p['roomName'] as String?;
          return _NotificationView(
            icon: Icons.meeting_room_rounded,
            background: ShukColors.positiveSoft,
            foreground: ShukColors.positive,
            title: actor == null
                ? 'Your room request was accepted'
                : 'accepted your room request',
            body: roomName != null && roomName.isNotEmpty
                ? 'Room “$roomName” is ready — Tap to open'
                : 'Tap to open the room',
            actor: actor,
          );
        }
        final isRoomRequest =
            p['isRoomRequest'] == true ||
            p['isRoomRequest'] == 'true' ||
            (p['requestId'] is String && (p['requestId'] as String).isNotEmpty);
        if (isRoomRequest) {
          final roomName = p['roomName'] as String?;
          return _NotificationView(
            icon: Icons.meeting_room_outlined,
            background: ShukColors.brandSoft,
            foreground: ShukColors.brand,
            title: actor == null
                ? 'Someone wants to create a room with you'
                : 'wants to create a room with you',
            body: roomName != null && roomName.isNotEmpty
                ? '“$roomName” — Tap to accept or decline'
                : 'Tap to accept or decline',
            actor: actor,
          );
        }
        return _NotificationView(
          icon: Icons.meeting_room_outlined,
          background: ShukColors.positiveSoft,
          foreground: ShukColors.positive,
          title: 'You were invited to a room',
          body: p['roomName'] as String?,
        );
      case 'dm_message':
        return _NotificationView(
          icon: Icons.mail_outline_rounded,
          background: ShukColors.brandSoft,
          foreground: ShukColors.brand,
          title: actor == null
              ? 'New direct message'
              : 'sent you a direct message',
          body: p['snippet'] as String?,
          actor: actor,
        );
      case 'report_outcome':
        return _NotificationView(
          icon: Icons.fact_check_outlined,
          background: ShukColors.positiveSoft,
          foreground: ShukColors.positive,
          title: 'A report was resolved',
          body: p['reason'] as String?,
        );
      default:
        return _NotificationView(
          icon: Icons.notifications_none_rounded,
          background: ShukColors.field,
          foreground: ShukColors.inkMuted,
          title: 'Notification',
        );
    }
  }
}

class _NotificationView {
  const _NotificationView({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.title,
    this.body,
    this.actor,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final String title;
  final String? body;

  /// Username behind the notification, when the payload carries one. Rendered
  /// as its own tap target leading to that member's profile.
  final String? actor;
}
