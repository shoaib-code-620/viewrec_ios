import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/data.dart';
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
