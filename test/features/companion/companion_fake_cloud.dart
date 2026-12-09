import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:iptv_player/account/firebase_api.dart';

/// Intercepts EVERY request; never opens a socket or contacts Firebase.
class CompanionFakeCloud {
  final documents = <String, Map<String, dynamic>>{};
  int writes = 0;
  int conflicts = 0;
  final conditions = <Map<String, dynamic>>[];

  void attach(FirebaseAccountApi api) {
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final path = Uri.parse(options.path).path;
          void reply(int code, Map<String, dynamic> data) {
            final response = Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: code,
              data: data,
            );
            if (code >= 400) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  response: response,
                  type: DioExceptionType.badResponse,
                ),
              );
            } else {
              handler.resolve(response);
            }
          }

          Map<String, dynamic> copy(Map<String, dynamic> value) =>
              jsonDecode(jsonEncode(value)) as Map<String, dynamic>;
          if (options.method == 'GET' && path.endsWith('/sync/state')) {
            reply(200, {'updateTime': 'state'});
            return;
          }
          if (options.method == 'GET' && path.endsWith('/records')) {
            reply(200, {
              'documents': [
                for (final entry in documents.entries)
                  if (entry.key.startsWith('$path/')) copy(entry.value),
              ],
            });
            return;
          }
          if (options.method == 'GET' && path.contains('/records/')) {
            final doc = documents[path];
            reply(
              doc == null ? 404 : 200,
              doc == null
                  ? {
                      'error': {'status': 'NOT_FOUND'},
                    }
                  : copy(doc),
            );
            return;
          }
          if (options.method == 'PATCH' && path.contains('/records/')) {
            final old = documents[path];
            final condition = Map<String, dynamic>.from(
              options.queryParameters,
            );
            conditions.add(condition);
            if (condition['currentDocument.exists'] == false && old != null ||
                condition.containsKey('currentDocument.updateTime') &&
                    condition['currentDocument.updateTime'] !=
                        old?['updateTime']) {
              conflicts++;
              reply(412, {
                'error': {'status': 'FAILED_PRECONDITION'},
              });
              return;
            }
            writes++;
            final body = Map<String, dynamic>.from(options.data as Map);
            final doc = documents[path] = {
              ...copy(body),
              'updateTime': 'version-$writes',
            };
            reply(200, copy(doc));
            return;
          }
          if (options.method == 'POST' && path.endsWith(':commit')) {
            final body = options.data as Map;
            for (final write in body['writes'] as List) {
              final update = write['update'] as Map?;
              final name = update?['name'];
              if (name is String && name.contains('/records/')) {
                writes++;
                documents['/v1/$name'] = {
                  'fields': update!['fields'],
                  'updateTime': 'version-$writes',
                };
              }
            }
            reply(200, {
              'writeResults': [
                for (final _ in body['writes'] as List) {'updateTime': 'state'},
              ],
            });
            return;
          }
          // Unexpected endpoints are a test failure, never a real network fallback.
          reply(400, {
            'error': {'status': 'TEST_UNEXPECTED_REQUEST'},
          });
        },
      ),
    );
  }
}
