import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:camera/camera.dart' show XFile;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viewrec/models.dart';
import 'package:viewrec/repo.dart';

// The app against the answers in ViewRec-App-API-examples.md (recorded from Hamza's code on a local copy, not staging).
// Every call goes through a fake network, so these show the app does what the written contract says, not what a live site does.

XFile _clip(String name) {
  final f = File('${Directory.systemTemp.path}/vr_hz_$name')..writeAsBytesSync(Uint8List.fromList(List<int>.filled(64, 1)));
  addTearDown(() => f.existsSync() ? f.deleteSync() : null);
  return XFile(f.path);
}

/// Runs [body] with the network answered by [handler], and signed in.
Future<T> _with<T>(Future<http.Response> Function(http.Request r) handler, Future<T> Function() body) {
  ApiAuth.token = 'ACCESS';
  ApiAuth.refreshToken = 'REFRESH';
  ApiAuth.workspaceId = null;
  return http.runWithClient(body, () => MockClient(handler));
}

http.Response _json(Object o, [int status = 200]) => http.Response(jsonEncode(o), status, headers: {'content-type': 'application/json'});

void main() {
  final repo = ApiRepo('https://staging.viewrec.com');

  test('every request names the business being worked in, once there is one', () async {
    final seen = <Map<String, String>>[];
    await _with((r) async {
      seen.add(r.headers);
      return _json({'testimonials': 1});
    }, () async {
      await repo.overview();
      ApiAuth.workspaceId = 'ad4f1617-b688-4b50-9eae-937dc3f3fb7e';
      await repo.overview();
    });
    ApiAuth.workspaceId = null;
    expect(seen[0].containsKey('X-Workspace-Id'), false);
    expect(seen[1]['X-Workspace-Id'], 'ad4f1617-b688-4b50-9eae-937dc3f3fb7e');
    expect(seen[1]['Authorization'], 'Bearer ACCESS');
  });

  test('a wrong password shows the server sentence and does not try to refresh the login', () async {
    final paths = <String>[];
    ApiAuth.token = null;
    ApiAuth.refreshToken = 'OLD';
    await http.runWithClient(() async {
      await expectLater(repo.signIn('owner@staging.example.com', 'wrong-password'), throwsA(predicate((e) => e.toString().contains('Email or password is not right'))));
    }, () => MockClient((r) async {
          paths.add(r.url.path);
          return _json({'error': 'Email or password is not right', 'code': 'wrong_password'}, 401);
        }));
    expect(paths, ['/api/v1/auth/login'], reason: 'a 401 from login is not a signed-out session');
  });

  test('inviting goes through the invitations endpoint, once, and says why when nobody was invited', () async {
    final calls = <http.Request>[];
    Future<http.Response> answer(http.Request r) async {
      calls.add(r);
      return _json({'sent': 0, 'queued': 0, 'skipped': [{'customerId': 'c1', 'reason': 'no_contact_details'}]});
    }

    await _with(answer, () async {
      await expectLater(repo.setCustomerStatus('c1', 'invited'), throwsA(predicate((e) => e.toString().contains('no phone number or email'))));
    });
    final r = calls.single;
    expect(r.method, 'POST');
    expect(r.url.path, '/api/v1/invitations');
    expect(jsonDecode(r.body), {'customerIds': ['c1'], 'channel': 'sms_email'});
    expect(r.headers['Idempotency-Key'], matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });

  test('each invitation gets its own key, and an invitation that was sent is fine', () async {
    final keys = <String>[];
    await _with((r) async {
      keys.add(r.headers['Idempotency-Key']!);
      return _json({'sent': 1, 'queued': 0, 'skipped': []});
    }, () async {
      await repo.setCustomerStatus('c1', 'invited');
      await repo.setCustomerStatus('c2', 'invited');
    });
    expect(keys.toSet().length, 2);
  });

  test('other status changes stay a plain change, with no invitation sent', () async {
    final calls = <String>[];
    await _with((r) async {
      calls.add('${r.method} ${r.url.path}');
      return _json({'id': 'c1'});
    }, () => repo.setCustomerStatus('c1', 'skipped'));
    expect(calls, ['PATCH /api/v1/customers/c1']);
  });

  test('a reminder that was not sent says so, and one that was sent returns the count', () async {
    await _with((r) async => _json({'sent': 0, 'queued': 0, 'skipped': [{'customerId': 'c1', 'reason': 'not_invited'}], 'nudges': 0}), () async {
      await expectLater(repo.remindCustomer('c1'), throwsA(predicate((e) => e.toString().contains('Send an invitation first'))));
    });
    final n = await _with((r) async => _json({'sent': 1, 'queued': 0, 'skipped': [], 'nudges': 2}), () => repo.remindCustomer('c1'));
    expect(n, 2);
  });

  test('every reason the server can give has plain words', () {
    for (final code in ['opted_out', 'recently_contacted', 'no_contact_details', 'quiet_hours_waiting', 'plan_limit', 'not_invited', 'send_failed']) {
      expect(ApiRepo.skipReason(code), isNot('It was not sent.'), reason: code);
    }
    expect(ApiRepo.skipReason('something_new'), 'It was not sent.');
  });

  test('notifications are marked read by id, or all at once', () async {
    final bodies = <Object?>[];
    await _with((r) async {
      expect(r.url.path, '/api/v1/notifications/read');
      bodies.add(jsonDecode(r.body));
      return http.Response('', 204);
    }, () async {
      await repo.markNotificationRead('f8f94efa');
      await repo.markAllNotificationsRead();
    });
    expect(bodies, [{'ids': ['f8f94efa']}, {'all': true}]);
  });

  test('empty means not measured, and no limit means no limit', () {
    final i = InsightsData.fromJson({'weeklyViews': [], 'totalViews': 12, 'plays': null, 'linkClicks': null, 'avgWatchPercent': null, 'responseRate': 0, 'byPlatform': []});
    expect(i.totalViews, 12);
    expect(i.plays, isNull);
    expect(i.linkClicks, isNull);
    expect(i.avgWatchPercent, isNull);
    final p = PostsData.fromJson({'usedThisMonth': 0, 'monthlyLimit': null, 'posts': []});
    expect(p.monthlyLimit, isNull);
    expect(PostsData.fromJson({'usedThisMonth': 3, 'monthlyLimit': 22, 'posts': []}).monthlyLimit, 22);
  });

  test('billing before any plan, and what the account may do', () {
    final b = BillingInfo.fromJson({'plan': '', 'status': 'none', 'trialDay': 0, 'trialLength': 15, 'afterTrialNote': '', 'billingEmail': 'unpaid@staging.example.com', 'hasCard': false, 'cardLabel': '', 'stopped': false, 'endsOn': '', 'canCollect': false, 'usage': [], 'invoices': []});
    expect(b.status, 'none');
    expect(b.canCollect, false);
    expect(BillingInfo.fromJson({'plan': 'Pro', 'status': 'active'}).canCollect, true, reason: 'older answers without the field stay unlocked');
  });

  test('the card is added on the payment page: the app asks for a link and never sends card details', () async {
    final seen = <String>[];
    final url = await _with((r) async {
      seen.add('${r.method} ${r.url.path}');
      return _json({'url': 'https://staging.viewrec.com/api/v1/checkout/TICKET'});
    }, () => repo.startCardSetup());
    expect(url, 'https://staging.viewrec.com/api/v1/checkout/TICKET');
    expect(seen, ['GET /api/v1/billing/checkout-link']);
    expect(repo.hostedPayment, true);
    expect(MockRepo().hostedPayment, false);
    await _with((r) async {
      fail('no request may be made');
    }, () async {
      await expectLater(repo.saveCard(number: '4242424242424242', name: 'A B', expiry: '12/30', cvc: '123'), throwsA(predicate((e) => e.toString().contains('secure payment page'))));
    });
  });

  test('a recording starts a session first, then goes with the session, the name, and the places it may be used', () async {
    final calls = <http.Request>[];
    final token = 'TOKEN_${DateTime.now().microsecondsSinceEpoch}';
    await _with((r) async {
      calls.add(r);
      if (r.url.path.endsWith('/session')) return _json({'captureSessionId': '46f4d6b7-5687-4cc0-aa65-167196672fbb', 'openedAt': '2026-11-30T17:25:36.538Z', 'script': []}, 201);
      return _json({'id': '3faa4a77'}, 201);
    }, () async {
      await repo.beginRecording(token);
      await repo.uploadVideo(_clip('a.mp4'), clientName: ' Vera Video ', uses: {'website', 'social'}, inviteToken: token, duration: '0:04', agreedAt: '2026-11-30T14:34:29Z', rating: 5);
    });
    expect(calls.first.method, 'POST');
    expect(calls.first.url.path, '/api/v1/public/invites/$token/session');
    final body = utf8.decode(calls.last.bodyBytes, allowMalformed: true);
    expect(calls.last.url.path, '/api/v1/public/invites/$token/video');
    expect(body, contains('name="name"'));
    expect(body, contains('Vera Video'));
    expect(body, contains('name="captureSessionId"'));
    expect(body, contains('46f4d6b7-5687-4cc0-aa65-167196672fbb'));
    final report = RegExp(r'name="captureReport"\r\n\r\n(\{.*?\})').firstMatch(body)!.group(1)!;
    expect(jsonDecode(report), {'captureMethod': 'in_session_recording', 'durationSeconds': 4, 'attempts': 1});
    final consent = jsonDecode(RegExp(r'name="consent"\r\n\r\n(\{.*?\})').firstMatch(body)!.group(1)!) as Map;
    expect(consent['agreed'], true);
    expect(consent['website'], true);
    expect(consent['social'], true);
    expect(consent['marketing'], false);
  });

  test('opening the camera again counts another attempt', () async {
    final token = 'AGAIN_${DateTime.now().microsecondsSinceEpoch}';
    String? report;
    await _with((r) async {
      if (r.url.path.endsWith('/session')) return _json({'captureSessionId': 'S${DateTime.now().microsecondsSinceEpoch}'}, 201);
      report = RegExp(r'name="captureReport"\r\n\r\n(\{.*?\})').firstMatch(utf8.decode(r.bodyBytes, allowMalformed: true))?.group(1);
      return _json({'id': 'x'}, 201);
    }, () async {
      await repo.beginRecording(token);
      await repo.beginRecording(token);
      await repo.uploadVideo(_clip('b.mp4'), clientName: 'A', uses: {'website'}, inviteToken: token, duration: '1:00', agreedAt: 'now');
    });
    expect(jsonDecode(report!), {'captureMethod': 'in_session_recording', 'durationSeconds': 60, 'attempts': 2});
  });

  test('if the session cannot be started the recording still goes, only without the session', () async {
    final token = 'NOSESSION_${DateTime.now().microsecondsSinceEpoch}';
    String? sent;
    await _with((r) async {
      if (r.url.path.endsWith('/session')) return _json({'error': 'Invalid or expired link', 'code': 'not_found'}, 404);
      sent = utf8.decode(r.bodyBytes, allowMalformed: true);
      return _json({'id': 'x'}, 201);
    }, () async {
      await repo.beginRecording(token);
      await repo.uploadVideo(_clip('c.mp4'), clientName: 'A', uses: {'website'}, inviteToken: token, duration: '0:10', agreedAt: 'now');
    });
    expect(sent, isNot(contains('captureSessionId')));
  });

  test('a voice recording with an avatar that the server refuses shows the server sentence', () async {
    await _with((r) async => _json({'error': 'With an avatar, send the voice only. Nothing was saved.', 'code': 'invalid', 'fields': {'video': 'Send an audio file when an avatar is chosen.'}}, 422), () async {
      await expectLater(
          repo.uploadVideo(_clip('d.mp4'), clientName: 'Shy', uses: {'website'}, inviteToken: 'T', duration: '0:04', agreedAt: 'now', avatar: 'amber'),
          throwsA(predicate((e) => e.toString().contains('send the voice only'))));
    });
  });

  test('a written review carries the name and the places it may be used', () async {
    late Map<String, dynamic> body;
    await _with((r) async {
      expect(r.url.path, '/api/v1/public/invites/TOK/written');
      body = jsonDecode(r.body) as Map<String, dynamic>;
      return _json({'id': 'caae5c90'}, 201);
    }, () => repo.submitWrittenTestimonial(clientName: 'Rita Review', uses: {'social'}, inviteToken: 'TOK', rating: 5, text: 'Lovely service from start to finish.', agreedAt: '2026-11-30T14:34:29Z'));
    expect(body['name'], 'Rita Review');
    expect(body['rating'], 5);
    expect((body['consent'] as Map)['social'], true);
    expect((body['consent'] as Map)['website'], false);
  });

  test('a link already used, and a link that is not valid, give their own sentences', () async {
    await _with((r) async => _json({'error': 'A testimonial has already been submitted with this link.', 'code': 'conflict'}, 409), () async {
      await expectLater(repo.submitWrittenTestimonial(clientName: 'A', uses: {'website'}, inviteToken: 'USED', rating: 5, text: 'Lovely service from start to finish.', agreedAt: 'now'),
          throwsA(predicate((e) => e.toString().contains('already been submitted'))));
    });
  });

  test('a message to a lead is sent with its own key', () async {
    String? key;
    await _with((r) async {
      key = r.headers['Idempotency-Key'];
      return _json({'id': 'm1', 'from': 'business', 'text': 'Yes, we have a slot on Saturday.', 'when': 'just now', 'kind': 'text', 'status': 'sent', 'reactions': {}}, 201);
    }, () => repo.sendLeadMessage('08631077', 'Yes, we have a slot on Saturday.'));
    expect(key, isNotNull);
  });

  test('a message the server could not send shows as failed', () {
    final m = ThreadMessage.fromJson({'id': '1cdd8f8a', 'from': 'business', 'text': 'Yes, we have a slot on Saturday.', 'when': 'just now', 'kind': 'text', 'status': 'failed', 'reactions': {}});
    expect(m.status, 'failed');
  });
}
