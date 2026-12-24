/// AppScaffold — SolidScaffold with nav for BillPod.
///
// Time-stamp: <Sunday 2026-10-11 15:31:10 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3

library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:solidpod/solidpod.dart';
import 'package:solidui/solidui.dart';

import 'package:billipod/constants/app.dart';
import 'package:billipod/screens/all_screen.dart';
import 'package:billipod/screens/expected_screen.dart';
import 'package:billipod/screens/import_screen.dart';
import 'package:billipod/screens/past_screen.dart';
import 'package:billipod/screens/scheduled_screen.dart';
import 'package:billipod/screens/share_screen.dart';
import 'package:billipod/services/app_provider.dart'
    show AppProvider, StartupPhase;
import 'package:billipod/services/pod_login_record.dart';
import 'package:billipod/widgets/pod_refresh_action.dart';

class AppScaffold extends StatefulWidget {
  const AppScaffold({super.key});

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  bool _isKeySaved = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initKeys());
  }

  // 20261223 gjw Runs again each time the app is pushed over the login page,
  // so a login (or logout) from within the app lands here too. Logged out,
  // or with the security key declined, the bills live on this device; with a
  // key in hand they live on the Pod, and load() merges the device bills in.

  Future<void> _initKeys() async {
    final provider = context.read<AppProvider>();
    // 20261224 gjw Not yet known whether there is a Pod to unlock, so the
    // overlay first says only that the data is loading. See below.

    provider.setStartupPhase(StartupPhase.loading);
    try {
      var loggedIn = false;
      try {
        loggedIn = await isUserLoggedIn();
      } on Object catch (e) {
        debugPrint('[AppScaffold] login state unknown, using device: $e');
      }

      // 20261223 gjw From now on, start-up shows the login page whenever the
      // saved session cannot be restored. Recorded before the security key
      // is asked for: a login whose key was declined is a login all the same.

      if (loggedIn) await PodLoginRecord.note();

      // 20261224 gjw Only with a Pod login is there a Pod to unlock. Without
      // one the data comes from this device, and the overlay keeps saying
      // that it is loading.

      if (loggedIn) provider.setStartupPhase(StartupPhase.unlocking);
      if (!mounted) return;

      // 20261002 gjw Cancel on the security key prompt is not an error, and
      // must not be treated as success.
      //
      // getKeyFromUserIfRequired returns false when the prompt was dismissed
      // (solidui 1.3.0 widened it from void for exactly this). Before that,
      // _isKeySaved was set true unconditionally, so the status bar claimed a
      // cached key that was not there, and the Pod was then read with no key
      // to decrypt it — "You must first set the security key!", once per
      // file.
      //
      // 20261223 gjw Cancel leaves the user in the app with the prompt
      // dismissed, which is what Cancel should mean, and the bills are then
      // loaded from this device instead of the Pod. The key can still be
      // entered from the status bar, which moves them to the Pod.

      final hasKey =
          loggedIn && await getKeyFromUserIfRequired(context, widget);
      if (!mounted) return;
      setState(() => _isKeySaved = hasKey);
      provider.setOnPod(hasKey);
      provider.setStartupPhase(StartupPhase.loading);
      await provider.load();
    } on Exception catch (e) {
      debugPrint('[AppScaffold] key/load error: $e');
    } finally {
      provider.setStartupPhase(StartupPhase.ready);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onPod = context.watch<AppProvider>().onPod;
    return SolidScaffold(
      showLogout: false,
      showLogin: false,
      themeToggle: const SolidThemeToggleConfig(enabled: true),
      aboutConfig: const SolidAboutConfig(
        applicationName: appName,
        applicationIcon: Icon(Icons.receipt_long, size: 64),
        applicationLegalese: '© 2026 Togaware Pty Ltd',
        text: aboutText,
        docsUrl: 'https://gjwgit.github.io/billipod',
      ),
      appBar: SolidAppBarConfig(
        title: appName,
        versionConfig: const SolidVersionConfig(
          changelogUrl:
              'https://github.com/gjwgit/billipod/blob/dev/CHANGELOG.md',
        ),
        // 20261223 gjw Refresh from the Pod only while the bills are on it.

        actions: [
          if (onPod)
            buildPodRefreshAction(
              context: context,
              onRefresh: context.read<AppProvider>().refreshFromPod,
            ),
        ],
      ),
      menu: [
        const SolidMenuItem(
          title: 'Bills',
          icon: Icons.home,
          tooltip:
              '**Bills**\n\nEvery bill grouped by status: Scheduled, Expected and Past.',
          child: AllScreen(),
        ),
        const SolidMenuItem(
          title: 'Scheduled',
          icon: Icons.schedule_send_outlined,
          tooltip:
              '**Scheduled**\n\nPayments that have been notified and scheduled.',
          child: ScheduledScreen(),
        ),
        const SolidMenuItem(
          title: 'Expected',
          icon: Icons.upcoming_outlined,
          tooltip: '**Expected**\n\nBills expected but not yet notified.',
          child: ExpectedScreen(),
        ),
        const SolidMenuItem(
          title: 'Past',
          icon: Icons.check_circle_outline,
          tooltip: '**Past**\n\nBills that have been paid.',
          child: PastScreen(),
        ),
        const SolidMenuItem(
          title: 'Share',
          icon: Icons.share_outlined,
          tooltip:
              '**Share**\n\n'
              'Grant or revoke access to your bills for another Solid WebID.',
          child: ShareScreen(),
        ),
        const SolidMenuItem(
          title: 'Export/Import',
          icon: Icons.save_alt,
          tooltip:
              '**Export/Import**\n\n'
              'Export and import all bills as JSON or view as PDF.',
          child: ImportScreen(),
        ),
      ],
      statusBar: SolidStatusBarConfig(
        loginStatus: const SolidLoginStatus(),
        serverInfo: const SolidServerInfo(
          serverUri: SolidConfig.defaultServerUrl,
        ),
        securityKeyStatus: SolidSecurityKeyStatus(
          isKeySaved: _isKeySaved,
          title: 'BilliPod Security Keys',
          onKeyStatusChanged: (hasKey) {
            final was = _isKeySaved;
            setState(() => _isKeySaved = hasKey);

            // 20261223 gjw A key entered later, after it was declined at
            // startup, moves the bills from the device to the Pod. A key
            // can outlive a logout, so the login is checked as well.

            if (hasKey && !was) {
              final provider = context.read<AppProvider>();
              isUserLoggedIn().then((loggedIn) {
                if (loggedIn) provider.setOnPod(true);
                provider.load();
              });
            }
          },
        ),
      ),
    );
  }
}
