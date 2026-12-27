import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool _firstSnapshotLoaded = false;

  void _showClearDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xff0d0f12),
        title: const Text(
          'Clear all notifications?',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: const Text(
          'This action cannot be undone. All notification history will be deleted.',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _clearAllNotifications();
            },
            child: const Text(
              'Clear',
              style: TextStyle(
                color: Color(0xffff5252),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _clearAllNotifications() async {
    try {
      final collection = FirebaseFirestore.instance.collection('events');
      final snapshot = await collection.get();

      for (var doc in snapshot.docs) {
        await doc.reference.delete();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All notifications cleared'),
            duration: Duration(seconds: 2),
            backgroundColor: Color(0xff43d17a),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: const Color(0xffff5252),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff8f9fa),
      appBar: AppBar(
        backgroundColor: const Color(0xfff8f9fa),
        elevation: 0,
        title: const Text(
          'Notifications',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: Colors.black87,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _showClearDialog,
            icon: const Icon(Icons.delete_sweep_rounded),
            color: Colors.black87,
            tooltip: 'Clear all notifications',
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('events')
            .orderBy('timestamp', descending: true)
            .limit(100)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _messageState(
              Icons.error_outline,
              'Could not load notifications',
              'Check your Firebase connection and Firestore index.',
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: Color(0xff0d0f12),
              ),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          if (!_firstSnapshotLoaded) {
            _firstSnapshotLoaded = true;
          } else if (snapshot.hasData) {
            for (final change in snapshot.data!.docChanges) {
              if (change.type == DocumentChangeType.added) {
                SystemSound.play(SystemSoundType.alert);
                break;
              }
            }
          }

          if (docs.isEmpty) {
            return _messageState(
              Icons.notifications_none_rounded,
              'No notifications yet',
              'Security events will appear here automatically.',
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              return _eventCard(docs[index]);
            },
          );
        },
      ),
    );
  }

  Widget _messageState(IconData icon, String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 52, color: Colors.black26),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _eventCard(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final type = (data['type'] ?? 'system').toString();
    final message = (data['message'] ?? 'Security event').toString();
    final source = (data['source'] ?? '').toString();
    final method = (data['accessMethod'] ?? data['method'] ?? '').toString();
    final timestamp = data['timestamp'];

    final info = _eventInfo(type, method);
    final time = timestamp is Timestamp
        ? DateFormat('dd MMM • HH:mm').format(timestamp.toDate())
        : 'Just now';

    final displayMessage = message.isEmpty ? info.description : message;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xff0d0f12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withOpacity(0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 5,
              decoration: BoxDecoration(
                color: info.color,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(16),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: info.color.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(info.icon, color: info.color, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  info.title,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              Text(
                                time,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.5),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            displayMessage,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.7),
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 7,
                            children: [
                              if (method.isNotEmpty)
                                _chip(_methodLabel(method), info.color),
                              if (source.isNotEmpty)
                                _chip(_sourceLabel(source), Colors.white54),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withOpacity(0.2),
          width: 0.5,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _methodLabel(String method) {
    switch (method.toLowerCase()) {
      case 'face':
      case 'face recognition':
        return 'Face Recognition';
      case 'qr':
      case 'qr code':
        return 'QR Code';
      case 'keypad':
        return 'Keypad';
      case 'app':
      case 'mobile app':
        return 'Mobile App';
      default:
        return method;
    }
  }

  String _sourceLabel(String source) {
    switch (source.toLowerCase()) {
      case 'face_ai':
        return 'Face AI';
      case 'esp32':
        return 'ESP32';
      case 'flutter':
        return 'Mobile App';
      default:
        return source;
    }
  }

  _EventInfo _eventInfo(String type, String method) {
    final t = type.toLowerCase();

    if (t == 'access_granted' || t == 'door_unlocked') {
      switch (method.toLowerCase()) {
        case 'face':
          return _EventInfo(
            'Access Granted • Face',
            'Door opened using face recognition.',
            Icons.face_rounded,
            const Color(0xff43d17a),
          );
        case 'qr':
          return _EventInfo(
            'Access Granted • QR',
            'Door opened using a valid QR code.',
            Icons.qr_code_2_rounded,
            const Color(0xff43d17a),
          );
        case 'keypad':
          return _EventInfo(
            'Access Granted • Keypad',
            'Door opened using the keypad.',
            Icons.dialpad_rounded,
            const Color(0xff43d17a),
          );
        default:
          return _EventInfo(
            'Access Granted • App',
            'Door opened from the mobile app.',
            Icons.phone_android_rounded,
            const Color(0xff43d17a),
          );
      }
    }

    switch (t) {
      case 'access_denied':
        return _EventInfo(
          'Access Denied',
          'An unauthorized access attempt was detected.',
          Icons.block_rounded,
          const Color(0xffff5252),
        );
      case 'laser':
        return _EventInfo(
          'Laser Sensor Alert',
          'The laser sensor detected a change.',
          Icons.linear_scale_rounded,
          const Color(0xffffb020),
        );
      case 'motion':
      case 'ultrasonic':
        return _EventInfo(
          'Ultrasonic Alert',
          'The ultrasonic sensor detected nearby movement.',
          Icons.radar_rounded,
          const Color(0xffff8a3d),
        );
      case 'alarm':
        return _EventInfo(
          'Alarm Triggered',
          'One or more security sensors triggered the alarm.',
          Icons.notifications_active_rounded,
          const Color(0xffff5252),
        );
      case 'sensor_restored':
      case 'alarm_restored':
        return _EventInfo(
          'Sensor Restored',
          'The security sensor returned to a normal state.',
          Icons.check_circle_outline_rounded,
          const Color(0xff43d17a),
        );
      case 'door_close':
      case 'door_locked':
        return _EventInfo(
          'Door Locked',
          'The main door was locked automatically.',
          Icons.lock_rounded,
          const Color(0xff63a4ff),
        );
      case 'panic':
      case 'panic_lockdown':
        return _EventInfo(
          'Emergency Lockdown',
          'Emergency mode was activated and the locks were closed.',
          Icons.warning_amber_rounded,
          const Color(0xffff3b30),
        );
      case 'panic_cleared':
        return _EventInfo(
          'Emergency Cleared',
          'Emergency mode was cleared.',
          Icons.verified_rounded,
          const Color(0xff43d17a),
        );
      case 'armed':
      case 'system_armed':
        return _EventInfo(
          'System Armed',
          'Security monitoring is active.',
          Icons.shield_rounded,
          const Color(0xffffb020),
        );
      case 'disarmed':
      case 'system_disarmed':
        return _EventInfo(
          'System Disarmed',
          'Security monitoring is inactive.',
          Icons.shield_outlined,
          const Color(0xff9aa0aa),
        );
      default:
        return _EventInfo(
          'System Event',
          'A new security event was recorded.',
          Icons.info_outline_rounded,
          const Color(0xff63a4ff),
        );
    }
  }
}

class _EventInfo {
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  const _EventInfo(
    this.title,
    this.description,
    this.icon,
    this.color,
  );
}