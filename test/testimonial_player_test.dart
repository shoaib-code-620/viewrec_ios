import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/data.dart';
import 'package:viewrec/screens/testimonial_player.dart';
import 'package:viewrec/theme.dart';

void main() {
  test('the video address is read from the website data, whole or starting with a slash', () {
    final v = Video.fromJson({'id': '1', 'name': 'A', 'url': '/files/a.mp4', 'mimeType': 'video/mp4', 'thumbnailUrl': 'https://viewrec.com/t.jpg'});
    expect(v.url, '/files/a.mp4');
    expect(v.mimeType, 'video/mp4');
    expect(testimonialMediaUrl(v.url, base: 'https://viewrec.com/'), 'https://viewrec.com/files/a.mp4');
    expect(testimonialMediaUrl('https://cdn.example.com/a.mp4', base: 'https://viewrec.com'), 'https://cdn.example.com/a.mp4');
    expect(testimonialMediaUrl('', base: 'https://viewrec.com'), isNull);
    expect(Video.fromJson({'id': '2', 'name': 'B'}).url, '');
  });

  test('the sign-in is never sent to a host that is not ours', () {
    expect(testimonialMediaHeaders('https://evil.example.com/a.mp4'), isEmpty);
  });

  testWidgets('a recording shows a play button, and a failed start says so plainly instead of doing nothing', (t) async {
    C.dark = false;
    final v = Video(id: 'v', name: 'A', job: '', duration: '1:02', quote: 'q', status: 'approved', views: 0, hue: Colors.indigo, platforms: [], url: 'https://viewrec.com/files/a.mp4', mimeType: 'video/mp4');
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: Scaffold(body: TestimonialPlayer(video: v))));
    expect(find.byKey(const ValueKey('testimonial_play')), findsOneWidget);
    expect(find.text('1:02'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('testimonial_play')));
    await t.pump();
    await t.pump(const Duration(seconds: 31));
    // There is no video system in a test, so this is the failure path: a clear sentence and a retry button.
    expect(find.byKey(const ValueKey('testimonial_error')), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
  });
}
