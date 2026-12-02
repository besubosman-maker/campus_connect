import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../constants/app_constants.dart';

/// Auto-playing, looping TikTok-style video reel player with tap-to-pause and mute toggle.
class TikTokVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final bool autoPlay;
  final bool compactControls;
  final BoxFit fit;

  const TikTokVideoPlayer({
    super.key,
    required this.videoUrl,
    this.autoPlay = true,
    this.compactControls = false,
    this.fit = BoxFit.cover,
  });

  @override
  State<TikTokVideoPlayer> createState() => _TikTokVideoPlayerState();
}

class _TikTokVideoPlayerState extends State<TikTokVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _isMuted = true;
  bool _showPlayOverlay = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant TikTokVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _disposeController();
      _initController();
    }
  }

  Future<void> _initController() async {
    setState(() {
      _isInitialized = false;
      _hasError = false;
    });

    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
      _controller = controller;
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0.0 : 1.0);
      if (widget.autoPlay) {
        await controller.play();
      }
      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      debugPrint('TikTokVideoPlayer init notice: $e');
      if (mounted) {
        setState(() {
          _hasError = true;
        });
      }
    }
  }

  void _disposeController() {
    final old = _controller;
    _controller = null;
    old?.dispose();
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _togglePlayPause() {
    final controller = _controller;
    if (controller == null || !_isInitialized) return;
    if (controller.value.isPlaying) {
      controller.pause();
      setState(() => _showPlayOverlay = true);
    } else {
      controller.play();
      setState(() => _showPlayOverlay = false);
    }
  }

  void _toggleMute() {
    final controller = _controller;
    if (controller == null || !_isInitialized) return;
    setState(() {
      _isMuted = !_isMuted;
    });
    controller.setVolume(_isMuted ? 0.0 : 1.0);
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        color: const Color(0xFF0F172A),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_rounded, size: 52, color: Colors.white38),
              const SizedBox(height: 10),
              const Text(
                'Video could not be played',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _initController,
                icon: const Icon(Icons.refresh_rounded, color: AppConstants.secondaryColor),
                label: const Text(
                  'Retry',
                  style: TextStyle(color: AppConstants.secondaryColor),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isInitialized || _controller == null) {
      return Container(
        color: const Color(0xFF0F172A),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppConstants.secondaryColor),
              SizedBox(height: 12),
              Text(
                'Loading Video Reel...',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    final controller = _controller!;
    final size = controller.value.size;

    return GestureDetector(
      onTap: _togglePlayPause,
      behavior: HitTestBehavior.opaque,
      child: Container(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: widget.fit,
              child: SizedBox(
                width: size.width > 0 ? size.width : 720,
                height: size.height > 0 ? size.height : 1280,
                child: VideoPlayer(controller),
              ),
            ),

            // Paused center icon
            if (_showPlayOverlay || !controller.value.isPlaying)
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 46,
                  ),
                ),
              ),

            // Mute / Unmute Button (top-left on full-screen TikTok feed to avoid right action rail)
            Positioned(
              top: widget.compactControls
                  ? 12
                  : MediaQuery.of(context).padding.top + 104,
              left: widget.compactControls ? null : 12,
              right: widget.compactControls ? 12 : null,
              child: GestureDetector(
                onTap: _toggleMute,
                child: Container(
                  padding: widget.compactControls
                      ? const EdgeInsets.all(8)
                      : const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withOpacity(0.22)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      if (!widget.compactControls) ...[
                        const SizedBox(width: 5),
                        Text(
                          _isMuted ? 'Muted' : 'Sound',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // Video progress bar at bottom
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: VideoProgressIndicator(
                controller,
                allowScrubbing: true,
                padding: EdgeInsets.zero,
                colors: VideoProgressColors(
                  playedColor: AppConstants.secondaryColor,
                  bufferedColor: Colors.white30,
                  backgroundColor: Colors.white12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
