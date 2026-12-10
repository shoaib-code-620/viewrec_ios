import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:image_picker/image_picker.dart';
import '../async_view.dart';
import '../liquid_widgets.dart';
import '../motion.dart';
import '../theme.dart';
import '../web_data.dart';
import '../widgets.dart';
import 'create_content.dart';
import 'testimonial_player.dart' show testimonialMediaHeaders;

String fmtBytes(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(0)} KB';
  if (b < 1024 * 1024 * 1024) return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
  return '${(b / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}

/// Gallery: the business's own videos, pictures and documents, in folders. 100 MB a file, 2 GB in all.
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncView<(List<GalleryFolder>, List<GalleryItem>)>(
        load: () async => (await webRepo.galleryFolders(), await webRepo.galleryItems()),
        builder: (context, data, refresh) => RefreshIndicator(color: C.primary, onRefresh: refresh, child: _GalleryBody(folders: data.$1, items: data.$2)),
      );
}

class _GalleryBody extends StatefulWidget {
  final List<GalleryFolder> folders;
  final List<GalleryItem> items;
  const _GalleryBody({required this.folders, required this.items});
  @override
  State<_GalleryBody> createState() => _GalleryBodyState();
}

class _GalleryBodyState extends State<_GalleryBody> {
  late final folders = List.of(widget.folders);
  late final items = List.of(widget.items);
  String? folder; // null = everything
  bool busy = false;

  int get used => items.fold(0, (a, i) => a + i.bytes);

  Future<void> _add(String name, String path, int bytes) async {
    if (bytes > kGalleryFileLimit) {
      showMsg(context, '$name is ${fmtBytes(bytes)}. Files can be up to 100 MB.');
      return;
    }
    if (used + bytes > kGalleryTotalLimit) {
      showMsg(context, 'Your gallery is full (2 GB). Delete something first.');
      return;
    }
    final lower = name.toLowerCase();
    final kind = ['.mp4', '.mov', '.m4v', '.webm'].any(lower.endsWith) ? 'video' : ['.jpg', '.jpeg', '.png', '.webp', '.gif', '.heic'].any(lower.endsWith) ? 'image' : 'document';
    setState(() => busy = true);
    try {
      final it = await webRepo.addGalleryItem(name: name, kind: kind, bytes: bytes, path: path, folderId: folder);
      if (mounted) setState(() => items.insert(0, it));
    } catch (e) {
      if (mounted) showMsg(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _upload() {
    Widget opt(IconData icon, String label, Color c, Future<void> Function() go) => Expanded(
          child: Pressable(
            onTap: () {
              Navigator.pop(context);
              go();
            },
            child: Column(children: [
              GlossIcon(icon, c, size: 58),
              const SizedBox(height: 8),
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ]),
          ),
        );
    showSheet(
      context,
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H2('Add to gallery'),
        const SizedBox(height: 4),
        const Muted('Up to 100 MB a file, 2 GB in all.', size: 13),
        const SizedBox(height: 18),
        Row(children: [
          opt(Icons.photo_library_rounded, 'Photo or video', const Color(0xFF3E94F5), () async {
            final f = await ImagePicker().pickMedia();
            if (f != null) await _add(f.name, f.path, await f.length());
          }),
          opt(Icons.insert_drive_file_rounded, 'Document', const Color(0xFFFFC21A), () async {
            final f = await FilePicker.pickFile();
            if (f != null && f.path != null) await _add(f.name, f.path!, (await f.length()) ?? 0);
          }),
        ]),
        const SizedBox(height: 8),
      ]),
    );
  }

  Future<void> _newFolder() async {
    final c = TextEditingController();
    await showSheet(
      context,
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H2('New folder'),
        const SizedBox(height: 14),
        Field('Folder name', controller: c, hint: 'Summer jobs'),
        AppButton('Create folder', small: true, onTap: () async {
          final name = c.text.trim();
          if (name.isEmpty) return;
          Navigator.pop(context);
          final f = await webRepo.createGalleryFolder(name);
          if (mounted) setState(() => folders.add(f));
        }),
      ]),
    );
  }

  /// Opens a picture or video full screen. A document opens in the phone's own viewer. Manage (move, delete) is inside.
  Future<void> _view(GalleryItem it) async {
    final p = it.path ?? '';
    if (it.kind == 'document') {
      final u = Uri.tryParse(p);
      if (u != null && u.scheme.startsWith('http')) {
        if (!await launchUrl(u, mode: LaunchMode.externalApplication) && mounted) showMsg(context, "Couldn't open the file");
      } else {
        showMsg(context, 'This document is stored on this phone. Use Manage to move or delete it.');
        _open(it);
      }
      return;
    }
    if (p.isEmpty) {
      showMsg(context, 'This file has no preview yet');
      _open(it);
      return;
    }
    final manage = await Navigator.of(context).push<bool>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _MediaViewer(item: it)));
    if (manage == true && mounted) _open(it);
  }

  void _open(GalleryItem it) {
    showSheet(
      context,
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(height: 4),
        Muted('${fmtBytes(it.bytes)} · ${it.when}', size: 13),
        const SizedBox(height: 14),
        Text('Move to', style: TextStyle(color: C.muted, fontWeight: FontWeight.w700, fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(runSpacing: 8, children: [
          AppChip('No folder', active: it.folderId == null, onTap: () => _move(it, null)),
          for (final f in folders) AppChip(f.name, active: it.folderId == f.id, onTap: () => _move(it, f.id)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: AppButton('Download', icon: Icons.download_rounded, small: true, style: BtnStyle.ghost, onTap: () async {
            final u = Uri.tryParse(it.path ?? '');
            if (u == null || !u.hasScheme || !u.scheme.startsWith('http')) return showMsg(context, 'This file is already on this phone');
            if (!await launchUrl(u, mode: LaunchMode.externalApplication) && mounted) showMsg(context, "Couldn't open the file");
          })),
          const SizedBox(width: 8),
          Expanded(child: AppButton('Copy link', icon: Icons.link_rounded, small: true, style: BtnStyle.ghost, onTap: () {
            final l = it.path ?? '';
            if (!l.startsWith('http')) return showMsg(context, 'This file has no link yet');
            Clipboard.setData(ClipboardData(text: l));
            showMsg(context, 'Link copied');
          })),
        ]),
        const SizedBox(height: 8),
        AppButton('Post to social media', icon: Icons.ios_share_rounded, small: true, onTap: () {
          Navigator.pop(context);
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Scaffold(body: CreateContentScreen())));
        }),
        const SizedBox(height: 8),
        AppButton('Delete', icon: Icons.delete_outline_rounded, small: true, style: BtnStyle.danger, onTap: () async {
          Navigator.pop(context);
          setState(() => items.remove(it));
          try {
            await webRepo.deleteGalleryItem(it.id);
          } catch (_) {
            if (mounted) {
              setState(() => items.insert(0, it));
              showMsg(context, "Couldn't delete it. Try again.");
            }
          }
        }),
      ]),
    );
  }

  Future<void> _move(GalleryItem it, String? id) async {
    Navigator.pop(context);
    await _moveTo(it, id);
  }

  /// Moves a file into a folder (or out of all folders). Used by the sheet and by dragging a file onto a folder.
  Future<void> _moveTo(GalleryItem it, String? id) async {
    final before = it.folderId;
    if (before == id) return;
    setState(() => it.folderId = id);
    try {
      await webRepo.moveGalleryItem(it.id, id);
      if (mounted) {
        final name = id == null ? 'No folder' : folders.firstWhere((f) => f.id == id).name;
        showMsg(context, 'Moved to $name');
      }
    } catch (_) {
      if (mounted) {
        setState(() => it.folderId = before);
        showMsg(context, "Couldn't move that file. Try again.");
      }
    }
  }

  Widget _thumb(GalleryItem it) {
    final colors = switch (it.kind) { 'video' => [const Color(0xFF0A2E66), const Color(0xFF0B5FC4)], 'image' => [const Color(0xFF0F9F78), const Color(0xFF1FC9A4)], _ => [const Color(0xFFF2A100), const Color(0xFFFFC21A)] };
    final icon = switch (it.kind) { 'video' => Icons.play_circle_fill_rounded, 'image' => Icons.image_rounded, _ => Icons.description_rounded };
    final p = it.path;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors))),
        if (it.kind == 'image' && p != null && p.startsWith('http')) Image.network(p, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        if (it.kind == 'image' && p != null && !p.startsWith('http') && !kIsWeb) Image.file(File(p), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        if (it.kind == 'video' && p != null && p.startsWith('http')) _FrameThumb(p),
        if (it.kind != 'image' || p == null) Center(child: Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 30)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withValues(alpha: 0.65)])),
            child: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = items.where((i) => folder == null || i.folderId == folder).toList();
    return AppPage(reveal: false, children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${fmtBytes(used)} of 2 GB used', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            Muted('${items.length} files', size: 12.5),
          ]),
          const SizedBox(height: 10),
          LiquidProgress(value: used / kGalleryTotalLimit, minHeight: 8, backgroundColor: C.surface2, color: C.primary),
        ]),
      ).reveal(context, 0),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: AppButton('Add files', icon: Icons.upload_rounded, small: true, loading: busy, onTap: _upload)),
        const SizedBox(width: 8),
        Expanded(child: AppButton('New folder', icon: Icons.create_new_folder_rounded, small: true, style: BtnStyle.ghost, onTap: _newFolder)),
      ]).reveal(context, 1),
      const SizedBox(height: 14),
      SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          AppChip('All', active: folder == null, onTap: () => setState(() => folder = null)),
          for (final f in folders)
            DragTarget<GalleryItem>(
              onWillAcceptWithDetails: (d) => d.data.folderId != f.id,
              onAcceptWithDetails: (d) => _moveTo(d.data, f.id),
              builder: (context, over, _) => Container(
                foregroundDecoration: over.isNotEmpty ? BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: C.primary, width: 2.5)) : null,
                child: AppChip(f.name, active: folder == f.id, onTap: () => setState(() => folder = f.id)),
              ),
            ),
        ]),
      ),
      if (folders.isNotEmpty && shown.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Muted('Press and hold a file, then drop it on a folder to move it.', size: 12)),
      const SizedBox(height: 10),
      if (shown.isEmpty)
        const EmptyState(Icons.photo_library_rounded, 'Nothing here yet', 'Add videos, pictures and documents to use in your posts.')
      else
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (var i = 0; i < shown.length; i++)
              LongPressDraggable<GalleryItem>(
                data: shown[i],
                delay: const Duration(milliseconds: 260),
                hapticFeedbackOnStart: true,
                feedback: Material(color: Colors.transparent, child: SizedBox(width: 96, height: 96, child: Transform.scale(scale: 1.06, child: _thumb(shown[i])))),
                childWhenDragging: Opacity(opacity: 0.3, child: _thumb(shown[i])),
                child: Pressable(onTap: () => _view(shown[i]), scale: 0.95, child: _thumb(shown[i])),
              ).reveal(context, 2 + i, 0.06),
          ],
        ),
    ]);
  }
}


/// Full-screen viewer: pinch to zoom a picture, tap to play or pause a video.
class _MediaViewer extends StatefulWidget {
  final GalleryItem item;
  const _MediaViewer({required this.item});
  @override
  State<_MediaViewer> createState() => _MediaViewerState();
}

class _MediaViewerState extends State<_MediaViewer> {
  VideoPlayerController? vc;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    if (it.kind == 'video') {
      final p = it.path ?? '';
      final c = p.startsWith('http') ? VideoPlayerController.networkUrl(Uri.parse(p)) : VideoPlayerController.file(File(p));
      vc = c;
      c.addListener(() {
        if (mounted) setState(() {});
      });
      c.initialize().then((_) {
        if (!mounted) return;
        c.setLooping(true);
        c.setVolume(1);
        c.play();
        setState(() {});
      }).catchError((_) {
        if (mounted) setState(() => failed = true);
      });
    }
  }

  @override
  void dispose() {
    vc?.dispose();
    super.dispose();
  }

  Widget _body() {
    final it = widget.item;
    final p = it.path ?? '';
    if (it.kind == 'image') {
      final img = p.startsWith('http')
          ? Image.network(p, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const _Fail())
          : Image.file(File(p), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const _Fail());
      return InteractiveViewer(minScale: 1, maxScale: 5, child: Center(child: img));
    }
    final c = vc;
    if (failed || (c != null && c.value.hasError)) return const _Fail();
    if (c == null || !c.value.isInitialized) return const Center(child: CircularProgressIndicator(color: Colors.white));
    // The picture is sized by hand, so it fills the screen as far as its own shape allows and never depends on how a parent hands out space.
    return LayoutBuilder(builder: (context, box) {
      final sz = c.value.size;
      final ar = (sz.width > 0 && sz.height > 0) ? sz.width / sz.height : 9 / 16;
      final w = (box.maxHeight * ar).clamp(0.0, box.maxWidth);
      final h = w / ar;
      final pos = c.value.position, dur = c.value.duration;
      String mmss(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => c.value.isPlaying ? c.pause() : c.play()),
        child: SizedBox(
          width: box.maxWidth,
          height: box.maxHeight,
          child: Stack(children: [
            Center(child: SizedBox(width: w, height: h, child: VideoPlayer(c))),
            if (c.value.isBuffering) const Center(child: CircularProgressIndicator(color: Colors.white)) else if (!c.value.isPlaying) const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 72)),
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.of(context).padding.bottom + 20,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 8), colors: const VideoProgressColors(playedColor: Colors.white, bufferedColor: Colors.white30, backgroundColor: Colors.white12)),
                Row(children: [
                  Text(mmss(pos), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  const Spacer(),
                  Text(mmss(dur), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ]),
            ),
          ]),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(fit: StackFit.expand, children: [
          Positioned.fill(child: _body()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.close_rounded, color: Colors.white), onPressed: () => Navigator.pop(context)),
                Expanded(child: Text(widget.item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Manage', style: TextStyle(color: Colors.white))),
              ]),
            ),
          ),
        ]),
      );
}

class _Fail extends StatelessWidget {
  const _Fail();
  @override
  Widget build(BuildContext context) => const Center(child: Text("Couldn't open this file", style: TextStyle(color: Colors.white70)));
}


/// The first frame of a video, shown as its picture in the grid. Shows nothing (the blue tile stays) if the video cannot be read.
class _FrameThumb extends StatefulWidget {
  final String url;
  const _FrameThumb(this.url);
  @override
  State<_FrameThumb> createState() => _FrameThumbState();
}

class _FrameThumbState extends State<_FrameThumb> {
  VideoPlayerController? c;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    final ctl = VideoPlayerController.networkUrl(Uri.parse(widget.url), httpHeaders: testimonialMediaHeaders(widget.url));
    c = ctl;
    ctl.initialize().then((_) async {
      await ctl.setVolume(0);
      await ctl.seekTo(const Duration(milliseconds: 300));
      if (mounted) setState(() => ready = true);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctl = c;
    if (!ready || ctl == null || !ctl.value.isInitialized) return const SizedBox.shrink();
    return Positioned.fill(child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: ctl.value.size.width, height: ctl.value.size.height, child: VideoPlayer(ctl))));
  }
}
