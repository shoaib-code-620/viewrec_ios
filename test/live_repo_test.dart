import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/data.dart';
import 'package:viewrec/media_data.dart';
import 'package:viewrec/models.dart';
import 'package:viewrec/repo.dart';

/// Stands in for the live website API, and records which calls reached it.
class _FakeApi extends ApiRepo {
  final calls = <String>[];
  _FakeApi() : super('http://live.invalid', legacyAutomations: true);
  @override
  Future<List<Customer>> customers() async {
    calls.add('customers');
    return [];
  }

  @override
  Future<OverviewStats> overview() async {
    calls.add('overview');
    return MockRepo().overview();
  }

  @override
  Future<AutomationSettings> automations() async {
    calls.add('automations');
    return AutomationSettings();
  }

  @override
  Future<PostsData> posts() async {
    calls.add('posts');
    return const PostsData(posts: [], usedThisMonth: 1, monthlyLimit: 22);
  }
}

void main() {
  companionTests();
  test('what the live API has comes from the API', () async {
    final api = _FakeApi();
    final repo = LiveRepo(api);
    await repo.customers();
    await repo.overview();
    await repo.posts();
    expect(api.calls, ['customers', 'overview', 'posts']);
  });

  test('what the live API does not have yet stays on the sample data, and never touches the network', () async {
    final api = _FakeApi();
    final repo = LiveRepo(api);
    expect(await repo.stories(), isNotEmpty, reason: 'Stories are sample data');
    expect(await repo.reels(), isNotEmpty, reason: 'the Media feed is sample data');
    expect((await repo.mediaInsights(30)).days, 30);
    expect(await repo.automationLog(), isNotEmpty);
    await repo.uploadLogo('/tmp/logo.png');
    expect(api.calls, isEmpty, reason: 'none of those called the API');
  });

  test('the live API only knows the older automation settings, so the newer options are hidden', () async {
    final repo = LiveRepo(_FakeApi());
    final s = await repo.automations();
    expect(s.supportsExtras, false);
    expect(AutomationSettings().supportsExtras, true, reason: 'our own server and the sample data keep them');
  });
}

/// Stands in for our own companion server.
class _FakeCompanion extends ApiRepo {
  final calls = <String>[];
  _FakeCompanion() : super('http://companion.invalid', authBase: 'http://live.invalid');
  @override
  Future<List<StoryGroup>> stories() async {
    calls.add('stories');
    return [];
  }

  @override
  Future<List<Reel>> reels() async {
    calls.add('reels');
    return [];
  }

  @override
  Future<MediaInsights> mediaInsights(int days) async {
    calls.add('mediaInsights');
    return MockRepo().mediaInsights(days);
  }
}

void companionTests() {
  test('with a companion server, the mobile-only features come from it and the website keeps the rest', () async {
    final api = _FakeApi();
    final companion = _FakeCompanion();
    final repo = LiveRepo(api, companion: companion);
    await repo.stories();
    await repo.reels();
    await repo.mediaInsights(7);
    await repo.customers();
    expect(companion.calls, ['stories', 'reels', 'mediaInsights']);
    expect(api.calls, ['customers'], reason: 'customers still come from the website, never from the companion');
  });

  test('the companion never gets the website-owned things (customers, automations)', () async {
    final companion = _FakeCompanion();
    final repo = LiveRepo(_FakeApi(), companion: companion);
    await repo.customers();
    await repo.automations();
    expect(companion.calls, isEmpty);
  });
}
