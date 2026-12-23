/// BillPod - app-wide constants.
///
// Time-stamp: <Friday 2026-08-21 09:08:43 +1000 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3 (the "License");
///
/// License: https://opensource.org/license/gpl-3-0
//
//
// This program is free software: you can redistribute it and/or modify it under
// the terms of the GNU General Public License as published by the Free Software
// Foundation, either version 3 of the License, or (at your option) any later
// version.
//
// This program is distributed in the hope that it will be useful, but WITHOUT
// ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
// FOR A PARTICULAR PURPOSE. See the GNU General Public License for more
// details.
//
// You should have received a copy of the GNU General Public License along with
// this program.  If not, see <https://opensource.org/license/gpl-3-0>.
///
/// Authors: Graham Williams

library;

const String appName = 'BilliPod';

/// Application title displayed as the window title.

const String appTitle = 'BilliPod - Manage Your Bills';

/// Text shown in the SolidScaffold About dialog (accessed via the appbar
/// info button). Supports basic Markdown.

const String aboutText = ''' BilliPod helps you track your bills — expected,
scheduled, and paid. Log in to your personal Solid Pod and everything is
stored there encrypted, so your data stays private, secure, and under your
control. Without a Pod your bills are kept on this device, and move to your
Pod when you first log in.

A common workflow is to create new bills as **Expected** bills. Once a
notification of the bill is recieved, often by email, tap the **Duplicate**
button (if it is a regular bill) and then move it to **Scheduled**.  The
**Duplicate** button will create the next **Expected** bill according to the
**Frequency**.

### Key features

- Scheduled, Expected and Past views of your bills
- Due dates, amounts, fees and payment methods
- Recurring and one-off bills
- PDF view of your bills for any date range
- Export and import all bills as JSON
- Use without a Pod, with your bills kept on this device
- Share bills with other Pod owners
- Security key management for encrypted data
- Theme switching (light / dark / system)
''';

const String appDirectory = 'billipod';
const String billsFileName = 'bills.ttl';

/// How many months ahead to expand recurring bills.
const int expansionMonths = 12;

/// Payment method options.
const List<String> paymentMethods = [
  'Direct Debit',
  'BPAY',
  'Bank Transfer',
  'Credit Card',
  'Debit Card',
  'Cheque',
  'Cash',
  'PayPal',
  'Other',
];

/// Notification method options.
const List<String> notificationMethods = [
  'Email',
  'Post',
  'SMS',
  'App',
  'None',
  'Other',
];
