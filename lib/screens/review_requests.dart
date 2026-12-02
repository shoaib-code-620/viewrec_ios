import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../async_view.dart';
import '../motion.dart';
import '../shell.dart';
import '../theme.dart';
import '../web_data.dart';
import '../widgets.dart';

/// Review access requests: people from your public page who ask to leave a review. Approve to send them a recording link.
class ReviewRequestsScreen extends StatelessWidget {
  const ReviewRequestsScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncView<List<ReviewAccessRequest>>(
        load: webRepo.reviewRequests,
        builder: (context, list, refresh) => RefreshIndicator(color: C.primary, onRefresh: refresh, child: _Body(initial: list)),
      );
}

class _Body extends StatefulWidget {
  final List<ReviewAccessRequest> initial;
  const _Body({required this.initial});
  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  late final list = List.of(widget.initial);
  int tab = 0; // Waiting, Decided, Sent links
  List<ReviewLink>? links;

  @override
  void initState() {
    super.initState();
    webRepo.reviewLinks().then((l) {
      if (mounted) setState(() => links = l);
    }).catchError((_) {
      if (mounted) setState(() => links = []);
    });
  }

  /// "Send a review link": the business enters who it is for, gets their personal link, and sends it by text, email or WhatsApp.
  void _sendLink() {
    final name = TextEditingController(), contact = TextEditingController();
    ReviewLink? made;
    var busy = false;
    String? error;
    showSheet(
      context,
      StatefulBuilder(
        builder: (ctx, set) {
          if (made != null) {
            final l = made!;
            return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                GlossIcon(Icons.check_circle_rounded, C.green, size: 40),
                const SizedBox(width: 12),
                Expanded(child: H2('Link ready for ${l.name.split(' ').first}')),
              ]),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(14)),
                child: Text(l.link, style: TextStyle(fontFamily: 'monospace', fontSize: 12.5, color: C.text, height: 1.4)),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: AppButton('Text', icon: Icons.sms_rounded, small: true, onTap: () => shareReviewLink(context, 'sms', name: l.name, link: l.link))),
                const SizedBox(width: 8),
                Expanded(child: AppButton('Email', icon: Icons.mail_rounded, small: true, onTap: () => shareReviewLink(context, 'email', name: l.name, link: l.link))),
                const SizedBox(width: 8),
                Expanded(child: AppButton('WhatsApp', icon: Icons.chat_rounded, small: true, onTap: () => shareReviewLink(context, 'whatsapp', name: l.name, link: l.link))),
              ]),
              const SizedBox(height: 8),
              AppButton('Copy link', icon: Icons.copy_rounded, small: true, style: BtnStyle.ghost, onTap: () async {
                await Clipboard.setData(ClipboardData(text: l.link));
                if (context.mounted) showMsg(context, 'Link copied');
              }),
            ]);
          }
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const H2('Send a review link'),
            const SizedBox(height: 6),
            const Muted('Give us who it is for. They get their own link to leave a review, and you can see when they open it.', size: 13),
            const SizedBox(height: 14),
            Field('Their name', controller: name, hint: 'Maya Brooks'),
            Field('Phone or email', controller: contact, hint: 'maya@example.com', keyboard: TextInputType.emailAddress),
            if (error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(error!, style: TextStyle(color: C.rec, fontSize: 13))),
            AppButton(busy ? 'Creating...' : 'Create link', icon: Icons.link_rounded, loading: busy, onTap: busy
                ? null
                : () async {
                    set(() {
                      busy = true;
                      error = null;
                    });
                    try {
                      final l = await webRepo.createReviewLink(name: name.text.trim(), contact: contact.text.trim());
                      if (mounted) setState(() => links = [l, ...?links]);
                      set(() => made = l);
                    } catch (e) {
                      set(() {
                        busy = false;
                        error = e.toString().replaceFirst('Exception: ', '');
                      });
                    }
                  }),
          ]);
        },
      ),
    );
  }

  Future<void> _decide(ReviewAccessRequest r, bool approve) async {
    final prev = r.status;
    setState(() => r.status = approve ? 'approved' : 'declined');
    try {
      await webRepo.decideReviewRequest(r.id, approve: approve);
      if (!mounted) return;
      if (approve) {
        showSuccess(context, 'Link sent to ${r.name.split(' ').first}');
      } else {
        showMsg(context, '${r.name} declined');
      }
    } catch (_) {
      if (mounted) {
        setState(() => r.status = prev);
        showMsg(context, "Couldn't update that. Try again.");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = list.where((r) => tab == 0 ? r.status == 'pending' : r.status != 'pending').toList();
    final waiting = list.where((r) => r.status == 'pending').length;
    return AppPage(reveal: false, children: [
      const Muted('People who found you in the directory and asked to leave a review. Approve to send them a link to record.').reveal(context, 0),
      const SizedBox(height: 14),
      AppButton('Send a review link', icon: Icons.send_rounded, small: true, onTap: _sendLink).reveal(context, 1),
      const SizedBox(height: 12),
      Pills(['Waiting${waiting > 0 ? ' ($waiting)' : ''}', 'Decided', 'Sent links'], tab, (i) => setState(() => tab = i)).reveal(context, 1),
      const SizedBox(height: 14),
      if (tab == 2) ...[
        if (links == null) const Muted('Loading...', size: 13),
        if (links != null && links!.isEmpty) const EmptyState(Icons.send_rounded, 'No links sent yet', 'Send one and you will see here when it is opened and reviewed.'),
        for (final l in links ?? const <ReviewLink>[])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              child: Row(children: [
                Avatar(l.name, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Muted('${l.contact} · ${l.when}', size: 12.5, maxLines: 1),
                  ]),
                ),
                Text(switch (l.status) { 'reviewed' => 'Reviewed', 'opened' => 'Opened', _ => 'Sent' },
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: l.status == 'reviewed' ? C.green : l.status == 'opened' ? C.primary : C.muted)),
              ]),
            ),
          ),
        const SizedBox(height: 80),
      ] else if (shown.isEmpty) EmptyState(Icons.how_to_reg_rounded, tab == 0 ? 'No requests waiting' : 'Nothing decided yet', 'New requests from your public page show up here.'),
      if (tab != 2)
      for (var i = 0; i < shown.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Avatar(shown[i].name, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(shown[i].name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Muted('${shown[i].email} · ${shown[i].when}', size: 12.5, maxLines: 1),
                  ]),
                ),
                if (shown[i].status != 'pending') StatusBadge(shown[i].status == 'approved' ? 'approved' : 'skipped'),
              ]),
              const SizedBox(height: 10),
              Text(shown[i].message, style: TextStyle(color: C.muted, fontSize: 14, height: 1.4)),
              if (shown[i].status == 'pending') ...[
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: AppButton('Approve', icon: Icons.check_rounded, small: true, onTap: () => _decide(shown[i], true))),
                  const SizedBox(width: 8),
                  Expanded(child: AppButton('Decline', small: true, style: BtnStyle.ghost, onTap: () => _decide(shown[i], false))),
                ]),
              ],
            ]),
          ),
        ).reveal(context, 2 + i, 0.08),
      const SizedBox(height: 80),
    ]);
  }
}
