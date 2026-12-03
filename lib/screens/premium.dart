import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets.dart';

/// ViewRec Premium: quick actions straight from a notification. Shown locked, as "coming soon", with a preview of how it will work.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});
  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  bool notify = false;

  static const _actions = <(IconData, String, String)>[
    (Icons.check_circle_rounded, 'Approve', 'Approve a new testimonial without opening the app'),
    (Icons.send_rounded, 'Send link', 'Send a customer their review link in one tap'),
    (Icons.reply_rounded, 'Reply', 'Answer a new request straight from the notification'),
  ];

  @override
  Widget build(BuildContext context) => AppPage(children: [
        AppCard(
          child: Column(children: [
            Stack(alignment: Alignment.center, children: [
              GlossIcon(Icons.workspace_premium_rounded, C.amber, size: 72),
              Positioned(right: 0, bottom: 0, child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: C.surface, shape: BoxShape.circle, border: Border.all(color: C.border)), child: Icon(Icons.lock_rounded, size: 16, color: C.muted))),
            ]),
            const SizedBox(height: 14),
            const Text('ViewRec Premium', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(color: C.amber.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
              child: Text('Coming soon', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: C.amber)),
            ),
            const SizedBox(height: 12),
            const Muted('Run your reviews from your notifications. A few quick buttons, right where the news arrives, so a new testimonial or request takes one tap.', size: 14, align: TextAlign.center),
          ]),
        ),
        const SectionHeader('A preview'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 34, height: 34, decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(10)), child: Icon(Icons.notifications_active_rounded, size: 18, color: C.primary)),
              const SizedBox(width: 10),
              const Expanded(child: Text('Lena Fischer recorded a video', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
            ]),
            const SizedBox(height: 4),
            const Padding(padding: EdgeInsets.only(left: 44), child: Muted('Ready for your approval · just now', size: 12.5)),
            const SizedBox(height: 12),
            Row(children: [
              for (final a in _actions)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Opacity(
                      opacity: 0.55,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(12)),
                        child: Column(children: [Icon(a.$1, size: 20, color: C.primary), const SizedBox(height: 4), Text(a.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))]),
                      ),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
        const SectionHeader('What you will get'),
        for (final a in _actions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              child: Row(children: [
                GlossIcon(a.$1, C.primary, size: 38),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a.$2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)), Muted(a.$3, size: 12.5)])),
                Icon(Icons.lock_rounded, size: 16, color: C.muted),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        AppButton(notify ? 'We will tell you' : 'Tell me when it is ready', icon: notify ? Icons.check_rounded : Icons.notifications_none_rounded, style: notify ? BtnStyle.ghost : BtnStyle.primary, onTap: () {
          setState(() => notify = !notify);
          if (notify) showSuccess(context, 'Sample: you would be told when Premium opens.');
        }),
        const SizedBox(height: 80),
      ]);
}
