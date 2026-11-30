import 'dart:convert';
import 'package:camera/camera.dart' show XFile;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// The website's own customer endpoints, used exactly as they are today (nothing on the website had to change):
/// `POST /api/review/submit-video` for a recording and `POST /api/review/submit` for a written review.
/// The customer's invitation token is the only credential. See the website's API handoff, section 4.1.
class WebsiteApi {
  final String base;
  final http.Client _client;
  WebsiteApi(this.base, {http.Client? client}) : _client = client ?? http.Client();

  static const _timeout = Duration(minutes: 5);

  Uri _u(String path) => Uri.parse('$base$path');

  /// "1:48" becomes 108 seconds. The website wants whole seconds.
  static int seconds(String duration) {
    final parts = duration.split(':').map((p) => int.tryParse(p) ?? 0).toList();
    if (parts.isEmpty) return 0;
    return parts.fold(0, (a, p) => a * 60 + p);
  }

  /// Which of the three places the customer allowed. At least one is required by the website.
  static Map<String, String> consentFields(Set<String> uses) => {
        'consentGiven': 'true',
        'consentWebsite': '${uses.contains('website')}',
        'consentSocial': '${uses.contains('social')}',
        'consentMarketing': '${uses.contains('marketing')}',
      };

  static String _ext(XFile f) {
    final name = f.name.isNotEmpty ? f.name : f.path;
    final dot = name.lastIndexOf('.');
    return dot < 0 ? 'mp4' : name.substring(dot + 1).toLowerCase();
  }

  /// Sends a recording. The website only accepts MP4, WebM or MKV: an iPhone `.mov` is refused with 415, so it is stopped here with a clear message.
  Future<void> submitVideo(
    XFile file, {
    required String token,
    required String clientName,
    required String duration,
    required int rating,
    required Set<String> uses,
    void Function(double)? onProgress,
  }) async {
    final ext = _ext(file);
    if (ext == 'mov') throw Exception('This video format is not supported yet. Please record it again.');
    final subtype = ext == 'webm' ? 'webm' : (ext == 'mkv' ? 'x-matroska' : 'mp4');
    final total = await file.length();
    var sent = 0;
    final stream = file.openRead().map((chunk) {
      sent += chunk.length;
      onProgress?.call(total == 0 ? 0 : sent / total);
      return chunk;
    });
    final req = http.MultipartRequest('POST', _u('/api/review/submit-video'))
      ..fields.addAll({
        'token': token,
        'clientName': clientName.trim(),
        ...consentFields(uses),
        'rating': '${rating.clamp(1, 5)}',
        'duration': '${seconds(duration)}',
      })
      ..files.add(http.MultipartFile('video', stream, total, filename: 'testimonial.$ext', contentType: MediaType('video', subtype)));
    await _finish(() async => http.Response.fromStream(await _client.send(req)));
  }

  /// Sends a written review.
  Future<void> submitWritten({
    required String token,
    required String clientName,
    required int rating,
    required String text,
    required Set<String> uses,
  }) async {
    final body = {
      'token': token,
      'clientName': clientName.trim(),
      'clientCompany': null,
      'rating': rating.clamp(1, 5),
      'writtenContent': text,
      'consentGiven': true,
      'consentWebsite': uses.contains('website'),
      'consentSocial': uses.contains('social'),
      'consentMarketing': uses.contains('marketing'),
    };
    await _finish(() => _client.post(_u('/api/review/submit'), headers: {'Content-Type': 'application/json'}, body: jsonEncode(body)));
  }

  Future<void> _finish(Future<http.Response> Function() send) async {
    final http.Response r;
    try {
      r = await send().timeout(_timeout);
    } catch (_) {
      throw Exception('Could not reach the server. Check your connection and try again.');
    }
    if (r.statusCode >= 400) throw Exception(_message(r));
  }

  /// The website answers `{"error":"A sentence to show"}`. A few statuses get their own wording when there is no usable message.
  @visibleForTesting
  static String message(int status, String body) {
    try {
      final e = jsonDecode(body);
      if (e is Map && e['error'] is String && (e['error'] as String).isNotEmpty) return e['error'] as String;
    } catch (_) {}
    return switch (status) {
      404 => 'This review link is not valid.',
      409 => 'A testimonial has already been sent with this link.',
      410 => 'This review link has expired.',
      413 => 'That recording is too large. Keep it under 100 MB.',
      415 => 'That file type is not supported.',
      429 => 'Too many tries. Please wait a moment and try again.',
      _ => 'Upload failed ($status). Please try again.',
    };
  }

  String _message(http.Response r) => message(r.statusCode, r.body);
}
