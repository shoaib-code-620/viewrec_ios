import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../data.dart';
import '../repo.dart';

/// Where a testimonial's recording is, as an address the phone can open. The website may give a full address or one that starts with "/".
String? testimonialMediaUrl(String url, {String? base}) {
  final u = url.trim();
  if (u.isEmpty) return null;
  if (u.startsWith('http://') || u.startsWith('https://')) return u;
  final b = (base ?? apiBaseUrl).replaceAll(RegExp(r'/+$'), '');
  if (b.isEmpty) return null;
  return u.startsWith('/') ? '$b$u' : '$b/$u';
}

/// The headers a recording needs. The website keeps recordings private, so the sign-in goes along, but only to our own servers and never to another host.
Map<String, String> testimonialMediaHeaders(String url) {
  final host = Uri.tryParse(url)?.host ?? '';
  final ours = {for (final b in [apiBaseUrl, companionBaseUrl]) if (b.isNotEmpty) Uri.parse(b).host};
  return ours.contains(host) ? {if (ApiAuth.token != null) 'Authorization': 'Bearer ${ApiAuth.token}'} : const {};
}

/// Plays a testimonial's video or voice recording. Shows the picture first, plays on tap, and says so plainly when it cannot.
class TestimonialPlayer extends StatefulWidget {
  final Video video;
  final double height;
  const TestimonialPlayer({super.key, required this.video, this.height = 240});
  @override
  State<TestimonialPlayer> createState() => _TestimonialPlayerState();
}

class _TestimonialPlayerState extends State<TestimonialPlayer> {
  VideoPlayerController? _c;
  bool _loading = false;
  String? _error;

  bool get _audio => widget.video.mimeType.startsWith('audio/');

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final url = testimonialMediaUrl(widget.video.url);
    if (url == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    VideoPlayerController? c;
    try {
      c = VideoPlayerController.networkUrl(Uri.parse(url), httpHeaders: testimonialMediaHeaders(url));
      await c.initialize().timeout(const Duration(seconds: 30));
      c.addListener(() {
        if (mounted) setState(() {});
      });
      await c.play();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _c = c;
        _loading = false;
      });
    } catch (_) {
      c?.dispose().catchError((_) {});
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'This recording could not be played. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.video;
    final c = _c;
    final thumb = testimonialMediaUrl(v.thumbnailUrl);
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: ColoredBox(
          color: Colors.black,
          child: c != null && c.value.isInitialized
              ? GestureDetector(
                  key: const ValueKey('testimonial_surface'),
                  onTap: () => c.value.isPlaying ? c.pause() : c.play(),
                  child: Stack(alignment: Alignment.center, children: [
                    if (_audio)
                      Icon(Icons.graphic_eq_rounded, size: 72, color: Colors.white.withValues(alpha: 0.85))
                    else
                      Center(child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c))),
                    if (!c.value.isPlaying) Container(width: 58, height: 58, decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle), child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34)),
                    Positioned(left: 0, right: 0, bottom: 0, child: VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.only(top: 8))),
                  ]),
                )
              : Stack(fit: StackFit.expand, children: [
                  DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [v.hue, Color.lerp(v.hue, Colors.black, 0.6)!]))),
                  if (thumb != null && !_audio)
                    Image.network(thumb, fit: BoxFit.cover, headers: testimonialMediaHeaders(thumb), errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  if (_audio) Center(child: Icon(Icons.graphic_eq_rounded, size: 72, color: Colors.white.withValues(alpha: 0.6))),
                  Center(
                    child: _loading
                        ? const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                        : GestureDetector(
                            key: const ValueKey('testimonial_play'),
                            onTap: _start,
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.4))),
                              child: Icon(_error == null ? Icons.play_arrow_rounded : Icons.refresh_rounded, color: Colors.white, size: 34),
                            ),
                          ),
                  ),
                  if (_error != null)
                    Positioned(left: 14, right: 14, bottom: 12, child: Text(_error!, key: const ValueKey('testimonial_error'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600))),
                  if (v.duration.isNotEmpty && _error == null && !_loading)
                    Positioned(right: 12, bottom: 10, child: Text(v.duration, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
                ]),
        ),
      ),
    );
  }
}


/// The picture behind a testimonial in a list: the website's thumbnail when it gives one, otherwise the first frame of the recording.
/// Shows nothing (so the coloured card behind it stays) when neither can be loaded, and for voice-only recordings.
class VideoPoster extends StatefulWidget {
  final Video video;
  const VideoPoster(this.video, {super.key});
  @override
  State<VideoPoster> createState() => _VideoPosterState();
}

class _VideoPosterState extends State<VideoPoster> {
  VideoPlayerController? c;
  bool useFrame = false;

  String? get _thumb => testimonialMediaUrl(widget.video.thumbnailUrl);

  @override
  void initState() {
    super.initState();
    if (_thumb == null) _loadFrame();
  }

  Future<void> _loadFrame() async {
    final v = widget.video;
    final url = testimonialMediaUrl(v.url);
    if (url == null || v.mimeType.startsWith('audio')) return;
    final ctl = VideoPlayerController.networkUrl(Uri.parse(url), httpHeaders: testimonialMediaHeaders(url));
    c = ctl;
    try {
      await ctl.initialize();
      await ctl.setVolume(0);
      await ctl.seekTo(const Duration(milliseconds: 300));
      if (mounted) setState(() => useFrame = true);
    } catch (_) {
      // No picture: the coloured card stays.
    }
  }

  @override
  void dispose() {
    c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = _thumb;
    if (t != null && !useFrame) {
      return Positioned.fill(
        child: Image.network(t, fit: BoxFit.cover, headers: testimonialMediaHeaders(t), errorBuilder: (_, __, ___) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && c == null) _loadFrame();
          });
          return const SizedBox.shrink();
        }),
      );
    }
    final ctl = c;
    if (ctl == null || !ctl.value.isInitialized) return const SizedBox.shrink();
    return Positioned.fill(child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: ctl.value.size.width, height: ctl.value.size.height, child: VideoPlayer(ctl))));
  }
}
