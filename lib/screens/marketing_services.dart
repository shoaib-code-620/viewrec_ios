import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets.dart';

/// Marketing services listings: things ViewRec's team can do for a business. Sample listings: asking about one is recorded as a sample only.
class MarketingServicesScreen extends StatefulWidget {
  const MarketingServicesScreen({super.key});
  @override
  State<MarketingServicesScreen> createState() => _MarketingServicesScreenState();
}

class _Service {
  final String name, category, blurb, price;
  final IconData icon;
  final Color color;
  final List<String> includes;
  final bool comingSoon;
  const _Service(this.name, this.category, this.blurb, this.price, this.icon, this.color, this.includes, {this.comingSoon = false});
}

const _services = <_Service>[
  _Service('Google reviews boost', 'Reviews', 'We help more of your happy customers leave a review.', 'From \$99 a month', Icons.star_rounded, Color(0xFFF2A100),
      ['Review invitations after each job', 'Reminders that never feel pushy', 'A monthly results note']),
  _Service('Video testimonial editing', 'Video', 'Polished videos with captions and your logo, ready to post.', 'From \$39 a video', Icons.movie_edit, Color(0xFF3E94F5),
      ['Captions and trimming', 'Your logo and colours', 'Square, vertical and wide versions']),
  _Service('Social posting', 'Social', 'We schedule your best testimonials on Facebook, Instagram, LinkedIn and Threads.', 'From \$149 a month', Icons.share_rounded, Color(0xFF0FA386),
      ['12 posts a month', 'Captions written for you', 'Best-time scheduling']),
  _Service('Ads management', 'Ads', 'We run your Google and Meta ads and use your reviews as the proof.', 'From \$299 a month', Icons.campaign_rounded, Color(0xFFE4513F),
      ['Setup and weekly tuning', 'Ads built from your testimonials', 'A simple monthly report']),
  _Service('Website embed setup', 'Website', 'We put your testimonials on your own website for you.', 'One-off \$79', Icons.code_rounded, Color(0xFF6C5CE7),
      ['Wall or carousel', 'Works with Hostinger, Wix, WordPress and more', 'Checked on phone and desktop']),
  _Service('Local listing clean-up', 'Local', 'We keep your Google and directory listings correct and active.', 'From \$59 a month', Icons.storefront_rounded, Color(0xFF1F8FCB),
      ['Details kept the same everywhere', 'Photos and opening hours', 'Questions answered for you'], comingSoon: true),
];

class _MarketingServicesScreenState extends State<MarketingServicesScreen> {
  String filter = 'All';
  final asked = <String>{};

  @override
  Widget build(BuildContext context) {
    final cats = ['All', ...{for (final s in _services) s.category}];
    final shown = _services.where((s) => filter == 'All' || s.category == filter).toList();
    return AppPage(children: [
      const Muted('Things our team can do for you, so you can get on with the work.'),
      const SizedBox(height: 12),
      const InfoBanner('Sample listings. This shows how the marketing services will look. Asking about one does not send anything yet.', icon: Icons.science_outlined),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [for (final c in cats) Padding(padding: const EdgeInsets.only(right: 8), child: AppChip(c, active: filter == c, onTap: () => setState(() => filter = c)))]),
      ),
      const SizedBox(height: 14),
      for (final s in shown)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            onTap: () => _open(s),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GlossIcon(s.icon, s.color, size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5))),
                    if (s.comingSoon) _tag('Coming soon', C.amber) else if (asked.contains(s.name)) _tag('Asked', C.green),
                  ]),
                  const SizedBox(height: 3),
                  Muted(s.blurb, size: 13),
                  const SizedBox(height: 6),
                  Text(s.price, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: C.primary)),
                ]),
              ),
            ]),
          ),
        ),
      const SizedBox(height: 80),
    ]);
  }

  Widget _tag(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      );

  void _open(_Service s) => showSheet(
        context,
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [GlossIcon(s.icon, s.color, size: 42), const SizedBox(width: 12), Expanded(child: H2(s.name))]),
          const SizedBox(height: 8),
          Muted(s.blurb, size: 14),
          const SizedBox(height: 12),
          Text(s.price, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.primary)),
          const SizedBox(height: 12),
          const Text('What is included', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final i in s.includes) Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(children: [Icon(Icons.check_circle_rounded, size: 16, color: C.green), const SizedBox(width: 8), Expanded(child: Text(i))])),
          const SizedBox(height: 14),
          if (s.comingSoon)
            const InfoBanner('This one is coming soon. Ask and we will tell you when it opens.', icon: Icons.lock_clock_rounded)
          else
            Builder(
              builder: (ctx) => AppButton(asked.contains(s.name) ? 'Asked' : 'Ask about this', icon: Icons.chat_bubble_outline_rounded, onTap: asked.contains(s.name)
                  ? null
                  : () {
                      setState(() => asked.add(s.name));
                      Navigator.pop(ctx);
                      showSuccess(context, 'Sample: our team would get back to you about ${s.name}.');
                    }),
            ),
        ]),
      );
}
