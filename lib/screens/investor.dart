import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../investor_data.dart';
import '../motion.dart';
import '../theme.dart';
import '../widgets.dart';

/// The date the sample deals are shown as of, so the screen reads the same every time.
final DateTime kInvestorSampleToday = DateTime(2026, 12, 2);

String _money(double v) {
  final negative = v < 0;
  final fixed = v.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  final cents = parts[1] == '00' ? '' : '.${parts[1]}';
  return '${negative ? '-' : ''}\$$whole$cents';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String _pct(double r) => '${(r * 100).toStringAsFixed(r * 100 % 1 == 0 ? 0 : 1)}%';

/// Investor dashboard for people who lent money to ViewRec through a promissory note (not equity).
/// Sample data only: it shows how the real dashboard would look on a phone.
class InvestorScreen extends StatefulWidget {
  const InvestorScreen({super.key});
  @override
  State<InvestorScreen> createState() => _InvestorScreenState();
}

class _InvestorScreenState extends State<InvestorScreen> {
  static const _tabs = ['Overview', 'Payments', 'Benefits', 'Data room', 'Deal terms'];
  final deals = sampleDeals();
  int tab = 0;
  int dealIndex = 0;
  bool admin = false;
  int payFilter = 0; // All, Paid, Coming up

  InvestorDeal get deal => deals[dealIndex];
  DateTime get today => kInvestorSampleToday;

  @override
  Widget build(BuildContext context) {
    final body = switch (tab) {
      0 => _overview(),
      1 => _payments(),
      2 => _benefits(),
      3 => _dataRoom(),
      _ => _terms(),
    };
    return AppPage(reveal: false, children: [
      const Muted('For people who lent money to ViewRec through a promissory note. This is a loan, not equity.').reveal(context, 0),
      const SizedBox(height: 12),
      const InfoBanner('Sample data. This shows how the investor dashboard will look. The numbers are not real.', icon: Icons.science_outlined).reveal(context, 1),
      const SizedBox(height: 12),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SwitchTile('Admin preview', admin, (v) => setState(() {
                admin = v;
                if (!v) dealIndex = 0;
              }), subtitle: 'Staff only. See every investor\'s deal. An investor only ever sees their own.'),
          if (admin) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < deals.length; i++) AppChip(deals[i].investor, active: dealIndex == i, onTap: () => setState(() => dealIndex = i)),
            ]),
          ],
        ]),
      ).reveal(context, 2),
      const SizedBox(height: 12),
      _who(),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var i = 0; i < _tabs.length; i++) Padding(padding: const EdgeInsets.only(right: 8), child: AppChip(_tabs[i], active: tab == i, onTap: () => setState(() => tab = i))),
        ]),
      ),
      const SizedBox(height: 14),
      body,
      const SizedBox(height: 80),
    ]);
  }

  Widget _who() => AppCard(
        child: Row(children: [
          Avatar(deal.investor, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(deal.investor, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Muted('${deal.company} · ${deal.note}', size: 12.5),
            ]),
          ),
        ]),
      );

  // ------------------------------------------------------------------ Overview
  Widget _kpi(IconData icon, String label, String value, String sub, Color color) => Expanded(
        child: AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GlossIcon(icon, color, size: 32),
            const SizedBox(height: 10),
            Muted(label, size: 12),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20))),
            const SizedBox(height: 2),
            Muted(sub, size: 11.5, maxLines: 2),
          ]),
        ),
      );

  Widget _overview() {
    final schedule = deal.schedule(today);
    final next = deal.nextPayment(today);
    final paidMonths = schedule.where((p) => p.status == PayStatus.paid).length;
    final month = (paidMonths + 1).clamp(1, deal.termMonths);
    final coming = schedule.where((p) => p.status != PayStatus.paid).take(3).toList();
    final chart = schedule; // the whole note, so the steps up in the rate show
    final peak = chart.map((p) => p.amount).reduce((a, b) => a > b ? a : b);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        _kpi(Icons.account_balance_rounded, 'Invested', _money(deal.principal), 'Note of ${deal.termMonths} months', C.primary),
        const SizedBox(width: 12),
        _kpi(Icons.payments_rounded, 'Paid to date', _money(deal.paidToDate(today)), '$paidMonths of ${deal.termMonths} payments', C.green),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        _kpi(Icons.event_rounded, 'Next payment', next == null ? 'None' : _money(next.amount), next == null ? 'All paid' : 'Due ${_date(next.dueDate)}', C.amber),
        const SizedBox(width: 12),
        _kpi(Icons.trending_up_rounded, 'Current rate', _pct(deal.rateForMonth(month)), 'A year, paid monthly', C.primary),
      ]),
      const SectionHeader('Monthly return'),
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Muted('Each bar is one payment. It rises as the rate steps up.', size: 12.5)),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 130,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final p in chart)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 0.6),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Container(
                        height: 100 * p.amount / peak,
                        decoration: BoxDecoration(
                          color: p.status == PayStatus.paid ? C.primary : C.primary.withValues(alpha: 0.28),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // A label under every sixth bar, so it stays readable.
                      SizedBox(height: 12, child: (p.number - 1) % 6 == 0 ? OverflowBox(maxWidth: 40, child: Text(_months[p.dueDate.month - 1], style: TextStyle(fontSize: 9.5, color: C.muted))) : null),
                    ]),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: C.primary, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            const Muted('Paid', size: 12),
            const SizedBox(width: 14),
            Container(width: 10, height: 10, decoration: BoxDecoration(color: C.primary.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            const Muted('Coming up', size: 12),
          ]),
        ]),
      ),
      const SectionHeader('Deal timeline'),
      AppCard(child: _timeline()),
      const SectionHeader('Upcoming dues'),
      if (coming.isEmpty)
        const AppCard(child: Muted('Nothing due. Every payment has been made.', size: 13.5))
      else
        for (final p in coming) Padding(padding: const EdgeInsets.only(bottom: 10), child: _paymentCard(p)),
    ]);
  }

  Widget _timeline() {
    final schedule = deal.schedule(today);
    final steps = <(String, String, bool)>[
      ('Note signed', _date(deal.start), true),
      ('First payment', _date(schedule.first.dueDate), schedule.first.status == PayStatus.paid),
      for (final t in deal.tiers.skip(1)) ('Rate rises to ${_pct(t.annualRate)}', 'From payment ${t.fromMonth}, ${_date(schedule[t.fromMonth - 1].dueDate)}', schedule[t.fromMonth - 1].status == PayStatus.paid),
      ('Note matures', _date(deal.maturity), false),
    ];
    return Column(children: [
      for (var i = 0; i < steps.length; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Column(children: [
              Container(
                width: 14,
                height: 14,
                margin: const EdgeInsets.only(top: 3),
                decoration: BoxDecoration(shape: BoxShape.circle, color: steps[i].$3 ? C.green : C.surface2, border: Border.all(color: steps[i].$3 ? C.green : C.border, width: 2)),
              ),
              if (i < steps.length - 1) Expanded(child: Container(width: 2, color: C.border)),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(steps[i].$1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  Muted(steps[i].$2, size: 12.5),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }

  // ------------------------------------------------------------------ Payments
  (String, Color) _statusLabel(PayStatus s) => switch (s) {
        PayStatus.paid => ('Paid', C.green),
        PayStatus.dueSoon => ('Due soon', C.amber),
        PayStatus.grace => ('In grace period', C.amber),
        PayStatus.missed => ('Missed', C.rec),
        PayStatus.upcoming => ('Upcoming', C.muted),
      };

  Widget _paymentCard(Payment p) {
    final (label, color) = _statusLabel(p.status);
    return AppCard(
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
          child: Text('${p.number}', style: TextStyle(fontWeight: FontWeight.w800, color: color)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_money(p.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            Muted('Due ${_date(p.dueDate)} · ${_pct(p.annualRate)} a year', size: 12.5),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
          child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
    );
  }

  String _csv(List<Payment> list) {
    final b = StringBuffer('Number,Due date,Amount,Yearly rate,Status\n');
    for (final p in list) {
      b.writeln('${p.number},${p.dueDate.toIso8601String().substring(0, 10)},${p.amount.toStringAsFixed(2)},${(p.annualRate * 100).toStringAsFixed(1)}%,${_statusLabel(p.status).$1}');
    }
    return b.toString();
  }

  Widget _payments() {
    final all = deal.schedule(today);
    final shown = all.where((p) => payFilter == 0 || (payFilter == 1 ? p.status == PayStatus.paid : p.status != PayStatus.paid)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Wrap(spacing: 8, children: [
          for (final (i, l) in ['All', 'Paid', 'Coming up'].indexed) AppChip(l, active: payFilter == i, onTap: () => setState(() => payFilter = i)),
        ])),
      ]),
      const SizedBox(height: 10),
      AppButton('Export CSV', icon: Icons.download_rounded, small: true, style: BtnStyle.ghost, onTap: () async {
        await Clipboard.setData(ClipboardData(text: _csv(all)));
        if (mounted) showMsg(context, 'The schedule is copied as CSV. Paste it into a spreadsheet.');
      }),
      const SizedBox(height: 12),
      for (final p in shown) Padding(padding: const EdgeInsets.only(bottom: 10), child: _paymentCard(p)),
    ]);
  }

  // ------------------------------------------------------------------ Benefits
  Widget _benefits() => Column(children: [
        for (final b in sampleBenefits)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                GlossIcon(b.title.contains('Plan') ? Icons.workspace_premium_rounded : Icons.card_giftcard_rounded, C.primary, size: 42),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(b.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(color: (b.status == 'active' ? C.green : C.amber).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
                        child: Text(b.status == 'active' ? 'Active' : 'Scheduled', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: b.status == 'active' ? C.green : C.amber)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Muted(b.detail, size: 13),
                  ]),
                ),
              ]),
            ),
          ),
      ]);

  // ------------------------------------------------------------------ Data room
  Widget _dataRoom() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Muted('Three documents are needed to keep your deal in good standing.', size: 13.5),
        const SizedBox(height: 12),
        for (final d in sampleDocs)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.description_rounded, color: C.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                  StatusBadge(switch (d.state) { 'approved' => 'approved', 'uploaded' => 'pending', _ => 'skipped' }),
                ]),
                const SizedBox(height: 6),
                Muted(d.why, size: 13),
                const SizedBox(height: 4),
                Muted(switch (d.state) { 'approved' => 'Checked by ViewRec', 'uploaded' => 'Waiting to be checked', _ => 'Not sent yet' }, size: 12),
              ]),
            ),
          ),
        AppButton('Upload a document', icon: Icons.upload_file_rounded, style: BtnStyle.ghost, onTap: kInvestorUploadsEnabled ? () {} : null),
        const SizedBox(height: 10),
        const InfoBanner('Uploads are switched off in the app for now. Identity and tax documents must not be kept on a phone, so they will go to secure storage once it is connected.', icon: Icons.lock_rounded),
      ]);

  // ------------------------------------------------------------------ Deal terms
  Widget _terms() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const InfoBanner('Sample terms. The real deal terms and legal wording from the website will be added here exactly as written.', icon: Icons.science_outlined),
        const SectionHeader('Rate tiers'),
        for (final t in deal.tiers)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              child: Row(children: [
                Container(
                  width: 56,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(14)),
                  child: Text(_pct(t.annualRate), style: TextStyle(fontWeight: FontWeight.w800, color: C.primary, fontSize: 16)),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text('From payment ${t.fromMonth} onward, a year, paid monthly', style: const TextStyle(fontSize: 14, height: 1.35))),
              ]),
            ),
          ),
        const SectionHeader('Payment dates'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _rule(Icons.event_rounded, 'Paid on the 15th of each month, or the next business day when the 15th is a weekend.'),
            _rule(Icons.hourglass_bottom_rounded, '${deal.graceDays} days of grace after the due date.'),
            _rule(Icons.warning_amber_rounded, 'After the grace period a payment counts as missed. The exact consequences are in the legal conditions below.'),
          ]),
        ),
        const SectionHeader('Legal conditions'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.gavel_rounded, color: C.muted),
              const SizedBox(width: 10),
              const Expanded(child: Text('Promissory note terms', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            ]),
            const SizedBox(height: 8),
            const Muted('The legal wording from the website goes here, word for word, with its section numbers. It is not written in the app yet.', size: 13.5),
          ]),
        ),
      ]);

  Widget _rule(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: C.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.4))),
        ]),
      );
}
