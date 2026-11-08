import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import 'token_store.dart';

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: '${Env.apiBaseUrl}/api/v1',
      connectTimeout: const Duration(seconds: 15),
      // The API always answers with fresh data, so ask intermediaries not to
      // hand back a cached copy of a previous response.
      headers: {'Content-Type': 'application/json', 'Cache-Control': 'no-cache'},
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Swap a stale token for a fresh one up front: going out with an
        // expired JWT only guarantees a 401 and a second round trip.
        final access = await TokenStore.freshAccess();
        if (access != null) {
          options.headers['Authorization'] = 'Bearer $access';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        if (error.response?.statusCode == 401) {
          final outcome = await TokenStore.refresh();
          if (outcome == RefreshOutcome.refreshed) {
            final access = await secureStorage.read(key: TokenStore.accessKey);
            if (access != null) {
              final req = error.requestOptions;
              req.headers['Authorization'] = 'Bearer $access';
              final clone = await dio.fetch(req);
              return handler.resolve(clone);
            }
          } else if (outcome == RefreshOutcome.rejected) {
            // The server has seen the refresh token and said no: this session
            // is over, so drop the credentials and let the UI fall back to the
            // signed-out state instead of retrying authorised calls forever.
            await secureStorage.deleteAll();
            TokenStore.reportSessionExpired();
          }
        }
        handler.next(error);
      },
    ),
  );

  return dio;
});
