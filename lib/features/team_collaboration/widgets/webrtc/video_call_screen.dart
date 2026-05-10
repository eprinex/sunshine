import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/webrtc_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/webrtc_model.dart';

class VideoCallScreen extends ConsumerStatefulWidget {
  const VideoCallScreen({super.key});

  @override
  ConsumerState<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends ConsumerState<VideoCallScreen> {
  bool _isOverlay = false;

  @override
  Widget build(BuildContext context) {
    final webrtcState = ref.watch(webrtcControllerProvider);
    final webrtcController = ref.read(webrtcControllerProvider.notifier);
    final theme = Theme.of(context);

    // Eğer aktif arama yoksa başlatma ekranı göster
    if (webrtcState.currentCall == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: webrtcState.isLoading
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: Colors.green),
                    const SizedBox(height: 16),
                    const Text('Toplantı oluşturuluyor ve kameraya bağlanılıyor...', style: TextStyle(color: Colors.white70)),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.videocam_outlined, size: 80, color: Colors.white54),
                    const SizedBox(height: 16),
                    const Text(
                      'Konferans Odası',
                      style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Kamera ve mikrofon izinleriniz istenecektir.',
                      style: TextStyle(color: Colors.white70),
                    ),
                    if (webrtcState.error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        webrtcState.error!,
                        style: const TextStyle(color: Colors.red, fontSize: 14),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 32),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                      icon: const Icon(Icons.call),
                      label: const Text('Toplantıyı Başlat', style: TextStyle(fontSize: 16)),
                      onPressed: () {
                        webrtcController.startCall(
                          participantIds: ['demo_user_1'],
                          type: CallType.video,
                        );
                      },
                    ),
                  ],
                ),
        ),
      );
    }

    final localRenderer = webrtcState.localRenderer;
    final remoteRenderer = webrtcState.remoteRenderer;
    final call = webrtcState.currentCall!;

    if (_isOverlay) {
      return Positioned(
        right: 16,
        bottom: 16,
        child: _buildPipView(context, webrtcState, webrtcController, theme),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Remote Video (Full Screen)
            if (remoteRenderer != null)
              Positioned.fill(
                child: RTCVideoView(
                  remoteRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              ),

            // Top Bar
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.picture_in_picture_alt, color: Colors.white),
                    onPressed: () => setState(() => _isOverlay = true),
                  ),
                  Text(
                    webrtcState.isConnected ? 'Görüşme Sürüyor' : 'Bağlanıyor...',
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.people, color: Colors.white),
                    onPressed: () {
                      // Katılımcıları göster
                    },
                  ),
                ],
              ),
            ),

            // Local Video (Small PIP style)
            if (localRenderer != null)
              Positioned(
                right: 16,
                top: 70,
                width: 100,
                height: 150,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    color: Colors.grey.shade900,
                    child: RTCVideoView(
                      localRenderer,
                      mirror: true,
                      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    ),
                  ),
                ),
              ),

            // Controls Bottom Bar
            Positioned(
              bottom: 30,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildControlButton(
                    icon: !webrtcState.isAudioEnabled ? Icons.mic_off : Icons.mic,
                    color: !webrtcState.isAudioEnabled ? Colors.red : Colors.white24,
                    onTap: webrtcController.toggleAudio,
                  ),
                  _buildControlButton(
                    icon: !webrtcState.isVideoEnabled ? Icons.videocam_off : Icons.videocam,
                    color: !webrtcState.isVideoEnabled ? Colors.red : Colors.white24,
                    onTap: webrtcController.toggleVideo,
                  ),
                  _buildControlButton(
                    icon: Icons.call_end,
                    color: Colors.red,
                    iconColor: Colors.white,
                    onTap: () async {
                      await webrtcController.endCall();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPipView(BuildContext context, WebRTCState state, WebRTCController controller, ThemeData theme) {
    return GestureDetector(
      onTap: () => setState(() => _isOverlay = false), // Tam ekrana dön
      child: Container(
        width: 120,
        height: 180,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.black87,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Remote video
            if (state.remoteRenderer != null)
              Positioned.fill(
                child: RTCVideoView(
                  state.remoteRenderer!,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              ),
            
            // Tap to expand overlay
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.1),
                child: const Center(
                  child: Icon(Icons.open_in_full, color: Colors.white54),
                ),
              ),
            ),
            
            // Hang up PIP button
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: () => controller.endCall(),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required Color color,
    Color iconColor = Colors.white,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 28),
      ),
    );
  }
}
