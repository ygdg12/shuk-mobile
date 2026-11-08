import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api_error.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/states.dart';
import '../../../core/ui/user_avatar.dart';
import '../../auth/session.dart';
import '../users_repository.dart';

/// Editor for the signed-in member's bio, profile picture and banner. Each
/// image is picked locally, uploaded straight to storage through a presigned
/// URL, and promoted to its field by the API before the bio is saved alongside
/// them.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _bio = TextEditingController();
  String? _username;
  String? _avatarUrl;
  String? _bannerUrl;
  Uint8List? _pickedBytes;
  String? _pickedMime;
  Uint8List? _pickedBannerBytes;
  String? _pickedBannerMime;

  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final profile = await ref.read(usersRepositoryProvider).me();
      if (!mounted) return;
      ref
          .read(sessionProvider.notifier)
          .setAvatarUrl(profile['avatarUrl'] as String?);
      setState(() {
        _username = profile['username'] as String?;
        _avatarUrl = profile['avatarUrl'] as String?;
        _bannerUrl = profile['bannerUrl'] as String?;
        _bio.text = (profile['bio'] as String? ?? '');
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _loadError = describeError(
          e,
          fallback: 'Could not load your profile',
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _mimeFor(XFile file) {
    final mime = file.mimeType;
    if (mime != null && mime.startsWith('image/')) return mime;
    final name = file.name.toLowerCase();
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.gif')) return 'image/gif';
    if (name.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _pickPhoto() async {
    final messenger = ScaffoldMessenger.of(context);
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open your photo library')),
      );
      return;
    }
    if (picked == null) return;
    final chosen = picked;
    final bytes = await chosen.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedBytes = bytes;
      _pickedMime = _mimeFor(chosen);
    });
  }

  Future<void> _pickBanner() async {
    final messenger = ScaffoldMessenger.of(context);
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 88,
      );
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open your photo library')),
      );
      return;
    }
    if (picked == null) return;
    final chosen = picked;
    final bytes = await chosen.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedBannerBytes = bytes;
      _pickedBannerMime = _mimeFor(chosen);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final session = ref.read(sessionProvider);
    if (!session.isRegistered) {
      context.go('/login');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      var avatarUrl = _avatarUrl;
      final bytes = _pickedBytes;
      final mime = _pickedMime;
      if (bytes != null && mime != null) {
        final updated = await ref
            .read(usersRepositoryProvider)
            .uploadAvatar(bytes: bytes, mimeType: mime);
        avatarUrl = updated['avatarUrl'] as String? ?? avatarUrl;
      }
      var bannerUrl = _bannerUrl;
      final bannerBytes = _pickedBannerBytes;
      final bannerMime = _pickedBannerMime;
      if (bannerBytes != null && bannerMime != null) {
        final updated = await ref
            .read(usersRepositoryProvider)
            .uploadBanner(bytes: bannerBytes, mimeType: bannerMime);
        bannerUrl = updated['bannerUrl'] as String? ?? bannerUrl;
      }
      await ref
          .read(usersRepositoryProvider)
          .updateMe(
            bio: _bio.text.trim(),
            avatarUrl: avatarUrl,
            bannerUrl: bannerUrl,
          );
      // Push the new picture onto the session so every self-avatar in the app
      // reflects it immediately, without waiting for another profile fetch.
      ref.read(sessionProvider.notifier).setAvatarUrl(avatarUrl);
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('Profile updated')));
      context.pop(true);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeError(e, fallback: 'Could not save your profile'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _bannerPreview() {
    final bytes = _pickedBannerBytes;
    if (bytes != null) return Image.memory(bytes, fit: BoxFit.cover);
    final url = _bannerUrl;
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _bannerPlaceholder(),
      );
    }
    return _bannerPlaceholder();
  }

  Widget _bannerPlaceholder() => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [ShukColors.brand, ShukColors.brandDark],
      ),
    ),
    child: Center(
      child: Text(
        'No banner yet',
        style: TextStyle(
          color: Colors.white70,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: const Text('Edit profile'),
        actions: [
          TextButton(
            onPressed: _saving || _loading ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return ErrorView(message: _loadError!, onRetry: _load);
    }

    final bytes = _pickedBytes;
    final bannerBytes = _pickedBannerBytes;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        const _SectionTitle(
          icon: Icons.photo_size_select_actual_outlined,
          title: 'Cover photo',
          subtitle: 'Wide images look best — it is the first thing people see.',
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: ShukRadius.card,
          child: AspectRatio(
            aspectRatio: 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _bannerPreview(),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 60,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00000000), Color(0x66000000)],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.34),
                      borderRadius: ShukRadius.pill,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          bannerBytes != null
                              ? Icons.check_circle_outline_rounded
                              : Icons.image_outlined,
                          size: 12,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          bannerBytes != null ? 'New cover selected' : 'Cover',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _saving ? null : _pickBanner,
          icon: const Icon(Icons.photo_size_select_actual_outlined, size: 18),
          label: Text(
            bannerBytes == null
                ? 'Upload banner'
                : 'Choose a different banner',
          ),
        ),
        const SizedBox(height: 26),
        const _SectionTitle(
          icon: Icons.face_rounded,
          title: 'Profile photo',
          subtitle: 'A clear photo helps people recognise you across Shuk.',
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: ShukColors.surface,
            borderRadius: ShukRadius.card,
            border: Border.all(color: ShukColors.line),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [ShukColors.brand, ShukColors.brandDark],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: bytes != null
                      ? ClipOval(
                          child: Image.memory(
                            bytes,
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                          ),
                        )
                      : UserAvatar(
                          username: _username,
                          imageUrl: _avatarUrl,
                          size: 72,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your avatar',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: ShukColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      bytes == null
                          ? 'Choose a photo from your library.'
                          : 'New photo ready to save.',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: ShukColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 9),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _saving ? null : _pickPhoto,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(40),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        icon: const Icon(
                          Icons.photo_camera_back_outlined,
                          size: 16,
                        ),
                        label: Text(
                          bytes == null ? 'Upload photo' : 'Choose another',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        const _SectionTitle(
          icon: Icons.notes_rounded,
          title: 'About you',
          subtitle: 'A short bio gives people something to connect with.',
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _bio,
          maxLines: 5,
          maxLength: 500,
          enabled: !_saving,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Say a little about yourself…',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: ShukColors.brandSoft,
            borderRadius: ShukRadius.field,
            border: Border.all(
              color: ShukColors.brand.withValues(alpha: 0.14),
            ),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.sell_outlined,
                size: 15,
                color: ShukColors.brand,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your interests become tags on your profile. Edit them any '
                  'time from the tags section.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: ShukColors.brandDark,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_rounded, size: 19),
          label: Text(_saving ? 'Saving…' : 'Save changes'),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: ShukColors.brandSoft,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: ShukColors.brand),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: ShukColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
