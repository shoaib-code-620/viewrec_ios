import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:camera/camera.dart' show XFile;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viewrec/screens/record.dart';
import 'package:viewrec/theme.dart';
import 'package:viewrec/website_api.dart';

XFile _clip(String name) {
  final f = File('${Directory.systemTemp.path}/vr_test_$name')..writeAsBytesSync(Uint8List.fromList(List<int>.filled(64, 1)));
  addTearDown(() => f.existsSync() ? f.deleteSync() : null);
  return XFile(f.path);
}

void main() {
  test('the duration the app shows becomes whole seconds', () {
    expect(WebsiteApi.seconds('1:48'), 108);
    expect(WebsiteApi.seconds('0:42'), 42);
    expect(WebsiteApi.seconds('02:05'), 125);
    expect(WebsiteApi.seconds(''), 0);
  });

  test('a recording goes to the website exactly as it expects it', () async {
    http.Request? seen;
    final api = WebsiteApi('https://viewrec.com', client: MockClient((r) async {
      seen = r;
      return http.Response('{"ok":true,"id":"abc"}', 200);
    }));
    final progress = <double>[];
    await api.submitVideo(_clip('clip.mp4'), token: 'T' * 43, clientName: ' John Example ', duration: '1:48', rating: 4, uses: {'website', 'social'}, onProgress: progress.add);
    final r = seen!;
    expect(r.method, 'POST');
    expect(r.url.toString(), 'https://viewrec.com/api/review/submit-video');
    expect(r.headers['content-type'], startsWith('multipart/form-data'));
    final body = utf8.decode(r.bodyBytes, allowMalformed: true);
    String field(String name) => RegExp('name="$name"\r\n\r\n([^\r]*)').firstMatch(body)!.group(1)!;
    expect(field('token'), 'T' * 43);
    expect(field('clientName'), 'John Example', reason: 'trimmed');
    expect(field('duration'), '108');
    expect(field('rating'), '4');
    expect(field('consentGiven'), 'true');
    expect(field('consentWebsite'), 'true');
    expect(field('consentSocial'), 'true');
    expect(field('consentMarketing'), 'false');
    expect(body, contains('name="video"; filename="testimonial.mp4"'));
    expect(body, contains('content-type: video/mp4'));
  });

  test('an iPhone .mov file is stopped with a clear message before it is sent', () async {
    var called = false;
    final api = WebsiteApi('https://viewrec.com', client: MockClient((r) async {
      called = true;
      return http.Response('{}', 200);
    }));
    await expectLater(api.submitVideo(_clip('clip.mov'), token: 'T' * 43, clientName: 'A B', duration: '0:10', rating: 5, uses: {'website'}), throwsA(predicate((e) => e.toString().contains('not supported yet'))));
    expect(called, isFalse);
  });

  test('a written review is sent as JSON with the four consent values', () async {
    http.Request? seen;
    final api = WebsiteApi('https://viewrec.com', client: MockClient((r) async {
      seen = r;
      return http.Response('{"ok":true,"id":"x"}', 200);
    }));
    await api.submitWritten(token: 'T' * 43, clientName: 'Jane Doe', rating: 5, text: 'Great service from start to finish.', uses: {'marketing'});
    expect(seen!.url.path, '/api/review/submit');
    final j = jsonDecode(seen!.body) as Map<String, dynamic>;
    expect(j['writtenContent'], 'Great service from start to finish.');
    expect(j['rating'], 5);
    expect(j['consentGiven'], true);
    expect(j['consentWebsite'], false);
    expect(j['consentMarketing'], true);
    expect(j['clientCompany'], isNull);
  });

  test("the website's own error sentence is shown, with plain wording when there is none", () async {
    final api = WebsiteApi('https://viewrec.com', client: MockClient((r) async => http.Response('{"error":"This review link has expired."}', 410)));
    await expectLater(api.submitWritten(token: 'T' * 43, clientName: 'Jane Doe', rating: 5, text: 'Great service from start to finish.', uses: {'website'}), throwsA(predicate((e) => e.toString().contains('This review link has expired.'))));
    expect(WebsiteApi.message(409, ''), contains('already been sent'));
    expect(WebsiteApi.message(415, 'nope'), contains('not supported'));
    expect(WebsiteApi.message(500, '<html>'), contains('Upload failed (500)'));
    final down = WebsiteApi('https://viewrec.com', client: MockClient((r) async => throw Exception('offline')));
    await expectLater(down.submitWritten(token: 'T' * 43, clientName: 'Jane Doe', rating: 5, text: 'Great service from start to finish.', uses: {'website'}), throwsA(predicate((e) => e.toString().contains('Could not reach the server'))));
  });

  testWidgets('The customer must give a name and allow at least one use before continuing', (t) async {
    t.view.physicalSize = const Size(780, 2000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    C.special = false;
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const RecordScreen()));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Where can they use your video?'), findsOneWidget);
    await t.tap(find.text('I agree, continue'), warnIfMissed: false);
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('I agree, continue'), findsOneWidget, reason: 'still here: nothing filled in');
    await t.enterText(find.byType(TextField).first, 'Jane Doe');
    await t.tap(find.byKey(const ValueKey('use_website')));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.text('I agree, continue'));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('I agree, continue'), findsNothing, reason: 'moved on to the rating');
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });
}
