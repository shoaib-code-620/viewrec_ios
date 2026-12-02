import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/investor_data.dart';

void main() {
  test('a payment falls on the 15th, or the next business day when the 15th is a weekend', () {
    expect(paymentDate(2026, 12), DateTime(2026, 12, 15)); // a Tuesday
    expect(paymentDate(2026, 8), DateTime(2026, 8, 17)); // the 15th is a Saturday
    expect(paymentDate(2026, 11), DateTime(2026, 11, 16)); // the 15th is a Sunday
    for (var m = 1; m <= 36; m++) {
      final d = paymentDate(2026, m);
      expect(d.weekday, lessThan(6), reason: 'month $m is never on a weekend');
      expect(d.difference(DateTime(d.year, d.month, 15)).inDays, inInclusiveRange(0, 2));
    }
  });

  test('months past December roll into the next year', () {
    expect(paymentDate(2026, 13).year, 2027);
    expect(paymentDate(2026, 13).month, 1);
    expect(paymentDate(2026, 25).year, 2028);
  });

  test('the rate steps up from 10% to 12% to 15%', () {
    final deal = sampleDeals().first;
    expect(deal.rateForMonth(1), 0.10);
    expect(deal.rateForMonth(12), 0.10);
    expect(deal.rateForMonth(13), 0.12);
    expect(deal.rateForMonth(24), 0.12);
    expect(deal.rateForMonth(25), 0.15);
    expect(deal.rateForMonth(36), 0.15);
  });

  test('each payment is the principal times the yearly rate over twelve, to the cent', () {
    final s = sampleDeals().first.schedule(DateTime(2026, 12, 2));
    expect(s.length, 36);
    expect(s.first.amount, 416.67); // 50,000 x 10% / 12
    expect(s[12].amount, 500.0); // 50,000 x 12% / 12
    expect(s[24].amount, 625.0); // 50,000 x 15% / 12
    expect(s.map((p) => p.number), List.generate(36, (i) => i + 1));
  });

  test('statuses follow the dates: paid, upcoming, due soon, in grace, missed', () {
    final deal = sampleDeals().first; // 8 payments paid; the 9th is due on 15 December 2026
    PayStatus at(DateTime today) => deal.schedule(today)[8].status;
    expect(at(DateTime(2026, 12, 2)), PayStatus.upcoming, reason: '13 days before');
    expect(at(DateTime(2026, 12, 8)), PayStatus.dueSoon, reason: 'a week before');
    expect(at(DateTime(2026, 12, 15)), PayStatus.dueSoon, reason: 'on the day');
    expect(at(DateTime(2026, 12, 20)), PayStatus.grace, reason: 'five days of grace');
    expect(at(DateTime(2026, 12, 21)), PayStatus.missed, reason: 'grace is over');
    expect(deal.schedule(DateTime(2026, 12, 2)).first.status, PayStatus.paid);
  });

  test('paid to date, what is left and the next payment add up', () {
    final deal = sampleDeals().first;
    final today = DateTime(2026, 12, 2);
    expect(deal.paidToDate(today), closeTo(8 * 416.67, 0.001));
    final all = deal.schedule(today).fold(0.0, (a, p) => a + p.amount);
    expect(deal.paidToDate(today) + deal.remainingInterest(today), closeTo(all, 0.001));
    expect(deal.nextPayment(today)!.number, 9);
    expect(deal.maturity.year, 2029);
  });

  test('uploads to the data room are off, so identity and tax documents are never kept on the phone', () {
    expect(kInvestorUploadsEnabled, false);
    expect(sampleDocs.length, 3);
  });
}
