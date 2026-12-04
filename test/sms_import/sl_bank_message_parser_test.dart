// Every message here is invented. They imitate the general shape of Sri Lankan
// bank and wallet alerts; none is a copy of a real one, so passing these tests
// does not show that any particular bank's current wording is read correctly.
import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/features/sms_import/domain/bank_message.dart';
import 'package:money_man/features/sms_import/domain/message_splitter.dart';
import 'package:money_man/features/sms_import/domain/sl_bank_message_parser.dart';

final parser = SlBankMessageParser(now: () => DateTime(2026, 12, 4, 18));

ParsedBankMessage read(String text) {
  final outcome = parser.parse(text);
  expect(outcome.message, isNotNull, reason: 'skipped: ${outcome.skipReason}');
  return outcome.message!;
}

void expectSkipped(String text, SkipReason reason) {
  final outcome = parser.parse(text);
  expect(outcome.message, isNull, reason: 'parsed: ${outcome.message?.amount}');
  expect(outcome.skipReason, reason);
}

const bocCredit =
    'BOC: Your A/C No XXXXXXXX4821 has been Credited with Rs. 25,000.00 on '
    '02/12/2026 14:35. Balance Available Rs. 45,320.50';
const bocAtm =
    'Rs 5,000.00 withdrawn from A/C No XXXXXXXX4821 via ATM at BOC KANDY on '
    '01/12/2026. Balance Available Rs. 40,320.50';
const comBankPos =
    'Dear Cardholder, Purchase at KEELLS SUPER NUGEGODA for LKR 3,482.75 on '
    '30/11/26 12:04 PM has been debited from your A/C ending 7710. '
    'Avl Bal LKR 18,204.10. ComBank';
const hnbMultiline =
    'HNB SMS ALERT: PURCHASE\n'
    'Account:0750***6093\n'
    'Location:ODEL COLOMBO 07, LK\n'
    'Amount(Approx.):8,950.00 LKR\n'
    'Av.Bal:62,114.35 LKR\n'
    'Date:28.11.26,Time:19:22';
const peoplesTransferIn =
    'Dear Sir/Madam, Your A/C 204-2001******58 has been credited by '
    'Rs. 12,500.00 (CEFTS transfer from N PERERA). Av.Bal Rs. 30,000.00 '
    "Ref No 884512903 - People's Bank";
const sampathPos =
    'LKR 2,150.00 debited from AC **9034 for POS at LANKA HOSPITALS on '
    '03-Dec-2026. Avl. Bal LKR 9,870.00 - Sampath Bank';
const foreignCard =
    'Your Credit Card ending #4417 has been used for USD 12.99 at NETFLIX.COM '
    'on 02/12/2026. Available credit limit LKR 187,000.00. NTB';
const salary =
    'Salary of Rs.185,000.00 credited to your a/c XXXX2290 on 25/11/2026. '
    'Bal Rs.201,440.10 - Seylan';

void main() {
  group('reads alerts', () {
    test('account credit', () {
      final m = read(bocCredit);
      expect(m.direction, MessageDirection.credit);
      expect(m.amount, 25000);
      expect(m.currency, 'LKR');
      expect(m.accountTail, '4821');
      expect(m.balance, 45320.50);
      expect(m.bank, 'Bank of Ceylon');
      expect(m.date, DateTime(2026, 12, 2, 14, 35));
      expect(m.hasTime, isTrue);
    });

    test('ATM withdrawal', () {
      final m = read(bocAtm);
      expect(m.direction, MessageDirection.debit);
      expect(m.kind, MessageKind.atmWithdrawal);
      expect(m.amount, 5000);
      expect(m.balance, 40320.50);
      expect(m.date, DateTime(2026, 12, 1, 12));
      expect(m.hasTime, isFalse);
    });

    test('card machine purchase with a merchant and 12-hour time', () {
      final m = read(comBankPos);
      expect(m.direction, MessageDirection.debit);
      expect(m.kind, MessageKind.purchase);
      expect(m.amount, 3482.75);
      expect(m.balance, 18204.10);
      expect(m.accountTail, '7710');
      expect(m.merchant, 'Keells Super Nugegoda');
      expect(m.bank, 'Commercial Bank');
      expect(m.date, DateTime(2026, 11, 30, 12, 4));
    });

    test('label and value lines, with the currency after the amount', () {
      final m = read(hnbMultiline);
      expect(m.direction, MessageDirection.debit);
      expect(m.amount, 8950);
      expect(m.balance, 62114.35);
      expect(m.accountTail, '6093');
      expect(m.merchant, 'Odel Colombo 07');
      expect(m.bank, 'HNB');
      expect(m.date, DateTime(2026, 11, 28, 19, 22));
    });

    test('incoming transfer with a reference', () {
      final m = read(peoplesTransferIn);
      expect(m.direction, MessageDirection.credit);
      expect(m.kind, MessageKind.transfer);
      expect(m.amount, 12500);
      expect(m.accountTail, '58');
      expect(m.merchant, 'N Perera');
      expect(m.reference, '884512903');
      expect(m.bank, "People's Bank");
      expect(m.date, isNull);
    });

    test('date with a month name', () {
      final m = read(sampathPos);
      expect(m.amount, 2150);
      expect(m.merchant, 'Lanka Hospitals');
      expect(m.date, DateTime(2026, 12, 3, 12));
      expect(m.card, isNull);
    });

    test(
      'foreign currency card use keeps the currency and ignores the limit',
      () {
        final m = read(foreignCard);
        expect(m.direction, MessageDirection.debit);
        expect(m.currency, 'USD');
        expect(m.isForeignCurrency, isTrue);
        expect(m.amount, 12.99);
        expect(m.balance, isNull);
        expect(m.card, CardType.credit);
        expect(m.accountTail, '4417');
        expect(m.merchant, 'Netflix.com');
      },
    );

    test('salary', () {
      final m = read(salary);
      expect(m.kind, MessageKind.salary);
      expect(m.direction, MessageDirection.credit);
      expect(m.amount, 185000);
      expect(m.balance, 201440.10);
    });

    test('a charge on its own is the transaction', () {
      final m = read(
        'A service charge of Rs. 25.00 has been debited from your A/C **9034. '
        'Bal Rs 9,845.00',
      );
      expect(m.kind, MessageKind.fee);
      expect(m.amount, 25);
      expect(m.balance, 9845);
    });

    test('a fee beside a transfer is not taken as the amount', () {
      final m = read(
        'LKR 10,000.00 transferred via CEFTS from your a/c XXXX4821 to a/c '
        'XXXX1109. Fee LKR 30.00. Ref: CF2612040091',
      );
      expect(m.direction, MessageDirection.debit);
      expect(m.kind, MessageKind.transfer);
      expect(m.amount, 10000);
      expect(m.accountTail, '4821');
      expect(m.reference, 'CF2612040091');
      expect(m.merchant, isNull);
    });

    test('debited from one account and credited to another is money out', () {
      final m = read(
        'Rs 1,000.00 debited from your a/c XXXX1111 and credited to a/c XXXX2222',
      );
      expect(m.direction, MessageDirection.debit);
      expect(m.accountTail, '1111');
    });

    test('cash deposit machine', () {
      final m = read(
        'Cash Deposit of Rs 20,000.00 to A/C XXXX4821 via CDM on 04/12/2026 '
        '10:02. Avl Bal Rs 65,320.50 BOC',
      );
      expect(m.direction, MessageDirection.credit);
      expect(m.kind, MessageKind.cashDeposit);
    });

    test('short Dr and Cr forms', () {
      final debit = read(
        'DFCC A/C ****5521 Dr LKR 750.00 SLT BILL 03/12/2026 Bal LKR 4,250.00',
      );
      expect(debit.direction, MessageDirection.debit);
      expect(debit.balance, 4250);

      final credit = read(
        'NSB: A/C 1-0012-34-56789 Cr. Rs.2,000.00 Interest 30/11/26',
      );
      expect(credit.direction, MessageDirection.credit);
      expect(credit.kind, MessageKind.interest);
      expect(credit.accountTail, '6789');
    });

    test('wallet money received, with a masked phone number as the sender', () {
      final m = read(
        'You have received Rs 1,500.00 from 077XXXXXXX. eZ Cash balance '
        'Rs 2,340.00. Txn ID 99887766',
      );
      expect(m.direction, MessageDirection.credit);
      expect(m.bank, 'eZ Cash');
      expect(m.merchant, isNull);
      expect(m.reference, '99887766');
      expect(m.balance, 2340);
    });

    test('wallet payment', () {
      final m = read(
        'FriMi: You paid LKR 850.00 to PERERA & SONS. Ref 55120934',
      );
      expect(m.direction, MessageDirection.debit);
      expect(m.merchant, 'Perera & Sons');
      expect(m.bank, 'FriMi');
    });

    test('a reversal is money back, even though it mentions a failure', () {
      final m = read(
        'LKR 3,482.75 reversed to your A/C ending 7710 due to a failed '
        'transaction. ComBank',
      );
      expect(m.direction, MessageDirection.credit);
      expect(m.kind, MessageKind.refund);
    });

    test('card payment confirmation is not income', () {
      final m = read(
        'Thank you for your payment of Rs. 15,000.00 to your Credit Card '
        'ending 4417. - NTB',
      );
      expect(m.direction, MessageDirection.debit);
      expect(m.kind, MessageKind.cardPayment);
    });

    test('a warning not to share codes does not hide a real alert', () {
      final m = read(
        'Rs 500.00 debited from A/C XXXX4821. Never share your OTP or PIN. BOC',
      );
      expect(m.amount, 500);
    });

    test('a date without a year is the most recent one', () {
      final m = read('Rs 900.00 debited from A/C XXXX4821 on 12 Dec. BOC');
      expect(m.date, DateTime(2025, 12, 12, 12));
    });

    test('a date in the future is not believed', () {
      final m = read('Rs 900.00 debited from A/C XXXX4821 01/01/2031. BOC');
      expect(m.date, isNull);
    });
  });

  group('leaves out what is not a transaction', () {
    test('one-time codes', () {
      expectSkipped(
        '123456 is your OTP for the transaction of LKR 5,000.00 at DARAZ. Do '
        'not share this OTP with anyone.',
        SkipReason.oneTimeCode,
      );
      expectSkipped(
        'Your one-time password is 884422. Valid for 5 minutes.',
        SkipReason.oneTimeCode,
      );
    });

    test('declined payments', () {
      expectSkipped(
        'Your transaction of LKR 12,000.00 at ABANS on card #4417 was declined '
        'due to insufficient funds.',
        SkipReason.declined,
      );
    });

    test('future debits and statements', () {
      expectSkipped(
        'Your loan installment of Rs 18,500.00 will be debited from A/C '
        'XXXX4821 on 10/12/2026.',
        SkipReason.upcoming,
      );
      expectSkipped(
        'NTB Credit Card statement for Nov: Total due Rs 45,230.00. Minimum '
        'payment Rs 2,300.00. Payment due date 18/12/2026.',
        SkipReason.upcoming,
      );
    });

    test('advertisements', () {
      expectSkipped(
        'Enjoy 25% off at ODEL with your Sampath Credit Card! Offer valid till '
        '31/12/2026. T&C apply.',
        SkipReason.promotion,
      );
      expectSkipped(
        'Get up to Rs 5,000 cashback when you spend Rs 25,000. Apply now!',
        SkipReason.promotion,
      );
    });

    test('balance only', () {
      expectSkipped(
        'Your A/C XXXX4821 balance is Rs 45,320.50 as at 04/12/2026. BOC',
        SkipReason.balanceOnly,
      );
    });

    test('text with no money in it', () {
      expectSkipped(
        'Dear Customer, your account password was changed on 04/12/2026.',
        SkipReason.noAmount,
      );
      expectSkipped(
        'Call us within 24 hrs 500 seats left',
        SkipReason.noAmount,
      );
    });

    test('an amount with no direction', () {
      expectSkipped(
        'Your ticket costs Rs 1,200.00 for seat 14',
        SkipReason.noDirection,
      );
    });
  });

  group('splits pasted text', () {
    test('alerts separated by blank lines', () {
      final out = readMessages('$bocCredit\n\n$sampathPos', parser);
      expect(out.map((o) => o.message?.amount), [25000, 2150]);
    });

    test('alerts on consecutive lines', () {
      final out = readMessages('$bocCredit\n$sampathPos\n$salary', parser);
      expect(out.map((o) => o.message?.amount), [25000, 2150, 185000]);
    });

    test('one alert spread over lines stays whole', () {
      final out = readMessages(hnbMultiline, parser);
      expect(out, hasLength(1));
      expect(out.single.message?.amount, 8950);
    });

    test('chat stamps and greetings are ignored', () {
      final out = readMessages(
        'Dear Customer,\n\n[12/2, 3:45 PM] $bocCredit',
        parser,
      );
      expect(out, hasLength(1));
      expect(out.single.message?.date, DateTime(2026, 12, 2, 14, 35));
    });

    test('empty text gives nothing', () {
      expect(readMessages('   \n\n ', parser), isEmpty);
    });
  });
}
