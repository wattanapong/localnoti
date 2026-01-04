import 'dart:async';
import 'package:flutter/material.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

@pragma('vm:entry-point')
Future<void> alarmCallback() async {
  debugPrint("Alarm triggered at ${DateTime.now()}");

  // 1. Initialize notifications inside the background isolate
  final FlutterLocalNotificationsPlugin localNotifications = FlutterLocalNotificationsPlugin();
  
  const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
  const InitializationSettings initSettings = InitializationSettings(android: androidSettings);
  
  await localNotifications.initialize(initSettings);

  // 2. Define the notification look and feel
  const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
    'alarm_channel_id',
    'Interval Alarms',
    channelDescription: 'Notifications for repeating interval alarms',
    importance: Importance.max,
    priority: Priority.high,
    showWhen: true,
  );

  const NotificationDetails platformDetails = NotificationDetails(android: androidDetails);

  // 3. Show the notification
  await localNotifications.show(
    0, // Notification ID
    'Alarm Active!',
    'Your scheduled interval has passed.',
    platformDetails,
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize the Alarm Manager
  await AndroidAlarmManager.initialize();

  runApp(const MaterialApp(
    home: AlarmScreen(),
    debugShowCheckedModeBanner: false,
  ));
}

class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key});

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  int selectedHours = 0;
  int selectedMinutes = 1; // Default to 1 minute for easy testing
  bool isAlarmRunning = false;
  final int alarmId = 1001; // Unique ID for our periodic task

  final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();

  @override
  void initState() {
    super.initState();
    _setupNotifications();
  }

  // Requesting permissions for Android 13+
  Future<void> _setupNotifications() async {
    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initSettings = InitializationSettings(android: androidSettings);
    await _notificationsPlugin.initialize(initSettings);

    // Explicitly request permission for Android 13+ (API 33+)
    final androidImplementation = 
    _notificationsPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation != null) {
      await androidImplementation.requestNotificationsPermission();
    }
  }

  // ---  Start Alarm Interval ---
  Future<void> startAlarm() async {
    int totalMinutes = (selectedHours * 60) + selectedMinutes;
    
    if (totalMinutes <= 0) {
      _showSnackbar("Please select a valid interval.");
      return;
    }

    // Schedule the periodic task
    // wakeup: true ensures the device wakes up from doze mode
    // exact: true ensures timing is precise
    bool success = await AndroidAlarmManager.periodic(
      Duration(minutes: totalMinutes),
      alarmId,
      alarmCallback,
      exact: true,
      wakeup: true,
      rescheduleOnReboot: true,
    );

    if (success) {
      setState(() => isAlarmRunning = true);
      _showSnackbar("Alarm started for every $totalMinutes minutes.");
    }
  }

  Future<void> stopAlarm() async {
    bool success = await AndroidAlarmManager.cancel(alarmId);
    if (success) {
      setState(() => isAlarmRunning = false);
      _showSnackbar("Alarm stopped.");
    }
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("CPE Interval Notifier"),
        centerTitle: true,
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isAlarmRunning ? Icons.notifications_active : Icons.notifications_none,
                size: 120,
                color: isAlarmRunning ? Colors.green : Colors.grey,
              ),
              const SizedBox(height: 20),
              Text(
                isAlarmRunning ? "ALARM ACTIVE" : "SET INTERVAL",
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: isAlarmRunning ? Colors.green : Colors.black54,
                ),
              ),
              const SizedBox(height: 40),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _timeDropdown("Hours", selectedHours, 23, (val) => setState(() => selectedHours = val!)),
                  _timeDropdown("Mins", selectedMinutes, 59, (val) => setState(() => selectedMinutes = val!)),
                ],
              ),
              const SizedBox(height: 50),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isAlarmRunning ? Colors.redAccent : Colors.indigo,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: isAlarmRunning ? stopAlarm : startAlarm,
                  child: Text(
                    isAlarmRunning ? "STOP ALARM" : "START REPEATING ALARM",
                    style: const TextStyle(fontSize: 18, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timeDropdown(String label, int current, int max, ValueChanged<int?> onChanged) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        DropdownButton<int>(
          value: current,
          items: List.generate(max + 1, (i) => i)
              .map((i) => DropdownMenuItem(value: i, child: Text(i.toString().padLeft(2, '0'))))
              .toList(),
          onChanged: isAlarmRunning ? null : onChanged, // Disable if running
        ),
      ],
    );
  }
}