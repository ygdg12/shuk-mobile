import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/auto_refresh.dart';
import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/shuk_hero_panel.dart';
import '../../../core/ui/shuk_skeleton.dart';
import '../../../core/ui/states.dart';
import '../communities_repository.dart';

class CommunitiesScreen extends ConsumerStatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  ConsumerState<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends ConsumerState<CommunitiesScreen>
    with SilentRefreshMixin {
  List<Map<String, dynamic>> _items = [];
  String? _nextCursor;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasLoadedMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Future<void> silentRefresh() async {
    if (_loading || _loadingMore) return;
    try {
      final page = await ref.read(communitiesRepositoryProvider).list();
      if (!mounted) return;
      final fresh = asMapList(page['data']);
      final merged = mergeNewestPage(
        _items,
        fresh,
        preserveTail: _hasLoadedMore,
      );
      final nextCursor =
          _hasLoadedMore ? _nextCursor : page['nextCursor'] as String?;
      if (!jsonDataEquals(_items, merged) ||
          _nextCursor != nextCursor ||
          _error != null) {
        setState(() {
          _items = merged;
          _nextCursor = nextCursor;
          _error = null;
        });
      }
    } catch (_) {}
  }

  Future<void> _load({String? cursor}) async {
    if (cursor == null) _hasLoadedMore = false;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(communitiesRepositoryProvider)
          .list(cursor: cursor);
      if (!mounted) return;
      _hasLoadedMore = true;
      setState(() {
        _items = cursor == null
            ? asMapList(page['data'])
            : [..._items, ...asMapList(page['data'])];
        _nextCursor = page['nextCursor'] as String?;
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = describeError(e, fallback: 'Could not load communities'),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    final cursor = _nextCursor;
    if (cursor == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref
          .read(communitiesRepositoryProvider)
          .list(cursor: cursor);
      if (!mounted) return;
      _hasLoadedMore = true;
      setState(() {
        _items = [..._items, ...asMapList(page['data'])];
        _nextCursor = page['nextCursor'] as String?;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load more communities')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: const Text('Communities'),
        actions: [
          IconButton(
            tooltip: 'Create community',
            icon: const Icon(Icons.add_rounded),
            onPressed: _showCreateSheet,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            ShukHeroPanel(
              eyebrow: 'Explore',
              title: 'Find your people',
              subtitle:
                  'Communities for every interest, hobby and half-formed idea.',
              icon: Icons.groups_rounded,
              footer: _SearchPill(onTap: () => context.go('/search')),
            ),
            const SizedBox(height: 18),
            _SectionHeader(count: _items.length, loading: _loading),
            if (_loading && _items.isEmpty)
              ...List.generate(
                3,
                (_) => const ShukPanelSkeleton(height: 98),
              )
            else if (_error != null && _items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: ErrorView(message: _error!, onRetry: _load),
              )
            else if (_items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 28),
                child: EmptyState(
                  icon: Icons.groups_outlined,
                  title: 'No communities yet',
                  message: 'Be the first and start one.',
                ),
              )
            else ...[
              for (final community in _items)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
                  child: _CommunityTile(
                    community: community,
                    onTap: () =>
                        context.push('/communities/${community['slug']}'),
                  ),
                ),
              if (_nextCursor != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Center(
                    child: _loadingMore
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          )
                        : OutlinedButton.icon(
                            onPressed: _loadMore,
                            icon: const Icon(
                              Icons.expand_more_rounded,
                              size: 18,
                            ),
                            label: const Text('Load more'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(168, 44),
                            ),
                          ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateSheet() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    var isPrivate = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ShukColors.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ShukColors.brandSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child:       Icon(
                  Icons.groups_rounded,
                  color: ShukColors.brand,
                  size: 22,
                ),
              ),
              const SizedBox(height: 12),
              Text('New community', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Pick a name people will recognise.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  prefixIcon: Icon(Icons.tag_rounded, size: 19),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    label: Text('Public'),
                    icon: Icon(Icons.public_rounded, size: 18),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('Private'),
                    icon: Icon(Icons.lock_outline_rounded, size: 18),
                  ),
                ],
                selected: {isPrivate},
                onSelectionChanged: (s) =>
                    setSheetState(() => isPrivate = s.first),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ShukColors.field,
                  borderRadius: ShukRadius.field,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      isPrivate
                          ? Icons.lock_outline_rounded
                          : Icons.public_rounded,
                      size: 17,
                      color: ShukColors.inkMuted,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        isPrivate
                            ? 'Only people with an invite link can join. It '
                                  'stays out of search and the community list.'
                            : 'Anyone can find and join this community.',
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Create community'),
              ),
            ],
          ),
        ),
      ),
    );

    if (submitted != true) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) return;

    try {
      final created = await ref
          .read(communitiesRepositoryProvider)
          .create(
            name: name,
            description: descCtrl.text.trim().isEmpty
                ? null
                : descCtrl.text.trim(),
            visibility: isPrivate ? 'private' : 'public',
          );
      if (mounted) context.push('/communities/${created['slug']}');
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeError(e, fallback: 'Could not create community'),
          ),
        ),
      );
    }
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.10),
      borderRadius: ShukRadius.pill,
      child: InkWell(
        onTap: onTap,
        borderRadius: ShukRadius.pill,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: ShukRadius.pill,
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: Row(
            children: [
                    Icon(
                Icons.search_rounded,
                size: 18,
                color: ShukColors.cream,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Search communities and posts',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: ShukColors.cream.withValues(alpha: 0.72),
                  ),
                ),
              ),
                    Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: ShukColors.cream,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.count, required this.loading});

  final int count;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        children: [
          Text(
            'All communities',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(width: 8),
          if (count > 0 && !loading)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: ShukColors.field,
                borderRadius: ShukRadius.pill,
                border: Border.all(color: ShukColors.line),
              ),
              child: Text(
                '$count',
                style:       TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: ShukColors.inkMuted,
                ),
              ),
            ),
          const Spacer(),
                Icon(
            Icons.schedule_rounded,
            size: 14,
            color: ShukColors.inkFaint,
          ),
          const SizedBox(width: 4),
                Text(
            'Newest',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: ShukColors.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityTile extends StatelessWidget {
  const _CommunityTile({required this.community, required this.onTap});

  final Map<String, dynamic> community;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = community['name'] as String? ?? '';
    final slug = community['slug'] as String? ?? '';
    final description = (community['description'] as String? ?? '').trim();
    final iconUrl = (community['iconUrl'] as String? ?? '').trim();
    // The API omits `isMember` entirely for anonymous requests, so only an
    // explicit `true` counts as membership.
    final isMember = community['isMember'] == true;
    final isPrivate = community['visibility'] == 'private';
    final nsfw = community['nsfw'] == true;

    return Material(
      color: ShukColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side:       BorderSide(color: ShukColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CommunityMark(
                name: name,
                slug: slug,
                iconUrl: iconUrl,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:       TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: ShukColors.ink,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        if (isMember) ...[
                          const SizedBox(width: 6),
                                Icon(
                            Icons.check_circle_rounded,
                            size: 15,
                            color: ShukColors.positive,
                          ),
                        ],
                        if (isPrivate) ...[
                          const SizedBox(width: 6),
                                Icon(
                            Icons.lock_outline_rounded,
                            size: 14,
                            color: ShukColors.inkFaint,
                          ),
                        ],
                        if (nsfw) ...[
                          const SizedBox(width: 6),
                                Icon(
                            Icons.warning_amber_rounded,
                            size: 14,
                            color: ShukColors.warning,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          'c/$slug',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:       TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: ShukColors.brand,
                          ),
                        ),
                        if (isMember) ...[
                          const SizedBox(width: 8),
                                Text(
                            '·',
                            style: TextStyle(
                              color: ShukColors.inkFaint,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 8),
                                Text(
                            'Member',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: ShukColors.positive,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:       TextStyle(
                          fontSize: 13,
                          height: 1.42,
                          color: ShukColors.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ShukColors.field,
                  shape: BoxShape.circle,
                  border: Border.all(color: ShukColors.line),
                ),
                child:       Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: ShukColors.inkFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommunityMark extends StatelessWidget {
  const _CommunityMark({
    required this.name,
    required this.slug,
    required this.iconUrl,
  });

  final String name;
  final String slug;
  final String iconUrl;

  @override
  Widget build(BuildContext context) {
    final seed = slug.isEmpty ? name : slug;
    final hue = seed.isEmpty
        ? 24.0
        : (seed.codeUnits.reduce((a, b) => a + b) % 360).toDouble();
    final background = HSLColor.fromAHSL(1, hue, 0.68, 0.93).toColor();
    final foreground = HSLColor.fromAHSL(1, hue, 0.62, 0.32).toColor();

    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: foreground.withValues(alpha: 0.14)),
      ),
      clipBehavior: Clip.antiAlias,
      child: iconUrl.isNotEmpty
          ? Image.network(
              iconUrl,
              width: 52,
              height: 52,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _letter(foreground),
            )
          : _letter(foreground),
    );
  }

  Widget _letter(Color foreground) {
    return Text(
      name.isEmpty ? '?' : name[0].toUpperCase(),
      style: TextStyle(
        color: foreground,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}
