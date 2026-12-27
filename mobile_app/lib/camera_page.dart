import 'package:flutter/material.dart';

class CameraPage extends StatefulWidget {
  final String streamUrl;

  const CameraPage({
    super.key,
    this.streamUrl = 'http://192.168.1.50/stream',
  });

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  Key _imageKey = UniqueKey();

  void _refreshCamera() {
    setState(() {
      _imageKey = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final bg =
        isDark ? const Color(0xff121212) : Colors.white;

    final textColor =
        isDark ? Colors.white : const Color(0xff111111);

    return Scaffold(
      backgroundColor: bg,

      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,

        iconTheme: IconThemeData(
          color: textColor,
        ),

        title: Text(
          'Live Camera',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),

        actions: [
          IconButton(
            icon: Icon(
              Icons.refresh,
              color: textColor,
            ),
            onPressed: _refreshCamera,
          ),
        ],
      ),

      body: Padding(
        padding: const EdgeInsets.all(12),

        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),

          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: Colors.black,

            child: Stack(
              alignment: Alignment.center,

              children: [

                // ============================================
                // ESP32-CAM LIVE STREAM
                // ============================================

                Image.network(
                  widget.streamUrl,
                  key: _imageKey,

                  width: double.infinity,
                  height: double.infinity,

                  fit: BoxFit.contain,

                  gaplessPlayback: true,

                  loadingBuilder: (
                    context,
                    child,
                    loadingProgress,
                  ) {
                    if (loadingProgress == null) {
                      return child;
                    }

                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          CircularProgressIndicator(
                            color: Colors.white,
                          ),

                          SizedBox(height: 16),

                          Text(
                            'Connecting to camera...',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    );
                  },

                  errorBuilder: (
                    context,
                    error,
                    stackTrace,
                  ) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),

                        child: Column(
                          mainAxisSize: MainAxisSize.min,

                          children: [
                            Icon(
                              Icons.videocam_off,
                              color: Colors.white,
                              size: 55,
                            ),

                            SizedBox(height: 16),

                            Text(
                              'Camera connection failed',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            SizedBox(height: 8),

                            Text(
                              'Make sure the phone and ESP32-CAM are connected to the same Wi-Fi.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                // ============================================
                // LIVE INDICATOR
                // ============================================

                Positioned(
                  top: 16,
                  left: 16,

                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),

                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.65),
                      borderRadius: BorderRadius.circular(20),
                    ),

                    child: const Row(
                      mainAxisSize: MainAxisSize.min,

                      children: [
                        Icon(
                          Icons.circle,
                          color: Colors.red,
                          size: 9,
                        ),

                        SizedBox(width: 6),

                        Text(
                          'LIVE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}