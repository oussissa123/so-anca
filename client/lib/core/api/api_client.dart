import 'dart:async';

import 'package:dio/dio.dart';

import '../config.dart';
import 'token_store.dart';

/// Erreur API au format RFC 9457 (problem+json).
class ApiException implements Exception {
  final int status;
  final String code;
  final String detail;
  final Map<String, dynamic> body;
  ApiException(this.status, this.code, this.detail, [this.body = const {}]);
  bool get isNetwork => status == 0;
  @override
  String toString() => detail;
}

/// Client HTTP : jeton d'accès court (15 min) + rafraîchissement rotatif transparent (SEC-02).
class ApiClient {
  final TokenStore tokens;
  final Dio dio;
  final String scope;
  void Function()? onSessionExpired;
  Future<bool>? _refreshing;

  ApiClient(this.tokens, {String? baseUrl, this.scope = 'app'})
    : dio = Dio(
        BaseOptions(
          baseUrl: baseUrl ?? Env.apiBase,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
          headers: {'Accept': 'application/json'},
        ),
      ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final access = await tokens.access();
          if (access != null && options.extra['noAuth'] != true) {
            options.headers['Authorization'] = 'Bearer $access';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          final res = err.response;
          final code = res?.data is Map ? res!.data['code'] : null;
          final retried = err.requestOptions.extra['retried'] == true;
          if (res?.statusCode == 401 &&
              !retried &&
              (code == 'token_expired' || code == 'invalid_token') &&
              err.requestOptions.extra['noAuth'] != true) {
            if (await _refresh()) {
              final opts = err.requestOptions..extra['retried'] = true;
              opts.headers['Authorization'] = 'Bearer ${await tokens.access()}';
              try {
                return handler.resolve(await dio.fetch(opts));
              } on DioException catch (e) {
                return handler.next(e);
              }
            }
            onSessionExpired?.call();
          }
          handler.next(err);
        },
      ),
    );
  }

  Future<bool> _refresh() {
    return _refreshing ??= () async {
      try {
        final rt = await tokens.refresh();
        if (rt == null) return false;
        final r = await dio.post(
          '/auth/refresh',
          data: {'refresh_token': rt},
          options: Options(extra: {'noAuth': true}),
        );
        await tokens.save(r.data['access_token'], r.data['refresh_token']);
        return true;
      } catch (_) {
        await tokens.clear();
        return false;
      } finally {
        Future.microtask(() => _refreshing = null);
      }
    }();
  }

  ApiException _wrap(Object e) {
    if (e is DioException) {
      final res = e.response;
      if (res == null) {
        return ApiException(0, 'network', 'Pas de connexion au serveur.');
      }
      final data = res.data;
      if (data is Map) {
        return ApiException(
          res.statusCode ?? 500,
          (data['code'] ?? 'error').toString(),
          (data['detail'] ?? data['title'] ?? 'Erreur').toString(),
          Map<String, dynamic>.from(data),
        );
      }
      return ApiException(
        res.statusCode ?? 500,
        'error',
        'Erreur ${res.statusCode}',
      );
    }
    return ApiException(500, 'error', e.toString());
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      return (await dio.get(path, queryParameters: query)).data;
    } catch (e) {
      throw _wrap(e);
    }
  }

  Future<dynamic> post(
    String path, [
    Object? data,
    Map<String, dynamic>? query,
  ]) async {
    try {
      return (await dio.post(path, data: data, queryParameters: query)).data;
    } catch (e) {
      throw _wrap(e);
    }
  }

  Future<dynamic> patch(String path, Object? data) async {
    try {
      return (await dio.patch(path, data: data)).data;
    } catch (e) {
      throw _wrap(e);
    }
  }

  Future<dynamic> put(String path, Object? data) async {
    try {
      return (await dio.put(path, data: data)).data;
    } catch (e) {
      throw _wrap(e);
    }
  }

  Future<dynamic> delete(String path) async {
    try {
      return (await dio.delete(path)).data;
    } catch (e) {
      throw _wrap(e);
    }
  }

  Future<List<int>> bytes(String path, {Map<String, dynamic>? query}) async {
    try {
      final r = await dio.get<List<int>>(
        path,
        queryParameters: query,
        options: Options(responseType: ResponseType.bytes),
      );
      return r.data ?? [];
    } catch (e) {
      throw _wrap(e);
    }
  }

  Future<dynamic> postPublic(String path, Object? data) async {
    try {
      return (await dio.post(
        path,
        data: data,
        options: Options(extra: {'noAuth': true}),
      )).data;
    } catch (e) {
      throw _wrap(e);
    }
  }
}
