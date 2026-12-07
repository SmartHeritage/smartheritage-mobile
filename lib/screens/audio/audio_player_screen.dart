import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../l10n/l10n.dart';
import '../../state/audio_player_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/rich_text_content.dart';
import '../../widgets/artifact_widgets.dart';
import '../artifact/artifact_detail_screen.dart';
import '../profile/language_screen.dart';

/// Màn hình nghe thuyết minh, kiểu now-playing: nền gradient tối lấy từ màu
/// của hiện vật, artwork lớn, và card nội dung hé ở dưới.
class AudioPlayerScreen extends StatefulWidget {
  const AudioPlayerScreen({
    super.key,
    required this.artifact,
    this.keepCurrentTrack = false,
  });

  final Artifact artifact;
  final bool keepCurrentTrack;

  /// Trượt từ dưới lên khi mở. Pop tự chạy transition ngược nên nút mũi tên
  /// xuống (và swipe back) trượt xuống, giống now-playing của app nhạc.
  static Route<void> route(Artifact artifact, {bool keepCurrentTrack = false}) {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (context, animation, secondaryAnimation) => AudioPlayerScreen(
        artifact: artifact,
        keepCurrentTrack: keepCurrentTrack,
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          )),
          child: child,
        );
      },
    );
  }

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen> {
  final _controller = AudioPlayerController.instance;

  /// Hiện vật đang hiển thị. Ban đầu là [AudioPlayerScreen.artifact], nhưng
  /// nghe theo Danh sách nghe thì hết bài player tự sang bài kế — màn này đi
  /// theo, không đứng lại ở bài cũ với tiến trình 0.
  late Artifact _shown = widget.artifact;

  Artifact _followQueue() {
    final playing = _controller.artifact;
    bool inQueue(Artifact a) => _controller.queue.any((q) => q.id == a.id);
    if (playing != null &&
        playing.id != _shown.id &&
        inQueue(playing) &&
        inQueue(_shown)) {
      _shown = playing;
    }
    return _shown;
  }

  @override
  void initState() {
    super.initState();
    // Hoãn sang sau frame: play() gọi notifyListeners() và MiniPlayerBar đang
    // lắng nghe, gọi thẳng trong initState sẽ markNeedsBuild giữa lúc build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_controller.artifact?.id != widget.artifact.id ||
          (!widget.keepCurrentTrack && _controller.isIntroduction)) {
        _controller.play(widget.artifact);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final artifact = _followQueue();
        // Progress của controller là chung; nếu đang phát hiện vật khác
        // thì màn này hiện 0 thay vì tiến trình của bài kia.
        final active = _controller.artifact?.id == artifact.id;
        final progress = active ? _controller.progress : 0.0;
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(gradient: _backdrop(artifact)),
            child: SafeArea(
              child: Column(
                children: [
                  _topBar(context, artifact),
                  // Artwork co theo chỗ còn lại nên không bao giờ tràn, kể cả
                  // máy màn hình ngắn.
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: LayoutBuilder(
                            builder: (context, constraints) => _artwork(
                              artifact,
                              constraints.biggest.shortestSide,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _titleRow(artifact),
                  const SizedBox(height: 10),
                  _statusLine(artifact, active),
                  _progressBar(artifact, progress, active),
                  const SizedBox(height: 4),
                  _controls(artifact, active),
                  const SizedBox(height: 6),
                  _secondaryRow(context, artifact),
                  const SizedBox(height: 10),
                  _contentCard(context, artifact),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Nền tối dần xuống dưới, pha từ chính gradient của hiện vật.
  LinearGradient _backdrop(Artifact artifact) {
    final top = artifact.gradient.first;
    final mid = artifact.gradient.last;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color.lerp(top, Colors.black, 0.22)!,
        Color.lerp(mid, Colors.black, 0.45)!,
        Color.lerp(top, Colors.black, 0.80)!,
      ],
      stops: const [0, 0.42, 1],
    );
  }

  Widget _topBar(BuildContext context, Artifact artifact) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              color: Colors.white, size: 30),
        ),
        Expanded(
          child: Text(
            context.l10n.playerNarration,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          onPressed: () => openArtifactDetail(context, artifact),
          tooltip: context.l10n.audioViewArtifact,
          icon: const Icon(Icons.more_horiz, color: Colors.white),
        ),
      ],
    );
  }

  Widget _artwork(Artifact artifact, double side) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ArtifactThumb(artifact: artifact, size: side, radius: 14),
    );
  }

  Widget _titleRow(Artifact artifact) {
    return Padding(
      padding: const EdgeInsets.only(left: 22, right: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  artifact.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${artifact.era} · ${artifact.zone}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
          FavoriteButton(artifact: artifact, color: Colors.white),
        ],
      ),
    );
  }

  /// Một dòng cho biết đang tải, lỗi, hay chưa có bản thu. Không có gì để nói
  /// thì chiếm 0 chỗ, giữ nguyên bố cục cũ.
  Widget _statusLine(Artifact artifact, bool active) {
    final String? message;
    // Lỗi của chính hiện vật đang mở đứng trước: với hiện vật không có bản
    // thu, controller đã nói rõ "chưa có" hay "cần vé" (FE-R01-M4).
    if (active && _controller.isLoading) {
      message = context.l10n.audioLoading;
    } else if (active && _controller.error != null) {
      message = _controller.error;
    } else if (!artifact.hasAudio) {
      message = context.l10n.audioNoRecording;
    } else {
      message = null;
    }
    if (message == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12.5,
          color: Colors.white.withValues(alpha: 0.85),
        ),
      ),
    );
  }

  Widget _progressBar(Artifact artifact, double progress, bool active) {
    // Khi đang phát thì lấy độ dài thật do player đọc từ file; chưa phát thì
    // tạm dùng con số backend ghi sẵn để thanh không nhảy lúc mới mở.
    final total = active
        ? _controller.duration
        : parseDuration(artifact.audioDuration);
    final elapsed = total * progress;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: Colors.white,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.25),
              thumbColor: Colors.white,
              thumbShape:
                  const RoundSliderThumbShape(enabledThumbRadius: 6.5),
              overlayShape:
                  const RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              value: progress,
              onChanged: artifact.hasAudio
                  ? (v) {
                      if (!active) _controller.play(artifact);
                      _controller.seek(v);
                    }
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_format(elapsed), style: _timeStyle),
                Text('-${_format(total - elapsed)}', style: _timeStyle),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls(Artifact artifact, bool active) {
    final playing = active && _controller.isPlaying;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(
          onPressed: _controller.toggleMute,
          tooltip: _controller.isMuted
              ? context.l10n.playerUnmute
              : context.l10n.playerMute,
          icon: Icon(
            _controller.isMuted
                ? Icons.volume_off_rounded
                : Icons.volume_up_rounded,
            // Đang tắt tiếng thì tô vàng kim cho nổi, giống cách Spotify
            // đánh dấu shuffle đang bật.
            color: _controller.isMuted
                ? AppColors.accent
                : Colors.white.withValues(alpha: 0.85),
            size: 26,
          ),
        ),
        IconButton(
          onPressed: () => _controller.seek(_controller.progress - 0.05),
          icon: const Icon(Icons.replay_10_rounded,
              color: Colors.white, size: 32),
        ),
        GestureDetector(
          // Hiện vật chưa có bản thu thì nút không làm gì — bấm vào mà im lặng
          // còn khó hiểu hơn là thấy nó mờ đi.
          onTap: artifact.hasAudio
              ? () {
                  if (!active) {
                    _controller.play(artifact);
                  } else {
                    _controller.togglePlay();
                  }
                }
              : null,
          child: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: artifact.hasAudio
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.4),
              shape: BoxShape.circle,
            ),
            child: active && _controller.isLoading
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: AppColors.primaryDark,
                    ),
                  )
                : Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: AppColors.primaryDark,
                    size: 38,
                  ),
          ),
        ),
        IconButton(
          onPressed: () => _controller.seek(_controller.progress + 0.05),
          icon: const Icon(Icons.forward_10_rounded,
              color: Colors.white, size: 32),
        ),
        TextButton(
          onPressed: _controller.cycleSpeed,
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            minimumSize: const Size(44, 44),
            padding: EdgeInsets.zero,
          ),
          child: Text(
            '${_trimSpeed(_controller.speed)}×',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _secondaryRow(BuildContext context, Artifact artifact) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LanguageScreen()),
            ),
            tooltip: context.l10n.audioLanguage,
            icon: Icon(Icons.translate,
                color: Colors.white.withValues(alpha: 0.75), size: 22),
          ),
          IconButton(
            onPressed: () => _share(context, artifact),
            tooltip: context.l10n.share,
            icon: Icon(Icons.ios_share,
                color: Colors.white.withValues(alpha: 0.75), size: 22),
          ),
        ],
      ),
    );
  }

  /// Card nội dung thuyết minh hé ở dưới, bấm để đọc toàn văn.
  Widget _contentCard(BuildContext context, Artifact artifact) {
    final introduction =
        _controller.isIntroduction && _controller.artifact?.id == artifact.id;
    return GestureDetector(
      onTap: () =>
          _showTranscript(context, artifact, introduction: introduction),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  context.l10n.audioTranscript,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Icon(Icons.keyboard_arrow_up_rounded,
                    color: Colors.white.withValues(alpha: 0.75), size: 20),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              // Dòng tóm tắt có maxLines + ellipsis nên không dựng rich text
              // được — lột thẻ lấy chữ thuần, không thì hiện nguyên "<p><strong>".
              introduction
                  ? artifact.shortIntro
                  : htmlToPlainText(artifact.description),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTranscript(BuildContext context, Artifact artifact,
      {required bool introduction}) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (context, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              artifact.name,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${artifact.era} · ${artifact.zone}',
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            if (introduction)
              Text(artifact.shortIntro)
            else
              RichTextContent(html: artifact.description),
          ],
        ),
      ),
    );
  }

  Future<void> _share(BuildContext context, Artifact artifact) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = context.l10n.audioLinkCopied;
    await Clipboard.setData(
      ClipboardData(
        text: 'smartheritage://artifact/${artifact.id} — ${artifact.name}',
      ),
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(copied)));
  }

  static const _timeStyle = TextStyle(
    color: Colors.white70,
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );

  /// 'mm:ss' → Duration. Trả về zero nếu chuỗi không đúng dạng.
  static String _format(Duration d) {
    final safe = d.isNegative ? Duration.zero : d;
    final seconds = safe.inSeconds % 60;
    return '${safe.inMinutes}:${seconds.toString().padLeft(2, '0')}';
  }

  /// 1.0 → '1', 1.25 → '1.25' (bỏ '.0' cho gọn).
  static String _trimSpeed(double speed) {
    return speed == speed.roundToDouble()
        ? speed.toStringAsFixed(0)
        : speed.toString();
  }
}
