import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api_error.dart';
import '../../../core/app_lock.dart';
import '../../../core/media_upload.dart';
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
  final Set<String> _selectedTags = {'#mentalhealth'};
  Uint8List? _mediaBytes;
  String? _mediaMime;
  String? _mediaType; // image | video
  String? _mediaName;

  @override
  void initState() {
    super.initState();
    _body.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _link.dispose();
    super.dispose();
  }

  String _mimeFor(XFile file, {required bool isVideo}) {
    final mime = file.mimeType;
    if (mime != null && (mime.startsWith('image/') || mime.startsWith('video/'))) {
      return mime;
    }
    final name = file.name.toLowerCase();
    if (isVideo) {
      if (name.endsWith('.mov')) return 'video/quicktime';
      if (name.endsWith('.webm')) return 'video/webm';
      return 'video/mp4';
    }
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.gif')) return 'image/gif';
    if (name.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _pickImage() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await ref.read(appLockProvider.notifier).runWithoutRelock(
            () => ImagePicker().pickImage(
              source: ImageSource.gallery,
              imageQuality: 88,
            ),
          );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _mediaBytes = bytes;
        _mediaMime = detectImageMime(
          bytes,
          declaredMime: picked.mimeType,
          fileName: picked.name,
        );
        _mediaType = 'image';
        _mediaName = picked.name;
        _type = 'text';
        _error = null;
      });
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open your photo library')),
      );
    }
  }

  Future<void> _pickVideo() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await ref.read(appLockProvider.notifier).runWithoutRelock(
            () => ImagePicker().pickVideo(source: ImageSource.gallery),
          );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _mediaBytes = bytes;
        _mediaMime = _mimeFor(picked, isVideo: true);
        _mediaType = 'video';
        _mediaName = picked.name;
        _type = 'text';
        _error = null;
      });
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open your video library')),
      );
    }
  }

  void _clearMedia() {
    setState(() {
      _mediaBytes = null;
      _mediaMime = null;
      _mediaType = null;
      _mediaName = null;
    });
  }

  Future<void> _addHashtag() async {
    final controller = TextEditingController();
    final tag = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add hashtag'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'e.g. support'),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (tag == null) return;
    var normalized = tag.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty) return;
    if (!normalized.startsWith('#')) normalized = '#$normalized';
    normalized = '#${normalized.substring(1).replaceAll(RegExp(r'[^a-z0-9_]'), '')}';
    if (normalized == '#') return;
    setState(() => _selectedTags.add(normalized));
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Give your post a title');
      return;
    }
    if (title.length > 300) {
      setState(() => _error = 'Keep the title under 300 characters');
      return;
    }
    if (_mediaBytes == null && _type == 'text' && _body.text.trim().isEmpty) {
      setState(() => _error = 'Write something to share');
      return;
    }
    if (_mediaBytes == null && _type == 'link') {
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
      final Map<String, dynamic> post;
      if (_mediaBytes != null && _mediaMime != null && _mediaType != null) {
        post = _mediaType == 'video'
            ? await repo.createVideo(
                communityId: widget.communityId,
                title: title,
                bytes: _mediaBytes!,
                mimeType: _mediaMime!,
              )
            : await repo.createImage(
                communityId: widget.communityId,
                title: title,
                bytes: _mediaBytes!,
                mimeType: _mediaMime!,
              );
      } else {
        post = _type == 'text'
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
      }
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
        title: const Text('Create a Post'),
        actions: [
          IconButton(
            tooltip: 'Clear',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () {
              _title.clear();
              _body.clear();
              _link.clear();
              setState(() {});
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            // Banner Card: Find your peace
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: ShukColors.brand,
                borderRadius: ShukRadius.card,
                boxShadow: [
                  BoxShadow(
                    color: ShukColors.brand.withValues(alpha: 0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.25),
                            borderRadius: ShukRadius.pill,
                          ),
                          child: const Text(
                            'Ad',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Find your peace',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Small steps. Big change.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: ShukColors.brandDark,
                            borderRadius: ShukRadius.pill,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Explore',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.self_improvement_rounded,
                    size: 54,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Posting to indicator
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(
                color: ShukColors.surface,
                borderRadius: ShukRadius.field,
                border: Border.all(color: ShukColors.line),
              ),
              child: Row(
                children: [
                        Icon(
                    Icons.groups_rounded,
                    size: 18,
                    color: ShukColors.brand,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Posting to c/${widget.slug}',
                    style:       TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: ShukColors.ink,
                    ),
                  ),
                  const Spacer(),
                  SegmentedButton<String>(
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    segments: const [
                      ButtonSegment(value: 'text', label: Text('Text')),
                      ButtonSegment(value: 'link', label: Text('Link')),
                    ],
                    selected: {_type},
                    onSelectionChanged: (v) => setState(() {
                      _type = v.first;
                      _error = null;
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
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
              const SizedBox(height: 12),
            ],
            // Main card: What's on your mind?
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              decoration: BoxDecoration(
                color: ShukColors.surface,
                borderRadius: ShukRadius.card,
                border: Border.all(color: ShukColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _title,
                    maxLength: 300,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Title your post...',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      fillColor: Colors.transparent,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const Divider(height: 16),
                  if (_type == 'text')
                    TextField(
                      controller: _body,
                      minLines: 5,
                      maxLines: 12,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: "What's on your mind?",
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        fillColor: Colors.transparent,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                        counterText: '',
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
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        fillColor: Colors.transparent,
                        filled: false,
                      ),
                    ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Text(
                      '${_body.text.length}/500',
                      style:       TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ShukColors.inkFaint,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ..._selectedTags.map((tag) {
                    final color = tag == '#vent'
                        ? ShukColors.dustyRose
                        : tag == '#life'
                            ? ShukColors.sage
                            : tag == '#mentalhealth'
                                ? ShukColors.lavender
                                : ShukColors.brand;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _TagChip(
                        label: tag,
                        color: color,
                        isSelected: true,
                        onTap: () => setState(() => _selectedTags.remove(tag)),
                      ),
                    );
                  }),
                  InkWell(
                    onTap: _loading ? null : _addHashtag,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: ShukColors.line),
                        color: ShukColors.surface,
                      ),
                      child:       Icon(
                        Icons.add_rounded,
                        size: 18,
                        color: ShukColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
                  const SizedBox(height: 18),
                  Text(
              'Add Media',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: ShukColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            if (_mediaBytes != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ShukColors.surface,
                  borderRadius: ShukRadius.field,
                  border: Border.all(color: ShukColors.line),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: _mediaType == 'image'
                          ? Image.memory(
                              _mediaBytes!,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            )
                          : Container(
                              width: 56,
                              height: 56,
                              color: ShukColors.brand.withValues(alpha: 0.12),
                              child:       Icon(
                                Icons.videocam_rounded,
                                color: ShukColors.brand,
                              ),
                            ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _mediaName ?? (_mediaType == 'video' ? 'Video selected' : 'Image selected'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:       TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ShukColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove media',
                      onPressed: _loading ? null : _clearMedia,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                _MediaIconBox(
                  icon: Icons.image_outlined,
                  onTap: _loading ? () {} : _pickImage,
                ),
                const SizedBox(width: 10),
                _MediaIconBox(
                  icon: Icons.videocam_outlined,
                  onTap: _loading ? () {} : _pickVideo,
                ),
                const SizedBox(width: 10),
                _MediaIconBox(
                  icon: Icons.sentiment_satisfied_outlined,
                  onTap: () {},
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _loading ? null : _submit,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: ShukColors.brand,
                      borderRadius: ShukRadius.pill,
                      boxShadow: [
                        BoxShadow(
                          color: ShukColors.brand.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Post',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: ShukRadius.pill,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isSelected ? 0.9 : 0.4),
          borderRadius: ShukRadius.pill,
          border: Border.all(
            color: isSelected ? ShukColors.dark : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style:       TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: ShukColors.dark,
          ),
        ),
      ),
    );
  }
}

class _MediaIconBox extends StatelessWidget {
  const _MediaIconBox({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isDark ? ShukColors.surfaceDark : ShukColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF404347) : ShukColors.line,
          ),
        ),
        child: Icon(
          icon,
          size: 22,
          color: isDark ? const Color(0xFFEDEDED) : ShukColors.ink,
        ),
      ),
    );
  }
}
