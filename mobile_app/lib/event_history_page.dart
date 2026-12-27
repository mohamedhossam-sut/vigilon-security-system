import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'vigilon_theme.dart';

class EventHistoryPage extends StatelessWidget {
  const EventHistoryPage({super.key});

  String _timeLabel(DateTime t) {
    final diff = DateTime.now().difference(t);
    

    if (diff.inMinutes < 1) {
      return 'Just now';
    }

    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    }

    if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    }

    if (diff.inDays < 2) {
      return 'Yesterday';
    }

    return '${t.day}/${t.month}/${t.year}';
  }

  // ============================================================
  // EVENT COLOR
  // ============================================================

  Color _colorFor(String? type) {
    switch (type) {
      // 🚨 Dangerous / alert events
      case 'motion':
      case 'laser':
      case 'face_unknown':
      case 'panic_lockdown':
      case 'lockdown':
        return kAlertRed;

      // ✅ Safe events
      case 'face_known':
      case 'system_armed':
      case 'armed':
      case 'door_locked':
      case 'door_close':
        return kSafeGreen;

      // ⚠️ Other events
      case 'system_disarmed':
      case 'disarmed':
      case 'door_unlocked':
      case 'door_open':
        return kAmber;

      default:
        return kMutedGrey;
    }
  }

  // ============================================================
  // EVENT ICON
  // ============================================================

  IconData _iconFor(String? type) {
    switch (type) {
      case 'motion':
        return Icons.directions_run;

      case 'laser':
        return Icons.linear_scale;

      case 'door_open':
        return Icons.meeting_room;

      case 'door_close':
        return Icons.door_front_door;

      case 'door_locked':
        return Icons.lock;

      case 'door_unlocked':
        return Icons.lock_open;

      case 'face_known':
        return Icons.face;

      case 'face_unknown':
        return Icons.no_accounts;

      case 'system_armed':
      case 'armed':
        return Icons.shield;

      case 'system_disarmed':
      case 'disarmed':
        return Icons.shield_outlined;

      case 'panic_lockdown':
      case 'lockdown':
        return Icons.warning_amber_rounded;

      default:
        return Icons.notifications;
    }
  }

  // ============================================================
  // EVENT TITLE
  // ============================================================

  String _eventTitle(String? type) {
    switch (type) {
      case 'panic_lockdown':
        return 'EMERGENCY LOCKDOWN';

      case 'system_armed':
        return 'SYSTEM ARMED';

      case 'system_disarmed':
        return 'SYSTEM DISARMED';

      case 'door_locked':
        return 'DOOR LOCKED';

      case 'door_unlocked':
        return 'DOOR UNLOCKED';

      case 'door_open':
        return 'DOOR OPENED';

      case 'door_close':
        return 'DOOR CLOSED';

      case 'face_known':
        return 'KNOWN FACE';

      case 'face_unknown':
        return 'UNKNOWN FACE';

      case 'motion':
        return 'MOTION DETECTED';

      case 'laser':
        return 'LASER TRIGGERED';

      default:
        return (type ?? 'Event')
            .replaceAll('_', ' ')
            .toUpperCase();
    }
  }

  // ============================================================
  // EVENT STATUS
  // ============================================================

  bool _isAlert(String? type) {
    return [
      'motion',
      'laser',
      'face_unknown',
      'panic_lockdown',
      'lockdown',
    ].contains(type);
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final bg =
        isDark ? const Color(0xff121212) : Colors.white;

    final textColor =
        isDark ? Colors.white : const Color(0xff111111);

    final surface =
        isDark ? const Color(0xff1e1e1e) : Colors.grey[100]!;

    return Scaffold(
      backgroundColor: bg,

      // ========================================================
      // APP BAR
      // ========================================================

      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,

        // IMPORTANT:
        // No back button because this page is opened
        // from Bottom Navigation.
        automaticallyImplyLeading: false,

        title: Text(
          'Event History',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w700,
          ),
        ),

        actions: [
          StreamBuilder<
              QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('events')
                .snapshots(),
            builder: (context, snapshot) {
              final count =
                  snapshot.data?.docs.length ?? 0;

              return Padding(
                padding: const EdgeInsets.only(
                  right: 16,
                ),
                child: Center(
                  child: Text(
                    '$count events',
                    style: const TextStyle(
                      color: kMutedGrey,
                      fontSize: 11,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),

      // ========================================================
      // EVENTS
      // ========================================================

      body: StreamBuilder<
          QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('events')
            .orderBy(
              'timestamp',
              descending: true,
            )
            .snapshots(),

        builder: (context, snapshot) {
          // ----------------------------------------------------
          // LOADING
          // ----------------------------------------------------

          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: kAmber,
              ),
            );
          }

          // ----------------------------------------------------
          // ERROR
          // ----------------------------------------------------

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: kAlertRed,
                      size: 48,
                    ),

                    const SizedBox(height: 12),

                    Text(
                      'Unable to load events',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      'Check your Firestore connection.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: kMutedGrey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          // ----------------------------------------------------
          // EMPTY
          // ----------------------------------------------------

          if (!snapshot.hasData ||
              snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment:
                    MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.history,
                    color: kMutedGrey,
                    size: 56,
                  ),

                  const SizedBox(height: 16),

                  Text(
                    'No events recorded yet',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 6),

                  const Text(
                    'Events will appear here when\nthe system detects activity.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: kMutedGrey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            );
          }

          final docs = snapshot.data!.docs;

          // ----------------------------------------------------
          // LIST
          // ----------------------------------------------------

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              16,
              8,
              16,
              24,
            ),
            itemCount: docs.length,

            itemBuilder: (context, i) {
              final data = docs[i].data();

              final type =
                  data['type'] as String?;

              final message =
                  data['message'] as String?;

              final timestamp =
                  (data['timestamp'] as Timestamp?)
                          ?.toDate() ??
                      DateTime.now();

              final imageUrl =
                  data['imageUrl'] as String?;

              final resolved =
                  data['resolved'] as bool? ??
                      !_isAlert(type);

              final color =
                  _colorFor(type);

              return Container(
                margin: const EdgeInsets.only(
                  bottom: 12,
                ),

                decoration: BoxDecoration(
                  color: surface,
                  borderRadius:
                      BorderRadius.circular(18),

                  border: type == 'panic_lockdown'
                      ? Border.all(
                          color:
                              kAlertRed.withOpacity(0.35),
                        )
                      : null,
                ),

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    // =================================================
                    // IMAGE
                    // =================================================

                    if (imageUrl != null &&
                        imageUrl.isNotEmpty)
                      ClipRRect(
                        borderRadius:
                            const BorderRadius.vertical(
                          top: Radius.circular(18),
                        ),

                        child: Image.network(
                          imageUrl,
                          height: 160,
                          width: double.infinity,
                          fit: BoxFit.cover,

                          errorBuilder:
                              (_, __, ___) {
                            return const SizedBox
                                .shrink();
                          },
                        ),
                      ),

                    // =================================================
                    // EVENT CONTENT
                    // =================================================

                    Padding(
                      padding:
                          const EdgeInsets.all(14),

                      child: Row(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,

                        children: [
                          // ICON
                          Container(
                            width: 42,
                            height: 42,

                            decoration:
                                BoxDecoration(
                              color: color
                                  .withOpacity(0.15),
                              shape:
                                  BoxShape.circle,
                            ),

                            child: Icon(
                              _iconFor(type),
                              color: color,
                              size: 19,
                            ),
                          ),

                          const SizedBox(width: 12),

                          // TEXT
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _eventTitle(type),
                                  style: TextStyle(
                                    color: textColor,
                                    fontWeight:
                                        FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),

                                const SizedBox(height: 4),

                                if (message != null &&
                                    message.isNotEmpty)
                                  Text(
                                    message,
                                    maxLines: 2,
                                    overflow:
                                        TextOverflow.ellipsis,
                                    style:
                                        const TextStyle(
                                      color: kMutedGrey,
                                      fontSize: 11.5,
                                    ),
                                  ),

                                const SizedBox(height: 5),

                                Text(
                                  _timeLabel(timestamp),
                                  style:
                                      const TextStyle(
                                    color: kMutedGrey,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 8),

                          // STATUS
                          Container(
                            padding:
                                const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),

                            decoration:
                                BoxDecoration(
                              color: resolved
                                  ? kSafeGreen
                                      .withOpacity(0.15)
                                  : kAlertRed
                                      .withOpacity(0.12),

                              borderRadius:
                                  BorderRadius.circular(
                                20,
                              ),
                            ),

                            child: Text(
                              resolved
                                  ? 'Resolved'
                                  : 'Active',

                              style: TextStyle(
                                color: resolved
                                    ? kSafeGreen
                                    : kAlertRed,
                                fontSize: 10,
                                fontWeight:
                                    FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}