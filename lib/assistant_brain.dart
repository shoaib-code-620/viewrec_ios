import 'repo.dart';
import 'shell.dart' show ShellState, kMediaIndex;
import 'app_features.dart';

/// What the assistant has decided to do with something the person said or typed: what to say, and what to do or show.
class AssistantMove {
  /// What she says (it is also the chat reply).
  final String say;

  /// Go to this section of the app after she has spoken. Null for none.
  final int? section;

  /// Open one of the tools: 'invite', 'record' or 'link'. Null for none.
  final String? open;

  /// Numbers to show on cards while she talks (label, value).
  final List<(String, String)> facts;

  /// People to show as a short list (name, what they asked about).
  final List<(String, String)> people;

  /// Words for the destination, such as "your gallery". Shown on the card that tells the person where she is taking them.
  final String? where;
  const AssistantMove(this.say, {this.section, this.open, this.facts = const [], this.people = const [], this.where});
}

/// The assistant's understanding. It works from what the person asks (open this, show me that, how am I doing) and from what the app really holds, so it needs no outside service.
class AssistantBrain {
  AssistantBrain._();

  /// Every place she can take someone, most specific words first.
  static const _places = <(List<String>, int, String)>[
    (['your pages', 'review page', 'business page', 'my pages', 'listing'], 6, 'your pages'),
    (['connected account', 'connected accounts', 'linked account'], 8, 'your connected accounts'),
    (['plan and billing', 'plan & billing', 'billing', 'invoice', 'subscription', 'my plan'], 9, 'your plan and billing'),
    (['business phonebook', 'phonebook', 'phone book', 'contacts', 'customer list', 'customers'], 3, 'your phonebook'),
    (['leads and requests', 'leads', 'lead', 'requests', 'enquiries', 'inquiries'], 4, 'your leads and requests'),
    (['review request'], 20, 'your review requests'),
    (['testimonials', 'testimonial', 'reviews', 'review'], 1, 'your testimonials'),
    (['create your posting', 'create a post', 'make a post', 'create content', 'posting'], 2, 'Create your posting'),
    (['automations', 'automation'], 5, 'your automations'),
    (['publishing', 'schedule'], 7, 'publishing'),
    (['contact bundle', 'bundles'], 16, 'your contact bundles'),
    (['calendar'], 17, 'your calendar'),
    (['embeds', 'embed'], 23, 'your embeds'),
    (['verification', 'blue tick'], 19, 'verification'),
    (['referrals', 'referral'], 21, 'referrals'),
    (['video settings', 'subtitles', 'watermark'], 22, 'your video settings'),
    (['security', 'two step', 'two-step'], 25, 'security'),
    (['marketing email'], 26, 'marketing email'),
    (['gallery', 'photos', 'pictures'], 15, 'your gallery'),
    (['media', 'reels', 'stories'], kMediaIndex, 'Media'),
    (['support', 'support team'], 24, 'support'),
    (['settings', 'profile', 'branding', 'privacy'], 10, 'your settings'),
    (['overview', 'dashboard', 'home', 'home screen', 'main screen'], 0, 'your overview'),
  ];

  static final _goVerb = RegExp(r'\b(open|go to|go back to|take me|navigate|show me|bring up|launch|switch to|jump to|let me see|i want to see|visit|go)\b');

  static bool _any(String s, List<String> words) => words.any(s.contains);

  /// The answer to a question, the way the assistant always answered: a short piece of advice.
  static String advice(String q) {
    final s = q.toLowerCase();
    if (s.contains('invite')) return 'Start with customers from the last 30 days who replied to you or left a 5-star review. They are the most likely to record. You will see them marked "Suggested" in your Phonebook.';
    if (s.contains('facebook') || s.contains('post')) return 'Open Connected accounts, connect Facebook, then go to Create content, pick a testimonial and choose Facebook. Nothing is posted until you press Schedule.';
    if (s.contains('thank')) return 'Try: "Thank you so much for taking the time to record that - it means a lot to the whole team. See you next time!"';
    if (s.contains('pro')) return 'Pro adds your logo on invitations, up to 5 reminders, Facebook and Instagram posting with no monthly limit, embeds and a testimonial wall, subtitles, and avatar mode for camera-shy customers.';
    return 'Good question. I can help with invitations, publishing and your plan. You can also say things like "open my gallery", "how am I doing" or "any new leads".';
  }

  static const abilities = 'I can open any part of the app for you, such as "open my gallery" or "take me to billing". I can tell you how you are doing, read out your new leads, start an invitation, or open the camera preview. I will never send or delete anything without you pressing the button yourself.';

  /// Works out what to do with [text]. Reads the app's own numbers when it needs them.
  static Future<AssistantMove> decide(String text) async {
    final s = text.toLowerCase().trim().replaceAll(RegExp(r'[?!.,]'), '');
    if (s.isEmpty) return const AssistantMove('I did not catch that. Tap the mic and try again.');

    if (RegExp(r'^(hi|hello|hey|good (morning|afternoon|evening))\b').hasMatch(s)) {
      return const AssistantMove('Hello! I am Ava. Ask me how you are doing, or tell me where to take you.');
    }
    if (_any(s, ['what can you do', 'what do you do', 'help me', 'how do you work', 'what can i ask'])) return const AssistantMove(abilities);

    // Numbers.
    if (_any(s, ['how am i doing', 'how is my business', 'my stats', 'statistics', 'my numbers', 'the numbers', 'summary', 'how many', 'my progress', 'give me an update', 'status report'])) {
      try {
        final o = await repo.overview();
        final rating = o.averageRating > 0 ? ' Your average rating is ${o.averageRating.toStringAsFixed(1)} out of 5.' : '';
        final waiting = o.waiting > 0 ? ' ${o.waiting} ${o.waiting == 1 ? 'is' : 'are'} waiting for your approval.' : ' Nothing is waiting for your approval.';
        return AssistantMove(
          'You have ${o.testimonials} ${o.testimonials == 1 ? 'testimonial' : 'testimonials'} and ${o.videos} ${o.videos == 1 ? 'video' : 'videos'}.$waiting$rating',
          facts: [
            ('Testimonials', '${o.testimonials}'),
            ('Videos', '${o.videos}'),
            ('Waiting', '${o.waiting}'),
            ('Customers', '${o.customers}'),
            ('Invites sent', '${o.invitesSent}'),
            if (o.averageRating > 0) ('Rating', o.averageRating.toStringAsFixed(1)),
          ],
        );
      } catch (_) {
        return const AssistantMove("I couldn't reach your numbers just now. Check your connection and ask me again.");
      }
    }

    // Leads.
    if (_any(s, ['new leads', 'any leads', 'any new leads', 'who messaged', 'who contacted', 'new requests', 'any requests', 'any messages', 'new messages']) && !_goVerb.hasMatch(s)) {
      try {
        final all = await repo.leads();
        final fresh = all.where((l) => l.status == 'new').toList();
        if (fresh.isEmpty) return const AssistantMove('No new requests right now. You are all caught up.');
        final first = fresh.first;
        return AssistantMove(
          'You have ${fresh.length} new ${fresh.length == 1 ? 'request' : 'requests'}. The latest is from ${first.name}${first.service.isEmpty ? '' : ' about ${first.service}'}. Say "open my leads" and I will take you there.',
          people: [for (final l in fresh.take(3)) (l.name, l.service)],
        );
      } catch (_) {
        return const AssistantMove("I couldn't reach your leads just now. Try again in a moment.");
      }
    }

    // Tools.
    if (_any(s, ['send an invitation', 'send invitation', 'send a video invitation', 'invite a customer', 'invite someone', 'write an invitation', 'new invitation'])) {
      return const AssistantMove('Opening the invitation writer. You choose who it goes to and press send yourself.', open: 'invite', where: 'the invitation writer');
    }
    if (_any(s, ['record a video', 'preview recording', 'open the camera', 'start recording', 'preview the recording'])) {
      return const AssistantMove('Opening the recording preview.', open: 'record', where: 'the recording preview');
    }
    if (_any(s, ['video link', 'get my link', 'share my link', 'my link'])) {
      return const AssistantMove('Here is your video link, ready to share.', open: 'link', where: 'your video link');
    }

    // Places.
    if (_goVerb.hasMatch(s)) {
      for (final p in _places) {
        if (_any(s, p.$1)) {
          if (p.$2 == kMediaIndex && !mediaVisible) return const AssistantMove('Media is not switched on for your account yet.');
          if (ShellState.isHidden(p.$2)) return AssistantMove('${_cap(p.$3)} is not part of this version of the app yet.');
          return AssistantMove('Opening ${p.$3}.', section: p.$2, where: p.$3);
        }
      }
    }
    return AssistantMove(advice(text));
  }

  static String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}
