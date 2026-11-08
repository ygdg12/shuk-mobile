import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../posts_repository.dart';

class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({
    super.key,
    required this.communityId,
    required this.slug,
  });

  final String communityId;
  final String slug;

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _link = TextEditingController();
  String _type = 'text';
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Give your post a title');
      return;
    }
    if (_type == 'link') {
      final uri = Uri.tryParse(_link.text.trim());
      if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
        setState(() => _error = 'Enter a full URL, including https://');
        return;
      }
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(postsRepositoryProvider);
      final post = _type == 'text'
          ? await repo.createText(
              communityId: widget.communityId,
              title: title,
              body: _body.text.trim(),
            )
          : await repo.createLink(
              communityId: widget.communityId,
              title: title,
              linkUrl: _link.text.trim(),
            );
      if (mounted) context.go('/posts/${post['id']}');
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = describeError(
            e,
            fallback: 'Could not publish your post',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: const Text('Create post'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white,
                    Color.lerp(
                      Colors.white,
                      ShukColors.brand,
                      0.07,
                    )!,
                  ],
                ),
                borderRadius: ShukRadius.card,
                border: Border.all(
                  color: ShukColors.brand.withValues(alpha: 0.14),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ShukColors.brandSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.edit_note_rounded,
                      size: 21,
                      color: ShukColors.brand,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Posting to',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: ShukColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'c/${widget.slug}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: ShukColors.brand,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: ShukRadius.pill,
                      border: Border.all(color: ShukColors.line),
                    ),
                    child: const Text(
                      'Draft',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: ShukColors.inkFaint,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'text',
                    icon: Icon(Icons.notes_rounded, size: 17),
                    label: Text('Text'),
                  ),
                  ButtonSegment(
                    value: 'link',
                    icon: Icon(Icons.link_rounded, size: 17),
                    label: Text('Link'),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (v) => setState(() {
                  _type = v.first;
                  _error = null;
                }),
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: ShukRadius.field,
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 17,
                      color: Color(0xFF991B1B),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: Color(0xFF991B1B),
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              decoration: BoxDecoration(
                color: ShukColors.surface,
                borderRadius: ShukRadius.card,
                border: Border.all(color: ShukColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _FieldLabel(
                    icon: Icons.title_rounded,
                    label: 'Title',
                    hint: 'Required',
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _title,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'An honest, specific headline',
                    ),
                  ),
                  const SizedBox(height: 18),
                  _FieldLabel(
                    icon: _type == 'text'
                        ? Icons.notes_rounded
                        : Icons.link_rounded,
                    label: _type == 'text' ? 'Body' : 'Link',
                    hint: _type == 'text' ? 'Optional' : 'Required',
                  ),
                  const SizedBox(height: 8),
                  if (_type == 'text')
                    TextField(
                      controller: _body,
                      minLines: 8,
                      maxLines: 20,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Add context or the rest of the story',
                        alignLabelWithHint: true,
                      ),
                    )
                  else
                    TextField(
                      controller: _link,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        hintText: 'https://example.com/article',
                        prefixIcon: Icon(Icons.link_rounded, size: 19),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ShukColors.field,
                borderRadius: ShukRadius.field,
                border: Border.all(color: ShukColors.line),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.tips_and_updates_outlined,
                    size: 16,
                    color: ShukColors.inkMuted,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'A clear title helps people find this post. You can keep '
                      'the body short and add the details in the comments.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: ShukColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _loading ? null : _submit,
              icon: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(_loading ? 'Publishing…' : 'Publish'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
    required this.icon,
    required this.label,
    required this.hint,
  });

  final IconData icon;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: ShukColors.brand),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: ShukColors.ink,
          ),
        ),
        const SizedBox(width: 7),
        Text(
          hint,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: ShukColors.inkFaint,
          ),
        ),
      ],
    );
  }
}
