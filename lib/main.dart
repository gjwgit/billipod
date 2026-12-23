/// BillPod — bill management with Solid Pod storage.
///
// Time-stamp: <Sunday 2026-10-11 15:31:51 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3 (the "License").
///
/// License: https://opensource.org/license/gpl-3-0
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
/// This main.dart can be used as a template for any solidui base app (and in
/// general for any Flutter app). It contains no app specific settings but
/// includes some settings that you may want to tune, like the minimum window
/// size for desktop apps, etc.
///
/// Authors: Graham Williams

library;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:solidui/solidui.dart';
import 'package:window_manager/window_manager.dart';

import 'package:billipod/app_scaffold.dart';
import 'package:billipod/constants/app.dart';
import 'package:billipod/services/app_provider.dart';
import 'package:billipod/services/pod_login_record.dart';

// 20260402 gjw Below is the main entry point for the application.  For main()
// we require [async] because we asynchronously [await] the window manager as
// below. Often, `main()` will include just the call [runApp].

void main() async {
  // 20260402 gjw Optionally for development we utilise [debugPrint] to trace
  // execution, and note that the output is not shown on a `--release`. To
  // quieten the `--debug` running we can globally remove [debugPrint] messages
  // by mapping it to null (no op).
  //
  // debugPrint = (String? message, {int? wrapWidth}) {
  //   null;
  // };

  // 20260402 gjw We want to ensure Flutter bindings are initialised for async
  // operations particularly to set the Linux desktop window [title] as we do
  // below.

  WidgetsFlutterBinding.ensureInitialized();
  SolidSecurityKeyCentralManager.instance;
  if (isDesktop) {
    await windowManager.ensureInitialized();

    // 20260808 gjw Route the window close button through the app so an editor
    // with unsaved changes can prompt to save, discard, or keep editing.

    await SolidWindowCloseGuard.enable();

    // 20260402 gjw For our desktop app we tune various window oriented
    // settings.

    // 20260913 gjw Shown through solidui, which opens the window at the size
    // it was last left at and keeps that size up to date as it is resized.
    // The user sets the size, and turns remembering it off, under Settings in
    // the profile menu.

    await SolidWindowSize.show(
      const WindowOptions(
        title: appTitle,
        minimumSize: Size(500, 800),
        backgroundColor: Colors.transparent,
        skipTaskbar: false,
        titleBarStyle: TitleBarStyle.normal,
      ),
    );
  }

  // 20261223 gjw Skip the login page only on a device that has never been
  // logged in to a Pod from BilliPod. See PodLoginRecord.

  final skipLogin = !await PodLoginRecord.seen();

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppProvider(),
      child: BilliPodApp(skipLogin: skipLogin),
    ),
  );
}

class BilliPodApp extends StatefulWidget {
  const BilliPodApp({super.key, this.skipLogin = true});

  /// Whether to go straight into the app at start-up, rather than show the
  /// login page. A saved session that can be restored goes straight in
  /// either way. See PodLoginRecord.

  final bool skipLogin;

  @override
  State<BilliPodApp> createState() => _BilliPodAppState();
}

class _BilliPodAppState extends State<BilliPodApp> {
  @override
  void initState() {
    super.initState();
    _initTheme();
    solidThemeNotifier.addListener(() => setState(() {}));
  }

  Future<void> _initTheme() async {
    await solidThemeNotifier.initialize();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appTitle,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A5276)),
        useMaterial3: true,
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          showCloseIcon: true,
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A5276),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          showCloseIcon: true,
        ),
      ),
      themeMode: solidThemeNotifier.themeMode,

      // 20261223 gjw Login is NOT required to start, as for todopod and
      // rolopod. Bills are kept on this device until the user logs in to a
      // Pod, from the status bar; they are then merged into the Pod. After
      // that a saved session is restored at start-up (autoLogin), so the Pod
      // is used by default. Once a Pod has been used, a session that cannot
      // be restored stops at the login page instead, whose close button still
      // goes into the app with the bills on this device.
      home: SolidLogin(
        skipLogin: widget.skipLogin,
        appDirectory: appDirectory,
        title: appTitle.replaceAll(' - ', '\n'),
        image: const AssetImage('assets/images/app_image.jpg'),
        logo: const AssetImage('assets/images/app_icon.png'),
        link: 'https://github.com/gjwgit/billipod',
        clientId: 'https://gjwgit.github.io/billipod/client-profile.jsonld',
        redirectUris: kIsWeb
            ? ['${Uri.base.origin}/redirect.html']
            : const [
                'com.togaware.billipod://redirect',
                'http://localhost:4400/redirect.html',
              ],
        child: const SolidWriteFailureListener(child: AppScaffold()),
      ),
    );
  }
}
