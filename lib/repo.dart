import 'dart:async';
import 'dart:convert';
import 'dart:math' show Random;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'data.dart';
import 'media_data.dart';
import 'package:flutter/painting.dart' show Color;
import 'models.dart';
import 'website_api.dart';

/// Everything the UI needs from a server. Screens only ever talk to [repo].
/// - No API_URL given  -> [MockRepo]: in-memory demo data, works offline.
/// - `--dart-define=API_URL=https://...` -> [ApiRepo]: the real backend.
abstract class Repo {
  Future<OverviewStats> overview();

  /// Signs in with email and password. Throws with a message the person can read (for example "Email or password is not right").
  Future<void> signIn(String email, String password);
  /// True when cards are added on a hosted payment page in the browser (the real server), not in a form in the app.
  bool get hostedPayment;
  /// Tells the server a customer is about to record, so the recording can be marked as made in one session. Best effort: it never blocks recording.
  Future<void> beginRecording(String inviteToken);
  Future<void> signOut();

  /// Signs in again from a saved renewable token (fingerprint sign-in). False when the server no longer accepts it.
  Future<bool> resumeSession(String refreshToken);

  Future<List<Customer>> customers();
  Future<Customer> addCustomer({required String name, required String job, String? contact});
  Future<void> setCustomerStatus(String id, String status);
  /// Send the next reminder for an invitation. Returns how many reminders have gone out now.
  Future<int> remindCustomer(String id);
  Future<void> updateCustomer(String id, {String? name, String? job, String? contact});
  Future<void> deleteCustomer(String id);

  Future<List<Video>> videos();
  Future<void> updateVideo(String id, {String? status, List<String>? platforms, String? transcript});

  Future<List<Lead>> leads();
  Future<void> setLeadStatus(String id, String status);

  Future<PostsData> posts();

  Future<InsightsData> insights();
  /// Media page results for the last [days] days (7, 30 or 90).
  Future<MediaInsights> mediaInsights(int days);

  // ---- Media: stories, reels, follow, like, save, comments
  Future<List<StoryGroup>> stories();
  Future<void> markStorySeen(String groupId);
  Future<List<Reel>> reels();
  Future<void> setFollow(String businessId, bool follow);
  /// A business's public page: details, counts and its posts.
  Future<PublicProfile> publicProfile(String businessId);
  Future<List<BusinessRef>> followersOf(String businessId);
  Future<List<BusinessRef>> followingOf(String businessId);
  /// Report a post, comment, profile or message. [targetType] is post, comment, profile or message.
  Future<void> report({required String targetType, required String targetId, required String reason, String note = ''});
  Future<void> setBlock(String businessId, bool block);
  Future<List<BusinessRef>> blockedAccounts();
  Future<void> setLike(String reelId, bool like);
  Future<void> setSave(String reelId, bool save);
  Future<List<Comment>> comments(String reelId);
  Future<Comment> addComment(String reelId, String text);
  /// Publish your own content from the Create menu. [kind] is 'post', 'reel' or 'story'.
  Future<void> createContent({required String kind, required XFile file, required bool isVideo, String caption = '', String duration = '0:00', EditSpec? edits, void Function(double)? onProgress});

  Future<List<ThreadMessage>> leadMessages(String leadId);
  Future<ThreadMessage> sendLeadMessage(String leadId, String text);
  /// Send a photo, file or voice note in a conversation. [kind] is 'image', 'file' or 'voice'.
  Future<ThreadMessage> sendLeadAttachment(String leadId, {required String kind, required String path, required String name, int size = 0, int durationMs = 0, void Function(double)? onProgress});
  /// Change the text of a message you sent. The other person sees it marked as edited.
  Future<ThreadMessage> editLeadMessage(String leadId, String messageId, String text);
  /// React to a message with an emoji, or pass null to take your reaction back.
  Future<void> reactLeadMessage(String leadId, String messageId, String? emoji);
  /// Remove a message you sent, for everyone in the conversation.
  Future<void> deleteLeadMessage(String leadId, String messageId);
  /// Note in the conversation that you called this person.
  Future<ThreadMessage> logLeadCall(String leadId);

  /// platformId -> account display name (only connected ones are present).
  Future<Map<String, String>> accounts();
  Future<void> connectAccount(String platformId);
  Future<void> disconnectAccount(String platformId);

  Future<List<AppNotification>> notifications();
  Future<void> markNotificationRead(String id);
  Future<void> markAllNotificationsRead();
  Future<BillingInfo> billing();
  /// Move to another plan. The server decides when the price changes.
  Future<void> changePlan(String planId);
  /// Stop the subscription. Nothing more is charged and the paid period keeps running.
  Future<void> stopSubscription();
  Future<void> resumeSubscription();
  /// Starts adding a card. The card number is typed on the payment provider's own page, never in this app.
  /// Returns the address of that page, or null when the card was added without one (sample data).
  Future<String?> startCardSetup();
  Future<void> removeCard();
  /// Saves a card typed in the short form. The server passes it straight to the payment provider and keeps only the last four digits.
  Future<void> saveCard({required String number, required String name, required String expiry, required String cvc});

  Future<AutomationSettings> automations();
  Future<void> saveAutomations(AutomationSettings s);
  /// What the automations did lately, newest first.
  Future<List<AutomationLogEntry>> automationLog();

  /// Saves the business logo. The server ticks "Add your logo" on the Get started checklist.
  Future<void> uploadLogo(String path);

  Future<BusinessProfile> profile();
  Future<void> saveProfile(BusinessProfile p);

  /// Customer side: upload a recorded testimonial. [onProgress] gets 0..1.
  Future<void> uploadVideo(XFile file, {String clientName = '', Set<String> uses = const {}, required String inviteToken, required String duration, required String agreedAt, int rating = 5, String? avatar, void Function(double)? onProgress});

  /// Customer side: submit a written testimonial instead of a video.
  Future<void> submitWrittenTestimonial({String clientName = '', Set<String> uses = const {}, required String inviteToken, required int rating, required String text, required String agreedAt});
}

/// Demo invite token used until deep links carry the real one.
const demoInviteToken = String.fromEnvironment('INVITE_TOKEN', defaultValue: 'tok_sarah');

const _apiUrl = String.fromEnvironment('API_URL');
bool get usingMock => _apiUrl.isEmpty;
/// The address of the real API, or empty when the app runs on sample data.
String get apiBaseUrl => _apiUrl;

const _mobileApiUrl = String.fromEnvironment('MOBILE_API_URL');

/// LAUNCH_MODE=true is for the store build. On a live account it hides every screen that still runs on sample data (the Media tab, templates,
/// verification, embeds, team and the like) so a customer or a store reviewer never sees invented content. Each one comes back, one by one, as the
/// website API gets its endpoint. Without the flag, the app shows everything, as it does in development and in tests.
const _launchFlag = bool.fromEnvironment('LAUNCH_MODE');
bool get launchMode => !usingMock && _launchFlag;

/// Whether prices, plan changes and the payment page are hidden in the store build. The owner decided the app takes payment (on the provider's page, in the browser), so this is off.
/// Switch it on if Google Play asks for its own billing instead.
const _hidePaymentsInStore = false;
bool get hidePayments => launchMode && _hidePaymentsInStore;

/// COMPANION_URL: our own server for the mobile-only features the live website does not have yet (the Media tab, review templates, verification,
/// review links and requests, referrals, video settings and embeds). Everything the website has still comes from API_URL. The same sign-in token
/// is sent to both, and the companion server checks it with the website, so there is no second login.
const _companionUrl = String.fromEnvironment('COMPANION_URL');
bool get usingCompanion => !usingMock && _companionUrl.isNotEmpty;
String get companionBaseUrl => _companionUrl;

/// API_URL: everything comes from the real backend.
/// MOBILE_API_URL only: the mobile-only parts (sign-in, Media, Media insights) come from the mobile API and the rest stays sample data
/// until the website backend is connected.
/// Neither: everything is sample data and works offline.
/// WEBSITE_URL: the website's own customer endpoints (the recording and the written review), used exactly as they are today.
const _websiteUrl = String.fromEnvironment('WEBSITE_URL');

/// ALL_FROM_API: every feature is read from the API. Without it, features the live website API does not have yet (the Media tab, the logo upload,
/// the newer automation options) run on the app's sample data, exactly as before, while the rest uses the live API.
const _allFromApi = bool.fromEnvironment('ALL_FROM_API');

/// True when the app is connected to the live website API but some features still run on sample data (the default for a live build).
/// Those screens show a small "Sample data" note so nobody mistakes them for live information.
bool get showSampleNotices => !usingMock && !_allFromApi;

/// The More sections that run on real data because the companion server has them.
const companionSections = {14, 18, 19, 20, 21, 22, 23};

final Repo repo = !usingMock
    ? (_allFromApi ? ApiRepo(_apiUrl) : LiveRepo(ApiRepo(_apiUrl, legacyAutomations: true), companion: _companionUrl.isEmpty ? null : ApiRepo(_companionUrl, authBase: _apiUrl)))
    : (_mobileApiUrl.isEmpty && _websiteUrl.isEmpty
        ? MockRepo()
        : HybridRepo(_mobileApiUrl.isEmpty ? MockRepo() : ApiRepo(_mobileApiUrl), website: _websiteUrl.isEmpty ? null : WebsiteApi(_websiteUrl)));

/// True when customer recordings go to the website's own endpoints.
bool get usingWebsite => _websiteUrl.isNotEmpty;

/// True when the app talks to a server for at least the mobile-only parts.
/// While the real servers are not live, the sign-in screen lets anyone in. Turn it off with --dart-define=DUMMY_LOGIN=false.
bool dummyLogin = const bool.fromEnvironment('DUMMY_LOGIN', defaultValue: true);

bool get usingServer => !usingMock || _mobileApiUrl.isNotEmpty;

// ===========================================================================
// Mock
// ===========================================================================

class MockRepo implements Repo {
  /// Simulated network delay, so loading states are visible and testable.
  static const _lag = Duration(milliseconds: 650);
  @override
  bool get hostedPayment => false;

  @override
  Future<void> beginRecording(String inviteToken) async {}

  @override
  Future<bool> resumeSession(String refreshToken) async => true;

  @override
  Future<void> signIn(String email, String password) async {
    await _wait(null);
    if (!email.contains('@') || password.isEmpty) throw Exception('Enter your email and password');
  }

  @override
  Future<void> signOut() => _wait(null);

  Future<T> _wait<T>(T v) async {
    await Future.delayed(_lag);
    return v;
  }

  final _customers = demoCustomers();
  final _videos = demoVideos();
  final _accounts = <String, String>{
    'google': 'Hartley Roofing · Manchester',
    'fb': 'Hartley Roofing Ltd',
    'ig': '@hartleyroofing',
    'yt': 'Hartley Roofing',
  };
  final _leads = [
    Lead(id: 'l1', phone: '+44 7700 800211', name: 'Rebecca Shaw', service: 'Roof inspection', message: 'Hi, I saw your video reviews. Can someone look at a leak above our bay window this week?', when: '12 min ago', source: 'Directory', status: 'new'),
    Lead(id: 'l6', phone: '+44 7700 801266', name: 'Marcus Reid', service: 'Boiler replacement', message: 'Could you send me information and a price for a full boiler replacement? Happy to be called.', when: '5 min ago', source: 'Request information', status: 'new'),
    Lead(id: 'l2', phone: '+44 7700 800422', name: 'Imran Qureshi', service: 'Gutter replacement', message: 'Looking for a quote for a 3-bed semi. Photos available.', when: '2 h ago', source: 'Review page', status: 'new'),
    Lead(id: 'l3', phone: '+44 7700 800633', name: 'Claire Dubois', service: 'Chimney repair', message: 'Recommended by a neighbour. Free on Thursday morning.', when: 'Yesterday', source: 'Website embed', status: 'contacted'),
    Lead(id: 'l4', phone: '+44 7700 800844', name: 'Pete Warren', service: 'Skylight install', message: 'Thanks, we went with another firm.', when: '3 days ago', source: 'Directory', status: 'lost'),
    Lead(id: 'l5', phone: '+44 7700 801055', name: 'Nadia Aziz', service: 'Full re-roof', message: 'Accepted your quote.', when: 'Last week', source: 'Review page', status: 'won'),
  ];
  var _automations = AutomationSettings();
  var _profile = BusinessProfile(
    owner: 'Jordan Hartley',
    name: 'Hartley Roofing',
    category: 'Home & Trades',
    phone: '+44 161 496 0123',
    email: 'demo@viewrec.com',
    website: 'https://hartleyroofing.example',
    area: 'Greater Manchester · 25 miles',
    about: 'Family-run roofers for over 20 years. Fixed prices, no surprises.',
  );

  @override
  Future<OverviewStats> overview() => _wait(OverviewStats(
        testimonials: _videos.length,
        videos: _videos.where((v) => !v.written).length,
        waiting: _videos.where((v) => v.status == 'pending').length,
        averageRating: _videos.isEmpty ? 0 : _videos.map((v) => v.rating).reduce((a, b) => a + b) / _videos.length,
        customers: _customers.where((c) => c.status == 'approved' || c.status == 'suggested').length,
        invitesSent: 31,
        reviewPages: 1,
        linkedAccounts: _accounts.length,
        embeds: 0,
        videoLink: 'https://viewrec.com/r/demo',
        approved: _videos.where((v) => v.status == 'approved' || v.status == 'published').length,
        published: _videos.where((v) => v.status == 'published' || v.platforms.isNotEmpty).length,
        hasLogo: _hasLogo,
        verified: false,
        hasGroup: true,
        remindersSet: true,
        hasCard: _card.isNotEmpty,
      ));

  @override
  Future<List<Customer>> customers() => _wait(List.of(_customers));

  @override
  Future<Customer> addCustomer({required String name, required String job, String? contact}) async {
    final c = Customer(id: DateTime.now().millisecondsSinceEpoch.toString(), name: name, job: job, date: 'just now', reason: 'Added by you', status: 'approved');
    _customers.insert(0, c);
    return _wait(c);
  }

  @override
  Future<void> setCustomerStatus(String id, String status) async {
    final c = _customers.firstWhere((c) => c.id == id);
    c.status = status;
    if (status == 'invited' && c.sentOn.isEmpty) c.sentOn = 'today';
    await _wait(null);
  }

  @override
  Future<int> remindCustomer(String id) async {
    final c = _customers.firstWhere((c) => c.id == id);
    c.nudges += 1;
    await _wait(null);
    return c.nudges;
  }

  @override
  Future<void> updateCustomer(String id, {String? name, String? job, String? contact}) async {
    final c = _customers.firstWhere((x) => x.id == id);
    if (name != null) c.name = name;
    if (job != null) c.job = job;
    if (contact != null) c.phone = contact;
    await _wait(null);
  }

  @override
  Future<void> deleteCustomer(String id) async {
    _customers.removeWhere((c) => c.id == id);
    await _wait(null);
  }

  @override
  Future<List<Video>> videos() => _wait(List.of(_videos));

  @override
  Future<void> updateVideo(String id, {String? status, List<String>? platforms, String? transcript}) async {
    final v = _videos.firstWhere((x) => x.id == id);
    if (status != null) v.status = status;
    if (platforms != null) v.platforms = platforms;
    if (transcript != null) v.transcript = transcript;
    await _wait(null);
  }

  @override
  Future<List<Lead>> leads() => _wait(List.of(_leads));

  @override
  Future<void> setLeadStatus(String id, String status) async {
    _leads.firstWhere((l) => l.id == id).status = status;
    await _wait(null);
  }

  @override
  Future<PostsData> posts() => _wait(const PostsData(usedThisMonth: 9, monthlyLimit: 22, posts: [
        Post(id: 'p1', title: 'Priya Nair - quote card', platform: 'Instagram', when: 'Today, 17:30', status: 'scheduled'),
        Post(id: 'p2', title: 'Aisha Rahman - video clip', platform: 'YouTube', when: 'Tomorrow, 10:00', status: 'scheduled'),
        Post(id: 'p3', title: 'Lena Fischer - story', platform: 'Facebook', when: 'Fri, 09:00', status: 'scheduled'),
        Post(id: 'p4', title: 'James Carter - quote card', platform: 'Google', when: '2 days ago', status: 'published', reactions: 14),
        Post(id: 'p5', title: 'Priya Nair - video', platform: 'Facebook', when: '4 days ago', status: 'published', reactions: 52),
        Post(id: 'p6', title: 'Omar Haddad - carousel', platform: 'Instagram', when: '5 days ago', status: 'failed'),
      ]));

  @override
  Future<MediaInsights> mediaInsights(int days) {
    final k = days / 7;
    int n(int v) => (v * k).round();
    return _wait(MediaInsights(
      days: days,
      reach: n(1840),
      reachDelta: days == 7 ? 14 : (days == 30 ? 9 : -3),
      impressions: n(3120),
      profileVisits: n(236),
      linkTaps: n(58),
      likes: n(412),
      comments: n(67),
      saves: n(93),
      shares: n(41),
      followers: 1284,
      followersGained: n(46),
      followersLost: n(9),
      daily: [for (var i = 0; i < (days > 30 ? 30 : days); i++) 160 + ((i * 37) % 140) + (i * 3)],
      pctFollowers: 38,
      topPosts: const [
        TopPost('Roof replaced in a day', 'reel', 2310, 188, 21, 210),
        TopPost('James Carter, 5 stars', 'post', 1450, 96, 12, 150),
        TopPost('Before and after: Maple St', 'reel', 1120, 84, 9, 28),
      ],
      topPlaces: const [PlatformViews('Reels', 1210), PlatformViews('Explore', 760), PlatformViews('Profile', 540), PlatformViews('Feed', 330)],
    ));
  }

  @override
  Future<InsightsData> insights() => _wait(const InsightsData(
        weeklyViews: [120, 180, 150, 260, 310, 280, 420, 512],
        totalViews: 2232,
        plays: 1604,
        linkClicks: 389,
        avgWatchPercent: 72,
        responseRate: 0.28,
        byPlatform: [PlatformViews('Google', 940), PlatformViews('Facebook', 610), PlatformViews('Website', 420), PlatformViews('Instagram', 262)],
      ));

  final _threads = <String, List<ThreadMessage>>{};

  @override
  Future<List<ThreadMessage>> leadMessages(String leadId) {
    final lead = _leads.firstWhere((l) => l.id == leadId);
    final list = _threads.putIfAbsent(leadId, () => [ThreadMessage(id: 'm0', from: 'customer', text: lead.message, when: lead.when)]);
    return _wait(List.of(list));
  }

  @override
  Future<ThreadMessage> sendLeadMessage(String leadId, String text) async {
    final m = ThreadMessage(id: DateTime.now().millisecondsSinceEpoch.toString(), from: 'business', text: text, when: 'just now');
    _threads.putIfAbsent(leadId, () => []).add(m);
    final lead = _leads.firstWhere((l) => l.id == leadId);
    if (lead.status == 'new') lead.status = 'contacted';
    lead.lastNote = 'You: $text';
    _simulateReceipts(m);
    return _wait(m);
  }

  /// Demo only: a real server marks a message delivered when the other phone gets it, and read when they open it.
  void _simulateReceipts(ThreadMessage m) {
    m.status = 'sent';
    Future<void>.delayed(const Duration(milliseconds: 1500), () => m.status = 'delivered');
    Future<void>.delayed(const Duration(milliseconds: 4200), () => m.status = 'read');
  }

  void _refreshLastNote(String leadId) {
    final lead = _leads.firstWhere((l) => l.id == leadId);
    final list = _threads[leadId] ?? [];
    final last = list.where((m) => m.kind != 'call').isEmpty ? null : list.where((m) => m.kind != 'call').last;
    if (last == null || last.id == 'm0') {
      lead.lastNote = null;
      return;
    }
    final mine = last.from == 'business' ? 'You: ' : '';
    final secs = (last.durationMs / 1000).round();
    lead.lastNote = switch (last.kind) {
      'voice' => '${mine}Voice note ${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}',
      'image' => '${mine}Photo',
      'file' => '$mine${last.fileName}',
      _ => '$mine${last.text}',
    };
  }

  @override
  Future<void> reactLeadMessage(String leadId, String messageId, String? emoji) async {
    (_threads[leadId] ?? []).firstWhere((x) => x.id == messageId).myReaction = emoji;
    await _wait(null);
  }

  @override
  Future<ThreadMessage> editLeadMessage(String leadId, String messageId, String text) async {
    final m = (_threads[leadId] ?? []).firstWhere((x) => x.id == messageId);
    m.text = text;
    m.edited = true;
    _refreshLastNote(leadId);
    return _wait(m);
  }

  @override
  Future<void> deleteLeadMessage(String leadId, String messageId) async {
    (_threads[leadId] ?? []).removeWhere((x) => x.id == messageId);
    _refreshLastNote(leadId);
    await _wait(null);
  }

  @override
  Future<ThreadMessage> logLeadCall(String leadId) async {
    final m = ThreadMessage(id: DateTime.now().millisecondsSinceEpoch.toString(), from: 'business', text: 'You called', when: 'just now', kind: 'call');
    _threads.putIfAbsent(leadId, () => []).add(m);
    return _wait(m);
  }

  @override
  Future<ThreadMessage> sendLeadAttachment(String leadId, {required String kind, required String path, required String name, int size = 0, int durationMs = 0, void Function(double)? onProgress}) async {
    final m = ThreadMessage(id: DateTime.now().millisecondsSinceEpoch.toString(), from: 'business', text: '', when: 'just now', kind: kind, fileName: name, path: path, sizeBytes: size, durationMs: durationMs);
    _threads.putIfAbsent(leadId, () => []).add(m);
    final lead = _leads.firstWhere((l) => l.id == leadId);
    if (lead.status == 'new') lead.status = 'contacted';
    final secs = (durationMs / 1000).round();
    lead.lastNote = switch (kind) {
      'voice' => 'You: Voice note ${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}',
      'image' => 'You: Photo',
      _ => 'You: $name',
    };
    _simulateReceipts(m);
    for (var i = 1; i <= 4; i++) {
      onProgress?.call(i / 4);
      await Future<void>.delayed(const Duration(milliseconds: 90));
    }
    return m;
  }

  // ---- Media
  final _stories = demoStories();
  final _reels = demoReels();
  final _comments = <String, List<Comment>>{};

  final _blocked = <String>{};
  final reportsSent = <Map<String, String>>[];

  @override
  Future<List<StoryGroup>> stories() => _wait(_stories.where((g) => !_blocked.contains(g.id)).toList());

  @override
  Future<void> markStorySeen(String groupId) async {
    final i = _stories.indexWhere((g) => g.id == groupId);
    if (i >= 0) _stories[i].seen = true;
  }

  @override
  Future<List<Reel>> reels() => _wait(_reels.where((r) => !_blocked.contains(r.businessId)).toList());

  BusinessRef _ref(Reel r) => BusinessRef(
        businessId: r.businessId,
        name: r.business,
        handle: r.handle,
        category: r.category,
        following: _reels.any((x) => x.businessId == r.businessId && x.following),
        verified: r.verified,
      );

  List<BusinessRef> _allBusinesses() {
    final seen = <String>{};
    return [for (final r in _reels) if (seen.add(r.businessId)) _ref(r)];
  }

  @override
  Future<PublicProfile> publicProfile(String businessId) async {
    final mine = _reels.where((r) => r.businessId == businessId).toList();
    final story = _stories.where((g) => g.id == businessId).toList();
    if (mine.isEmpty && story.isEmpty) throw Exception('This profile is not available');
    final first = mine.isNotEmpty ? mine.first : null;
    final name = first?.business ?? story.first.business;
    final handle = first?.handle ?? '@${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}';
    final n = int.tryParse(businessId.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
    return _wait(PublicProfile(
      businessId: businessId,
      handle: handle,
      name: name,
      category: first?.category ?? story.first.category,
      about: 'Local business on ViewRec. Every review on this page is a real customer on camera.',
      verified: first?.verified ?? true,
      mine: businessId == 'b0',
      followers: 80 + n * 37,
      followingCount: 12 + n * 3,
      testimonials: 6 + n * 2,
      rating: 4.5 + (n % 5) / 10,
      following: mine.any((r) => r.following),
      blocked: _blocked.contains(businessId),
      posts: mine,
      highlights: [
        Highlight(id: 'h1', title: 'Reviews', hue: const Color(0xFF3E94F5), items: [
          StoryItem(hue: const Color(0xFF3E94F5), text: 'What our customers say', when: ''),
          StoryItem(hue: const Color(0xFF0847A0), text: 'Five stars, again', when: ''),
        ]),
        Highlight(id: 'h2', title: 'Our team', hue: const Color(0xFF1FC9A4), items: [
          StoryItem(hue: const Color(0xFF1FC9A4), text: 'Meet the people behind the work', when: ''),
        ]),
        Highlight(id: 'h3', title: 'Before and after', hue: const Color(0xFFFF6B5E), items: [
          StoryItem(hue: const Color(0xFFFF6B5E), text: 'Before', when: ''),
          StoryItem(hue: const Color(0xFFF2A100), text: 'After', when: ''),
        ]),
      ],
    ));
  }

  @override
  Future<List<BusinessRef>> followersOf(String businessId) =>
      _wait(_allBusinesses().where((b) => b.businessId != businessId && !_blocked.contains(b.businessId)).toList());

  @override
  Future<List<BusinessRef>> followingOf(String businessId) {
    final all = _allBusinesses().where((b) => b.businessId != businessId && !_blocked.contains(b.businessId)).toList();
    return _wait([for (var i = 0; i < all.length; i++) if (i.isEven) all[i]]);
  }

  @override
  Future<void> report({required String targetType, required String targetId, required String reason, String note = ''}) async {
    reportsSent.add({'targetType': targetType, 'targetId': targetId, 'reason': reason, 'note': note});
    await _wait(null);
  }

  @override
  Future<void> setBlock(String businessId, bool block) async {
    if (block) {
      _blocked.add(businessId);
      for (final r in _reels.where((r) => r.businessId == businessId)) {
        r.following = false;
      }
    } else {
      _blocked.remove(businessId);
    }
    await _wait(null);
  }

  @override
  Future<List<BusinessRef>> blockedAccounts() => _wait(_allBusinesses().where((b) => _blocked.contains(b.businessId)).toList());

  @override
  Future<void> setFollow(String businessId, bool follow) async {
    for (final r in _reels.where((r) => r.businessId == businessId)) {
      r.following = follow;
    }
    await _wait(null);
  }

  @override
  Future<void> setLike(String reelId, bool like) async {
    final r = _reels.firstWhere((x) => x.id == reelId);
    if (r.liked != like) {
      r.liked = like;
      r.likes += like ? 1 : -1;
    }
    await _wait(null);
  }

  @override
  Future<void> setSave(String reelId, bool save) async {
    _reels.firstWhere((x) => x.id == reelId).saved = save;
    await _wait(null);
  }

  @override
  Future<List<Comment>> comments(String reelId) => _wait(List.of(_comments.putIfAbsent(reelId, () => List.of(demoComments(reelId)))));

  @override
  Future<Comment> addComment(String reelId, String text) async {
    final c = Comment(id: DateTime.now().millisecondsSinceEpoch.toString(), author: 'You', text: text, when: 'now');
    _comments.putIfAbsent(reelId, () => List.of(demoComments(reelId))).add(c);
    _reels.firstWhere((x) => x.id == reelId).comments += 1;
    return _wait(c);
  }

  @override
  Future<void> createContent({required String kind, required XFile file, required bool isVideo, String caption = '', String duration = '0:00', EditSpec? edits, void Function(double)? onProgress}) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    if (kind == 'story') {
      final me = _stories.firstWhere((g) => g.mine);
      me.items.add(StoryItem(hue: const Color(0xFF0847A0), text: caption, when: 'now', mediaPath: file.path, isVideo: isVideo, edits: edits));
    } else {
      _reels.insert(
        0,
        Reel(
          id: id,
          businessId: 'b0',
          business: 'Hartley Roofing',
          handle: '@hartleyroofing',
          category: 'Home & Trades',
          caption: caption,
          reviewer: '',
          duration: duration,
          rating: 0,
          views: 0,
          likes: 0,
          comments: 0,
          hue: const Color(0xFF0A2E66),
          following: true,
          kind: kind,
          mediaPath: file.path,
          isVideo: isVideo,
          edits: edits,
        ),
      );
    }
    for (var i = 1; i <= 4; i++) {
      onProgress?.call(i / 4);
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
  }

  @override
  Future<Map<String, String>> accounts() => _wait(Map.of(_accounts));

  @override
  Future<void> connectAccount(String platformId) async {
    _accounts[platformId] = 'Hartley Roofing';
    await _wait(null);
  }

  @override
  Future<void> disconnectAccount(String platformId) async {
    _accounts.remove(platformId);
    await _wait(null);
  }

  final _notifications = [
    AppNotification(id: 'n0', kind: 'lead', title: 'Rebecca Shaw sent a request', subtitle: 'Roof inspection · 12 min ago', refId: 'l1'),
    AppNotification(id: 'n1', kind: 'video', title: 'Lena Fischer recorded a video', subtitle: 'Ready for your approval · 2h ago', refId: 'v1'),
    AppNotification(id: 'n2', kind: 'suggestion', title: '2 customers suggested', subtitle: 'Approve before invitations go out · 5h ago'),
    AppNotification(id: 'n3', kind: 'views', title: "Priya Nair's video hit 1,000 views", subtitle: 'On Google and your website · 1d ago', refId: 'v2', read: true),
    AppNotification(id: 'n4', kind: 'invite', title: 'Invitation sent to Tom Hendricks', subtitle: 'Reminder goes out in 3 days · 2d ago', read: true),
  ];

  @override
  Future<List<AppNotification>> notifications() => _wait(List.of(_notifications));

  @override
  Future<void> markNotificationRead(String id) async {
    for (final n in _notifications.where((n) => n.id == id)) {
      n.read = true;
    }
    await _wait(null);
  }

  @override
  Future<void> markAllNotificationsRead() async {
    for (final n in _notifications) {
      n.read = true;
    }
    await _wait(null);
  }

  var _planName = 'Pro';
  var _stopped = false;
  var _card = '';

  @override
  Future<BillingInfo> billing() {
    final price = plans.firstWhere((p) => p.name == _planName).price;
    return _wait(BillingInfo(
      plan: _planName,
      status: 'trial',
      trialDay: 4,
      trialLength: 15,
      trialEndsAt: DateTime.now().add(const Duration(days: 11, hours: 6, minutes: 24)),
      afterTrialNote: _stopped ? 'Your subscription is stopped. Nothing more will be charged.' : 'then \$$price a month on $_planName, on the same card.',
      billingEmail: 'demo@viewrec.com',
      hasCard: _card.isNotEmpty,
      cardLabel: _card,
      stopped: _stopped,
      endsOn: _stopped ? '10 Dec 2026' : '',
      usage: const [UsageItem('Invitations sent', 31, 'unlimited'), UsageItem('Reminders', 22, '5 per invitation'), UsageItem('Social posts', 9, '22'), UsageItem('Loyalty rewards', 2, '15')],
      invoices: [
        const Invoice('Activation · Visa ending 0002', '\$1', 'November 19, 2026'),
        const Invoice('Activation · Visa ending 1111', '\$1', 'November 19, 2026'),
        const Invoice('Activation', '\$1', 'November 19, 2026', status: 'pending'),
        const Invoice('Activation · Visa ending 1111', '\$1', 'November 12, 2026'),
      ],
    ));
  }

  @override
  Future<void> changePlan(String planId) async {
    _planName = plans.firstWhere((p) => p.id == planId).name;
    await _wait(null);
  }

  @override
  Future<void> stopSubscription() async {
    _stopped = true;
    await _wait(null);
  }

  @override
  Future<void> resumeSubscription() async {
    _stopped = false;
    await _wait(null);
  }

  @override
  Future<String?> startCardSetup() async {
    _card = 'Visa ending 4242';
    await _wait(null);
    return null;
  }

  @override
  Future<void> removeCard() async {
    _card = '';
    await _wait(null);
  }

  @override
  Future<void> saveCard({required String number, required String name, required String expiry, required String cvc}) async {
    final digits = number.replaceAll(RegExp(r'\D'), '');
    final brand = digits.startsWith('4') ? 'Visa' : (digits.startsWith('5') ? 'Mastercard' : (digits.startsWith('3') ? 'Amex' : 'Card'));
    _card = '$brand ending ${digits.substring(digits.length - 4)}';
    await _wait(null);
  }

  @override
  Future<AutomationSettings> automations() => _wait(AutomationSettings.fromJson(_automations.toJson()));

  @override
  Future<List<AutomationLogEntry>> automationLog() => _wait(const [
        AutomationLogEntry(id: 'l1', kind: 'invite', text: 'Invitation sent to Priya Nair after waiting 2 hours.', when: '2 h ago'),
        AutomationLogEntry(id: 'l2', kind: 'follow_up', text: 'Follow-up sent to Sarah Mitchell: "Need a hand? It takes two minutes."', when: 'Yesterday'),
        AutomationLogEntry(id: 'l3', kind: 'lead_reply', text: "Replied to Tom Brennan's request straight away.", when: 'Yesterday'),
      ]);

  bool _hasLogo = false;
  @override
  Future<void> uploadLogo(String path) async {
    _hasLogo = true;
    await _wait(null);
  }

  @override
  Future<void> saveAutomations(AutomationSettings s) async {
    _automations = AutomationSettings.fromJson(s.toJson());
    await _wait(null);
  }

  @override
  Future<BusinessProfile> profile() => _wait(BusinessProfile.fromJson(_profile.toJson()));

  @override
  Future<void> saveProfile(BusinessProfile p) async {
    _profile = BusinessProfile.fromJson(p.toJson());
    await _wait(null);
  }

  @override
  Future<void> uploadVideo(XFile file, {String clientName = '', Set<String> uses = const {}, required String inviteToken, required String duration, required String agreedAt, int rating = 5, String? avatar, void Function(double)? onProgress}) async {
    for (var i = 1; i <= 10; i++) {
      await Future.delayed(const Duration(milliseconds: 180));
      onProgress?.call(i / 10);
    }
  }

  @override
  Future<void> submitWrittenTestimonial({String clientName = '', Set<String> uses = const {}, required String inviteToken, required int rating, required String text, required String agreedAt}) async {
    await _wait(null);
  }
}

// ===========================================================================
// Real API
// ===========================================================================

/// iPhones record .mov (QuickTime), Android .mp4, browsers .webm.
String _videoExt(XFile f) {
  if (kIsWeb) return 'webm';
  final dot = f.path.lastIndexOf('.');
  final ext = dot < 0 ? 'mp4' : f.path.substring(dot + 1).toLowerCase();
  return (ext == 'mov' || ext == 'mp4' || ext == 'webm') ? ext : 'mp4';
}

String _videoSubtype(XFile f) => switch (_videoExt(f)) { 'mov' => 'quicktime', 'webm' => 'webm', _ => 'mp4' };

/// Who is signed in, for every request to the real API. The sign-in screen will set [token]; until then requests go without one.
class ApiAuth {
  static String? token;
  static String? refreshToken;
  /// The business being worked in, when it is not the person's own. Sent as X-Workspace-Id on every request.
  static String? workspaceId;
  /// Called with the new renewable token each time one is issued (null when it is refused), so fingerprint sign-in always holds the latest.
  static Future<void> Function(String?)? persist;

  static Future<bool>? _renewing;

  /// Gets a new access token with the renewable one. The server replaces the renewable token every time, so two calls at once would make the
  /// second one fail and sign the person out: they all wait for the same renewal. If another call already renewed it, nothing more is needed.
  /// Only a clear "no" from the server (400, 401, 403) ends the sign-in. A busy or unreachable server (429, 5xx, no network) keeps it, so the
  /// fingerprint sign-in is not lost on a bad moment.
  static Future<bool> refresh(String base, {String? usedToken}) {
    if (usedToken != null && token != null && token != usedToken) return Future.value(true);
    return _renewing ??= _renew(base).whenComplete(() => _renewing = null);
  }

  static Future<bool> _renew(String base) async {
    final sent = refreshToken;
    if (sent == null) return false;
    try {
      final r = await http
          .post(Uri.parse('$base/api/v1/auth/refresh'), headers: headers(json: true), body: jsonEncode({'refreshToken': sent}))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode == 200) {
        final j = jsonDecode(r.body) as Map<String, dynamic>;
        token = j['accessToken'] as String?;
        refreshToken = j['refreshToken'] as String?;
        await persist?.call(refreshToken);
        return token != null;
      }
      if (r.statusCode == 400 || r.statusCode == 401 || r.statusCode == 403) {
        token = null;
        refreshToken = null;
        await persist?.call(null);
      }
      return false;
    } catch (_) {
      return false;
    }
  }
  static const appVersion = '1.0.0';
  static Map<String, String> headers({bool json = false}) => {
        if (json) 'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
        if (workspaceId != null) 'X-Workspace-Id': workspaceId!,
        'X-App-Version': appVersion,
        'X-App-Platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      };
}

class ApiRepo implements Repo {
  final String base;
  /// The live website API only knows the older automation settings, so only those are sent.
  final bool legacyAutomations;
  /// Where a refused token is renewed. The companion server has no logins of its own: the website renews the token.
  final String? authBase;
  ApiRepo(this.base, {this.legacyAutomations = false, this.authBase});

  /// One id for each action. The server answers a repeated request with the same key once, so a retry never sends a message twice.
  static String newKey() {
    final r = Random.secure();
    String h(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
    return '${h(8)}-${h(4)}-4${h(3)}-${(8 + r.nextInt(4)).toRadixString(16)}${h(3)}-${h(12)}';
  }

  /// The words for why the server did not send to somebody.
  static String skipReason(String code) => switch (code) {
        'opted_out' => 'This customer has asked not to be contacted.',
        'recently_contacted' => 'They were contacted recently. Please wait before sending again.',
        'no_contact_details' => 'There is no phone number or email for that way of sending.',
        'quiet_hours_waiting' => 'It is outside sending hours (11am to 8pm US Eastern). Nothing was sent. Try again later.',
        'plan_limit' => 'You have no reminders left on your plan.',
        'not_invited' => 'Send an invitation first.',
        'send_failed' => 'It could not be sent. Try again later.',
        _ => 'It was not sent.',
      };

  /// What the server says about a send: a 200 does not mean it went out. Throws the reason when nothing was sent.
  static void checkSent(dynamic r) {
    if (r is! Map) return;
    final sent = (r['sent'] as num?)?.toInt() ?? 0;
    final skipped = r['skipped'];
    if (sent == 0 && skipped is List && skipped.isNotEmpty) {
      final first = skipped.first;
      throw Exception(skipReason(first is Map ? '${first['reason']}' : '$first'));
    }
  }

  /// For each invitation link: the session started before recording, and how many times the camera was opened.
  final Map<String, ({String id, int attempts})> _sessions = {};

  static const _timeout = Duration(seconds: 10);

  Uri _u(String p) => Uri.parse('$base$p');

  String _err(http.Response r) {
    try {
      return (jsonDecode(r.body)['error'] ?? 'Request failed (${r.statusCode})').toString();
    } catch (_) {
      return 'Request failed (${r.statusCode})';
    }
  }

  /// The access token only lives 15 minutes. When a call is refused as signed out, the refresh token gets a new one and the call is tried once more.
  Future<http.Response> _retrying(Future<http.Response> Function() call) async {
    final used = ApiAuth.token;
    final r = await call();
    if (r.statusCode == 401 && ApiAuth.refreshToken != null && await _refresh(used)) return call();
    return r;
  }

  Future<bool> _refresh([String? usedToken]) => ApiAuth.refresh(authBase ?? base, usedToken: usedToken);

  @override
  Future<void> signIn(String email, String password) async {
    final http.Response r;
    try {
      r = await http
          .post(_u('/api/v1/auth/login'), headers: ApiAuth.headers(json: true), body: jsonEncode({'email': email.trim(), 'password': password}))
          .timeout(_timeout);
    } catch (_) {
      throw Exception('Could not reach the server. Check your connection and try again.');
    }
    if (r.statusCode >= 400) throw Exception(_err(r));
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    if (j['twoFactorRequired'] == true) throw Exception('Two-step sign-in is not in the app yet. Turn it off on the website for now.');
    ApiAuth.token = j['accessToken'] as String?;
    ApiAuth.refreshToken = j['refreshToken'] as String?;
    ApiAuth.persist?.call(ApiAuth.refreshToken);
  }

  @override
  Future<bool> resumeSession(String refreshToken) async {
    ApiAuth.refreshToken = refreshToken;
    return _refresh();
  }

  @override
  Future<void> signOut() async {
    try {
      await http.post(_u('/api/v1/auth/logout'), headers: ApiAuth.headers(json: true)).timeout(_timeout);
    } catch (_) {
      // Signing out on the phone works even when the server cannot be reached.
    }
    ApiAuth.token = null;
    ApiAuth.refreshToken = null;
  }

  Future<dynamic> _get(String p) async {
    final r = await _retrying(() => http.get(_u(p), headers: ApiAuth.headers()).timeout(_timeout));
    if (r.statusCode >= 400) throw Exception(_err(r));
    return jsonDecode(r.body);
  }

  Future<dynamic> _send(String method, String p, [Map<String, dynamic>? body, bool once = false]) async {
    final key = once ? newKey() : null; // made here, so a retry after a refreshed login reuses it
    final r = await _retrying(() async {
      final req = http.Request(method, _u(p))..headers.addAll(ApiAuth.headers(json: true));
      if (key != null) req.headers['Idempotency-Key'] = key;
      if (body != null) req.body = jsonEncode(body);
      return http.Response.fromStream(await req.send().timeout(_timeout));
    });
    if (r.statusCode >= 400) throw Exception(_err(r));
    return r.body.isEmpty ? null : jsonDecode(r.body);
  }

  @override
  Future<OverviewStats> overview() async => OverviewStats.fromJson(await _get('/api/v1/overview'));

  @override
  Future<List<Customer>> customers() async => (await _get('/api/v1/customers') as List).map((e) => Customer.fromJson(e)).toList();

  @override
  Future<Customer> addCustomer({required String name, required String job, String? contact}) async =>
      Customer.fromJson(await _send('POST', '/api/v1/customers', {'name': name, 'job': job, 'contact': contact}, true));

  @override
  Future<void> setCustomerStatus(String id, String status) async {
    // Inviting goes through the sending rules (opt-outs, sending hours, how recently they were contacted), not a plain status change.
    if (status == 'invited') {
      checkSent(await _send('POST', '/api/v1/invitations', {'customerIds': [id], 'channel': 'sms_email'}, true));
      return;
    }
    await _send('PATCH', '/api/v1/customers/$id', {'status': status});
  }

  @override
  Future<int> remindCustomer(String id) async {
    final r = await _send('POST', '/api/v1/customers/$id/remind');
    checkSent(r);
    return (r is Map ? r['nudges'] : null) as int? ?? 1;
  }

  @override
  Future<void> updateCustomer(String id, {String? name, String? job, String? contact}) =>
      _send('PATCH', '/api/v1/customers/$id', {if (name != null) 'name': name, if (job != null) 'job': job, if (contact != null) 'contact': contact});

  @override
  Future<void> deleteCustomer(String id) => _send('DELETE', '/api/v1/customers/$id', null);

  @override
  Future<List<Video>> videos() async => (await _get('/api/v1/videos') as List).map((e) => Video.fromJson(e)).toList();

  @override
  Future<void> updateVideo(String id, {String? status, List<String>? platforms, String? transcript}) =>
      _send('PATCH', '/api/v1/videos/$id', {if (status != null) 'status': status, if (platforms != null) 'platforms': platforms, if (transcript != null) 'transcript': transcript});

  @override
  Future<List<Lead>> leads() async => (await _get('/api/v1/leads') as List).map((e) => Lead.fromJson(e)).toList();

  @override
  Future<void> setLeadStatus(String id, String status) => _send('PATCH', '/api/v1/leads/$id', {'status': status});

  @override
  Future<PostsData> posts() async => PostsData.fromJson(await _get('/api/v1/posts'));

  @override
  Future<MediaInsights> mediaInsights(int days) async => MediaInsights.fromJson(await _get('/api/v1/insights/media?days=$days'));

  @override
  Future<InsightsData> insights() async => InsightsData.fromJson(await _get('/api/v1/insights'));

  @override
  Future<List<ThreadMessage>> leadMessages(String leadId) async =>
      (await _get('/api/v1/leads/$leadId/messages') as List).map((e) => ThreadMessage.fromJson(e)).toList();

  @override
  Future<ThreadMessage> sendLeadMessage(String leadId, String text) async =>
      ThreadMessage.fromJson(await _send('POST', '/api/v1/leads/$leadId/messages', {'text': text}, true));

  // See MOBILE_API.md for every address, request and response.
  @override
  Future<ThreadMessage> editLeadMessage(String leadId, String messageId, String text) async =>
      ThreadMessage.fromJson(await _send('PATCH', '/api/v1/leads/$leadId/messages/$messageId', {'text': text}));

  @override
  Future<void> deleteLeadMessage(String leadId, String messageId) => _send('DELETE', '/api/v1/leads/$leadId/messages/$messageId');

  @override
  Future<void> reactLeadMessage(String leadId, String messageId, String? emoji) =>
      emoji == null ? _send('DELETE', '/api/v1/leads/$leadId/messages/$messageId/reaction') : _send('PUT', '/api/v1/leads/$leadId/messages/$messageId/reaction', {'emoji': emoji});

  @override
  Future<ThreadMessage> logLeadCall(String leadId) async => ThreadMessage.fromJson(await _send('POST', '/api/v1/leads/$leadId/calls'));

  // POST /api/v1/leads/{id}/messages/attachment as multipart: file, kind, durationMs.
  @override
  Future<ThreadMessage> sendLeadAttachment(String leadId, {required String kind, required String path, required String name, int size = 0, int durationMs = 0, void Function(double)? onProgress}) async {
    final req = http.MultipartRequest('POST', _u('/api/v1/leads/$leadId/messages/attachment'))
      ..headers.addAll(ApiAuth.headers())
      ..fields['kind'] = kind
      ..fields['durationMs'] = '$durationMs'
      ..files.add(await http.MultipartFile.fromPath('file', path, filename: name));
    http.StreamedResponse res;
    try {
      res = await req.send().timeout(const Duration(minutes: 3));
    } catch (_) {
      throw Exception('Could not reach the server. Check your connection and try again.');
    }
    final body = await res.stream.bytesToString();
    if (res.statusCode >= 400) {
      String msg = 'Upload failed (${res.statusCode})';
      try {
        msg = jsonDecode(body)['error'] ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }
    onProgress?.call(1);
    return ThreadMessage.fromJson(jsonDecode(body));
  }

  // ---- Media
  @override
  Future<List<StoryGroup>> stories() async => (await _get('/api/v1/stories') as List).map((e) => StoryGroup.fromJson(e)).toList();

  @override
  Future<void> markStorySeen(String groupId) => _send('POST', '/api/v1/stories/$groupId/seen');

  @override
  Future<List<Reel>> reels() async => (await _get('/api/v1/feed') as List).map((e) => Reel.fromJson(e)).toList();

  @override
  Future<void> setFollow(String businessId, bool follow) => _send(follow ? 'PUT' : 'DELETE', '/api/v1/accounts/$businessId/follow');

  @override
  Future<PublicProfile> publicProfile(String businessId) async => PublicProfile.fromJson(await _get('/api/v1/profiles/$businessId') as Map<String, dynamic>);

  @override
  Future<List<BusinessRef>> followersOf(String businessId) async => (await _get('/api/v1/profiles/$businessId/followers') as List).map((e) => BusinessRef.fromJson(e)).toList();

  @override
  Future<List<BusinessRef>> followingOf(String businessId) async => (await _get('/api/v1/profiles/$businessId/following') as List).map((e) => BusinessRef.fromJson(e)).toList();

  @override
  Future<void> report({required String targetType, required String targetId, required String reason, String note = ''}) =>
      _send('POST', '/api/v1/reports', {'targetType': targetType, 'targetId': targetId, 'reason': reason, if (note.isNotEmpty) 'note': note});

  @override
  Future<void> setBlock(String businessId, bool block) => _send(block ? 'PUT' : 'DELETE', '/api/v1/blocks/$businessId');

  @override
  Future<List<BusinessRef>> blockedAccounts() async => (await _get('/api/v1/blocks') as List).map((e) => BusinessRef.fromJson(e)).toList();

  @override
  Future<void> setLike(String reelId, bool like) => _send(like ? 'PUT' : 'DELETE', '/api/v1/posts/$reelId/like');

  @override
  Future<void> setSave(String reelId, bool save) => _send(save ? 'PUT' : 'DELETE', '/api/v1/posts/$reelId/save');

  @override
  Future<List<Comment>> comments(String reelId) async => (await _get('/api/v1/posts/$reelId/comments') as List).map((e) => Comment.fromJson(e)).toList();

  @override
  Future<Comment> addComment(String reelId, String text) async => Comment.fromJson(await _send('POST', '/api/v1/posts/$reelId/comments', {'text': text}));

  // POST /api/v1/posts as multipart: file, kind (post | reel | story), caption, duration, isVideo, edits. See MOBILE_API.md.
  @override
  Future<void> createContent({required String kind, required XFile file, required bool isVideo, String caption = '', String duration = '0:00', EditSpec? edits, void Function(double)? onProgress}) async {
    final total = await file.length();
    var sent = 0;
    final stream = file.openRead().map((chunk) {
      sent += chunk.length;
      onProgress?.call(total == 0 ? 0 : sent / total);
      return chunk;
    });
    final req = http.MultipartRequest('POST', _u('/api/v1/posts'))
      ..headers.addAll(ApiAuth.headers())
      ..fields['kind'] = kind
      ..fields['caption'] = caption
      ..fields['duration'] = duration
      ..fields['isVideo'] = '$isVideo'
      ..fields['edits'] = jsonEncode(edits?.toJson() ?? {})
      ..files.add(http.MultipartFile('file', stream, total, filename: file.name, contentType: MediaType(isVideo ? 'video' : 'image', _ext(file))));
    http.StreamedResponse res;
    try {
      res = await req.send().timeout(const Duration(minutes: 5));
    } catch (_) {
      throw Exception('Could not reach the server. Check your connection and try again.');
    }
    final body = await res.stream.bytesToString();
    if (res.statusCode >= 400) {
      String msg = 'Upload failed (${res.statusCode})';
      try {
        msg = jsonDecode(body)['error'] ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }
  }

  static String _ext(XFile f) {
    final n = f.name.toLowerCase();
    final dot = n.lastIndexOf('.');
    final e = dot < 0 ? '' : n.substring(dot + 1);
    return e == 'jpg' || e.isEmpty ? 'jpeg' : e;
  }

  @override
  Future<Map<String, String>> accounts() async => Map<String, String>.from(await _get('/api/v1/accounts') as Map);

  @override
  Future<void> connectAccount(String platformId) => _send('PUT', '/api/v1/accounts/$platformId');

  @override
  Future<void> disconnectAccount(String platformId) => _send('DELETE', '/api/v1/accounts/$platformId');

  @override
  Future<List<AppNotification>> notifications() async => (await _get('/api/v1/notifications') as List).map((e) => AppNotification.fromJson(e)).toList();

  @override
  Future<void> markNotificationRead(String id) => _send('POST', '/api/v1/notifications/read', {'ids': [id]});

  @override
  Future<void> markAllNotificationsRead() => _send('POST', '/api/v1/notifications/read', {'all': true});

  @override
  Future<BillingInfo> billing() async => BillingInfo.fromJson(await _get('/api/v1/billing'));

  @override
  Future<void> changePlan(String planId) => _send('PUT', '/api/v1/billing/plan', {'planId': planId});

  @override
  Future<void> stopSubscription() => _send('POST', '/api/v1/billing/stop');

  @override
  Future<void> resumeSubscription() => _send('POST', '/api/v1/billing/resume');

  @override
  bool get hostedPayment => true;

  /// The address of the secure payment page. The card is typed there, in the browser, never in the app.
  @override
  Future<String?> startCardSetup() async {
    final r = await _get('/api/v1/billing/checkout-link');
    return (r is Map ? r['url'] : null) as String?;
  }

  @override
  Future<void> removeCard() => _send('DELETE', '/api/v1/billing/card');

  @override
  Future<void> saveCard({required String number, required String name, required String expiry, required String cvc}) async =>
      throw Exception('Cards are added on the secure payment page, not in the app.');

  @override
  Future<AutomationSettings> automations() async => AutomationSettings.fromJson(await _get('/api/v1/automations'));

  @override
  Future<void> saveAutomations(AutomationSettings s) {
    final j = s.toJson();
    if (legacyAutomations) {
      const old = ['requestAfterJob', 'autoInvite', 'thankYou', 'reminders', 'autoPublish', 'politeHours', 'reminderCount', 'gapDays', 'channel'];
      j.removeWhere((k, _) => !old.contains(k));
    }
    return _send('PUT', '/api/v1/automations', j);
  }

  @override
  Future<List<AutomationLogEntry>> automationLog() async {
    final r = await _get('/api/v1/automations/log');
    return (r as List).map((e) => AutomationLogEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  // POST /api/v1/profile/logo as multipart: file.
  @override
  Future<void> uploadLogo(String path) async {
    final req = http.MultipartRequest('POST', _u('/api/v1/profile/logo'))
      ..headers.addAll(ApiAuth.headers())
      ..files.add(await http.MultipartFile.fromPath('file', path));
    http.StreamedResponse res;
    try {
      res = await req.send().timeout(const Duration(minutes: 2));
    } catch (_) {
      throw Exception('Could not reach the server. Check your connection and try again.');
    }
    final body = await res.stream.bytesToString();
    if (res.statusCode >= 400) {
      String msg = 'Upload failed (${res.statusCode})';
      try {
        msg = jsonDecode(body)['error'] ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }
  }

  @override
  Future<BusinessProfile> profile() async => BusinessProfile.fromJson(await _get('/api/v1/profile'));

  @override
  Future<void> saveProfile(BusinessProfile p) => _send('PUT', '/api/v1/profile', p.toJson());

  /// What the customer agreed to. The server needs at least one place (website, social or marketing) set to true.
  static Map<String, dynamic> consentJson(Set<String> uses, String agreedAt) => {
        'agreed': true,
        'agreedAt': agreedAt,
        'singleSession': true,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'website': uses.contains('website'),
        'social': uses.contains('social'),
        'marketing': uses.contains('marketing'),
      };

  @override
  Future<void> beginRecording(String inviteToken) async {
    final before = _sessions[inviteToken]?.attempts ?? 0;
    try {
      final r = await http.post(_u('/api/v1/public/invites/$inviteToken/session'), headers: ApiAuth.headers(json: true)).timeout(_timeout);
      if (r.statusCode == 201 || r.statusCode == 200) {
        final id = (jsonDecode(r.body) as Map)['captureSessionId'];
        if (id is String) _sessions[inviteToken] = (id: id, attempts: before + 1);
      }
    } catch (_) {
      // Without a session the recording is still saved, only it cannot be marked as verified.
    }
  }

  @override
  Future<void> submitWrittenTestimonial({String clientName = '', Set<String> uses = const {}, required String inviteToken, required int rating, required String text, required String agreedAt}) =>
      _send('POST', '/api/v1/public/invites/$inviteToken/written', {
        if (clientName.trim().isNotEmpty) 'name': clientName.trim(),
        'rating': rating,
        'text': text,
        'consent': consentJson(uses, agreedAt),
      });

  @override
  Future<void> uploadVideo(XFile file, {String clientName = '', Set<String> uses = const {}, required String inviteToken, required String duration, required String agreedAt, int rating = 5, String? avatar, void Function(double)? onProgress}) async {
    final total = await file.length();
    var sent = 0;
    final stream = file.openRead().map((chunk) {
      sent += chunk.length;
      onProgress?.call(total == 0 ? 0 : sent / total);
      return chunk;
    });

    final req = http.MultipartRequest('POST', _u('/api/v1/public/invites/$inviteToken/video'))
      ..headers.addAll(ApiAuth.headers())
      ..fields['consent'] = jsonEncode(consentJson(uses, agreedAt))
      ..fields['duration'] = duration
      ..fields['rating'] = '$rating'
      ..fields['avatar'] = avatar ?? ''
      ..files.add(http.MultipartFile('video', stream, total,
          filename: 'testimonial.${_videoExt(file)}', contentType: MediaType('video', _videoSubtype(file))));
    if (clientName.trim().isNotEmpty) req.fields['name'] = clientName.trim();
    final session = _sessions[inviteToken];
    if (session != null) {
      req.fields['captureSessionId'] = session.id;
      req.fields['captureReport'] = jsonEncode({'captureMethod': 'in_session_recording', 'durationSeconds': WebsiteApi.seconds(duration), 'attempts': session.attempts});
    }

    http.StreamedResponse res;
    try {
      res = await req.send().timeout(const Duration(minutes: 5));
    } catch (_) {
      throw Exception('Could not reach the server. Check your connection and try again.');
    }
    final body = await res.stream.bytesToString();
    if (res.statusCode >= 400) {
      String msg = 'Upload failed (${res.statusCode})';
      try {
        msg = jsonDecode(body)['error'] ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }
  }
}


// ===========================================================================
// Hybrid: the mobile API for the mobile-only parts, sample data for the rest
// ===========================================================================

/// Used while the website backend is not connected yet. Sign-in, the Media tab and Media insights come from the mobile API;
/// customers, testimonials, leads, billing and the rest stay sample data.
class HybridRepo extends MockRepo {
  final Repo api;
  /// When set, a customer's recording or written review goes to the website's own endpoints instead of the mobile API.
  final WebsiteApi? website;
  HybridRepo(this.api, {this.website});

  @override
  Future<void> uploadVideo(XFile file,
      {String clientName = '', Set<String> uses = const {}, required String inviteToken, required String duration, required String agreedAt, int rating = 5, String? avatar, void Function(double)? onProgress}) {
    final site = website;
    if (site == null) {
      return api.uploadVideo(file, clientName: clientName, uses: uses, inviteToken: inviteToken, duration: duration, agreedAt: agreedAt, rating: rating, avatar: avatar, onProgress: onProgress);
    }
    // The website takes an avatar only with a voice-only recording and one of its own pictures, which the app does not make yet.
    if (avatar != null && avatar.isNotEmpty) {
      throw Exception('Avatar recordings are not connected to the website yet. Please record with your face.');
    }
    return site.submitVideo(file, token: inviteToken, clientName: clientName, duration: duration, rating: rating, uses: uses, onProgress: onProgress);
  }

  @override
  Future<void> submitWrittenTestimonial({String clientName = '', Set<String> uses = const {}, required String inviteToken, required int rating, required String text, required String agreedAt}) {
    final site = website;
    if (site == null) return api.submitWrittenTestimonial(clientName: clientName, uses: uses, inviteToken: inviteToken, rating: rating, text: text, agreedAt: agreedAt);
    return site.submitWritten(token: inviteToken, clientName: clientName, rating: rating, text: text, uses: uses);
  }

  @override
  Future<void> beginRecording(String inviteToken) => website == null ? api.beginRecording(inviteToken) : Future.value();
  @override
  Future<void> signIn(String email, String password) => api.signIn(email, password);
  @override
  Future<void> signOut() => api.signOut();
  @override
  Future<bool> resumeSession(String refreshToken) => api.resumeSession(refreshToken);
  @override
  Future<MediaInsights> mediaInsights(int days) => api.mediaInsights(days);
  @override
  Future<List<StoryGroup>> stories() => api.stories();
  @override
  Future<void> markStorySeen(String groupId) => api.markStorySeen(groupId);
  @override
  Future<List<Reel>> reels() => api.reels();
  @override
  Future<void> setFollow(String businessId, bool follow) => api.setFollow(businessId, follow);
  @override
  Future<PublicProfile> publicProfile(String businessId) => api.publicProfile(businessId);
  @override
  Future<List<BusinessRef>> followersOf(String businessId) => api.followersOf(businessId);
  @override
  Future<List<BusinessRef>> followingOf(String businessId) => api.followingOf(businessId);
  @override
  Future<void> report({required String targetType, required String targetId, required String reason, String note = ''}) =>
      api.report(targetType: targetType, targetId: targetId, reason: reason, note: note);
  @override
  Future<void> setBlock(String businessId, bool block) => api.setBlock(businessId, block);
  @override
  Future<List<BusinessRef>> blockedAccounts() => api.blockedAccounts();
  @override
  Future<void> setLike(String reelId, bool like) => api.setLike(reelId, like);
  @override
  Future<void> setSave(String reelId, bool save) => api.setSave(reelId, save);
  @override
  Future<List<Comment>> comments(String reelId) => api.comments(reelId);
  @override
  Future<Comment> addComment(String reelId, String text) => api.addComment(reelId, text);
  @override
  Future<void> createContent({required String kind, required XFile file, required bool isVideo, String caption = '', String duration = '0:00', EditSpec? edits, void Function(double)? onProgress}) =>
      api.createContent(kind: kind, file: file, isVideo: isVideo, caption: caption, duration: duration, edits: edits, onProgress: onProgress);
}

// ===========================================================================
// Live: the website API for what it has, sample data for what it does not
// ===========================================================================

/// Used when the app is connected to the live website API. Everything the API has (sign-in, Home, customers, testimonials, leads, notifications,
/// insights, publishing, connected accounts, plan and billing, automations, profile and the customer recording) comes from the API.
/// The mobile-only features it does not have yet (the Media tab and Media insights, the logo upload, the automations activity log) run on sample data.
class LiveRepo extends MockRepo {
  final ApiRepo api;
  /// Our own server for the mobile-only features. Null: those stay on sample data.
  final ApiRepo? companion;
  LiveRepo(this.api, {this.companion});

  @override
  bool get hostedPayment => api.hostedPayment;
  @override
  Future<void> signIn(String email, String password) => api.signIn(email, password);
  @override
  Future<void> signOut() => api.signOut();
  @override
  Future<bool> resumeSession(String refreshToken) => api.resumeSession(refreshToken);
  @override
  Future<void> beginRecording(String inviteToken) => api.beginRecording(inviteToken);
  @override
  Future<OverviewStats> overview() => api.overview();

  @override
  Future<List<Customer>> customers() => api.customers();
  @override
  Future<Customer> addCustomer({required String name, required String job, String? contact}) => api.addCustomer(name: name, job: job, contact: contact);
  @override
  Future<void> setCustomerStatus(String id, String status) => api.setCustomerStatus(id, status);
  @override
  Future<int> remindCustomer(String id) => api.remindCustomer(id);
  @override
  Future<void> updateCustomer(String id, {String? name, String? job, String? contact}) => api.updateCustomer(id, name: name, job: job, contact: contact);
  @override
  Future<void> deleteCustomer(String id) => api.deleteCustomer(id);

  @override
  Future<List<Video>> videos() => api.videos();
  @override
  Future<void> updateVideo(String id, {String? status, List<String>? platforms, String? transcript}) => api.updateVideo(id, status: status, platforms: platforms, transcript: transcript);

  @override
  Future<List<Lead>> leads() => api.leads();
  @override
  Future<void> setLeadStatus(String id, String status) => api.setLeadStatus(id, status);
  @override
  Future<List<ThreadMessage>> leadMessages(String leadId) => api.leadMessages(leadId);
  @override
  Future<ThreadMessage> sendLeadMessage(String leadId, String text) => api.sendLeadMessage(leadId, text);
  // The live API has text replies only for now. Photos, files, voice notes, editing, reactions, deleting and calls are not on it yet.
  @override
  Future<ThreadMessage> sendLeadAttachment(String leadId, {required String kind, required String path, required String name, int size = 0, int durationMs = 0, void Function(double)? onProgress}) =>
      throw Exception('Sending photos, files and voice notes is coming soon. You can send text for now.');
  @override
  Future<ThreadMessage> editLeadMessage(String leadId, String messageId, String text) => throw Exception('Editing messages is coming soon.');
  @override
  Future<void> reactLeadMessage(String leadId, String messageId, String? emoji) => throw Exception('Reactions are coming soon.');
  @override
  Future<void> deleteLeadMessage(String leadId, String messageId) => throw Exception('Deleting messages is coming soon.');
  @override
  Future<ThreadMessage> logLeadCall(String leadId) => throw Exception('Logging calls is coming soon.');

  @override
  Future<PostsData> posts() => api.posts();
  @override
  Future<InsightsData> insights() => api.insights();
  @override
  Future<Map<String, String>> accounts() => api.accounts();
  @override
  Future<void> connectAccount(String platformId) => api.connectAccount(platformId);
  @override
  Future<void> disconnectAccount(String platformId) => api.disconnectAccount(platformId);

  @override
  Future<List<AppNotification>> notifications() => api.notifications();
  @override
  Future<void> markNotificationRead(String id) => api.markNotificationRead(id);
  @override
  Future<void> markAllNotificationsRead() => api.markAllNotificationsRead();

  @override
  Future<BillingInfo> billing() => api.billing();
  @override
  Future<void> changePlan(String planId) => api.changePlan(planId);
  @override
  Future<void> stopSubscription() => api.stopSubscription();
  @override
  Future<void> resumeSubscription() => api.resumeSubscription();
  @override
  Future<String?> startCardSetup() => api.startCardSetup();
  @override
  Future<void> removeCard() => api.removeCard();
  @override
  Future<void> saveCard({required String number, required String name, required String expiry, required String cvc}) => api.saveCard(number: number, name: name, expiry: expiry, cvc: cvc);

  /// The live API only has the older automation settings, so the newer options and the activity log are hidden.
  @override
  Future<AutomationSettings> automations() async => (await api.automations())
    ..supportsExtras = false
    ..liveLimited = true;
  @override
  Future<void> saveAutomations(AutomationSettings s) => api.saveAutomations(s);

  @override
  Future<BusinessProfile> profile() => api.profile();
  @override
  Future<void> saveProfile(BusinessProfile p) => api.saveProfile(p);

  @override
  Future<void> uploadVideo(XFile file, {String clientName = '', Set<String> uses = const {}, required String inviteToken, required String duration, required String agreedAt, int rating = 5, String? avatar, void Function(double)? onProgress}) =>
      api.uploadVideo(file, clientName: clientName, uses: uses, inviteToken: inviteToken, duration: duration, agreedAt: agreedAt, rating: rating, avatar: avatar, onProgress: onProgress);
  @override
  Future<void> submitWrittenTestimonial({String clientName = '', Set<String> uses = const {}, required String inviteToken, required int rating, required String text, required String agreedAt}) =>
      api.submitWrittenTestimonial(clientName: clientName, uses: uses, inviteToken: inviteToken, rating: rating, text: text, agreedAt: agreedAt);

  // Not on the live API yet. With a companion server they come from it, otherwise they stay on the sample data from MockRepo.
  // automationLog and uploadLogo stay on sample data: they act on the website's own customers and logo, which the companion does not have.
  @override
  Future<MediaInsights> mediaInsights(int days) => companion?.mediaInsights(days) ?? super.mediaInsights(days);
  @override
  Future<List<StoryGroup>> stories() => companion?.stories() ?? super.stories();
  @override
  Future<void> markStorySeen(String groupId) => companion?.markStorySeen(groupId) ?? super.markStorySeen(groupId);
  @override
  Future<List<Reel>> reels() => companion?.reels() ?? super.reels();
  @override
  Future<void> setFollow(String businessId, bool follow) => companion?.setFollow(businessId, follow) ?? super.setFollow(businessId, follow);
  @override
  Future<PublicProfile> publicProfile(String businessId) => companion?.publicProfile(businessId) ?? super.publicProfile(businessId);
  @override
  Future<List<BusinessRef>> followersOf(String businessId) => companion?.followersOf(businessId) ?? super.followersOf(businessId);
  @override
  Future<List<BusinessRef>> followingOf(String businessId) => companion?.followingOf(businessId) ?? super.followingOf(businessId);
  @override
  Future<void> report({required String targetType, required String targetId, required String reason, String note = ''}) =>
      companion?.report(targetType: targetType, targetId: targetId, reason: reason, note: note) ?? super.report(targetType: targetType, targetId: targetId, reason: reason, note: note);
  @override
  Future<void> setBlock(String businessId, bool block) => companion?.setBlock(businessId, block) ?? super.setBlock(businessId, block);
  @override
  Future<List<BusinessRef>> blockedAccounts() => companion?.blockedAccounts() ?? super.blockedAccounts();
  @override
  Future<void> setLike(String reelId, bool like) => companion?.setLike(reelId, like) ?? super.setLike(reelId, like);
  @override
  Future<void> setSave(String reelId, bool save) => companion?.setSave(reelId, save) ?? super.setSave(reelId, save);
  @override
  Future<List<Comment>> comments(String reelId) => companion?.comments(reelId) ?? super.comments(reelId);
  @override
  Future<Comment> addComment(String reelId, String text) => companion?.addComment(reelId, text) ?? super.addComment(reelId, text);
  @override
  Future<void> createContent({required String kind, required XFile file, required bool isVideo, String caption = '', String duration = '0:00', EditSpec? edits, void Function(double)? onProgress}) =>
      companion?.createContent(kind: kind, file: file, isVideo: isVideo, caption: caption, duration: duration, edits: edits, onProgress: onProgress) ??
      super.createContent(kind: kind, file: file, isVideo: isVideo, caption: caption, duration: duration, edits: edits, onProgress: onProgress);
}

/// A free companion server sleeps when nobody uses it and takes up to a minute to wake. Asking it for its health page as the app opens
/// gives it a head start, so the screens that need it are ready by the time they are opened. Nothing is shown and any failure is ignored.
void wakeCompanion() {
  if (!usingCompanion) return;
  http.get(Uri.parse('$_companionUrl/api/health')).timeout(const Duration(seconds: 90)).then((_) {}, onError: (_) {});
}
