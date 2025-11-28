

import 'dart:isolate';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

Future<void> startResQForegroundService() async {
  final isRunning = await FlutterForegroundTask.isRunningService;
  if (!isRunning) {
    await FlutterForegroundTask.startService(
      notificationTitle: 'ResQ is active',
      notificationText: 'Your safety is our priority.',
      callback: startCallback,
    );
  }
}

void startCallback() {
  FlutterForegroundTask.setTaskHandler(MyTaskHandler());
}

class MyTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter taskStarter) async {
    print('[ForegroundTask] Service started at $timestamp');
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    print('[ForegroundTask] Repeating event at $timestamp');
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isForegroundDestroyed) async {
    print('[ForegroundTask] Service destroyed at $timestamp');
  }

  @override
  void onNotificationButtonPressed(String id) {
    if (id == 'Stop') {
      FlutterForegroundTask.stopService();
    }
  }

  @override
  void onNotificationPressed() {
    FlutterForegroundTask.launchApp('/');
  }
}