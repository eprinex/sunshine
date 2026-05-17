import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:sunshine_life_hub/features/annotate/controllers/webrtc_controller.dart';
import 'package:sunshine_life_hub/features/annotate/models/webrtc_model.dart';

class VideoCallScreen extends ConsumerStatefulWidget {
  final String? teamId;

  const VideoCallScreen({super.key, this.teamId});

  @override
  ConsumerState<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends ConsumerState<VideoCallScreen> {
  bool _isOverlay = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    if (widget.teamId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _joinTeamCall());
    }
  }

  Future<void> _joinTeamCall() async {
    if (_started || widget.teamId == null) return;
    _started = true;
    await ref.read(webrtcControllerProvider.notifier).joinTeamCall(
          teamId: widget.teamId!,
          type: CallType.video,
        );
  }

  @override
  Widget build(BuildContext context) {
    final webrtcState = ref.watch(webrtcControllerProvider);
    final webrtcController = ref.read(webrtcControllerProvider.notifier);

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
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Colors.green),
                    SizedBox(height: 16),
                    Text(
                      'Toplantıya bağlanılıyor...',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.videocam_outlined, size: 80, color: Colors.white54),
                    const SizedBox(height: 16),
                    Text(
                      widget.teamId != null ? 'Takım Konferansı' : 'Konferans Odası',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.teamId != null
                          ? 'Takım üyeleri aynı odaya katılabilir.'
                          : 'Kamera ve mikrofon izinleriniz istenecektir.',
                      style: const TextStyle(color: Colors.white70),
                      textAlign: TextAlign.center,
                    ),
                    if (webrtcState.error != null) ...[
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          webrtcState.error!,
                          style: const TextStyle(color: Colors.red, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                    if (widget.teamId == null) ...[
                      const SizedBox(height: 32),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 16,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                        icon: const Icon(Icons.call),
                        label: const Text('Toplantıyı Başlat', style: TextStyle(fontSize: 16)),
                        onPressed: () {
                          webrtcController.startCall(
                            participantIds: const [],
                            type: CallType.video,
                          );
                        },
                      ),
                    ],
                  ],
                ),
        ),
      );
    }

    final localRenderer = webrtcState.localRenderer;
    final remoteRenderer = webrtcState.remoteRenderer;
    final hasRemote = remoteRenderer != null &&
        webrtcState.remoteStreams.isNotEmpty;

    if (_isOverlay) {
      return Positioned(
        right: 16,
        bottom: 16,
        child: _buildPipView(webrtcState, webrtcController),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            if (hasRemote)
              Positioned.fill(
                child: RTCVideoView(
                  remoteRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              )
            else if (localRenderer != null)
              Positioned.fill(
                child: RTCVideoView(
                  localRenderer,
                  mirror: true,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              ),
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () async {
                      await webrtcController.endCall();
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                  Text(
                    hasRemote
                        ? 'Görüşme sürüyor'
                        : (webrtcState.isLoading
                            ? 'Bağlanıyor...'
                            : 'Davet bekleniyor'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.picture_in_picture_alt, color: Colors.white),
                    onPressed: () => setState(() => _isOverlay = true),
                  ),
                ],
              ),
            ),
            if (localRenderer != null && hasRemote)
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
                      if (context.mounted) Navigator.pop(context);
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

  Widget _buildPipView(WebRTCState state, WebRTCController controller) {
    return GestureDetector(
      onTap: () => setState(() => _isOverlay = false),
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
            if (state.remoteRenderer != null)
              Positioned.fill(
                child: RTCVideoView(
                  state.remoteRenderer!,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              )
            else if (state.localRenderer != null)
              Positioned.fill(
                child: RTCVideoView(
                  state.localRenderer!,
                  mirror: true,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              ),
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: () async {
                  await controller.endCall();
                },
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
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
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: 28),
      ),
    );
  }
}
