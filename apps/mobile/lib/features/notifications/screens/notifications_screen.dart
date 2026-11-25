import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/shuk_hero_panel.dart';
import '../../../core/ui/shuk_skeleton.dart';
import '../../../core/ui/states.dart';
import '../notifications_repository.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: const Text('Notifications'),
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
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(notificationsRepositoryProvider).list();
      if (!mounted) return;
      setState(() => _items = asMapList(page['data']));
    } catch (e) {
      if (!mounted) return;
      setState(
        () =>
            _error = describeError(e, fallback: 'Could not load notifications'),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _unreadCount => _items.where((n) => n['readAt'] == null).length;

  @override
  Widget build(BuildContext context) => _body();

  Widget _body() {
    if (_loading && _items.isEmpty) {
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
    if (_error != null && _items.isEmpty) {
      return ErrorView(message: _error!, onRetry: _load);
    }

    final unread = _items.where((n) => n['readAt'] == null).toList();
    final earlier = _items.where((n) => n['readAt'] != null).toList();
    final allRead = unread.isEmpty && _items.isNotEmpty;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(top: 14, bottom: 32),
        children: [
          ShukHeroPanel(
            eyebrow: 'Activity',
            title: 'Stay in the loop',
            subtitle: _items.isEmpty
                ? 'Replies, mentions and invites will collect here.'
                : allRead
                ? 'You are all caught up. Nothing needs your attention.'
                : 'You have $_unreadCount unread '
                      '${_unreadCount == 1 ? 'update' : 'updates'}.',
            icon: Icons.notifications_active_outlined,
            trailing: _CountBadge(
              count: _unreadCount,
              total: _items.length,
            ),
          ),
          if (_items.isEmpty)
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
              _SectionLabel(
                label: 'New',
                count: unread.length,
                accent: true,
              ),
              for (final notification in unread)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: _NotificationTile(
                    notification: notification,
                    unread: true,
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
                  ),
                ),
            ],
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
            count > 0 ? Icons.mark_email_unread_rounded : Icons.done_all_rounded,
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
  const _NotificationTile({required this.notification, required this.unread});

  final Map<String, dynamic> notification;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final type = notification['type'] as String? ?? 'unknown';
    final payload = asMap(notification['payload']) ?? const {};
    final createdAt = relativeTime(notification['createdAt'] as String?);

    final view = _describe(type, payload);
    final route = _routeFor(type, payload);

    return Material(
      color: unread ? const Color(0xFFFFF8F3) : ShukColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: BorderSide(
          color: unread
              ? ShukColors.brand.withValues(alpha: 0.22)
              : ShukColors.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: route == null ? null : () => context.push(route),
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
                        // The actor's name is the one thing here worth opening
                        // on its own — it leads to their profile rather than to
                        // whatever the notification as a whole points at.
                        if (view.actor != null) ...[
                          InkWell(
                            borderRadius: ShukRadius.pill,
                            onTap: () => context.push('/u/${view.actor}'),
                            child: Text(
                              'u/${view.actor}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:       TextStyle(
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
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 4),
                            decoration:       BoxDecoration(
                              color: ShukColors.brand,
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
                        style:       TextStyle(
                          fontSize: 13,
                          height: 1.42,
                          color: ShukColors.inkMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          view.icon,
                          size: 12,
                          color: ShukColors.inkFaint,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          createdAt.isEmpty ? 'Just now' : '$createdAt ago',
                          style:       TextStyle(
                            fontSize: 11.5,
                            color: ShukColors.inkFaint,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        if (route != null)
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
    // Comment notifications name who acted; with a name the sentence reads as
    // the tail after `u/name`, without one it has to fall back to "Someone".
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
          background: const Color(0xFFFEF2F2),
          foreground: ShukColors.negative,
          title: isComment
              ? 'Your comment was removed'
              : 'Your post was removed',
          body: p['reason'] as String?,
        );
      case 'ban_applied':
        return _NotificationView(
          icon: Icons.block_rounded,
          background: const Color(0xFFFEF2F2),
          foreground: ShukColors.negative,
          title: 'You were banned from a community',
          body: p['reason'] as String?,
        );
      case 'room_invite':
        return _NotificationView(
          icon: Icons.meeting_room_outlined,
          background: const Color(0xFFECFDF5),
          foreground: ShukColors.positive,
          title: 'You were invited to a room',
          body: p['roomName'] as String?,
        );
      case 'dm_message':
        return       _NotificationView(
          icon: Icons.mail_outline_rounded,
          background: ShukColors.brandSoft,
          foreground: ShukColors.brand,
          title: 'New direct message',
        );
      case 'report_outcome':
        return       _NotificationView(
          icon: Icons.fact_check_outlined,
          background: Color(0xFFECFDF5),
          foreground: ShukColors.positive,
          title: 'A report was resolved',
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

  /// Where tapping this notification goes. Null makes the row inert, which is
  /// the honest answer for types that carry nothing worth opening.
  static String? _routeFor(String type, Map<String, dynamic> p) {
    switch (type) {
      case 'comment_reply':
      case 'post_comment':
        final postId = p['postId'] as String?;
        return postId == null ? null : '/posts/$postId';
      case 'dm_message':
        final conversationId = p['conversationId'] as String?;
        return conversationId == null ? null : '/chats/dm/$conversationId';
      case 'room_invite':
        // The payload carries the invite link as well as the room: without
        // the token there is nothing the invitee could actually join with.
        final link = p['invitationLink'] as String?;
        final token = link == null
            ? null
            : Uri.tryParse(link)?.queryParameters['token'];
        if (token != null && token.isNotEmpty) {
          return '/rooms/join?token=${Uri.encodeQueryComponent(token)}';
        }
        final roomId = p['roomId'] as String?;
        return roomId == null ? null : '/chats/room/$roomId';
      default:
        return null;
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
