import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    hide Person;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';
import 'recurrence.dart';

/// Schedules one local notification per task for its next due date.
class Reminders {
  Reminders._();
  static final instance = Reminders._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Called with a task id when a reminder is tapped.
  void Function(int taskId)? onOpenTask;

  /// Task id from a tap that launched the app, if any.
  int? launchTaskId;

  Future<void> init() async {
    if (_ready || kIsWeb) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Fall back to UTC if the zone is unknown.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (r) {
        final id = int.tryParse(r.payload ?? '');
        if (id != null) onOpenTask?.call(id);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      launchTaskId =
          int.tryParse(launch?.notificationResponse?.payload ?? '');
    }
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    _ready = true;
  }

  /// Replaces all scheduled reminders.
  Future<void> rescheduleAll(List<Task> tasks, List<Person> people,
      {required int hour, required int minute}) async {
    if (!_ready) return;
    await _plugin.cancelAll();
    final now = tz.TZDateTime.now(tz.local);
    final byId = {for (final p in people) p.id: p};
    for (final t in tasks) {
      if (t.archived || t.nextDue == null || t.id == null) continue;
      final day = t.nextDue!.subtract(Duration(days: t.remindDaysBefore));
      var when = tz.TZDateTime(tz.local, day.year, day.month, day.day, hour, minute);
      // Overdue or today-but-past: remind a minute from now so it isn't lost.
      if (when.isBefore(now)) {
        if (dateOnly(t.nextDue!).isBefore(dateOnly(DateTime.now()))) {
          continue; // Already overdue; shown in the app instead of nagging.
        }
        when = now.add(const Duration(minutes: 1));
      }
      final person = byId[t.assigneeId];
      final who = person == null ? '' : ' (${person.name})';
      final body = person == null
          ? 'Due ${_nice(t.nextDue!)}'
          : 'Due ${_nice(t.nextDue!)}. Tap to text ${person.name}.';
      await _plugin.zonedSchedule(
        id: t.id!,
        scheduledDate: when,
        title: '${t.title}$who',
        body: body,
        payload: '${t.id}',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'task_reminders',
            'Task reminders',
            channelDescription: 'Reminders for household tasks',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  static String _nice(DateTime d) {
    final today = dateOnly(DateTime.now());
    final diff = dateOnly(d).difference(today).inDays;
    if (diff == 0) return 'today';
    if (diff == 1) return 'tomorrow';
    return 'in $diff days';
  }
}

/// Opens the messaging app (or email) with a reminder for [person].
/// Returns false if neither a phone number nor an email is set.
Future<bool> sendReminderTo(Person person, Task task) async {
  final due = task.nextDue == null ? '' : ' (due ${fmtDate(task.nextDue!)})';
  final text = "Reminder from Butler's Book: ${task.title}$due."
      '${task.instructions.isEmpty ? '' : '\n${task.instructions}'}';
  if (person.phone.trim().isNotEmpty) {
    final uri = Uri(
      scheme: 'sms',
      path: person.phone.trim(),
      queryParameters: {'body': text},
    );
    return launchUrl(uri);
  }
  if (person.email.trim().isNotEmpty) {
    final uri = Uri(
      scheme: 'mailto',
      path: person.email.trim(),
      query: 'subject=${Uri.encodeComponent('Reminder: ${task.title}')}'
          '&body=${Uri.encodeComponent(text)}',
    );
    return launchUrl(uri);
  }
  return false;
}
