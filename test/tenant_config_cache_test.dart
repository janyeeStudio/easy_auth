import 'dart:async';
import 'dart:convert';

import 'package:easy_auth/easy_auth.dart';
import 'package:easy_auth/src/tenant_config_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

TenantConfig config({String tenant = 'buddha', List<String>? channels}) =>
    TenantConfig(
      tenantId: tenant,
      tenantName: '佛经佛学',
      supportedChannels: (channels ?? ['sms', 'email', 'apple'])
          .map(
            (id) => SupportedChannelInfo(
              channelId: id,
              channelName: id,
              channelTitle: id,
              sortOrder: 1,
            ),
          )
          .toList(),
    );

TenantConfigCache cache({
  String issuer = 'https://auth.test',
  String tenant = 'buddha',
  String scene = 'app_native',
}) => TenantConfigCache(baseUrl: issuer, tenantId: tenant, sceneId: scene);

EasyAuthConfig settings({TenantConfig? seed, String tenant = 'buddha'}) =>
    EasyAuthConfig(
      baseUrl: 'https://auth.test',
      tenantId: tenant,
      sceneId: 'app_native',
      enableAutoRefresh: false,
      initialTenantConfig: seed,
    );

http.Response response(TenantConfig value) => http.Response(
  jsonEncode({'code': 0, 'data': value.toJson()}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => EasyAuth().resetForTesting());

  test(
    'last downloaded settings survive restart and are scoped by issuer, tenant and scene',
    () async {
      await cache().write(config());
      expect(
        (await cache(issuer: 'https://auth.test/').read())?.tenantId,
        'buddha',
      );
      expect(await cache(tenant: 'other').read(), isNull);
      expect(await cache(issuer: 'https://other.test').read(), isNull);
      expect(await cache(scene: 'web').read(), isNull);
      await cache().write(config(tenant: 'other'));
      expect((await cache().read())?.tenantId, 'buddha');
    },
  );

  test('corrupt and legacy unscoped settings are ignored', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'easy_auth_tenant_config',
      jsonEncode(config().toJson()),
    );
    expect(await cache().read(), isNull);
    await prefs.setString(cache().key, '{broken');
    expect(await cache().read(), isNull);
  });

  test(
    'blank tenant is rejected before network; special characters are encoded',
    () async {
      var requests = 0;
      final api = EasyAuthApiClient(
        baseUrl: 'https://auth.test',
        tenantId: ' ',
        sceneId: 'app_native',
        httpClient: MockClient((_) async {
          requests++;
          return response(config());
        }),
      );
      await expectLater(
        api.getTenantConfig(),
        throwsA(isA<ConfigurationException>()),
      );
      expect(requests, 0);
      final encoded = EasyAuthApiClient(
        baseUrl: 'https://auth.test/',
        tenantId: 'a&b',
        sceneId: 'native +',
        httpClient: MockClient((request) async {
          expect(request.url.queryParameters, {
            'tenant_id': 'a&b',
            'scene_id': 'native +',
          });
          return response(config(tenant: 'a&b'));
        }),
      );
      expect((await encoded.getTenantConfig()).tenantId, 'a&b');
    },
  );

  test(
    'wrong-tenant and HTTP error responses never replace the downloaded cache',
    () async {
      await cache().write(config(channels: ['email']));
      final auth = EasyAuth();
      await auth.init(
        settings(seed: config()),
        httpClient: MockClient((_) async => response(config(tenant: 'other'))),
      );
      await expectLater(
        auth.reloadTenantConfig(),
        throwsA(isA<ConfigurationException>()),
      );
      expect(auth.tenantConfig!.supportedChannels.single.channelId, 'email');
      expect(
        (await cache().read())!.supportedChannels.single.channelId,
        'email',
      );
      await auth.init(
        settings(seed: config()),
        httpClient: MockClient((_) async => http.Response('unavailable', 503)),
      );
      await expectLater(
        auth.reloadTenantConfig(),
        throwsA(isA<EasyAuthException>()),
      );
      expect(auth.tenantConfig!.supportedChannels.single.channelId, 'email');
    },
  );

  testWidgets(
    'first offline launch immediately displays bundled methods on iPad and keeps them after timeout',
    (tester) async {
      tester.view.physicalSize = const Size(820, 1180);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = EasyAuth();
      var requests = 0;
      final pending = Completer<http.Response>();
      await auth.init(
        settings(seed: config()),
        httpClient: MockClient((_) {
          requests++;
          return pending.future;
        }),
      );
      await tester.pumpWidget(const MaterialApp(home: EasyAuthLoginPage()));
      await tester.pump();
      expect(find.text('短信登录'), findsOneWidget);
      expect(find.text('邮箱登录'), findsOneWidget);
      expect(find.byType(TextFormField), findsWidgets);
      expect(find.text('登录配置加载失败'), findsNothing);
      expect(
        requests,
        1,
        reason: 'startup refresh and login page share a request',
      );
      await tester.pump(const Duration(seconds: 11));
      expect(find.text('短信登录'), findsOneWidget);
      expect(find.text('登录配置加载失败'), findsNothing);
      pending.complete(response(config(channels: [])));
      await tester.pumpAndSettle();
      expect(
        auth.tenantConfig!.supportedChannels,
        isNotEmpty,
        reason: 'late result after timeout must be discarded',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'background updates notify the visible page and persist disabled channels',
    (tester) async {
      final auth = EasyAuth();
      final pending = Completer<http.Response>();
      await auth.init(
        settings(seed: config()),
        httpClient: MockClient((_) => pending.future),
      );
      await tester.pumpWidget(const MaterialApp(home: EasyAuthLoginPage()));
      await tester.pump();
      final first = auth.reloadTenantConfig();
      expect(identical(first, auth.reloadTenantConfig()), isTrue);
      pending.complete(response(config(channels: [])));
      await tester.pumpAndSettle();
      await first;
      expect(auth.tenantConfig!.supportedChannels, isEmpty);
      expect((await cache().read())!.supportedChannels, isEmpty);
      expect(find.text('短信登录'), findsNothing);
    },
  );

  test('late response cannot overwrite a newly selected tenant', () async {
    final auth = EasyAuth();
    final old = Completer<http.Response>();
    await auth.init(
      settings(seed: config()),
      httpClient: MockClient((_) => old.future),
    );
    final oldRefresh = auth.reloadTenantConfig();
    final oldError = expectLater(
      oldRefresh,
      throwsA(isA<ConfigurationException>()),
    );
    await auth.init(
      settings(
        tenant: 'other',
        seed: config(tenant: 'other'),
      ),
      httpClient: MockClient((_) async => response(config(tenant: 'other'))),
    );
    await auth.reloadTenantConfig();
    old.complete(response(config()));
    await oldError;
    expect(auth.tenantConfig!.tenantId, 'other');
    expect(await cache().read(), isNull);
  });
}
