import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/repo.dart';

void main() {
  late HttpServer server;
  late String base;
  var hits = 0;
  var status = 200;
  final persisted = <String?>[];

  setUp(() async {
    HttpOverrides.global = null; // the test binding would otherwise answer every request itself
    hits = 0;
    status = 200;
    persisted.clear();
    server = await HttpServer.bind('127.0.0.1', 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((req) async {
      hits++;
      await utf8.decoder.bind(req).join();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      req.response.statusCode = status;
      req.response.headers.contentType = ContentType.json;
      req.response.write(status == 200 ? jsonEncode({'accessToken': 'access-$hits', 'refreshToken': 'refresh-$hits'}) : '{"error":"no"}');
      await req.response.close();
    });
    ApiAuth.token = 'old-access';
    ApiAuth.refreshToken = 'refresh-0';
    ApiAuth.persist = (t) async => persisted.add(t);
  });
  tearDown(() async {
    ApiAuth.persist = null;
    ApiAuth.token = null;
    ApiAuth.refreshToken = null;
    await server.close(force: true);
  });

  test('calls that run out at the same moment share one renewal, so the second never signs the person out', () async {
    final results = await Future.wait([ApiAuth.refresh(base, usedToken: 'old-access'), ApiAuth.refresh(base, usedToken: 'old-access'), ApiAuth.refresh(base, usedToken: 'old-access')]);
    expect(results, [true, true, true]);
    expect(hits, 1, reason: 'the server replaces the renewable token each time, so it must only be asked once');
    expect(ApiAuth.refreshToken, 'refresh-1');
    expect(persisted, ['refresh-1']);
  });

  test('a call that finds the token already renewed by another call does not renew again', () async {
    await ApiAuth.refresh(base, usedToken: 'old-access');
    expect(await ApiAuth.refresh(base, usedToken: 'old-access'), true);
    expect(hits, 1);
  });

  test('a busy server or a bad moment keeps the sign-in, so the fingerprint is not lost', () async {
    status = 503;
    expect(await ApiAuth.refresh(base), false);
    expect(ApiAuth.refreshToken, 'refresh-0', reason: 'still there for the next try');
    expect(persisted, isEmpty);
    status = 429;
    expect(await ApiAuth.refresh(base), false);
    expect(ApiAuth.refreshToken, 'refresh-0');
  });

  test('only a clear no from the server ends the sign-in', () async {
    status = 401;
    expect(await ApiAuth.refresh(base), false);
    expect(ApiAuth.refreshToken, isNull);
    expect(ApiAuth.token, isNull);
    expect(persisted, [null], reason: 'the saved fingerprint sign-in is removed');
  });

  test('no network keeps the sign-in too', () async {
    await server.close(force: true);
    expect(await ApiAuth.refresh(base), false);
    expect(ApiAuth.refreshToken, 'refresh-0');
  });
}
