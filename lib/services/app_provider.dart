/// AppProvider — state management for BillPod.
///
// Time-stamp: <2026-04-14>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3

library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:billipod/constants/app.dart';
import 'package:billipod/models/bill.dart';
import 'package:billipod/models/tagged_bill.dart';
import 'package:billipod/services/bill_sort.dart';
import 'package:billipod/services/local_store.dart';
import 'package:billipod/services/pod_service.dart';
import 'package:billipod/services/recurring.dart';
import 'package:billipod/services/shared_sources.dart';

/// Phases of app startup for phase-aware busy feedback.
enum StartupPhase { idle, unlocking, loading, ready }

class AppProvider extends ChangeNotifier with SharedSources {
  List<Bill> _bills = [];
  bool _loading = false;
  String? _error;

  // 20261223 gjw Where the bills live: on this device until a Pod login,
  // then on the Pod. Set by AppScaffold once the login and security key are
  // settled, so nothing is read from or written to a Pod we cannot decrypt.

  bool _onPod = false;

  // 20261224 gjw Whether the bills in memory were read from the Pod. Until
  // they are, nothing is written to the Pod: after a failed read the list in
  // memory may be empty or part of it, and saving it would replace the
  // bills on the Pod. Cleared whenever [setOnPod] settles where the bills
  // live, which may be a different Pod, and set by a [load] that read it.

  bool _podRead = false;

  /// True when bills are read from and written to the Pod, false while they
  /// are kept on this device ([LocalStore]).

  bool get onPod => _onPod;

  void setOnPod(bool onPod) {
    _onPod = onPod;
    _podRead = false;
    notifyListeners();
  }

  // ── Startup phase ─────────────────────────────────────────────────────────

  StartupPhase _startupPhase = StartupPhase.idle;

  StartupPhase get startupPhase => _startupPhase;

  bool get isStartingUp =>
      _startupPhase == StartupPhase.unlocking ||
      _startupPhase == StartupPhase.loading;

  /// Single source of truth for "show a busy indicator, not content".
  bool get busy => _loading || isStartingUp;

  void setStartupPhase(StartupPhase phase) {
    _startupPhase = phase;
    notifyListeners();
  }

  // ── Tagged bill computed properties ───────────────────────────────────────

  /// Bills tagged with their source, combined from all active sources.
  List<TaggedBill> get activeScheduledBills =>
      _taggedByStatus(BillStatus.scheduled);

  List<TaggedBill> get activeFutureBills => _taggedByStatus(BillStatus.future);

  List<TaggedBill> get activePastBills =>
      _taggedByStatus(BillStatus.past, desc: true);

  List<TaggedBill> get activeAllBills {
    final result = <TaggedBill>[
      ..._taggedByStatus(BillStatus.scheduled),
      ..._taggedByStatus(BillStatus.future),
      ..._taggedByStatus(BillStatus.past, desc: true),
    ];
    return result;
  }

  List<TaggedBill> _taggedByStatus(BillStatus status, {bool desc = false}) {
    final result = <TaggedBill>[];
    if (ownActive) {
      final own = switch (status) {
        BillStatus.scheduled => scheduledBills,
        BillStatus.future => futureBills,
        BillStatus.past => pastBills,
      };
      result.addAll(own.map((b) => TaggedBill(b, null)));
    }
    for (final src in sharedSources.where((s) => s.isActive && !s.isLoading)) {
      final srcBills = src.bills
          .where((b) => b.status == status && !b.isTemplate)
          .toList();
      result.addAll(
        srcBills.map(
          (b) => TaggedBill(
            b,
            src.name,
            canEdit: src.canEdit,
            fileUrl: src.fileUrl,
            ownerWebId: src.webId,
          ),
        ),
      );
    }
    result.sort((a, b) {
      if (a.bill.dueDate == null && b.bill.dueDate == null) return 0;
      if (a.bill.dueDate == null) return 1;
      if (b.bill.dueDate == null) return -1;
      return desc
          ? b.bill.dueDate!.compareTo(a.bill.dueDate!)
          : a.bill.dueDate!.compareTo(b.bill.dueDate!);
    });
    return result;
  }

  bool get loading => _loading;
  String? get error => _error;

  /// All bills sorted by due date (nulls last).
  /// True when there is already a future or scheduled bill with the same title
  /// whose due date falls around the next frequency cycle of [bill].
  /// Returns false for one-off bills (they have no follow-on concept).
  bool hasFollowOn(Bill bill) {
    if (bill.frequency == BillFrequency.oneOff) return false;
    final next = bill.nextDueDate(bill.dueDate ?? DateTime.now());
    if (next == null) return false;
    final window = const Duration(days: 5);
    return _bills.any(
      (b) =>
          b.id != bill.id &&
          b.status != BillStatus.past &&
          b.title == bill.title &&
          b.dueDate != null &&
          (b.dueDate!.difference(next)).abs() <= window,
    );
  }

  List<Bill> get allBills => List.unmodifiable(_bills);

  List<Bill> get futureBills => sortedByDueAsc(
    _bills
        .where((b) => b.status == BillStatus.future && !b.isTemplate)
        .toList(),
  );

  List<Bill> get scheduledBills => sortedByDueAsc(
    _bills.where((b) => b.status == BillStatus.scheduled).toList(),
  );

  List<Bill> get pastBills => sortedByDueDesc(
    _bills.where((b) => b.status == BillStatus.past).toList(),
  );

  List<Bill> get templateBills => _bills.where((b) => b.isTemplate).toList();

  // ── Load / Save ────────────────────────────────────────────────────────────

  /// Load bills directly — used in tests to avoid requiring a live pod.
  void loadTestData({required List<Bill> bills}) {
    _testMode = true;
    _bills = bills;
    _expandRecurring();
    _loading = false;
    notifyListeners();
  }

  bool _testMode = false;

  /// Load the bills from wherever they live ([onPod]).
  ///
  /// On the Pod, bills kept on this device before the login are merged in
  /// and saved, then cleared from the device: see [_mergeLocal].

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    final loaded = _onPod
        ? await PodService.loadBills(billsFileName)
        : await LocalStore.load();
    if (loaded == null) {
      _error = 'Could not load bills from Pod.';
    } else {
      _bills = loaded;
      if (_onPod) _podRead = true;

      // 20261223 gjw Only a Pod that answered takes the device bills. A
      // failed read (null) leaves them on the device for the next load,
      // rather than saving them over Pod data that could not be seen.

      if (_onPod) await _mergeLocal();
      _expandRecurring();
    }
    _loading = false;
    notifyListeners();

    // Load shared sources in background — own bills are already visible.
    // 20261223 gjw Sharing needs a Pod, so off the Pod there are none, and
    // any from before a logout are forgotten.

    if (_onPod) {
      unawaited(loadSharedSources());
    } else {
      clearShared();
    }
  }

  /// Add the bills kept on this device to those just loaded from the Pod,
  /// skipping any the Pod already has (by id, see [mergeLocalBills]), save,
  /// and clear the device.
  ///
  /// The device copy is cleared only after the Pod write succeeds.

  Future<void> _mergeLocal() async {
    final local = await LocalStore.load();
    if (local.isEmpty) return;
    final before = _bills.length;
    _bills = mergeLocalBills(_bills, local);
    if (_bills.length > before) {
      _expandRecurring();
      if (await saveToPod() != null) return;
    }
    await LocalStore.clear();
  }

  /// A stable content signature of the user's own bills, used to detect whether
  /// a reload from the Pod actually changed anything. Signs the source bills
  /// (not the expanded recurring instances). Sorted so ordering is not a change.
  String _billsSignature() {
    final items = _bills.map((b) => jsonEncode(b.toJson())).toList()..sort();
    return items.join('\u0001');
  }

  /// Reloads the user's own bills from the Pod, replacing the in-memory data,
  /// and reports whether the Pod copy differed from what was held in memory.
  ///
  /// Returns true if the reload changed the data (the Pod was updated by
  /// another instance/app), false if the data was already up to date.
  ///
  /// Reusable "refresh from Pod" pattern: snapshot a signature, reload, compare.
  /// Only the user's own bills are compared (shared sources load in the
  /// background and are owned by other Pods).
  Future<bool> refreshFromPod() async {
    final before = _billsSignature();
    await load();
    final after = _billsSignature();
    return before != after;
  }

  // 20261223 gjw The save keeps its name, but writes to this device rather
  // than the Pod until [onPod] is set. LocalStore logs rather than throws, so
  // there is never an error to report from the device.

  Future<String?> saveToPod() async {
    if (_testMode) return null;
    if (!_onPod) {
      await LocalStore.save(_bills);

      return null;
    }
    if (!_podRead) {
      const err =
          'The bills have not been read from your Pod yet. '
          'Refresh from the Pod, then try again.';
      _error = err;
      notifyListeners();
      return err;
    }
    final err = await PodService.saveBills(billsFileName, _bills);
    if (err != null) {
      _error = err;
      notifyListeners();
    }
    return err;
  }

  // ── CRUD ───────────────────────────────────────────────────────────────────

  void addBill(Bill bill) {
    _bills = [bill, ..._bills];
    if (bill.isTemplate) _expandRecurring();
    notifyListeners();
  }

  void updateBill(Bill bill) {
    _bills = [for (final b in _bills) b.id == bill.id ? bill : b];
    if (bill.isTemplate) _expandRecurring();
    notifyListeners();
  }

  void deleteBill(String id) {
    final bill = _bills.firstWhere((b) => b.id == id);
    // If deleting a template, also remove its expanded instances.
    if (bill.isTemplate) {
      _bills = _bills.where((b) => b.id != id && b.parentId != id).toList();
    } else {
      _bills = _bills.where((b) => b.id != id).toList();
    }
    notifyListeners();
  }

  /// Move a bill to a new status.
  void moveToStatus(String id, BillStatus newStatus) {
    _bills = [
      for (final b in _bills)
        if (b.id == id) b.copyWith(status: newStatus) else b,
    ];
    notifyListeners();
  }

  // ── Recurring expansion ────────────────────────────────────────────────────

  /// Expand recurring bill templates into individual Future instances: see
  /// [expandRecurring].

  void _expandRecurring() => _bills = expandRecurring(_bills);
}
