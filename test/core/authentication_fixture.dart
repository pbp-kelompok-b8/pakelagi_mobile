import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';

ApiSession authenticatedSession(
  Future<http.Response> Function(http.Request) handle,
) => ApiSession(
  baseUrl: 'https://pakelagi.test',
  client: MockClient((request) async {
    if (request.url.path == '/api/v1/auth/token/') {
      return http.Response(
        jsonEncode({
          'token': 'test-token',
          'account': {'id': 7, 'username': 'nina'},
          'profile_complete': true,
          'is_moderator': true,
          'next': '/api/v1/profiles/me/',
        }),
        200,
      );
    }
    return handle(request);
  }),
);
