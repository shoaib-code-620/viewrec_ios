import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'repo.dart';

/// What the website says this app may show, read from the public `GET /api/v1/meta` (`features`).
/// In the store build ([launchMode]) a feature that is not switched on stays hidden, and it appears by itself the moment the website turns it on,
/// with no new app release. Outside the store build nothing is hidden, so development and the tests see every screen.
class AppFeatures {
  /// The Media tab (feed, stories, reels). Off until the website's `/meta` says `features.media` is true.
  static final ValueNotifier<bool> media = ValueNotifier(false);

  /// Reads `/meta` once. A failure leaves everything as it was (hidden in the store build).
  static Future<void> load() async {
    if (usingMock || apiBaseUrl.isEmpty) return;
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/v1/meta')).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return;
      final j = jsonDecode(r.body);
      final f = j is Map ? j['features'] : null;
      media.value = f is Map && f['media'] == true;
    } catch (_) {}
  }
}

/// Whether the Media tab, its Home card and its search results are shown.
/// For now the Media tab is always shown (the owner wants it in the app while its backend is built). When it should follow the website's switch
/// instead, change this to `!launchMode || AppFeatures.media.value`.
bool get mediaVisible => true;
