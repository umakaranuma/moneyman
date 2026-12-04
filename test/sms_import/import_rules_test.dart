import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/features/sms_import/domain/duplicate_detector.dart';
import 'package:money_man/features/sms_import/domain/import_item.dart';
import 'package:money_man/features/sms_import/domain/import_suggester.dart';
import 'package:money_man/features/sms_import/domain/sl_eligibility.dart';
import 'package:money_man/models/transaction.dart';

import 'sl_bank_message_parser_test.dart' as samples;

class _Learned implements LearnedChoices {
  final Map<String, String> categories;
  final Map<String, AccountType> accounts;

  _Learned({this.categories = const {}, this.accounts = const {}});

  @override
  String? categoryFor(String merchant, {required bool isIncome}) =>
      categories[merchant];

  @override
  AccountType? accountFor(String accountTail) => accounts[accountTail];
}

const _catalog = CategoryCatalog(
  income: ['Salary', 'Investment', 'Other'],
  expense: ['Food', 'Health', 'Apparel', 'Culture', 'Other'],
);

ImportItem _suggest(
  String text, {
  LearnedChoices? learned,
  CategoryCatalog catalog = _catalog,
  List<Transaction> existing = const [],
  Set<String> imported = const {},
}) {
  final suggester = ImportSuggester(
    categories: catalog,
    learned: learned ?? _Learned(),
    now: () => DateTime(2026, 12, 4, 18),
  );
  return suggester.suggest(
    samples.read(text),
    DuplicateDetector(existing: existing, wasImported: imported.contains),
  );
}

Transaction _expense(double amount, DateTime date, {String? note}) =>
    Transaction(
      id: 'x',
      title: 'Lunch',
      amount: amount,
      type: TransactionType.expense,
      date: date,
      category: 'Food',
      note: note,
      accountType: AccountType.cash,
    );

void main() {
  group('suggestions', () {
    test('a purchase gets the merchant, category and account', () {
      final item = _suggest(samples.comBankPos);
      expect(item.type, TransactionType.expense);
      expect(item.title, 'Keells Super Nugegoda');
      expect(item.category, 'Food');
      expect(item.categorySource, CategorySource.keyword);
      expect(item.accountType, AccountType.bank);
      expect(item.selected, isTrue);
      expect(item.problem, isNull);
    });

    test('an ATM withdrawal is a transfer to cash', () {
      final item = _suggest(samples.bocAtm);
      expect(item.type, TransactionType.transfer);
      expect(item.category, isNull);
      expect(item.fromAccount, 'Bank of Ceylon ••4821');
      expect(item.toAccount, 'Cash');
      expect(item.problem, isNull);
    });

    test('salary is income', () {
      final item = _suggest(samples.salary);
      expect(item.type, TransactionType.income);
      expect(item.category, 'Salary');
    });

    test('foreign currency waits for the rupee amount', () {
      final item = _suggest(samples.foreignCard);
      expect(item.amount, isNull);
      expect(item.selected, isFalse);
      expect(item.problem, 'Enter the amount in rupees');
      expect(item.accountType, AccountType.card);
      expect(item.category, 'Culture');
    });

    test('what the user chose before wins over the guess', () {
      final item = _suggest(
        samples.comBankPos,
        learned: _Learned(
          categories: {'Keells Super Nugegoda': 'Other'},
          accounts: {'7710': AccountType.card},
        ),
      );
      expect(item.category, 'Other');
      expect(item.categorySource, CategorySource.learned);
      expect(item.accountType, AccountType.card);
    });

    test('only categories the user still has are suggested', () {
      final item = _suggest(
        samples.comBankPos,
        catalog: const CategoryCatalog(income: [], expense: ['Groceries']),
      );
      expect(item.category, isNull);
      expect(item.problem, 'Choose a category');
      expect(item.selected, isFalse);
    });

    test('the message text is not saved unless asked for', () {
      final item = _suggest(samples.peoplesTransferIn);
      expect(item.toTransaction('1').note, 'Ref 884512903');
      item.keepOriginal = true;
      expect(
        item.toTransaction('1').note,
        'Ref 884512903\nBank message: ${samples.peoplesTransferIn}',
      );
    });
  });

  group('duplicates', () {
    test('a saved message is blocked, whatever its spacing or case', () {
      final first = _suggest(samples.comBankPos);
      final again = _suggest(
        samples.comBankPos.toUpperCase().replaceAll(' ', '  '),
        imported: first.keys.all.toSet(),
      );
      expect(again.duplicate.status, DuplicateStatus.imported);
      expect(again.isBlocked, isTrue);
      expect(again.selected, isFalse);
    });

    test('the same alert behind a sender prefix is still caught', () {
      final first = _suggest(samples.comBankPos);
      final shared = _suggest(
        'COMBANK: ${samples.comBankPos}',
        imported: first.keys.all.toSet(),
      );
      expect(shared.duplicate.status, DuplicateStatus.imported);
    });

    test('a later purchase of the same amount is not a repeat', () {
      final first = _suggest(samples.comBankPos);
      final second = _suggest(
        samples.comBankPos.replaceAll('18,204.10', '14,721.35'),
        imported: first.keys.all.toSet(),
      );
      expect(second.duplicate.status, DuplicateStatus.none);
    });

    test('a bare message is only called a possible repeat', () {
      const bare = 'Rs 100.00 debited from A/C XXXX4821. BOC';
      final first = _suggest(bare);
      expect(first.keys.detail, isNull);
      final again = _suggest(bare, imported: first.keys.all.toSet());
      expect(again.duplicate.status, DuplicateStatus.possiblyImported);
      expect(again.isBlocked, isFalse);
      expect(again.selected, isFalse);
    });

    test('messages saved by the old import are recognised', () {
      final item = _suggest(
        samples.comBankPos,
        existing: [
          _expense(
            1,
            DateTime(2020),
            note: 'Imported from SMS: ${samples.comBankPos}',
          ),
        ],
      );
      expect(item.duplicate.status, DuplicateStatus.imported);
    });

    test('a hand-entered transaction like it raises a warning', () {
      final item = _suggest(
        samples.comBankPos,
        existing: [_expense(3482.75, DateTime(2026, 11, 30, 8))],
      );
      expect(item.duplicate.status, DuplicateStatus.similar);
      expect(item.selected, isFalse);
      expect(item.canSave, isTrue);
      expect(item.warnings.first, contains('"Lunch"'));
    });
  });

  group('who counts as a Sri Lankan user', () {
    test('before a currency is chosen, any one device signal is enough', () {
      expect(sriLankaSignal(simCountry: 'lk'), SriLankaSignal.simCard);
      expect(
        sriLankaSignal(networkCountry: 'LK'),
        SriLankaSignal.mobileNetwork,
      );
      expect(
        sriLankaSignal(localeCountries: ['US', 'LK']),
        SriLankaSignal.phoneRegion,
      );
    });

    test('choosing LKR is enough on any phone', () {
      expect(
        sriLankaSignal(simCountry: 'us', chosenCurrency: 'lkr'),
        SriLankaSignal.mainCurrency,
      );
    });

    test('choosing another currency hides it, even on a Sri Lankan phone', () {
      expect(
        sriLankaSignal(
          simCountry: 'lk',
          networkCountry: 'lk',
          localeCountries: ['LK'],
          chosenCurrency: 'usd',
        ),
        isNull,
      );
    });

    test('no signal and no choice means no', () {
      expect(
        sriLankaSignal(
          simCountry: 'in',
          networkCountry: '',
          localeCountries: ['IN', null],
        ),
        isNull,
      );
      expect(sriLankaSignal(), isNull);
    });
  });
}
