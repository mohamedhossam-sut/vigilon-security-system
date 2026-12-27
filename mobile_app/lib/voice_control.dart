import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

// ✅ Custom Colors
const Color primaryBlue = Color(0xFF121A2A); // RGB(18, 24, 42)
const Color accentGold = Color(0xFFE7AC52); // RGB(231, 172, 82)

/// ✅ Voice Control Sheet - Compact Design (Half Screen)
class VoiceControlSheet extends StatefulWidget {
  final Function() onArm;
  final Function() onDisarm;
  final Function() onOpenDoor;
  final Function() onCloseDoor;
  final Function() onPanic;
  final Function() onGetStatus;

  const VoiceControlSheet({
    super.key,
    required this.onArm,
    required this.onDisarm,
    required this.onOpenDoor,
    required this.onCloseDoor,
    required this.onPanic,
    required this.onGetStatus,
  });

  @override
  State<VoiceControlSheet> createState() => _VoiceControlSheetState();
}

class _VoiceControlSheetState extends State<VoiceControlSheet>
    with SingleTickerProviderStateMixin {
  final stt.SpeechToText _speechToText = stt.SpeechToText();
  bool _isListening = false;
  String _lastWords = '';
  String _feedback = 'Ready to listen...';
  bool _isInitialized = false;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
    _initSpeech();
  }

  bool _initializingSpeech = false;

  Future<void> _initSpeech() async {
    if (_isInitialized || _initializingSpeech) return;

    _initializingSpeech = true;
    _setFeedback('🎤 Preparing microphone...');

    try {
      // IMPORTANT:
      // speech_to_text should be initialized only once per session.
      // On iOS this call also triggers the native permission requests.
      final available = await _speechToText.initialize(
        debugLogging: false,
        onError: (error) {
          debugPrint('Speech error: ${error.errorMsg}');
          if (mounted) {
            setState(() {
              _isListening = false;
              _feedback = '❌ ${error.errorMsg}';
            });
          }
        },
        onStatus: (status) {
          debugPrint('Speech status: $status');

          if (!mounted) return;

          if (status == 'listening') {
            setState(() {
              _isListening = true;
              _feedback = '🎤 Listening...';
            });
          } else if (status == 'notListening' || status == 'done') {
            setState(() {
              _isListening = false;
            });
          }
        },
      );

      if (!mounted) return;

      setState(() {
        _isInitialized = available;
        _feedback = available
            ? '✅ Ready'
            : '❌ Speech recognition is not available';
      });
    } catch (e, stackTrace) {
      debugPrint('Speech initialization error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        setState(() {
          _isInitialized = false;
          _isListening = false;
          _feedback = '❌ Microphone / Speech permission required';
        });
      }
    } finally {
      _initializingSpeech = false;
    }
  }

  Future<void> _startListening() async {
    if (_isListening) return;

    if (!_isInitialized) {
      await _initSpeech();
      if (!_isInitialized || !mounted) return;
    }

    try {
      if (mounted) {
        setState(() {
          _isListening = true;
          _lastWords = '';
          _feedback = '🎤 Listening...';
        });
      }

      await _speechToText.listen(
        onResult: (result) {
          if (!mounted) return;

          final words = result.recognizedWords.trim();

          setState(() {
            _lastWords = words;

            if (result.finalResult && words.isNotEmpty) {
              _feedback = '✓ Processing...';
            } else if (words.isNotEmpty) {
              _feedback = '🎤 $words';
            }
          });

          if (result.finalResult && words.isNotEmpty) {
            _processCommand(words);

            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                setState(() => _feedback = '✅ Done');
              }
            });
          }
        },
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
      );
    } catch (e, stackTrace) {
      debugPrint('Speech listen error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        setState(() {
          _isListening = false;
          _feedback = '❌ Could not start microphone';
        });
      }
    }
  }

  void _stopListening() async {
    try {
      await _speechToText.stop();
      if (mounted) {
        setState(() {
          _isListening = false;
          _feedback = 'Ready to listen...';
        });
      }
    } catch (e) {
      debugPrint('Error: $e');
    }
  }

  void _processCommand(String command) {
    final cmd = command.toLowerCase().trim();

    if (cmd.contains('arm') && !cmd.contains('disarm')) {
      widget.onArm();
      return;
    }

    if (cmd.contains('disarm')) {
      widget.onDisarm();
      return;
    }

    if (cmd.contains('open') && cmd.contains('door')) {
      widget.onOpenDoor();
      return;
    }

    if (cmd.contains('close') || cmd.contains('lock')) {
      widget.onCloseDoor();
      return;
    }

    if (cmd.contains('panic')) {
      widget.onPanic();
      return;
    }

    if (cmd.contains('status')) {
      widget.onGetStatus();
      return;
    }
  }

  void _setFeedback(String msg) {
    if (mounted) {
      setState(() => _feedback = msg);
    }
  }

  @override
  void dispose() {
    // Stop recognition before disposing the native speech object.
    _speechToText.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : const Color(0xff111111);
    final surface = isDark ? const Color(0xff1e1e1e) : Colors.grey[100]!;
    final bg = isDark ? const Color(0xff121212) : Colors.white;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.5, // نص الشاشة فقط
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle Bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [primaryBlue, Color(0xFF1F2E48)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.mic, color: accentGold, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Voice Control',
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(Icons.close, color: textColor, size: 16),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Status Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isListening ? accentGold : Colors.grey.shade300,
                  width: 1.5,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _feedback,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (_isListening)
                    AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        return Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accentGold.withOpacity(0.5 + _pulseController.value * 0.5),
                            boxShadow: [
                              BoxShadow(
                                color: accentGold.withOpacity(0.3 * (1 - _pulseController.value)),
                                blurRadius: 6,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  else
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.green.shade400,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Mic Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: !_isInitialized
                    ? null
                    : (_isListening ? _stopListening : _startListening),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isListening ? accentGold : primaryBlue,
                  disabledBackgroundColor: Colors.grey.shade400,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: _isListening ? 6 : 3,
                  shadowColor: (_isListening ? accentGold : primaryBlue).withOpacity(0.3),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _isListening ? Icons.stop : Icons.mic,
                      size: 20,
                      color: _isListening ? Colors.black87 : Colors.white,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      !_isInitialized
                          ? 'Init...'
                          : (_isListening ? 'Stop' : 'Start'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _isListening ? Colors.black87 : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Commands Title - صغير جداً
            Text(
              'Commands:',
              style: TextStyle(
                color: textColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),

            const SizedBox(height: 8),

            // Commands List - مختصرة جداً
            SizedBox(
              height: 100,
              child: ListView(
                scrollDirection: Axis.vertical,
                shrinkWrap: true,
                children: [
                  _compactCommand('🔐 arm', 'Arm system'),
                  _compactCommand('🔓 disarm', 'Disarm system'),
                  _compactCommand('🚪 open door', 'Open door'),
                  _compactCommand('🔒 close', 'Close door'),
                  _compactCommand('🚨 panic', 'Emergency'),
                  _compactCommand('📊 status', 'Check status'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _compactCommand(String command, String desc) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xff1e1e1e) : Colors.grey[100]!;
    final textColor = isDark ? Colors.white : const Color(0xff111111);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.grey.shade300.withOpacity(0.3),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              command,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            Text(
              desc,
              style: TextStyle(
                fontSize: 9,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }
}