import 'package:flutter_test/flutter_test.dart';
import 'package:Tajirika/core/services/sms_service.dart';
// import 'package:app/lib/core/services/sms_service.dart';

// ── Real SMS samples from Ivan's phone (Nov 2026) ─────────────────────────
// These are the exact formats Safaricom sends. Tests must pass on these.

void main() {
  // ── Send money ──────────────────────────────────────────────────────────
  group('send_money', () {
    test('parses a standard P2P send', () {
      const body =
          'UKC5E24RRX Confirmed. Ksh170.00 sent to grace  amoi 0717542074 '
          'on 12/11/26 at 6:14 PM. New M-PESA balance is Ksh664.05. '
          'Transaction cost, Ksh7.00.  Amount you can transact within the '
          'day is 498,064.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'send_money');
      expect(r.amount,          170.00);
      expect(r.balanceAfter,    664.05);
      expect(r.isDebit,         true);
      expect(r.receiptNo,       'UKC5E24RRX');
      expect(r.merchantId,      '0717542074');
      expect(r.merchantName.toLowerCase(), contains('grace'));
      expect(r.timestamp.day,   12);
      expect(r.timestamp.month, 11);
      expect(r.timestamp.year,  2026);
      expect(r.timestamp.hour,  18); // 6 PM
    });

    test('parses a second P2P send with different amount', () {
      const body =
          'UK55E18ROT Confirmed. Ksh110.00 sent to grace  amoi 0717542074 '
          'on 5/11/26 at 6:12 PM. New M-PESA balance is Ksh0.00. '
          'Transaction cost, Ksh7.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'send_money');
      expect(r.amount,       110.00);
      expect(r.balanceAfter, 0.00);
      expect(r.receiptNo,    'UK55E18ROT');
    });

    test('parses a send to Moses Ogola', () {
      const body =
          'UJR5E029TP Confirmed. Ksh130.00 sent to MOSES  OGOLA 0708015501 '
          'on 27/10/26 at 1:56 PM. New M-PESA balance is Ksh0.00. '
          'Transaction cost, Ksh7.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'send_money');
      expect(r.amount,       130.00);
      expect(r.merchantId,   '0708015501');
      expect(r.merchantName.toLowerCase(), contains('moses'));
    });
  });

  // ── Buy goods ───────────────────────────────────────────────────────────
  group('buy_goods', () {
    test('parses a Naivas till payment', () {
      const body =
          "UKB2C1V5ZU Confirmed. Ksh106.00 paid to NAIVAS LANG'ATA. "
          'on 11/11/26 at 1:17 PM.New M-PESA balance is Ksh3,255.81. '
          'Transaction cost, Ksh0.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'buy_goods');
      expect(r.amount,       106.00);
      expect(r.balanceAfter, 3255.81);
      expect(r.isDebit,      true);
      expect(r.merchantName.toUpperCase(), contains('NAIVAS'));
    });

    test('parses a Strathmore catering payment', () {
      const body =
          'UKA5E1TUVV Confirmed. Ksh135.00 paid to STRATHMORE UNIVERSITY '
          'CATERING DEPARTMENT. on 10/11/26 at 10:34 AM.New M-PESA balance '
          'is Ksh3,411.81. Transaction cost, Ksh0.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'buy_goods');
      expect(r.amount,       135.00);
      expect(r.merchantName.toUpperCase(), contains('STRATHMORE'));
    });

    test('parses a Wrapped Foods payment', () {
      const body =
          'UJV5E0JFQZ Confirmed. Ksh260.00 paid to WRAPPED FOODS. '
          'on 31/10/26 at 10:21 AM.New M-PESA balance is Ksh0.00. '
          'Transaction cost, Ksh0.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'buy_goods');
      expect(r.amount,       260.00);
      expect(r.merchantName.toUpperCase(), contains('WRAPPED'));
    });

    test('parses a DAD LANGATA payment', () {
      const body =
          'UK25E0VY8G Confirmed. Ksh599.00 paid to DAD LANGATA. '
          'on 2/11/26 at 10:13 PM.New M-PESA balance is Ksh1,583.51. '
          'Transaction cost, Ksh0.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'buy_goods');
      expect(r.amount,       599.00);
      expect(r.balanceAfter, 1583.51);
    });
  });

  // ── Receive money ───────────────────────────────────────────────────────
  group('receive_money', () {
    test('parses a receive from Rose Musila', () {
      const body =
          'UKB2C1V5ZU Confirmed.You have received Ksh1,795.00 from '
          'ROSE  MUSILA 0718***994 on 11/11/26 at 12:46 PM  '
          'New M-PESA balance is Ksh3,361.81.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'receive_money');
      expect(r.amount,       1795.00);
      expect(r.balanceAfter, 3361.81);
      expect(r.isDebit,      false);
      expect(r.merchantId,   '0718***994');
      expect(r.merchantName.toUpperCase(), contains('ROSE'));
    });

    test('parses a receive from Lee Mark Nyoike (business till)', () {
      const body =
          'UK35E0X9IT Confirmed.You have received Ksh3,940.00 from '
          'Lee Mark Nyoike 6361826 on 3/11/26 at 11:42 AM '
          'New M-PESA balance is Ksh5,454.17.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'receive_money');
      expect(r.amount,       3940.00);
      expect(r.balanceAfter, 5454.17);
      expect(r.isDebit,      false);
    });

    test('parses a large receive from Rose Musila', () {
      const body =
          'UK92C1MZ62 Confirmed.You have received Ksh5,060.00 from '
          'ROSE  MUSILA 0718***994 on 9/11/26 at 4:28 PM  '
          'New M-PESA balance is Ksh5,060.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'receive_money');
      expect(r.amount,       5060.00);
      expect(r.balanceAfter, 5060.00);
    });
  });

  // ── Paybill ─────────────────────────────────────────────────────────────
  group('paybill', () {
    test('parses a Springreen Stima electricity payment', () {
      const body =
          'UJS5E056LF Confirmed. Ksh200.00 sent to SPRINGREEN STIMA ACCOUNT '
          'for account 47001242420 on 28/10/26 at 7:47 AM '
          'New M-PESA balance is Ksh437.02. Transaction cost, Ksh5.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'paybill');
      expect(r.amount,       200.00);
      expect(r.balanceAfter, 437.02);
      expect(r.isDebit,      true);
      expect(r.merchantName.toUpperCase(), contains('SPRINGREEN'));
    });

    test('parses a Parklands Sports Club subscription', () {
      const body =
          'UK85E1LLSZ Confirmed. Ksh150.00 sent to Parklands Sports Club Subs '
          'for account M2626 on 8/11/26 at 2:29 PM New M-PESA balance is '
          'Ksh0.00. Transaction cost, Ksh5.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'paybill');
      expect(r.amount,       150.00);
      expect(r.balanceAfter, 0.00);
      expect(r.merchantName.toLowerCase(), contains('parklands'));
    });

    test('parses a Kaps Parking payment', () {
      const body =
          'UK65E1D61A Confirmed. Ksh50.00 sent to Kaps Parking  Gateway '
          'for account 2524863435 on 6/11/26 at 5:47 PM New M-PESA balance '
          'is Ksh0.00. Transaction cost, Ksh0.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'paybill');
      expect(r.amount, 50.00);
      expect(r.merchantName.toLowerCase(), contains('kaps'));
    });
  });

  // ── Data bundles ────────────────────────────────────────────────────────
  group('data_bundle', () {
    test('parses a Safaricom data bundle purchase', () {
      const body =
          'UKC5E22DC7 Confirmed. Ksh20.00 sent to SAFARICOM DATA BUNDLES '
          'for account SAFARICOM DATA BUNDLES on 12/11/26 at 8:37 AM. '
          'New M-PESA balance is Ksh2,450.05. Transaction cost, Ksh0.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'data_bundle');
      expect(r.amount,       20.00);
      expect(r.balanceAfter, 2450.05);
      expect(r.isDebit,      true);
      expect(r.merchantId,   '4093441');
    });
  });

  // ── Savings deposit ─────────────────────────────────────────────────────
  group('savings_deposit', () {
    test('parses a Ziidi savings deposit', () {
      const body =
          'UK35E0XAYV Confirmed. Ksh3,900.00 sent to ZIIDI on 3/11/26 '
          'at 11:43 AM New M-PESA balance is Ksh1,554.17. '
          'Transaction cost, Ksh0.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'savings_deposit');
      expect(r.amount,       3900.00);
      expect(r.balanceAfter, 1554.17);
      expect(r.isDebit,      true);
      expect(r.merchantId,   '4145555');
      expect(r.merchantName, 'ZIIDI');
    });
  });

  // ── Card / GlobalPay ────────────────────────────────────────────────────
  group('card_globalpay', () {
    test('parses an Apple subscription via M-PESA CARD', () {
      const body =
          'UKB5E21163 Confirmed. Ksh469.76 sent to M-PESA CARD for account '
          'APPLE.COM/BILL           ITUNES.COM   IE on 11/11/26 at 7:31 PM '
          'New M-PESA balance is Ksh2,647.05. Transaction cost, Ksh0.00.';

      final r = MpesaSmsParser.parse(body);

      expect(r, isNotNull);
      expect(r!.transactionType, 'paybill');
      expect(r.amount,       469.76);
      expect(r.balanceAfter, 2647.05);
      expect(r.isDebit,      true);
      expect(r.merchantId,   '903470');
    });
  });

  // ── Timestamp parsing ───────────────────────────────────────────────────
  group('timestamp', () {
    test('correctly parses 6:14 PM as 18:14', () {
      const body =
          'UKC5E24RRX Confirmed. Ksh170.00 sent to grace  amoi 0717542074 '
          'on 12/11/26 at 6:14 PM. New M-PESA balance is Ksh664.05.';

      final r = MpesaSmsParser.parse(body);
      expect(r!.timestamp.hour,   18);
      expect(r.timestamp.minute,  14);
    });

    test('correctly parses 8:37 AM as 08:37', () {
      const body =
          'UKC5E22DC7 Confirmed. Ksh20.00 sent to SAFARICOM DATA BUNDLES '
          'for account SAFARICOM DATA BUNDLES on 12/11/26 at 8:37 AM. '
          'New M-PESA balance is Ksh2,450.05.';

      final r = MpesaSmsParser.parse(body);
      expect(r!.timestamp.hour,   8);
      expect(r.timestamp.minute,  37);
    });

    test('correctly parses 12:46 PM as 12:46 (not 24:46)', () {
      const body =
          'UKB2C1V5ZU Confirmed.You have received Ksh1,795.00 from '
          'ROSE  MUSILA 0718***994 on 11/11/26 at 12:46 PM  '
          'New M-PESA balance is Ksh3,361.81.';

      final r = MpesaSmsParser.parse(body);
      expect(r!.timestamp.hour,   12);
      expect(r.timestamp.minute,  46);
    });

    test('correctly parses day/month/year from DD/MM/YY', () {
      const body =
          'UJS5E056LF Confirmed. Ksh200.00 sent to SPRINGREEN STIMA ACCOUNT '
          'for account 47001242420 on 28/10/26 at 7:47 AM '
          'New M-PESA balance is Ksh437.02.';

      final r = MpesaSmsParser.parse(body);
      expect(r!.timestamp.day,   28);
      expect(r.timestamp.month,  10);
      expect(r.timestamp.year,   2026);
    });
  });

  // ── Amount parsing ──────────────────────────────────────────────────────
  group('amount_parsing', () {
    test('parses amount with comma separator correctly', () {
      const body =
          'UK35E0X9IT Confirmed.You have received Ksh3,940.00 from '
          'Lee Mark Nyoike 6361826 on 3/11/26 at 11:42 AM '
          'New M-PESA balance is Ksh5,454.17.';

      final r = MpesaSmsParser.parse(body);
      expect(r!.amount,       3940.00);
      expect(r.balanceAfter,  5454.17);
    });

    test('parses a zero balance correctly', () {
      const body =
          'UJV5E0JFQZ Confirmed. Ksh260.00 paid to WRAPPED FOODS. '
          'on 31/10/26 at 10:21 AM.New M-PESA balance is Ksh0.00.';

      final r = MpesaSmsParser.parse(body);
      expect(r!.balanceAfter, 0.00);
    });
  });

  // ── toJson ───────────────────────────────────────────────────────────────
  group('toJson', () {
    test('produces all required fields for the backend sync endpoint', () {
      const body =
          'UKC5E24RRX Confirmed. Ksh170.00 sent to grace  amoi 0717542074 '
          'on 12/11/26 at 6:14 PM. New M-PESA balance is Ksh664.05.';

      final r = MpesaSmsParser.parse(body)!;
      final j = r.toJson();

      expect(j.containsKey('receipt_no'),       true);
      expect(j.containsKey('timestamp'),         true);
      expect(j.containsKey('merchant_name'),     true);
      expect(j.containsKey('merchant_id'),       true);
      expect(j.containsKey('transaction_type'),  true);
      expect(j.containsKey('amount'),            true);
      expect(j.containsKey('balance_after'),     true);
      expect(j.containsKey('is_debit'),          true);
      expect(j.containsKey('details'),           true);

      expect(j['receipt_no'],       'UKC5E24RRX');
      expect(j['transaction_type'], 'send_money');
      expect(j['amount'],           170.00);
      expect(j['is_debit'],         true);
    });
  });

  // ── parseAll ─────────────────────────────────────────────────────────────
  group('parseAll', () {
    test('parses a list and skips non-M-Pesa messages', () {
      final bodies = [
        // Valid M-Pesa
        'UKC5E24RRX Confirmed. Ksh170.00 sent to grace  amoi 0717542074 '
            'on 12/11/26 at 6:14 PM. New M-PESA balance is Ksh664.05.',
        // Non-M-Pesa — should be ignored
        'Your OTP is 123456. Do not share this with anyone.',
        // Valid M-Pesa
        'UKB2C1V5ZU Confirmed.You have received Ksh1,795.00 from '
            'ROSE  MUSILA 0718***994 on 11/11/26 at 12:46 PM  '
            'New M-PESA balance is Ksh3,361.81.',
        // Promotional Safaricom — should be ignored
        'Get 40 minutes for just Ksh 20! Dial *544# to buy.',
      ];

      final results = MpesaSmsParser.parseAll(bodies);

      expect(results.length, 2);
      expect(results[0].transactionType, 'send_money');
      expect(results[1].transactionType, 'receive_money');
    });

    test('returns empty list for all non-M-Pesa messages', () {
      final bodies = [
        'Your OTP is 123456.',
        'Get 40 minutes for Ksh20.',
        'You do not have an active data bundle.',
      ];
      expect(MpesaSmsParser.parseAll(bodies), isEmpty);
    });

    test('handles empty list gracefully', () {
      expect(MpesaSmsParser.parseAll([]), isEmpty);
    });
  });

  // ── Null / invalid inputs ────────────────────────────────────────────────
  group('invalid_input', () {
    test('returns null for a non-M-Pesa message', () {
      expect(MpesaSmsParser.parse('Your OTP is 123456.'), isNull);
    });

    test('returns null for a Safaricom promotional message', () {
      expect(
        MpesaSmsParser.parse('Get 40 minutes for just Ksh 20! Dial *544#.'),
        isNull,
      );
    });

    test('returns null for an empty string', () {
      expect(MpesaSmsParser.parse(''), isNull);
    });

    test('returns null for a message with Confirmed but no M-PESA balance', () {
      expect(
        MpesaSmsParser.parse('Confirmed. Your order has been placed.'),
        isNull,
      );
    });
  });
}