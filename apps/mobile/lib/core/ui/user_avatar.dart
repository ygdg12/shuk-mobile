import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/session.dart';
import 'shuk_avatar.dart';

/// A [ShukAvatar] that knows whose face it is showing.
///
/// For anyone else it simply renders the [imageUrl] handed in from an API DTO.
/// For the signed-in member it prefers the avatar cached on the session, so a
/// picture uploaded on the edit screen appears on every screen at once — even
/// on surfaces whose payload predates the change.
class UserAvatar extends ConsumerWidget {
  const UserAvatar({
    super.key,
    required this.username,
    this.imageUrl,
    this.size = 40,
  });

  final String? username;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final name = username?.trim();
    final isSelf = name != null &&
        name.isNotEmpty &&
        session.isRegistered &&
        name.toLowerCase() == (session.username ?? '').toLowerCase();

    final url = (isSelf ? session.avatarUrl : null) ?? imageUrl;
    return ShukAvatar(username: username, imageUrl: url, size: size);
  }
}
