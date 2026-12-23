/// PodService — save and load encrypted bills on a Solid Pod.
///
// Time-stamp: <2026-04-14>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3 (the "License");
///
/// License: https://opensource.org/license/gpl-3-0

library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:solidpod/solidpod.dart';
import 'package:solidui/solidui.dart';

import 'package:billipod/models/bill.dart';

/// Handles reading and writing bills to a Solid Pod.
///
/// Bills are stored as a JSON array embedded as a literal in a Turtle (.ttl)
/// file, encrypted by solidpod.

class PodService {
  PodService._();

  static const _prefixes =
      '@prefix billipod: <https://'
      'billipod.solidcommunity.au/ont/> .\n'
      '@prefix xsd:     <http://'
      'www.w3.org/2001/XMLSchema#> .\n';

  // ── Turtle helpers ────────────────────────────────────────────────────────

  static String _buildTtl(String fileName, String json) =>
      '$_prefixes\n'
      'billipod:${fileName.replaceAll('.', '_')} a billipod:BillList ;\n'
      '  billipod:bills """$json""" .\n';

  static String? _extractJson(String ttl) {
    final match = RegExp(
      r'billipod:bills\s+"""(.*?)"""',
      dotAll: true,
    ).firstMatch(ttl);
    return match?.group(1)?.trim();
  }

  // ── Public API ────────────────────────────────────────────────────────────

  /// Save [bills] to [fileName] on the pod.
  /// Returns an error message on failure, or null on success.
  static Future<String?> saveBills(String fileName, List<Bill> bills) async {
    try {
      final json = jsonEncode(bills.map((b) => b.toJson()).toList());
      final ttl = _buildTtl(fileName, json);
      await SolidPendingWrites.track(writePod(fileName, ttl, overwrite: true));
      return null;
    } catch (e) {
      debugPrint('[PodService] saveBills error: $e');
      return e.toString();
    }
  }

  /// Load bills from [fileName] on the pod.
  /// Returns null on failure, empty list if file not yet created.
  ///
  /// 20261223 gjw The two are told apart so that bills kept on the device are
  /// merged into a Pod that merely has no bills yet, but never written over a
  /// Pod that could not be read.

  static Future<List<Bill>?> loadBills(String fileName) async {
    try {
      final ttl = await readPod(fileName);
      if (ttl.isEmpty) return [];
      final json = _extractJson(ttl);
      if (json == null || json.isEmpty) return [];
      final list = jsonDecode(json) as List;
      return list.map((j) => Bill.fromJson(j as Map<String, dynamic>)).toList();
    } on ResourceNotExistException {
      return [];
    } catch (e) {
      debugPrint('[PodService] loadBills error ($fileName): $e');
      return null;
    }
  }

  /// Load bills from a full URL on an external pod (shared with us).
  /// Returns null on failure, empty list if file has no bills.
  static Future<List<Bill>?> loadBillsFromUrl(String url) async {
    try {
      final ttl = await readExternalPod(url);
      if (ttl.isEmpty) return [];
      final json = _extractJson(ttl);
      if (json == null || json.isEmpty) return [];
      final list = jsonDecode(json) as List;
      return list.map((j) => Bill.fromJson(j as Map<String, dynamic>)).toList();
    } catch (e) {
      debugPrint('[PodService] loadBillsFromUrl error ($url): $e');
      return null;
    }
  }

  /// Save [bills] back to a full URL on an external pod (requires write access).
  /// Returns an error message on failure, or null on success.
  static Future<String?> saveBillsToUrl(
    String url,
    String ownerWebId,
    List<Bill> bills,
  ) async {
    try {
      final fileName = Uri.parse(url).pathSegments.last;
      final json = jsonEncode(bills.map((b) => b.toJson()).toList());
      final ttl = _buildTtl(fileName, json);
      await SolidPendingWrites.track(writeExternalPod(url, ttl, ownerWebId));
      return null;
    } catch (e) {
      debugPrint('[PodService] saveBillsToUrl error ($url): $e');
      return e.toString();
    }
  }
}
