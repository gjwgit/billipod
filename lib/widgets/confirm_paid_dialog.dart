/// ConfirmPaidDialog — confirm payment of a bill before it moves to Past.
///
// Time-stamp: <2026-12-19>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3

library;

import 'package:material_ui/material_ui.dart';

import 'package:billipod/models/bill.dart';

/// Pops true when the user confirms payment of [bill], false on Cancel.

class ConfirmPaidDialog extends StatelessWidget {
  final Bill bill;
  const ConfirmPaidDialog({super.key, required this.bill});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mark as paid?'),
      content: Text('Confirm payment of "${bill.title}"?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}
