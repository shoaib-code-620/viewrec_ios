/// Investor dashboard: sample deals and the payment schedule logic. This is the app's own sample data, not a real source.
/// The terms here (rate tiers, grace period, wording) are placeholders for the layout. The real terms come from the website's deal terms.
library;

/// How far a payment is: paid, due soon, in its grace period, missed, or still ahead.
enum PayStatus { paid, dueSoon, grace, missed, upcoming }

/// One row of the payment schedule.
class Payment {
  final int number;
  final DateTime dueDate;
  final double amount;
  final double annualRate;
  final PayStatus status;
  const Payment({required this.number, required this.dueDate, required this.amount, required this.annualRate, required this.status});
}

/// A step up in the yearly rate. [fromMonth] is the first month of the deal it applies to (1 is the first month).
class RateTier {
  final int fromMonth;
  final double annualRate;
  const RateTier(this.fromMonth, this.annualRate);
}

class InvestorDeal {
  final String id, investor, company, note;
  final double principal;
  final DateTime start;
  final int termMonths;
  final List<RateTier> tiers;
  /// Days after the due date before a payment counts as missed.
  final int graceDays;
  /// How many payments have actually been paid, counted from the first.
  final int paidCount;
  const InvestorDeal({
    required this.id,
    required this.investor,
    required this.company,
    required this.note,
    required this.principal,
    required this.start,
    required this.termMonths,
    required this.tiers,
    required this.graceDays,
    required this.paidCount,
  });

  /// The yearly rate in force during deal month [month] (1 is the first).
  double rateForMonth(int month) {
    var rate = tiers.first.annualRate;
    for (final t in tiers) {
      if (month >= t.fromMonth) rate = t.annualRate;
    }
    return rate;
  }

  /// The full schedule, one payment a month, with each one's status as of [today].
  List<Payment> schedule(DateTime today) {
    final out = <Payment>[];
    for (var i = 1; i <= termMonths; i++) {
      final rate = rateForMonth(i);
      final due = paymentDate(start.year, start.month + i);
      final amount = _round2(principal * rate / 12);
      out.add(Payment(number: i, dueDate: due, amount: amount, annualRate: rate, status: _statusOf(i, due, today)));
    }
    return out;
  }

  PayStatus _statusOf(int number, DateTime due, DateTime today) {
    final d = DateTime(today.year, today.month, today.day);
    if (number <= paidCount) return PayStatus.paid;
    if (d.isBefore(due.subtract(const Duration(days: 7)))) return PayStatus.upcoming;
    if (!d.isAfter(due)) return PayStatus.dueSoon;
    if (!d.isAfter(due.add(Duration(days: graceDays)))) return PayStatus.grace;
    return PayStatus.missed;
  }

  double paidToDate(DateTime today) => schedule(today).where((p) => p.status == PayStatus.paid).fold(0.0, (a, p) => a + p.amount);
  double remainingInterest(DateTime today) => schedule(today).where((p) => p.status != PayStatus.paid).fold(0.0, (a, p) => a + p.amount);

  /// The next payment that has not been paid, or null when every one is.
  Payment? nextPayment(DateTime today) {
    for (final p in schedule(today)) {
      if (p.status != PayStatus.paid) return p;
    }
    return null;
  }

  DateTime get maturity => paymentDate(start.year, start.month + termMonths);
}

double _round2(double v) => (v * 100).round() / 100;

/// The payment day for [month] of [year]: the 15th, or the next business day when the 15th is a Saturday or Sunday.
/// A month above 12 rolls into the next year. Public holidays are not counted.
DateTime paymentDate(int year, int month) {
  var d = DateTime(year, month, 15);
  while (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
    d = d.add(const Duration(days: 1));
  }
  return d;
}

/// What the investor receives apart from interest.
class Benefit {
  final String title, detail, status; // status: active | scheduled | paid
  const Benefit(this.title, this.detail, this.status);
}

/// One document in the data room. [state] is requested, uploaded or approved.
class DataRoomDoc {
  final String name, why, state;
  const DataRoomDoc(this.name, this.why, this.state);
}

/// Uploads to the data room are off in the app. Identity and tax documents must not be kept on a phone, so they stay switched off
/// until they go to secure server storage.
const bool kInvestorUploadsEnabled = false;

/// Three sample deals: an investor sees only their own, and the Admin preview can switch between all three.
List<InvestorDeal> sampleDeals() => [
      InvestorDeal(
        id: 'd1',
        investor: 'Alex Morgan',
        company: 'Morgan Family Office',
        note: 'Promissory note, signed in March.',
        principal: 50000,
        start: DateTime(2026, 3, 1),
        termMonths: 36,
        tiers: const [RateTier(1, 0.10), RateTier(13, 0.12), RateTier(25, 0.15)],
        graceDays: 5,
        paidCount: 8,
      ),
      InvestorDeal(
        id: 'd2',
        investor: 'Priya Shah',
        company: 'Shah Ventures',
        note: 'Promissory note, signed in May.',
        principal: 120000,
        start: DateTime(2026, 5, 1),
        termMonths: 36,
        tiers: const [RateTier(1, 0.10), RateTier(13, 0.12), RateTier(25, 0.15)],
        graceDays: 5,
        paidCount: 6,
      ),
      InvestorDeal(
        id: 'd3',
        investor: 'Daniel Okafor',
        company: 'Okafor Holdings',
        note: 'Promissory note, signed in October.',
        principal: 25000,
        start: DateTime(2026, 10, 1),
        termMonths: 24,
        tiers: const [RateTier(1, 0.10), RateTier(13, 0.12)],
        graceDays: 5,
        paidCount: 1,
      ),
    ];

const sampleBenefits = [
  Benefit('Free Pro Plus plan', 'Every investor gets ViewRec Pro Plus for the life of the note.', 'active'),
  Benefit('Goodwill payment', 'A one-off \$500 payment as a thank you for investing.', 'scheduled'),
];

const sampleDocs = [
  DataRoomDoc('Signed promissory note', 'The agreement between you and ViewRec.', 'approved'),
  DataRoomDoc('Identity verification', 'A photo ID, so payments go to the right person.', 'uploaded'),
  DataRoomDoc('Tax form', 'The form your country needs for interest payments.', 'requested'),
];
