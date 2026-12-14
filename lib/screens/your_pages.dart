import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../repo.dart';
import '../data.dart';
import '../identity.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'page_editors.dart';
import 'testimonial_player.dart';
import 'templates.dart';

/// Review page, public directory listing, and website embeds.
class YourPagesScreen extends StatefulWidget {
  const YourPagesScreen({super.key});
  @override
  State<YourPagesScreen> createState() => _YourPagesScreenState();
}

class _YourPagesScreenState extends State<YourPagesScreen> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => AppPage(children: [
        const Muted('Where your customers find your proof: your review page, public listing and website.'),
        const SizedBox(height: 14),
        Pills(launchMode ? const ['Review page', 'Business page'] : const ['Review page', 'What they are asked', 'Business page', 'Website embed'],
            launchMode ? (tab == 2 ? 1 : 0) : tab, (i) => setState(() => tab = launchMode ? (i == 1 ? 2 : 0) : i)),
        const SizedBox(height: 14),
        if (tab == 0) const _ReviewPage(),
        if (tab == 1)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const H2('What they are asked'),
              const SizedBox(height: 6),
              const Muted('The questions your customer is guided through while recording. Pick a default or write your own.', size: 13),
              const SizedBox(height: 12),
              AppButton('Open review questions', icon: Icons.quiz_rounded, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Scaffold(body: TemplatesScreen())))),
            ]),
          ),
        if (tab == 2) const _Listing(),
        if (tab == 3) const _Embed(),
        const SizedBox(height: 80),
      ]);
}

class _LinkBox extends StatelessWidget {
  final String link;
  const _LinkBox(this.link);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(rMd)),
        child: Row(children: [
          Expanded(child: Text(link, style: const TextStyle(fontFamily: 'monospace', fontSize: 13), overflow: TextOverflow.ellipsis)),
          IconButton(icon: const Icon(Icons.copy_rounded, size: 18), onPressed: () {
            Clipboard.setData(ClipboardData(text: link));
            showMsg(context, 'Link copied');
          }),
          IconButton(
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            onPressed: () async {
              final u = Uri.tryParse(link.startsWith('http') ? link : 'https://$link');
              if (u == null || !await launchUrl(u, mode: LaunchMode.externalApplication)) {
                if (context.mounted) showMsg(context, "Couldn't open the link");
              }
            },
          ),
        ]),
      );
}

class _ReviewPage extends StatefulWidget {
  const _ReviewPage();
  @override
  State<_ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<_ReviewPage> {
  bool live = PageDraft.live, showRatings = PageDraft.starRating, showVideo = true;
  String link = 'https://viewrec.com/r/demo';
  List<Video> pub = [];
  int total = 0;
  double avg = 0;

  @override
  void initState() {
    super.initState();
    // The link and the QR code must be the same address, so both come from the business's own video link.
    repo.videos().then((l) {
      if (!mounted) return;
      final ok = l.where((v) => v.status == 'published' || v.status == 'approved').toList();
      setState(() {
        pub = ok.take(2).toList();
        total = ok.length;
        avg = ok.isEmpty ? 0 : ok.map((v) => v.rating).reduce((a, b) => a + b) / ok.length;
      });
    }).catchError((_) {});
    repo.overview().then((o) {
      if (mounted && o.videoLink.isNotEmpty) setState(() => link = o.videoLink);
    }).catchError((_) {});
  }

  String get _msg => 'Hi, could you share a quick video review of your experience? It only takes a minute: $link';

  Future<void> _share(BuildContext context, String url) async {
    final u = Uri.parse(url);
    if (!await launchUrl(u, mode: LaunchMode.externalApplication) && context.mounted) showMsg(context, "Couldn't open that app");
  }

  @override
  Widget build(BuildContext context) {
    final vids = pub;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _LinkBox(link),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: AppButton('SMS', icon: Icons.sms_rounded, small: true, style: BtnStyle.ghost, onTap: () => _share(context, 'sms:?body=${Uri.encodeComponent(_msg)}'))),
        const SizedBox(width: 8),
        Expanded(child: AppButton('Email', icon: Icons.mail_rounded, small: true, style: BtnStyle.ghost, onTap: () => _share(context, 'mailto:?subject=${Uri.encodeComponent('Could you leave us a quick video review?')}&body=${Uri.encodeComponent(_msg)}'))),
        const SizedBox(width: 8),
        Expanded(child: AppButton('WhatsApp', icon: Icons.chat_rounded, small: true, style: BtnStyle.ghost, onTap: () => _share(context, 'https://wa.me/?text=${Uri.encodeComponent(_msg)}'))),
      ]),
      const SizedBox(height: 14),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          Container(
            height: 90,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFF3A2A8C), Color(0xFF0B5FC4)]),
              borderRadius: BorderRadius.vertical(top: Radius.circular(rLg)),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -28),
            child: Column(children: [
              Avatar(myBusiness, size: 60),
              const SizedBox(height: 8),
              Text(myBusiness, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Row(mainAxisSize: MainAxisSize.min, children: [Stars(avg.round()), const SizedBox(width: 6), Muted('${avg.toStringAsFixed(1)} · $total testimonials', size: 12.5)]),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  for (final v in vids)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(rMd)),
                      child: Row(children: [
                        SizedBox(width: 72, height: 56, child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Stack(children: [VideoThumb(hue: v.hue, height: 56), VideoPoster(v)]))),
                        const SizedBox(width: 12),
                        Expanded(child: Text('“${v.quote}”', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.35))),
                      ]),
                    ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
      const SectionHeader('Page settings'),
      AppCard(
        child: Column(children: [
          SwitchTile('Page is live', live, (v) => setState(() => live = PageDraft.live = v)),
          Divider(color: C.border),
          SwitchTile('Show star ratings', showRatings, (v) => setState(() => showRatings = PageDraft.starRating = v)),
          Divider(color: C.border),
          SwitchTile('Show video testimonials first', showVideo, (v) => setState(() => showVideo = v)),
        ]),
      ),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: AppButton('Edit page', icon: Icons.edit_rounded, small: true, onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReviewPageEditor()));
          if (mounted) setState(() {
            live = PageDraft.live;
            showRatings = PageDraft.starRating;
          });
        })),
        const SizedBox(width: 8),
        Expanded(child: AppButton('QR code', icon: Icons.qr_code_2_rounded, small: true, style: BtnStyle.ghost, onTap: () => _qr(context))),
      ]),
    ]);
  }

  void _qr(BuildContext context) => showSheet(
        context,
        Column(children: [
          const H2('Scan to leave a video'),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: QrImageView(data: link, size: 190, padding: EdgeInsets.zero, backgroundColor: Colors.white, errorCorrectionLevel: QrErrorCorrectLevel.M),
          ),
          const SizedBox(height: 10),
          Muted(link, size: 12.5, maxLines: 1, align: TextAlign.center),
          const SizedBox(height: 10),
          const Muted('Print it for your van, invoices or counter.', size: 13),
          const SizedBox(height: 14),
          AppButton('Copy link', icon: Icons.copy_rounded, onTap: () {
            Clipboard.setData(ClipboardData(text: link));
            Navigator.pop(context);
            showMsg(context, 'Link copied');
          }),
        ]),
      );
}

class _Listing extends StatefulWidget {
  const _Listing();
  @override
  State<_Listing> createState() => _ListingState();
}

class _ListingState extends State<_Listing> {
  bool listed = PageDraft.listPublicly, requests = true;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const InfoBanner('Your free public listing lets customers find you in the ViewRec directory and send a request.', icon: Icons.travel_explore_rounded),
        const SizedBox(height: 14),
        AppCard(
          child: Column(children: [
            SwitchTile('Listed in the directory', listed, (v) => setState(() => listed = PageDraft.listPublicly = v)),
            Divider(color: C.border),
            SwitchTile('Show "Request" button', requests, (v) => setState(() => requests = v), subtitle: 'Leads arrive under Leads and Requests'),
          ]),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(children: [
            Tile(icon: Icons.category_rounded, title: 'Category', subtitle: PageDraft.category.isEmpty ? 'Not set' : PageDraft.category),
            Tile(icon: Icons.place_rounded, title: 'Where to find you', subtitle: [PageDraft.city, PageDraft.country].where((e) => e.isNotEmpty).join(', ').isEmpty ? 'Not set' : [PageDraft.city, PageDraft.country].where((e) => e.isNotEmpty).join(', ')),
            Tile(icon: Icons.info_outline_rounded, title: 'One line', subtitle: PageDraft.oneLine.isEmpty ? 'Not set' : PageDraft.oneLine),
            Tile(icon: Icons.workspace_premium_rounded, title: 'Pro badge', subtitle: 'Shown on Pro and above', iconColor: C.amber, divider: false, onTap: () => showMsg(context, 'The Pro badge appears on your public page automatically')),
          ]),
        ),
        const SizedBox(height: 14),
        AppButton('Edit listing', icon: Icons.edit_rounded, onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BusinessPageEditor()));
          if (mounted) setState(() {
            listed = PageDraft.listPublicly;
          });
        }),
      ]);
}

class _Embed extends StatefulWidget {
  const _Embed();
  @override
  State<_Embed> createState() => _EmbedState();
}

class _EmbedState extends State<_Embed> {
  int style = 0;
  bool subtitles = true;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H2('Show reviews on your website'),
        const SizedBox(height: 4),
        const Muted('Paste one snippet into your site. It updates itself as you approve new videos.', size: 13),
        const SizedBox(height: 14),
        Pills(const ['Wall', 'Carousel', 'Single video', 'Badge'], style, (i) => setState(() => style = i)),
        const SizedBox(height: 12),
        AppCard(
          child: Column(children: [
            Row(children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Container(
                    height: style == 2 || style == 3 ? 100 : 80 + i * 16.0,
                    margin: EdgeInsets.only(right: i < 2 ? 8 : 0),
                    decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [demoVideos()[i].hue, C.bg], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                        borderRadius: BorderRadius.circular(12)),
                    child: const Center(child: Icon(Icons.play_circle_outline_rounded, size: 26, color: Colors.white)),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            SwitchTile('Video subtitles', subtitles, (v) => setState(() => subtitles = v)),
          ]),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(rMd)),
          child: const Text('<script src="https://viewrec.com/embed.js"\n  data-business="demo" data-style="wall"></script>',
              style: TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.5)),
        ),
        const SizedBox(height: 12),
        AppButton('Copy embed code', icon: Icons.copy_rounded, onTap: () => showMsg(context, 'Embed code copied')),
        const SizedBox(height: 8),
        const Muted('0 embeds installed so far. Embeds, wall and subtitles are part of the Pro plan.', size: 12.5),
      ]);
}
