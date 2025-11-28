import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:test_run/pages/admin_page.dart';

import 'pages/home_page.dart';
import 'pages/login_page.dart';
import 'widgets/public_safety_app.dart';
import 'services/foreground_service.dart';
import 'services/notification_service.dart';

// Add this global navigator key
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  

  await NotificationService.initialize();

  await NotificationService.showPersistentNotification(
    id: 999,
    title: 'ResQ is Active',
    body: 'Your safety is being monitored.',
  );

  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'resq_foreground_channel',
      channelName: 'ResQ Foreground Service',
      channelDescription: 'This notification keeps ResQ running in the background',
      channelImportance: NotificationChannelImportance.DEFAULT,
      priority: NotificationPriority.DEFAULT,
      visibility: NotificationVisibility.VISIBILITY_PUBLIC,
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(5000),
      autoRunOnBoot: true,
      allowWakeLock: true,
      allowWifiLock: true,
    ),
  );

  await startResQForegroundService();

  await Supabase.initialize(
    anonKey: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZoc25hZGtlZXFlb3J4a3JhdHZqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Mzg1NzE1MDcsImV4cCI6MjA1NDE0NzUwN30.dXTPfR8RmsPmwWyvTLKVMhFp3WjziXi2wZnLXAZtmnc",
    url: "https://vhsnadkeeqeorxkratvj.supabase.co",
  );

  final session = Supabase.instance.client.auth.currentSession;

  runApp(PublicSafetyApp(
    startingPage: session != null ? HomePage() : LoginPage(),
    navigatorKey: navigatorKey,
    home: AdminPage(), // Pass the navigator key to your app
  ));
}