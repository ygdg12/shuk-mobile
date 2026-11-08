import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  return SearchRepository(ref.watch(dioProvider));
});

class SearchRepository {
  SearchRepository(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> search(String q) async {
    final res = await _dio.get('/search', queryParameters: {'q': q});
    return res.data as Map<String, dynamic>;
  }
}
