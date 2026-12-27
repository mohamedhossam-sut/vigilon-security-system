import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import 'voice_control.dart';  // ✅ For VoiceControlSheet
import 'theme_controller.dart';
import 'vigilon_theme.dart';
import 'login_screen.dart' hide kAmber;
import 'notifications_page.dart';
import 'camera_page.dart';
import 'access_qr_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {

  int selectedTab = 0;
  String userName = "User";
  String currentDate = "";

  late AnimationController _doorTimerController;
  bool _doorOpening = false;
  bool _systemArmed = false;
  bool _systemPanic = false;

  @override
  void initState() {
    super.initState();

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      userName = (user.displayName?.isNotEmpty ?? false) ? user.displayName! : "Mohamed Hossam";
    } else {
      userName = "Mohamed Hossam";
    }

    currentDate = DateFormat('EEEE, d MMM').format(DateTime.now());

    _doorTimerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _doorTimerController.addStatusListener((status) async {
      if (status == AnimationStatus.completed) {
        await _closeDoorAutomatically();
      }
    });

    _loadInitialStatus();
  }

  Future<void> _loadInitialStatus() async {
    try {
      final doc = await FirebaseFirestore.instance.collection('system_status').doc('current').get();
      if (doc.exists) {
        final data = doc.data() ?? {};
        setState(() {
          _systemArmed = data['armed'] ?? false;
          _systemPanic = data['panic'] ?? false;
        });
      }
    } catch (e) {
      debugPrint('Error loading status: $e');
    }
  }

  @override
  void dispose() {
    _doorTimerController.dispose();
    super.dispose();
  }

  // ============================================================
  // VOICE SHEET
  // ============================================================

  void _showVoiceSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: false,
      backgroundColor: Colors.transparent,
      builder: (context) => VoiceControlSheet(
        onArm: () => _toggleArm(_systemArmed),
        onDisarm: () => _toggleArm(_systemArmed),
        onOpenDoor: _openDoor,
        onCloseDoor: _closeDoorAutomatically,
        onPanic: _panicLockdown,
        onGetStatus: _getStatus,
      ),
    );
  }

  // ============================================================
  // ARM / DISARM
  // ============================================================

  Future<void> _toggleArm(bool currentlyArmed) async {
    try {
      final newState = !currentlyArmed;

      await FirebaseFirestore.instance.collection('system_status').doc('current').set({
        'armed': newState,
        'panic': false,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await _addEvent(
        type: newState ? 'system_armed' : 'system_disarmed',
        message: newState ? 'System armed from mobile app' : 'System disarmed from mobile app',
      );

      setState(() {
        _systemArmed = newState;
        _systemPanic = false;
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(newState ? 'Security system ARMED' : 'Security system DISARMED'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint('Toggle arm error: $e');
    }
  }

  // ============================================================
  // OPEN DOOR
  // ============================================================

  Future<void> _openDoor() async {
    if (_doorOpening) return;

    setState(() {
      _doorOpening = true;
    });

    try {
      await FirebaseFirestore.instance.collection('actuators').doc('door').set({
        'locked': false,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await _addEvent(
        type: 'door_unlocked',
        message: 'Main door opened from mobile app',
      );

      if (!mounted) return;
      _doorTimerController.forward(from: 0);
    } catch (e) {
      debugPrint('Open door error: $e');
      if (!mounted) return;
      setState(() {
        _doorOpening = false;
      });
    }
  }

  // ============================================================
  // CLOSE DOOR
  // ============================================================

  Future<void> _closeDoorAutomatically() async {
    try {
      await FirebaseFirestore.instance.collection('actuators').doc('door').set({
        'locked': true,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await _addEvent(
        type: 'door_locked',
        message: 'Main door automatically closed',
      );

      if (!mounted) return;
      setState(() {
        _doorOpening = false;
      });
    } catch (e) {
      debugPrint('Auto close door error: $e');
    }
  }

  // ============================================================
  // PANIC
  // ============================================================

  Future<void> _panicLockdown() async {
    try {
      if (_doorOpening) {
        _doorTimerController.stop();
        if (mounted) {
          setState(() {
            _doorOpening = false;
          });
        }
      }

      await FirebaseFirestore.instance.collection('system_status').doc('current').set({
        'armed': true,
        'panic': true,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await FirebaseFirestore.instance.collection('actuators').doc('door').set({
        'locked': true,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await _addEvent(
        type: 'panic_lockdown',
        message: 'Emergency lockdown activated - all locks closed',
      );

      setState(() {
        _systemArmed = true;
        _systemPanic = true;
        _doorOpening = false;
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('EMERGENCY LOCKDOWN ACTIVATED\nAll locks are closed.'),
          duration: Duration(seconds: 3),
        ),
      );
    } catch (e) {
      debugPrint('Panic error: $e');
    }
  }

  // ============================================================
  // STATUS
  // ============================================================

  Future<void> _getStatus() async {
    await _loadInitialStatus();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'System: ${_systemArmed ? "Armed ✅" : "Disarmed ❌"} | Panic: ${_systemPanic ? "ON 🚨" : "OFF ✅"}',
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ============================================================
  // ADD EVENT
  // ============================================================

  Future<void> _addEvent({required String type, required String message}) async {
    try {
      await FirebaseFirestore.instance.collection('events').add({
        'type': type,
        'message': message,
        'timestamp': FieldValue.serverTimestamp(),
        'source': 'mobile_app',
      });
    } catch (e) {
      debugPrint('Add event error: $e');
    }
  }

  // ============================================================
  // CAMERA
  // ============================================================

  Future<void> _openCamera() async {
    String streamUrl = 'http://192.168.1.50:81/stream';

    try {
      final doc = await FirebaseFirestore.instance.collection('config').doc('camera').get();
      streamUrl = doc.data()?['streamUrl'] ?? streamUrl;
    } catch (_) {}

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CameraPage(streamUrl: streamUrl),
      ),
    );
  }

  // ============================================================
  // QR
  // ============================================================

  void _openAccessQr() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AccessQrPage(),
      ),
    );
  }

  // ============================================================
  // SETTINGS
  // ============================================================

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _settingsSheet(),
    );
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> _logout() async {
    Navigator.pop(context);
    await FirebaseAuth.instance.signOut();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const LoginScreen(),
      ),
      (route) => false,
    );
  }

  // ============================================================
  // PANIC CONFIRMATION
  // ============================================================

  void _showPanicConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: kAlertRed),
            SizedBox(width: 8),
            Text('Emergency Lockdown'),
          ],
        ),
        content: const Text('This will immediately arm the system and lock all servos.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlertRed),
            onPressed: () async {
              Navigator.pop(context);
              await _panicLockdown();
            },
            child: const Text('LOCKDOWN'),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SETTINGS SHEET
  // ============================================================

  Widget _settingsSheet() {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, _) {
        final isDark = mode == ThemeMode.dark;
        final bg = isDark ? const Color(0xff1e1e1e) : Colors.white;
        final text = isDark ? Colors.white : const Color(0xff111111);
        final subtle = isDark ? const Color(0xff2a2a2a) : Colors.grey[100];

        return Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Settings',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: text),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(color: subtle, borderRadius: BorderRadius.circular(16)),
                child: Row(
                  children: [
                    Icon(isDark ? Icons.dark_mode : Icons.light_mode, color: text),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text('Dark Mode', style: TextStyle(fontSize: 16, color: text)),
                    ),
                    Switch(
                      value: isDark,
                      activeColor: Colors.white,
                      activeTrackColor: const Color(0xff111111),
                      onChanged: (_) => toggleTheme(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _logout,
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.red.withOpacity(0.1),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.logout, color: Colors.red),
                  label: const Text(
                    'Logout',
                    style: TextStyle(color: Colors.red, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : const Color(0xff111111);
    final subtleText = isDark ? Colors.grey[400]! : Colors.grey[600]!;
    final surface = isDark ? const Color(0xff1e1e1e) : Colors.grey[100]!;
    final accentDark = const Color(0xFF121A2A); // أزرق غامق
    final accentContent = isDark ? const Color(0xFF111111) : Colors.white;

    return Scaffold(
      body: IndexedStack(
        index: selectedTab,
        children: [
          _buildHomeTab(
            textColor: textColor,
            subtleText: subtleText,
            surface: surface,
            accentDark: accentDark,
            accentContent: accentContent,
          ),
          const NotificationsPage(),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(textColor: textColor, surface: surface),
      floatingActionButton: FloatingActionButton(
        onPressed: _showVoiceSheet,
        backgroundColor: const Color(0xFF121A2A),
        mini: true,
        tooltip: 'Voice Control',
        child: const Icon(Icons.mic, color: Color(0xFFE7AC52)),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  // ============================================================
  // HOME TAB
  // ============================================================

  Widget _buildHomeTab({
    required Color textColor,
    required Color subtleText,
    required Color surface,
    required Color accentDark,
    required Color accentContent,
  }) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(textColor, subtleText, surface),
            const SizedBox(height: 16),
            _buildStatusCard(surface, textColor, subtleText, accentDark, accentContent),
            const SizedBox(height: 20),
            Text(
              'QUICK ACTIONS',
              style: TextStyle(
                color: subtleText,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildDoorLockCard(surface, textColor, subtleText, accentDark, accentContent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildQrCard(surface, textColor, subtleText),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'SENSORS',
              style: TextStyle(
                color: subtleText,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            _buildSensorGrid(surface, textColor, accentDark, accentContent),
            const SizedBox(height: 16),
            _buildCameraRow(surface, textColor, subtleText),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(Color textColor, Color subtleText, Color surface) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(shape: BoxShape.circle, color: surface),
              padding: const EdgeInsets.all(6),
              child: Image.asset('assets/vigilon_logo.png', fit: BoxFit.contain),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Hi, $userName",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textColor),
                ),
                Text(currentDate, style: TextStyle(color: subtleText, fontSize: 12)),
              ],
            ),
          ],
        ),
        Row(
          children: [
            GestureDetector(
              onTap: _showPanicConfirmation,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFF121A2A).withOpacity(0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF121A2A).withOpacity(0.35)),
                ),
                child: const Icon(Icons.warning_amber_rounded, color: Color(0xFF121A2A), size: 21),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _openSettings,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: surface, shape: BoxShape.circle),
                child: Icon(Icons.settings_outlined, color: textColor, size: 19),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatusCard(
    Color surface,
    Color textColor,
    Color subtleText,
    Color accentDark,
    Color accentContent,
  ) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('system_status').doc('current').snapshots(),
      builder: (context, statusSnapshot) {
        final armed = statusSnapshot.data?.data()?['armed'] as bool? ?? false;

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('sensors').snapshots(),
          builder: (context, sensorsSnapshot) {
            final sensors = sensorsSnapshot.data?.docs ?? [];
            final totalSensors = sensors.length;
            final onlineSensors = sensors.where((doc) => doc.data()['online'] == true).length;

            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('events')
                  .orderBy('timestamp', descending: true)
                  .limit(1)
                  .snapshots(),
              builder: (context, eventSnapshot) {
                String lastEvent = 'No events yet';
                String eventTime = '';

                if (eventSnapshot.hasData && eventSnapshot.data!.docs.isNotEmpty) {
                  final event = eventSnapshot.data!.docs.first.data();
                  lastEvent = event['message']?.toString() ?? event['type']?.toString() ?? 'System event';
                  final timestamp = event['timestamp'];
                  if (timestamp is Timestamp) {
                    eventTime = DateFormat('HH:mm').format(timestamp.toDate());
                  }
                }

                final onCard = armed;
                final cardTextMain = onCard ? accentContent : textColor;
                final cardTextSub = onCard ? accentContent.withOpacity(0.6) : subtleText;
                final cardTextFaint = onCard ? accentContent.withOpacity(0.45) : subtleText;
                final dividerColor = onCard ? accentContent.withOpacity(0.15) : Colors.grey.withOpacity(0.2);
                final iconBg = onCard ? accentContent.withOpacity(0.12) : accentDark;

                return GestureDetector(
                  onTap: () => _toggleArm(armed),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: onCard ? accentDark : surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: onCard ? kAmber.withOpacity(0.5) : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: armed ? kSafeGreen : Colors.grey,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'SYSTEM STATUS',
                                  style: TextStyle(
                                    color: cardTextSub,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
                              child: Icon(
                                armed ? Icons.shield : Icons.shield_outlined,
                                color: kAmber,
                                size: 25,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          armed ? 'ARMED' : 'DISARMED',
                          style: TextStyle(
                            color: cardTextMain,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          armed ? 'Your system is protecting the area' : 'System protection is currently off',
                          style: TextStyle(color: cardTextSub, fontSize: 12),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Icon(Icons.sensors, size: 17, color: cardTextSub),
                            const SizedBox(width: 7),
                            Text(
                              '$onlineSensors/$totalSensors sensors online',
                              style: TextStyle(
                                color: cardTextMain,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Divider(color: dividerColor),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.history, size: 17, color: cardTextFaint),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'LAST EVENT',
                                    style: TextStyle(
                                      color: cardTextFaint,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    lastEvent,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: cardTextMain,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (eventTime.isNotEmpty)
                              Text(eventTime, style: TextStyle(color: cardTextFaint, fontSize: 10)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Tap to ${armed ? 'disarm' : 'arm'}',
                          style: TextStyle(color: cardTextFaint, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildDoorLockCard(
    Color surface,
    Color textColor,
    Color subtleText,
    Color accentDark,
    Color accentContent,
  ) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('actuators').doc('door').snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final locked = data?['locked'] as bool? ?? true;

        return AnimatedBuilder(
          animation: _doorTimerController,
          builder: (context, child) {
            final progress = _doorTimerController.value.clamp(0.0, 1.0);

            return GestureDetector(
              onTap: _doorOpening ? null : _openDoor,
              child: Container(
                height: 125,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16)),
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: _doorOpening ? progress : 0.0,
                        heightFactor: 1.0,
                        child: Container(decoration: BoxDecoration(color: textColor.withOpacity(0.16))),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                _doorOpening
                                    ? Icons.lock_open
                                    : (locked ? Icons.lock_outline : Icons.lock_open),
                                color: textColor,
                                size: 19,
                              ),
                              if (_doorOpening)
                                Text(
                                  '${(5 - (progress * 5)).ceil()}s',
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                )
                              else
                                const SizedBox(width: 20, height: 20),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            _doorOpening ? 'Door Open' : 'Main door',
                            style: TextStyle(
                              color: textColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _doorOpening ? 'Closing...' : (locked ? 'Locked' : 'Unlocked'),
                            style: TextStyle(color: subtleText, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildQrCard(Color surface, Color textColor, Color subtleText) {
    return GestureDetector(
      onTap: _openAccessQr,
      child: Container(
        height: 125,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.qr_code, color: textColor, size: 19),
            const Spacer(),
            Text('Access QR', style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text('Show or share', style: TextStyle(color: subtleText, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  Widget _buildSensorGrid(
    Color surface,
    Color textColor,
    Color accentDark,
    Color accentContent,
  ) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.5,
      children: [
        _sensorCard(
          docId: 'laser',
          label: 'Laser',
          icon: Icons.linear_scale,
          surface: surface,
          textColor: textColor,
          accentDark: accentDark,
          accentContent: accentContent,
        ),
        _sensorCard(
          docId: 'door',
          label: 'Ultrasonic',
          icon: Icons.straighten_outlined,
          surface: surface,
          textColor: textColor,
          accentDark: accentDark,
          accentContent: accentContent,
        ),
        _sensorCard(
          docId: 'piezo1',
          label: 'Piezo',
          icon: Icons.volume_up_outlined,
          surface: surface,
          textColor: textColor,
          accentDark: accentDark,
          accentContent: accentContent,
        ),
      ],
    );
  }

  Widget _sensorCard({
    required String docId,
    required String label,
    required IconData icon,
    required Color surface,
    required Color textColor,
    required Color accentDark,
    required Color accentContent,
  }) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('sensors').doc(docId).snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final online = data?['online'] as bool? ?? false;
        final triggered = (data?['triggered'] as bool?) ?? (data?['open'] as bool?) ?? false;
        final alert = online && triggered;
        final cardColor = alert ? accentDark : surface;
        final iconColor = alert ? kAlertRed : textColor;
        final statusColor = !online ? Colors.grey : (alert ? kAlertRed : kSafeGreen);
        final labelColor = alert ? accentContent : textColor;
        final statusText = !online ? 'Offline' : (alert ? 'Triggered' : 'Clear');

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: iconColor, size: 18),
              const Spacer(),
              Text(
                label,
                style: TextStyle(color: labelColor, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                  Text(statusText, style: TextStyle(color: statusColor, fontSize: 11.5)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCameraRow(Color surface, Color textColor, Color subtleText) {
    return GestureDetector(
      onTap: _openCamera,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: textColor.withOpacity(0.08), shape: BoxShape.circle),
              child: Icon(Icons.videocam_outlined, color: textColor, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Live camera', style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.w600)),
                  Text('Tap to view feed', style: TextStyle(color: subtleText, fontSize: 11.5)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: subtleText),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav({required Color textColor, required Color surface}) {
    return SafeArea(
      top: false,
      child: Container(
        height: 76,
        color: Colors.transparent,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navItem(index: 0, icon: Icons.shield_outlined, label: 'Home', textColor: textColor),
            _navItem(index: 1, icon: Icons.event_outlined, label: 'Events', textColor: textColor),
          ],
        ),
      ),
    );
  }

  Widget _navItem({
    required int index,
    required IconData icon,
    required String label,
    required Color textColor,
  }) {
    final selected = selectedTab == index;

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedTab = index;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 75,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: selected ? textColor : Colors.grey),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: selected ? textColor : Colors.grey,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}