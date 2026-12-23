/// NeedsPod — what the Share screen shows while the bills are on the device.
///
// Time-stamp: <Wednesday 2026-12-23 12:00:00 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3 (the "License");
///
/// License: https://opensource.org/license/gpl-3-0

library;

import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';

/// 20261223 gjw Sharing is between Pods, so with no Pod in use say how to
/// get one in use rather than fail.

class NeedsPod extends StatelessWidget {
  const NeedsPod({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.share_outlined, size: 48, color: cs.onSurfaceVariant),
            const Gap(12),
            Text(
              'Your bills are kept on this device. Log in to your Pod, from '
              'the status bar, with your security key, to move them there. '
              'Then you can share them with other Pod owners, and see the '
              'bills they share with you.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
