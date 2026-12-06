import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../data/mock_data.dart';
import '../l10n/l10n.dart';
import '../services/api_client.dart';
import '../state/audio_player_state.dart';
import '../theme/app_theme.dart';
import 'artifact_widgets.dart';

/// Trình phát video của hiện vật — tab Video trang chi tiết, chỉ bản V2
/// (2026-12-06: trước đó tab là khung giả, admin tải video lên mà app không
/// hiện). Phát [Artifact.videoUrl] — video chính, backend chỉ trả một — bằng
/// `video_player`. Video trong `/uploads/video/` của backend cần Bearer như
/// audio ([ApiClient.mediaHeaders]).
///
/// Chỉ tạo player khi khách bấm phát: video có thể dài cả tiếng, cả trăm MB,
/// mở trang không tự tải.
class ArtifactVideoPlayer extends StatefulWidget {
  const ArtifactVideoPlayer({super.key, required this.artifact});

  final Artifact artifact;

  /// Tạo controller cho một URL — gán được trong test (môi trường test không
  /// có plugin video).
  static Future<VideoPlayerController> Function(String url) createController =
      _networkController;

  static Future<VideoPlayerController> _networkController(String url) async {
    final headers = await ApiClient.instance.mediaHeaders(url);
    return VideoPlayerController.networkUrl(
      Uri.parse(url),
      httpHeaders: headers,
    );
  }

  @override
  State<ArtifactVideoPlayer> createState() => _ArtifactVideoPlayerState();
}

class _ArtifactVideoPlayerState extends State<ArtifactVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _controller?.removeListener(_onValue);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _start(String url) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    VideoPlayerController? controller;
    try {
      controller = await ArtifactVideoPlayer.createController(url);
      await controller.initialize();
    } catch (_) {
      await controller?.dispose();
      final message = await _explainFailure(url);
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = message;
        });
      }
      return;
    }
    if (!mounted) {
      await controller.dispose();
      return;
    }
    controller.addListener(_onValue);
    // Thuyết minh đang phát (vd. popup beacon tự phát) thì dừng, khỏi hai
    // tiếng chồng nhau.
    final audio = AudioPlayerController.instance;
    if (audio.isPlaying) audio.togglePlay();
    setState(() {
      _controller = controller;
      _isLoading = false;
    });
    await controller.play();
  }

  /// Lỗi giữa chừng (mất mạng, hết phiên…): về khung lỗi có "Thử lại".
  void _onValue() {
    final value = _controller?.value;
    if (value == null || !value.hasError || _error != null) return;
    final url = widget.artifact.videoUrl;
    if (url == null) return;
    unawaited(
      _explainFailure(url).then((message) {
        if (!mounted) return;
        _controller?.removeListener(_onValue);
        _controller?.dispose();
        setState(() {
          _controller = null;
          _error = message;
        });
      }),
    );
  }

  /// Player chỉ báo "không mở được" — hỏi lại backend để biết vì sao (như
  /// audio): 403 = tài khoản chưa có quyền xem nội dung đầy đủ của địa điểm.
  Future<String> _explainFailure(String url) async {
    final status = await ApiClient.instance.probeMedia(url);
    return status == 403
        ? appStrings.videoSitePassRequired
        : appStrings.videoLoadFailed;
  }

  void _openFullscreen(VideoPlayerController controller) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _FullscreenVideo(controller: controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.artifact.videoUrl;
    final controller = _controller;
    final Widget frame;
    if (controller != null) {
      frame = AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: _VideoSurface(
          controller: controller,
          onFullscreen: () => _openFullscreen(controller),
        ),
      );
    } else {
      frame = AspectRatio(
        aspectRatio: 16 / 9,
        child: _Poster(
          artifact: widget.artifact,
          isLoading: _isLoading,
          error: _error,
          onPlay: url == null || _isLoading ? null : () => _start(url),
        ),
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(12), child: frame);
  }
}

/// Khung trước khi phát: ảnh hiện vật tối đi, nút phát, thời lượng; đang tải
/// thì vòng quay; lỗi thì lời báo + "Thử lại".
class _Poster extends StatelessWidget {
  const _Poster({
    required this.artifact,
    required this.isLoading,
    required this.error,
    required this.onPlay,
  });

  final Artifact artifact;
  final bool isLoading;
  final String? error;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return Stack(
      fit: StackFit.expand,
      children: [
        artifactPicture(
          artifact,
          placeholder: () => DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: artifact.gradient,
              ),
            ),
          ),
        ),
        ColoredBox(color: Colors.black.withValues(alpha: 0.45)),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: onPlay,
                  child: Text(context.l10n.retry),
                ),
              ],
            ),
          )
        else
          Center(
            child: isLoading
                ? const CircularProgressIndicator(color: Colors.white)
                : Semantics(
                    button: true,
                    label: context.l10n.videoPlay,
                    child: GestureDetector(
                      onTap: onPlay,
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.95),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          size: 38,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
          ),
        if (error == null && artifact.videoDuration != '--:--')
          Positioned(
            bottom: 12,
            right: 14,
            child: _Chip(text: artifact.videoDuration),
          ),
      ],
    );
  }
}

/// Video đang phát + lớp điều khiển (chạm để hiện/ẩn; đang phát thì tự ẩn sau
/// 3 giây). Dùng chung cho khung trong tab và trang toàn màn hình.
class _VideoSurface extends StatefulWidget {
  const _VideoSurface({
    required this.controller,
    required this.onFullscreen,
    this.isFullscreen = false,
  });

  final VideoPlayerController controller;
  final VoidCallback onFullscreen;
  final bool isFullscreen;

  @override
  State<_VideoSurface> createState() => _VideoSurfaceState();
}

class _VideoSurfaceState extends State<_VideoSurface> {
  bool _showControls = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && widget.controller.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHide();
  }

  void _togglePlay() {
    final controller = widget.controller;
    final value = controller.value;
    if (value.isPlaying) {
      controller.pause();
    } else {
      // Hết video thì phát lại từ đầu.
      if (value.position >= value.duration) controller.seekTo(Duration.zero);
      controller.play();
      _scheduleHide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleControls,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: Colors.black,
            child: VideoPlayer(widget.controller),
          ),
          ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: widget.controller,
            builder: (context, value, _) {
              // Đang dừng thì luôn hiện điều khiển.
              final visible = _showControls || !value.isPlaying;
              return IgnorePointer(
                ignoring: !visible,
                child: AnimatedOpacity(
                  opacity: visible ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.35),
                    child: Stack(
                      children: [
                        Center(
                          child: value.isBuffering && value.isPlaying
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : IconButton(
                                  iconSize: 56,
                                  color: Colors.white,
                                  tooltip: value.isPlaying
                                      ? l10n.videoPause
                                      : l10n.videoPlay,
                                  icon: Icon(
                                    value.isPlaying
                                        ? Icons.pause_circle_filled_rounded
                                        : Icons.play_circle_fill_rounded,
                                  ),
                                  onPressed: _togglePlay,
                                ),
                        ),
                        Positioned(
                          left: 12,
                          right: 4,
                          bottom: 4,
                          child: Row(
                            children: [
                              _Chip(
                                text:
                                    '${_clock(value.position)} / ${_clock(value.duration)}',
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: VideoProgressIndicator(
                                  widget.controller,
                                  allowScrubbing: true,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  colors: VideoProgressColors(
                                    playedColor: AppColors.primary,
                                    bufferedColor: Colors.white.withValues(
                                      alpha: 0.5,
                                    ),
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.2,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                color: Colors.white,
                                tooltip: widget.isFullscreen
                                    ? l10n.videoExitFullscreen
                                    : l10n.videoFullscreen,
                                icon: Icon(
                                  widget.isFullscreen
                                      ? Icons.fullscreen_exit_rounded
                                      : Icons.fullscreen_rounded,
                                ),
                                onPressed: widget.onFullscreen,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Toàn màn hình: nền đen, video giữa trang (xoay ngang máy để xem lớn), cùng
/// controller với khung trong tab nên thoát ra vẫn phát tiếp đúng chỗ.
class _FullscreenVideo extends StatelessWidget {
  const _FullscreenVideo({required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: _VideoSurface(
              controller: controller,
              isFullscreen: true,
              onFullscreen: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// `m:ss`, hoặc `h:mm:ss` khi dài từ một tiếng.
String _clock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}
