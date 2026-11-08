import 'package:dio/dio.dart';

/// Turns a thrown error into a message worth showing a user.
///
/// The API's [HttpExceptionFilter] responds with `{ statusCode, code, message }`,
/// so `message` is the useful part. Network failures and anything unexpected
/// fall back to [fallback] rather than leaking a raw exception string.
String describeError(Object error, {String fallback = 'Something went wrong'}) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['message'] is String) {
      final message = (data['message'] as String).trim();
      if (message.isNotEmpty) return _humanise(message);
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return 'The server took too long to respond';
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return 'Could not reach the server';
      case DioExceptionType.badCertificate:
        return 'Could not establish a secure connection';
      case DioExceptionType.cancel:
        return 'Request cancelled';
      case DioExceptionType.badResponse:
        return fallback;
    }
  }
  return fallback;
}

/// Strips a leading exception class name the filter forwards verbatim,
/// e.g. "ThrottlerException: Too Many Requests" -> "Too Many Requests".
String _humanise(String message) {
  final match = RegExp(r'^[A-Za-z]*(Exception|Error):\s*(.+)$')
      .firstMatch(message);
  if (match != null) {
    final rest = match.group(2)!.trim();
    if (rest.isNotEmpty) {
      return rest[0].toUpperCase() + rest.substring(1);
    }
  }
  return message;
}
