/// LocalStore — the bills held on this device until a Pod is in use.
///
// Time-stamp: <Wednesday 2026-12-23 12:00:00 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3 (the "License");
///
/// License: https://opensource.org/license/gpl-3-0

library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:billipod/models/bill.dart';

/// The user's own bills kept in SharedPreferences on this device.
///
/// BilliPod opens straight into the app with no login, and the bills made
/// then live here, as the same list that would be saved to bills.ttl on the
/// Pod (templates and their recurring instances included). At the first Pod
/// login they are merged into the Pod and this copy is cleared, after which
/// the Pod is the home for the bills.
///
/// PRIVACY. The Pod copy is encrypted; this one is plain JSON in the app's
/// private storage, readable by anything with access to the unlocked device.
/// It never leaves the device.

class LocalStore {
  LocalStore._();

  static const _billsKey = 'local_bills';

  /// Write the bills. Failures are logged, never thrown.

  static Future<void> save(List<Bill> bills) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _billsKey,
        jsonEncode(bills.map((b) => b.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('[LocalStore] save error: $e');
    }
  }

  /// Read the bills, empty when there are none.

  static Future<List<Bill>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      return _decode(prefs.getString(_billsKey));
    } catch (e) {
      debugPrint('[LocalStore] load error: $e');

      return [];
    }
  }

  /// Forget the device copy, once it has been merged into the Pod.

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_billsKey);
  }

  /// Decode a stored JSON array, treating anything unparseable as empty
  /// rather than refusing to start.

  static List<Bill> _decode(String? json) {
    if (json == null || json.isEmpty) return [];
    try {
      return (jsonDecode(json) as List)
          .map((j) => Bill.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[LocalStore] discarding unreadable data: $e');

      return [];
    }
  }
}

/// The bills from the Pod, [pod], followed by those kept on this device,
/// [local], that the Pod does not already have.
///
/// 20261223 gjw Bills are matched by id, as the JSON import does, and a bill
/// on both keeps the Pod's copy. A new bill gets a fresh id, so the same id
/// on both is the same bill, as from a backup of the Pod imported on the
/// device. Recurring instances are regenerated from their templates after
/// the merge, so those generated on the device do not linger beside the
/// Pod's.

List<Bill> mergeLocalBills(List<Bill> pod, List<Bill> local) {
  final ids = {for (final b in pod) b.id};

  return [...pod, ...local.where((b) => ids.add(b.id))];
}
