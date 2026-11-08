import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/states.dart';
import '../search_repository.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _q = TextEditingController();
  Map<String, dynamic>? _results;
  bool _loading = false;
  String? _error;
  bool _hasSearched = false;
  Timer? _debounce;

  /// Guards against an older, slower response overwriting a newer one when the
  /// user is typing quickly.
  int _requestId = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _results = null;
        _hasSearched = false;
        _error = null;
        _loading = false;
      });
      return;
    }
    // Live results while typing, so the field does not feel inert.
    _debounce = Timer(const Duration(milliseconds: 350), _run);
  }

  /// Runs the search immediately, bypassing the debounce (Enter, search button).
  void _submit() {
    _debounce?.cancel();
    _run();
  }

  Future<void> _run() async {
    final query = _q.text.trim();
    if (query.isEmpty) {
      setState(() {
        _results = null;
        _hasSearched = false;
        _error = null;
        _loading = false;
      });
      return;
    }
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(searchRepositoryProvider).search(query);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _results = res;
        _hasSearched = true;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = describeError(e, fallback: 'Search failed');
        _hasSearched = true;
      });
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  void _clear() {
    _debounce?.cancel();
    _q.clear();
    setState(() {
      _results = null;
      _hasSearched = false;
      _error = null;
      _loading = false;
    });
  }

  void _searchFor(String query) {
    _q.text = query;
    _q.selection = TextSelection.collapsed(offset: query.length);
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final communities = asMapList(asMap(_results?['communities'])?['data']);
    final posts = asMapList(asMap(_results?['posts'])?['data']);
    final comments = asMapList(asMap(_results?['comments'])?['data']);
    final total = communities.length + posts.length + comments.length;

    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: const Text('Search'),
      ),
      body: Column(
        children: [
          Container(
            color: ShukColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: ShukRadius.pill,
                boxShadow: [
                  BoxShadow(
                    color: ShukColors.dark.withValues(alpha: 0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: TextField(
                controller: _q,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Search posts, communities, comments',
                  fillColor: ShukColors.field,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 15,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: ShukRadius.pill,
                    borderSide: const BorderSide(color: ShukColors.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: ShukRadius.pill,
                    borderSide: const BorderSide(color: ShukColors.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: ShukRadius.pill,
                    borderSide: const BorderSide(
                      color: ShukColors.brand,
                      width: 1.6,
                    ),
                  ),
                  // Tappable so search is reachable without a keyboard action.
                  prefixIcon: IconButton(
                    tooltip: 'Search',
                    icon: const Icon(Icons.search_rounded, size: 20),
                    onPressed: _submit,
                  ),
                  suffixIcon: _loading
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : _q.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          tooltip: 'Clear',
                          onPressed: _clear,
                        ),
                ),
                onChanged: _onChanged,
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _body(communities, posts, comments, total)),
        ],
      ),
    );
  }

  Widget _body(
    List<Map<String, dynamic>> communities,
    List<Map<String, dynamic>> posts,
    List<Map<String, dynamic>> comments,
    int total,
  ) {
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _submit);
    }
    if (!_hasSearched) return _landing();
    if (total == 0) {
      return _loading
          ? const SizedBox.shrink()
          : EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No results',
              message: 'Nothing matched “${_q.text.trim()}”.',
            );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 2),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Results for ',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: ShukColors.inkMuted,
                        ),
                      ),
                      TextSpan(
                        text: '“${_q.text.trim()}”',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: ShukColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: ShukColors.brandSoft,
                  borderRadius: ShukRadius.pill,
                  border: Border.all(
                    color: ShukColors.brand.withValues(alpha: 0.16),
                  ),
                ),
                child: Text(
                  '$total found',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: ShukColors.brand,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (communities.isNotEmpty) ...[
          const _SectionHeader(
            label: 'Communities',
            icon: Icons.groups_rounded,
          ),
          for (final c in communities)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: _CommunityResult(community: c),
            ),
        ],
        if (posts.isNotEmpty) ...[
          const _SectionHeader(label: 'Posts', icon: Icons.article_outlined),
          for (final p in posts)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: _PostResult(post: p),
            ),
        ],
        if (comments.isNotEmpty) ...[
          const _SectionHeader(
            label: 'Comments',
            icon: Icons.mode_comment_outlined,
          ),
          for (final c in comments)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: _CommentResult(comment: c),
            ),
        ],
      ],
    );
  }

  Widget _landing() {
    const suggestions = ['technology', 'design', 'music'];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
          decoration: BoxDecoration(
            borderRadius: ShukRadius.card,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [ShukColors.charcoal, ShukColors.dark],
            ),
            boxShadow: [
              BoxShadow(
                color: ShukColors.dark.withValues(alpha: 0.16),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ShukColors.brand.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ShukColors.brand.withValues(alpha: 0.28),
                  ),
                ),
                child: const Icon(
                  Icons.travel_explore_rounded,
                  size: 27,
                  color: ShukColors.brand,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Search Shuk',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Find communities, posts and comments. Start with a name, a '
                'topic or a phrase.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: ShukColors.cream.withValues(alpha: 0.74),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'TRY SEARCHING FOR',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            color: ShukColors.inkFaint,
          ),
        ),
        const SizedBox(height: 9),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final suggestion in suggestions)
              ActionChip(
                avatar: const Icon(
                  Icons.north_west_rounded,
                  size: 13,
                  color: ShukColors.brand,
                ),
                label: Text(suggestion),
                onPressed: () => _searchFor(suggestion),
                side: const BorderSide(color: ShukColors.line),
                backgroundColor: ShukColors.surface,
              ),
          ],
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ShukColors.surface,
            borderRadius: ShukRadius.card,
            border: Border.all(color: ShukColors.line),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.tips_and_updates_outlined,
                size: 18,
                color: ShukColors.brand,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Search runs as you type. Results update automatically after '
                  'a short pause.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: ShukColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 5),
      child: Row(
        children: [
          Icon(icon, size: 15, color: ShukColors.brand),
          const SizedBox(width: 7),
          Text(label, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _CommunityResult extends StatelessWidget {
  const _CommunityResult({required this.community});

  final Map<String, dynamic> community;

  @override
  Widget build(BuildContext context) {
    final name = community['name'] as String? ?? '';
    return _ResultCard(
      onTap: () => context.push('/communities/${community['slug']}'),
      leading: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ShukColors.brandSoft,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: ShukColors.brand.withValues(alpha: 0.14),
          ),
        ),
        child: Text(
          name.isEmpty ? '?' : name[0].toUpperCase(),
          style: const TextStyle(
            color: ShukColors.brand,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
      ),
      title: name,
      subtitle: 'c/${community['slug']}',
    );
  }
}

class _PostResult extends StatelessWidget {
  const _PostResult({required this.post});

  final Map<String, dynamic> post;

  @override
  Widget build(BuildContext context) {
    return _ResultCard(
      onTap: () => context.push('/posts/${post['id']}'),
      leading: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: const Color(0xFF0EA5E9).withValues(alpha: 0.14),
          ),
        ),
        child: const Icon(
          Icons.article_outlined,
          size: 20,
          color: Color(0xFF0EA5E9),
        ),
      ),
      title: post['title'] as String? ?? '',
      subtitle: 'Post',
    );
  }
}

class _CommentResult extends StatelessWidget {
  const _CommentResult({required this.comment});

  final Map<String, dynamic> comment;

  @override
  Widget build(BuildContext context) {
    return _ResultCard(
      onTap: () => context.push('/posts/${comment['postId']}'),
      leading: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF5F3FF),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
          ),
        ),
        child: const Icon(
          Icons.mode_comment_outlined,
          size: 19,
          color: Color(0xFF8B5CF6),
        ),
      ),
      title: comment['body'] as String? ?? '',
      subtitle: 'Comment',
      titleMaxLines: 3,
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.onTap,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.titleMaxLines = 2,
  });

  final VoidCallback onTap;
  final Widget leading;
  final String title;
  final String subtitle;
  final int titleMaxLines;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ShukColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: const BorderSide(color: ShukColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 12, 12, 12),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: titleMaxLines,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: ShukColors.ink,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: ShukColors.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: ShukColors.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
