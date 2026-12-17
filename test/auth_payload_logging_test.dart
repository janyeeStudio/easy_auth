import 'dart:async';
import 'dart:convert';

import 'package:easy_auth/easy_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'authentication requests preserve payloads without logging credentials',
    () async {
      final requests = <Map<String, dynamic>>[];
      final logs = <String>[];
      final client = EasyAuthApiClient(
        baseUrl: 'https://auth.example.test',
        tenantId: 'buddha',
        sceneId: 'app_native',
        httpClient: MockClient((request) async {
          requests.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response(
            jsonEncode({
              'code': 0,
              'data': {
                'token': 'private-session-token',
                'user_info': {'user_id': 'review-user'},
              },
            }),
            200,
          );
        }),
      );
      await runZoned(
        () async {
          await client.sendSMSCode('+15551234567');
          await client.sendEmailCode('private@example.test');
          final sms = await client.loginWithSMS(
            phoneNumber: '+15551234567',
            code: '1234',
          );
          expect(sms.token, 'private-session-token');
          final web = await client.loginWithAppleWeb(
            callbackUrl:
                'https://auth.example.test/apple/callback?code=private-code&state=private-state',
          );
          expect(web.token, 'private-session-token');
        },
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => logs.add(line),
        ),
      );
      expect(requests[0]['phone'], '+15551234567');
      expect(requests[1]['email'], 'private@example.test');
      expect(requests[2]['channel_data']['code'], '1234');
      expect(
        requests[3]['channel_data']['callback_url'],
        contains('private-code'),
      );
      expect(logs, isEmpty);
    },
  );
}
