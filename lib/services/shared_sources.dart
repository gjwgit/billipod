/// SharedSources — bills that other Pod owners have shared with the user.
///
// Time-stamp: <Wednesday 2026-12-23 12:00:00 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3 (the "License");
///
/// License: https://opensource.org/license/gpl-3-0

library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:solidpod/solidpod.dart';

import 'package:billipod/constants/app.dart';
import 'package:billipod/models/bill.dart';
import 'package:billipod/models/tagged_bill.dart';
import 'package:billipod/services/pod_service.dart';

// 20261223 gjw Moved out of AppProvider, unchanged apart from [clearShared],
// to keep that file to a manageable size. Shared bills only exist on a Pod,
// so none of this is used while the bills are kept on the device.

mixin SharedSources on ChangeNotifier {
  String _ownName = '';
  bool _ownActive = true;
  final List<SharedSource> _sharedSources = [];

  String get ownName => _ownName;
  bool get ownActive => _ownActive;
  List<SharedSource> get sharedSources => List.unmodifiable(_sharedSources);
  bool get hasSharedSources => _sharedSources.isNotEmpty;

  void toggleOwn() {
    _ownActive = !_ownActive;
    notifyListeners();
  }

  void toggleSharedSource(String webId) {
    final src = _sharedSources.firstWhere((s) => s.webId == webId);
    src.isActive = !src.isActive;
    notifyListeners();
  }

  /// Forget the shared sources, as when the bills move back to the device
  /// after a logout.

  void clearShared() {
    _ownName = '';
    _ownActive = true;
    _sharedSources.clear();
    notifyListeners();
  }

  /// Loads the list of PODs that have shared their bills.ttl with the current
  /// user, then asynchronously loads their bills in the background.
  Future<void> loadSharedSources() async {
    // Resolve own pod username.
    final webId = await getWebId();
    if (webId != null && webId.isNotEmpty) {
      _ownName = _podName(webId);
    }
    // Fetch shared resource map filtered to bills.ttl.
    final result = await sharedResources(billsFileName, null);
    if (result is! Map || result.isEmpty) {
      notifyListeners();
      return;
    }
    _sharedSources.clear();
    for (final key in result.keys) {
      final fileUrl = key as String;
      final entry = result[key] as Map<dynamic, dynamic>;
      final ownerWebId =
          entry[PermissionLogLiteral.owner] as String? ?? fileUrl;
      final permissions =
          entry[PermissionLogLiteral.permissions] as String? ?? '';
      final p = permissions.toLowerCase();
      final canEdit =
          p.contains(AccessMode.write.mode.toLowerCase()) ||
          p.contains(AccessMode.control.mode.toLowerCase());
      _sharedSources.add(
        SharedSource(
          webId: ownerWebId,
          name: _podName(ownerWebId),
          fileUrl: fileUrl,
          canEdit: canEdit,
        ),
      );
    }
    notifyListeners();
    // Load bills for each source in the background.
    for (final src in _sharedSources) {
      unawaited(_loadSourceBills(src));
    }
  }

  Future<void> _loadSourceBills(SharedSource src) async {
    src.isLoading = true;
    notifyListeners();
    final bills = await PodService.loadBillsFromUrl(src.fileUrl);
    src.bills = bills ?? [];
    src.isLoading = false;
    notifyListeners();
  }

  static String _podName(String webId) {
    try {
      final segments = Uri.parse(
        webId,
      ).pathSegments.where((s) => s.isNotEmpty).toList();
      return segments.isNotEmpty ? segments.first : webId;
    } catch (_) {
      return webId;
    }
  }

  /// Add one or more bills to a shared source and save once.
  Future<String?> addSharedBills(String ownerWebId, List<Bill> bills) async {
    final src = _sharedSources.firstWhere((s) => s.webId == ownerWebId);
    src.bills = [...src.bills, ...bills];
    notifyListeners();
    return PodService.saveBillsToUrl(src.fileUrl, src.webId, src.bills);
  }

  /// Like hasFollowOn but checks within a shared source's bill list.
  bool hasFollowOnInSource(String ownerWebId, Bill bill) {
    if (bill.frequency == BillFrequency.oneOff) return false;
    final next = bill.nextDueDate(bill.dueDate ?? DateTime.now());
    if (next == null) return false;
    final src = _sharedSources.firstWhere(
      (s) => s.webId == ownerWebId,
      orElse: () =>
          SharedSource(webId: '', name: '', fileUrl: '', canEdit: false),
    );
    const window = Duration(days: 5);
    return src.bills.any(
      (b) =>
          b.id != bill.id &&
          b.status != BillStatus.past &&
          b.title == bill.title &&
          b.dueDate != null &&
          (b.dueDate!.difference(next)).abs() <= window,
    );
  }

  /// Update a single bill in a shared source and save back to their POD.
  /// Returns an error message on failure, or null on success.
  Future<String?> updateSharedBill(String ownerWebId, Bill updated) async {
    final src = _sharedSources.firstWhere((s) => s.webId == ownerWebId);
    src.bills = [for (final b in src.bills) b.id == updated.id ? updated : b];
    notifyListeners();
    return PodService.saveBillsToUrl(src.fileUrl, src.webId, src.bills);
  }

  /// Delete a single bill from a shared source and save back to their POD.
  /// Returns an error message on failure, or null on success.
  Future<String?> deleteSharedBill(String ownerWebId, String billId) async {
    final src = _sharedSources.firstWhere((s) => s.webId == ownerWebId);
    src.bills = src.bills.where((b) => b.id != billId).toList();
    notifyListeners();
    return PodService.saveBillsToUrl(src.fileUrl, src.webId, src.bills);
  }
}
