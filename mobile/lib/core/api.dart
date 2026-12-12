import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mime/mime.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';

final secureStoreProvider = Provider((ref) => FlutterSecureStorage());
final authExpiredEvents = StreamController<void>.broadcast();
final apiProvider = Provider((ref) => Api(ref.read(secureStoreProvider)));
String apiErrorMessage(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    final payload = data is Map ? data['error'] : null;
    final message = payload is Map
        ? payload['message']
        : data is Map
        ? data['message']
        : null;
    final requestId = payload is Map
        ? payload['request_id']
        : error.response?.headers.value('X-Request-Id');
    if (message is String && message.isNotEmpty)
      return requestId is String && requestId.isNotEmpty
          ? '$message (Reference: $requestId)'
          : '$message';
    if (error.response?.statusCode == 401)
      return 'Your session has expired. Sign in again to continue.';
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.connectionError)
      return 'Unable to reach DravyaSetu. Check your connection and try again.';
    if (error.type == DioExceptionType.receiveTimeout)
      return 'The request is taking longer than expected. Check your activity before retrying.';
    if (error.response?.statusCode != null)
      return 'The request failed (${error.response!.statusCode}). Please try again.';
  }
  return error.toString();
}

class Api {
  Api(this.store)
    : dio = Dio(
        BaseOptions(
          baseUrl: const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'https://dravyasetu-backend.onrender.com/api/v1',
          ).replaceAll(RegExp(r'/$'), ''),
          connectTimeout: const Duration(
            milliseconds: int.fromEnvironment(
              'CONNECTION_TIMEOUT',
              defaultValue: 20000,
            ),
          ),
          receiveTimeout: const Duration(
            milliseconds: int.fromEnvironment(
              'RECEIVE_TIMEOUT',
              defaultValue: 190000,
            ),
          ),
          headers: {'Accept': 'application/json'},
        ),
      ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await store.read(key: 'dravya_token');
          if (token != null) options.headers['Authorization'] = 'Bearer $token';
          handler.next(options);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 401 &&
              error.requestOptions.headers['Authorization'] != null) {
            store
                .delete(key: 'dravya_token')
                .then((_) => authExpiredEvents.add(null))
                .catchError((_) => authExpiredEvents.add(null));
          }
          handler.next(error);
        },
      ),
    );
  }
  final FlutterSecureStorage store;
  final Dio dio;
  Future<Json> json(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    Options? options,
    ProgressCallback? onSendProgress,
  }) async {
    final r = await dio.request<Object?>(
      path,
      data: data,
      queryParameters: query,
      options: (options ?? Options()).copyWith(method: method),
      onSendProgress: onSendProgress,
    );
    return r.data is Map
        ? Map<String, dynamic>.from(r.data! as Map)
        : <String, dynamic>{};
  }

  Future<String> login(String email, String password) async {
    final j = await json(
      'POST',
      '/auth/login',
      data: {'email': email.trim(), 'password': password},
    );
    final t = j['token'] as String?;
    if (t == null || t.isEmpty)
      throw const FormatException(
        'The sign-in response did not include an access token.',
      );
    await store.write(key: 'dravya_token', value: t);
    return t;
  }

  Future<User> me() async => User.fromJson(await json('GET', '/auth/me'));
  Future<void> logout() async {
    try {
      await json('POST', '/auth/logout');
    } finally {
      await store.delete(key: 'dravya_token');
    }
  }

  Future<void> register(String email, String password) async {
    await json(
      'POST',
      '/auth/register',
      data: {'email': email.trim(), 'password': password},
    );
  }

  Future<void> verify(String email, String otp) async {
    await json(
      'POST',
      '/auth/verify-email',
      data: {'email': email.trim(), 'otp': otp},
    );
  }

  Future<void> resend(String email) async {
    await json(
      'POST',
      '/auth/resend-verification',
      data: {'email': email.trim()},
    );
  }

  Future<void> forgot(String email) async {
    await json('POST', '/auth/forgot-password', data: {'email': email.trim()});
  }

  Future<Json> verifyReset(String email, String otp) => json(
    'POST',
    '/auth/verify-reset-otp',
    data: {'email': email.trim(), 'otp': otp},
  );
  Future<void> reset(String ticket, String password, String confirm) async {
    await json(
      'POST',
      '/auth/reset-password',
      data: {
        'reset_token': ticket,
        'password': password,
        'confirm_password': confirm,
      },
    );
  }

  Future<List<Plant>> plants([String search = '']) async {
    final r = await dio.get<Object?>(
      '/plants',
      queryParameters: search.trim().isEmpty ? null : {'search': search.trim()},
    );
    return (r.data as List)
        .whereType<Map>()
        .map((j) => Plant.fromJson(Map<String, dynamic>.from(j)))
        .toList();
  }

  Future<Plant> plant(String id) async =>
      Plant.fromJson(await json('GET', '/plants/${Uri.encodeComponent(id)}'));
  Future<Json> identify(
    List<File> files, {
    String? part,
    ProgressCallback? progress,
  }) async {
    if (files.isEmpty || files.length > 5)
      throw const FormatException('Choose between one and five images.');
    final form = FormData();
    var total = 0;
    for (final f in files) {
      final size = await f.length();
      total += size;
      if (size == 0 || size > 10 * 1024 * 1024)
        throw FormatException(
          '${f.uri.pathSegments.last} must be a non-empty image no larger than 10 MiB.',
        );
      final signature = await f.openRead(0, 16).first;
      final mime = lookupMimeType(f.path, headerBytes: signature);
      if (!['image/jpeg', 'image/png', 'image/webp'].contains(mime))
        throw FormatException(
          '${f.uri.pathSegments.last} is not a JPEG, PNG, or WebP image.',
        );
      form.files.add(
        MapEntry(
          'image',
          await MultipartFile.fromFile(
            f.path,
            filename: f.uri.pathSegments.last,
            contentType: DioMediaType.parse(mime!),
          ),
        ),
      );
    }
    if (total > 49 * 1024 * 1024)
      throw const FormatException(
        'The selected images exceed the upload limit. Remove an image or choose smaller files.',
      );
    if (part != null && part.isNotEmpty)
      form.fields.add(MapEntry('plantPart', part));
    return json(
      'POST',
      '/identifications',
      data: form,
      options: Options(headers: {'Idempotency-Key': const Uuid().v4()}),
      onSendProgress: progress,
    );
  }

  Future<Json> page(String path, {int page = 0, int size = 20}) => json(
    'GET',
    path,
    query: {
      'page': page,
      'size': size,
      if (path == '/identifications') 'sort': 'newest',
    },
  );
  Future<Json> identification(int id) => json('GET', '/identifications/$id');
  Future<Json> sendChat({
    String? session,
    String? plant,
    required String message,
    required String language,
    required bool audio,
  }) => json(
    'POST',
    '/chat',
    data: {
      if (session != null) 'session_id': session,
      if (plant != null && plant.isNotEmpty) 'plant_id': plant,
      'message': message,
      'language': language,
      'generate_audio': audio,
    },
  );
  Future<Json> voice(
    File file, {
    String? session,
    String? plant,
    required String language,
  }) async {
    final form = FormData.fromMap({
      'audio': await MultipartFile.fromFile(
        file.path,
        filename: 'question.m4a',
        contentType: DioMediaType.parse('audio/mp4'),
      ),
      'input_language': 'auto',
      'response_language': language,
      'generate_audio': 'true',
      if (session != null) 'session_id': session,
      if (plant != null && plant.isNotEmpty) 'plant_id': plant,
    });
    return json('POST', '/chat/voice', data: form);
  }

  Future<List<Json>> languages() async {
    final j = await json('GET', '/languages');
    return ((j['languages'] as List?) ?? const [])
        .whereType<Map>()
        .map((x) => Map<String, dynamic>.from(x))
        .toList();
  }
}
