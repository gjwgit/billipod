/// Tests for keeping bills on the device until a Pod login.
///
/// The Pod side (and the save to it at the first login) needs a live Pod and
/// is left to manual testing; these cover the device store, the merge rule,
/// and the provider's use of the store while logged out.
///
library;

// Run: flutter test test/local_store_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:billipod/models/bill.dart';
import 'package:billipod/services/app_provider.dart';
import 'package:billipod/services/local_store.dart';

Bill _bill(String id, {String? title, BillStatus status = BillStatus.future}) =>
    Bill(
      id: id,
      title: title ?? 'Bill $id',
      amount: 10,
      dueDate: DateTime(2026, 12, 30),
      status: status,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('LocalStore', () {
    test('loads an empty list when nothing is saved', () async {
      expect(await LocalStore.load(), isEmpty);
    });

    test('round-trips the bills and clears them', () async {
      await LocalStore.save([_bill('a'), _bill('b', status: BillStatus.past)]);
      final bills = await LocalStore.load();

      expect(bills.map((b) => b.id), ['a', 'b']);
      expect(bills.last.status, BillStatus.past);
      expect(bills.first.amount, 10);

      await LocalStore.clear();

      expect(await LocalStore.load(), isEmpty);
    });

    test('unreadable data loads as empty', () async {
      SharedPreferences.setMockInitialValues({'local_bills': 'not json'});

      expect(await LocalStore.load(), isEmpty);
    });
  });

  group('mergeLocalBills', () {
    test('adds device bills the Pod does not have', () {
      final merged = mergeLocalBills([_bill('a')], [_bill('b'), _bill('c')]);

      expect(merged.map((b) => b.id), ['a', 'b', 'c']);
    });

    test('a bill on both keeps the Pod copy', () {
      final merged = mergeLocalBills(
        [_bill('a', title: 'Pod')],
        [_bill('a', title: 'Device'), _bill('b')],
      );

      expect(merged.map((b) => b.id), ['a', 'b']);
      expect(merged.first.title, 'Pod');
    });

    test('an empty Pod takes every device bill', () {
      final merged = mergeLocalBills([], [_bill('a'), _bill('b')]);

      expect(merged.map((b) => b.id), ['a', 'b']);
    });

    test('nothing on the device leaves the Pod as it was', () {
      final merged = mergeLocalBills([_bill('a')], []);

      expect(merged.single.id, 'a');
    });
  });

  group('AppProvider logged out', () {
    test('starts on the device, not the Pod', () {
      expect(AppProvider().onPod, isFalse);
    });

    test('saves to the device and loads back', () async {
      final provider = AppProvider()
        ..addBill(_bill('a'))
        ..addBill(_bill('b'));
      provider.moveToStatus('a', BillStatus.past);

      expect(await provider.saveToPod(), isNull);

      final reloaded = AppProvider();
      await reloaded.load();

      expect(reloaded.error, isNull);
      expect(reloaded.pastBills.single.id, 'a');
      expect(reloaded.futureBills.single.id, 'b');
      expect(reloaded.hasSharedSources, isFalse);
    });

    test('a recurring template is expanded when loaded', () async {
      final template = Bill(
        id: 't',
        title: 'Rent',
        dueDate: DateTime.now().add(const Duration(days: 3)),
        frequency: BillFrequency.monthly,
        isTemplate: true,
      );
      await LocalStore.save([template]);

      final provider = AppProvider();
      await provider.load();

      expect(provider.templateBills.single.id, 't');
      expect(provider.futureBills.where((b) => b.parentId == 't'), isNotEmpty);
    });
  });

  // 20261224 gjw A Pod that has not been read is never written: the list in
  // memory may be empty, and saving it would replace the Pod's bills.

  group('AppProvider on an unread Pod', () {
    test('refuses to save, leaving the Pod alone', () async {
      final provider = AppProvider()..setOnPod(true);
      final err = await provider.saveToPod();
      expect(err, contains('not been read from your Pod'));
      expect(provider.error, err);
    });
  });
}
