import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';

ApiSession authenticatedSession(
  Future<http.Response> Function(http.Request) handle,
) => ApiSession(
  baseUrl: 'https://pakelagi.test',
  client: MockClient((request) async {
    if (request.url.path == '/accounts/login/') {
      return http.Response('', 200, headers: {'set-cookie': 'csrftoken=awal'});
    }
    if (request.url.path == '/api/v1/accounts/login/') {
      return http.Response(
        jsonEncode({
          'account': {'id': 7, 'username': 'nina'},
          'profile_complete': true,
          'is_moderator': true,
          'next': '/api/v1/profiles/me/',
        }),
        200,
        headers: {'set-cookie': 'sessionid=abc, csrftoken=baru'},
      );
    }
    return handle(request);
  }),
);
