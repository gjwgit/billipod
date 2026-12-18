/// DuplicateCountDialog — ask how many copies to duplicate a bill into.
///
// Time-stamp: <2026-04-17>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3

library;

import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';

import 'package:billipod/models/bill.dart';

class DuplicateCountDialog extends StatefulWidget {
  final Bill bill;

  /// True when offered unprompted, after the bill moved to Past with no
  /// follow-on bill, rather than asked for from the Duplicate button.
  final bool offer;

  const DuplicateCountDialog({
    super.key,
    required this.bill,
    this.offer = false,
  });

  @override
  State<DuplicateCountDialog> createState() => _DuplicateCountDialogState();
}

class _DuplicateCountDialogState extends State<DuplicateCountDialog> {
  int _count = 1;

  String get _frequencyLabel => widget.bill.frequency == BillFrequency.oneOff
      ? 'copy'
      : '${widget.bill.frequency.label.toLowerCase()} cycle';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.offer ? 'Create the next bill?' : 'Duplicate bill'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.offer) ...[
            Text(
              'There is no bill for the next $_frequencyLabel of '
              '"${widget.bill.title}". Create it now?',
              style: const TextStyle(fontSize: 14),
            ),
            const Gap(12),
          ],
          Text(
            'How many copies of "${widget.bill.title}"?',
            style: const TextStyle(fontSize: 14),
          ),
          if (widget.bill.frequency != BillFrequency.oneOff) ...[
            const Gap(4),
            Text(
              'Each copy advances dates by one $_frequencyLabel.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const Gap(16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: _count > 1 ? () => setState(() => _count--) : null,
              ),
              const Gap(8),
              SizedBox(
                width: 48,
                child: Text(
                  '$_count',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              const Gap(8),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: _count < 24 ? () => setState(() => _count++) : null,
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.offer ? 'Not now' : 'Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _count),
          child: Text('Create $_count ${_count == 1 ? 'copy' : 'copies'}'),
        ),
      ],
    );
  }
}
