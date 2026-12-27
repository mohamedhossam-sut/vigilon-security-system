import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:share_plus/share_plus.dart';

/// Displays and shares the existing QR code image.
/// The QR image must exist at:
/// assets/access_qr.png
class AccessQrPage extends StatelessWidget {
  const AccessQrPage({super.key});

  static const String _assetPath = 'assets/access_qr.png';

  // ============================================================
  // SHARE QR CODE
  // ============================================================

  Future<void> _shareQr(BuildContext context) async {
    try {
      // Read QR image directly from assets
      final byteData = await rootBundle.load(_assetPath);

      final bytes = byteData.buffer.asUint8List();

      // Create XFile directly from memory.
      // No path_provider
      // No dart:io
      // No temporary file
      final qrFile = XFile.fromData(
        bytes,
        name: 'vigilon_access_qr.png',
        mimeType: 'image/png',
      );

      // Share directly
      await Share.shareXFiles(
        [qrFile],
        text: 'Vigilon home access QR code',
      );
    } catch (e) {
      debugPrint('QR Share Error: $e');

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not share the QR code: $e',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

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

    final subtleText =
        isDark ? Colors.grey[400]! : Colors.grey[600]!;

    return Scaffold(
      backgroundColor: bg,

      // ========================================================
      // APP BAR
      // ========================================================

      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,

        iconTheme: IconThemeData(
          color: textColor,
        ),

        title: Text(
          'Access QR',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      // ========================================================
      // BODY
      // ========================================================

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),

          child: Column(
            children: [

              const SizedBox(height: 24),

              // ==================================================
              // QR CONTAINER
              // ==================================================

              Container(
                padding: const EdgeInsets.all(20),

                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(24),
                ),

                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),

                  child: Image.asset(
                    _assetPath,

                    width: 240,
                    height: 240,

                    fit: BoxFit.contain,

                    errorBuilder:
                        (context, error, stackTrace) {
                      return SizedBox(
                        width: 240,
                        height: 240,

                        child: Center(
                          child: Text(
                            'Add your QR image at\n$_assetPath',

                            textAlign: TextAlign.center,

                            style: TextStyle(
                              color: subtleText,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // ==================================================
              // DESCRIPTION
              // ==================================================

              Text(
                'Scan this to enter the house',

                style: TextStyle(
                  color: subtleText,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 28),

              // ==================================================
              // SHARE BUTTON
              // ==================================================

              SizedBox(
                width: double.infinity,
                height: 50,

                child: ElevatedButton.icon(
                  onPressed: () => _shareQr(context),

                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        const Color(0xff111111),

                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(12),
                    ),
                  ),

                  icon: const Icon(
                    Icons.share,
                    color: Colors.white,
                  ),

                  label: const Text(
                    'Share QR code',

                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}