import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../config/env.dart';

String normalizeImageMime(String raw) {
  final base = raw.split(';').first.trim().toLowerCase();
  if (base == 'image/jpg' || base == 'image/pjpeg') return 'image/jpeg';
  if (base == 'image/x-png') return 'image/png';
  return base;
}

/// Detects the actual image MIME type from magic bytes so a transcoded
/// photo (for example `imageQuality` converting HEIC/PNG to JPEG bytes)
/// always declares a matching content type to the upload validator.
String detectImageMime(
  List<int> bytes, {
  String? declaredMime,
  String? fileName,
}) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff) {
    return 'image/jpeg';
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4e &&
      bytes[3] == 0x47) {
    return 'image/png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46) {
    return 'image/gif';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  if (declaredMime != null && declaredMime.trim().isNotEmpty) {
    final normalized = normalizeImageMime(declaredMime);
    if (normalized.startsWith('image/')) return normalized;
  }
  final lower = (fileName ?? '').toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}

Future<void> uploadMediaBytes({
  required String uploadUrl,
  required List<int> bytes,
  required String mimeType,
}) async {
  final normalizedMime = normalizeImageMime(mimeType);
  final payload = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final parsed = Uri.tryParse(uploadUrl);
  final isAbsolute = parsed != null && parsed.hasScheme;
  final baseUrl = Env.apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');
  final uploader = Dio(
    BaseOptions(
      baseUrl: isAbsolute ? '' : baseUrl,
      connectTimeout: const Duration(seconds: 25),
      sendTimeout: const Duration(seconds: 90),
      receiveTimeout: const Duration(seconds: 60),
    ),
  );
  // Stream raw bytes with explicit length so Dio never stringifies a List<int>
  // or drops binary headers across presigned S3 and API proxy uploads.
  await uploader.put<Object?>(
    uploadUrl,
    data: Stream<List<int>>.fromIterable([payload]),
    options: Options(
      headers: {
        Headers.contentTypeHeader: normalizedMime,
        Headers.contentLengthHeader: payload.length,
      },
    ),
  );
}
