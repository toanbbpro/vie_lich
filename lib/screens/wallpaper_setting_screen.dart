import 'dart:async';
import 'dart:io' show File;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/su_kien_provider.dart';
import '../services/wallpaper_pack_service.dart';
import '../services/wallpaper_service.dart';
import '../services/wallpaper_settings.dart';
import '../widgets/calendar_wallpaper_ui.dart';

class WallpaperSettingScreen extends StatefulWidget {
  const WallpaperSettingScreen({super.key});

  @override
  State<WallpaperSettingScreen> createState() => _WallpaperSettingScreenState();
}

class _WallpaperSettingScreenState extends State<WallpaperSettingScreen> {
  final GlobalKey<AnimatedTearOffBlocState> _blocKey =
      GlobalKey<AnimatedTearOffBlocState>();

  WallpaperConfig _config = const WallpaperConfig();
  List<WallpaperDayData> _previewDays = const [];
  int _dayIndex = 1; // index 0 is yesterday, index 1 is today
  bool _isLockPreview = true;
  bool _showZodiacTab = false;
  bool _isDragging = false;
  bool _snappedX = false;
  bool _loading = true;
  bool _applying = false;
  Map<String, File> _zodiacFiles = const {};
  bool _downloadingPack = false;
  double _downloadProgress = 0.0;
  String? _downloadError;

  bool get _zodiacInstalled =>
      _zodiacFiles.length == WallpaperThemeSpec.zodiacs.length;

  Offset _dragStartGlobal = Offset.zero;
  double _startCenterX = WallpaperConfig.defaultCenterX;
  double _startCenterY = WallpaperConfig.defaultCenterY;
  double _startScale = WallpaperConfig.defaultScale;

  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    final loaded = await WallpaperSettings.load();
    final zFiles = await WallpaperPackService.loadInstalledZodiacFiles();
    if (!mounted) return;
    final events =
        Provider.of<SuKienProvider>(context, listen: false).danhSachSuKien;
    final days = WallpaperService.buildDaysPayload(
      daysCount: 14,
      danhSachSuKien: events,
    );
    setState(() {
      _config = loaded;
      _zodiacFiles = zFiles;
      _showZodiacTab = loaded.theme.isZodiac;
      _previewDays = days;
      _dayIndex = days.length > 1 ? 1 : 0;
      _loading = false;
    });
  }

  Future<void> _taiBoConGiap() async {
    if (_downloadingPack) return;
    setState(() {
      _downloadingPack = true;
      _downloadProgress = 0.0;
      _downloadError = null;
    });
    try {
      await WallpaperPackService.downloadZodiacPack(
        onProgress: (p) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      final files = await WallpaperPackService.loadInstalledZodiacFiles();
      if (!mounted) return;
      setState(() {
        _zodiacFiles = files;
        _downloadingPack = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã tải xong bộ hình nền 12 con giáp')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloadingPack = false;
        _downloadError = 'Không tải được bộ hình nền: $e';
      });
    }
  }

  Future<void> _xoaBoConGiap() async {
    await WallpaperPackService.deleteZodiacPack();
    if (!mounted) return;
    setState(() => _zodiacFiles = const {});
    if (_config.theme.isZodiac) {
      _updateConfig(
        _config.copyWith(themeId: WallpaperConfig.defaultThemeId),
        syncNow: true,
      );
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã xóa bộ hình nền 12 con giáp khỏi máy')),
    );
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  void _updateConfig(WallpaperConfig next, {bool syncNow = false}) {
    setState(() => _config = next);
    _syncTimer?.cancel();
    if (syncNow) {
      unawaited(WallpaperSettings.save(next));
      unawaited(WallpaperService.syncWallpaperData(config: next));
      return;
    }
    _syncTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(WallpaperSettings.save(_config));
      unawaited(WallpaperService.syncWallpaperData(config: _config));
    });
  }

  void _thuXeSangNgayMai() {
    if (_previewDays.length < 2) return;
    final nextIdx = (_dayIndex + 1) % _previewDays.length;
    final safeNext = nextIdx == 0 ? 1 : nextIdx;
    final nextDay = _previewDays[safeNext];
    setState(() => _dayIndex = safeNext);
    _blocKey.currentState?.triggerTear(nextDay);
  }

  void _resetDay() {
    if (_previewDays.isEmpty) return;
    final todayIdx = _previewDays.length > 1 ? 1 : 0;
    setState(() => _dayIndex = todayIdx);
  }

  void _resetPosition() {
    _updateConfig(
      _config.copyWith(
        centerX: WallpaperConfig.defaultCenterX,
        centerY: WallpaperConfig.defaultCenterY,
        scale: WallpaperConfig.defaultScale,
      ),
      syncNow: true,
    );
  }

  Future<void> _datHinhNenDong() async {
    if (_applying) return;
    setState(() => _applying = true);
    _syncTimer?.cancel();
    final ok = await WallpaperService.openLiveWallpaperPicker(_config);
    if (!mounted) return;
    setState(() => _applying = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không mở được màn hình chọn hình nền động trên thiết bị này'),
        ),
      );
    }
  }

  Widget _buildPhonePreview(WallpaperDayData currentDay) {
    final theme = _config.theme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment<bool>(value: true, label: Text('Màn hình khóa')),
            ButtonSegment<bool>(value: false, label: Text('Màn hình chính')),
          ],
          selected: {_isLockPreview},
          showSelectedIcon: false,
          onSelectionChanged: (sel) {
            if (sel.isNotEmpty) setState(() => _isLockPreview = sel.first);
          },
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 288),
          child: AspectRatio(
            aspectRatio: kCanonicalStageWidth / 624.0,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stageW = constraints.maxWidth;
                final stageH = constraints.maxHeight;
                final renderScale =
                    (stageW / kCanonicalStageWidth) * _config.scale;
                final centerPxX = _config.centerX * stageW;
                final centerPxY = _config.centerY * stageH;

                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(34),
                    border: Border.all(color: const Color(0xFF1C1F26), width: 6),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onDoubleTap: _thuXeSangNgayMai,
                      onScaleStart: (details) {
                        _dragStartGlobal = details.focalPoint;
                        _startCenterX = _config.centerX;
                        _startCenterY = _config.centerY;
                        _startScale = _config.scale;
                        setState(() => _isDragging = true);
                      },
                      onScaleUpdate: (details) {
                        final delta = details.focalPoint - _dragStartGlobal;
                        var nx = _startCenterX + (delta.dx / stageW);
                        var ny = _startCenterY + (delta.dy / stageH);
                        nx = nx.clamp(
                          WallpaperConfig.minCenterX,
                          WallpaperConfig.maxCenterX,
                        );
                        ny = ny.clamp(
                          WallpaperConfig.minCenterY,
                          WallpaperConfig.maxCenterY,
                        );

                        final snap = (nx - 0.5).abs() < 0.025;
                        if (snap) nx = 0.5;

                        final newScale = (_startScale * details.scale).clamp(
                          WallpaperConfig.minScale,
                          WallpaperConfig.maxScale,
                        );

                        _snappedX = snap;
                        _updateConfig(
                          _config.copyWith(
                            centerX: nx,
                            centerY: ny,
                            scale: newScale,
                          ),
                        );
                      },
                      onScaleEnd: (_) {
                        setState(() {
                          _isDragging = false;
                          _snappedX = false;
                        });
                        _updateConfig(_config, syncNow: true);
                      },
                      child: WallpaperBackdrop(
                        theme: theme,
                        backgroundFile: theme.zodiacSlug != null
                            ? _zodiacFiles[theme.zodiacSlug!]
                            : null,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Safe Area dashed guide while dragging
                            if (_isDragging)
                              Positioned(
                                left: stageW * 0.05,
                                right: stageW * 0.05,
                                top: stageH * 0.25,
                                bottom: stageH * 0.18,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: theme.overlay
                                            .withValues(alpha: 0.28),
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                            // Center axis snap hairline
                            if (_snappedX)
                              Positioned(
                                top: 0,
                                bottom: 0,
                                left: stageW / 2 - 0.5,
                                child: IgnorePointer(
                                  child: Container(
                                    width: 1,
                                    color: theme.accent.withValues(alpha: 0.65),
                                  ),
                                ),
                              ),

                            // Status bar mock
                            Positioned(
                              top: 10,
                              left: 20,
                              right: 20,
                              child: IgnorePointer(
                                child: Row(
                                  children: [
                                    Text(
                                      '09:41',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: theme.overlay,
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      width: 54,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: Colors.black
                                            .withValues(alpha: 0.78),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      '96%',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: theme.overlay,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Lock screen clock mock
                            if (_isLockPreview)
                              Positioned(
                                top: stageH * 0.085,
                                left: 16,
                                right: 16,
                                child: IgnorePointer(
                                  child: Column(
                                    children: [
                                      Text(
                                        '${currentDay.weekday}, ${currentDay.solarDay} tháng ${currentDay.solarMonth}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme.overlay
                                              .withValues(alpha: 0.78),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '09:41',
                                        style: TextStyle(
                                          fontSize: 44,
                                          fontWeight: FontWeight.w600,
                                          height: 1.0,
                                          letterSpacing: -1.0,
                                          color: theme.overlay,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                            // Free-positioned & scalable Bloc Calendar (exact center anchor)
                            Positioned(
                              left: 0,
                              top: 0,
                              child: Transform.translate(
                                offset: Offset(centerPxX, centerPxY),
                                child: FractionalTranslation(
                                  translation: const Offset(-0.5, -0.5),
                                  child: Transform.scale(
                                    scale: renderScale,
                                    alignment: Alignment.center,
                                    child: AnimatedTearOffBloc(
                                      key: _blocKey,
                                      day: currentDay,
                                      theme: theme,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Bottom controls mock
                            if (_isLockPreview)
                              Positioned(
                                bottom: 20,
                                left: 26,
                                right: 26,
                                child: IgnorePointer(
                                  child: Row(
                                    children: [
                                      _lockMockButton(
                                          Icons.flashlight_on_outlined,
                                          theme.overlay),
                                      const Spacer(),
                                      Container(
                                        width: 82,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: theme.overlay
                                              .withValues(alpha: 0.35),
                                          borderRadius:
                                              BorderRadius.circular(2),
                                        ),
                                      ),
                                      const Spacer(),
                                      _lockMockButton(
                                          Icons.camera_alt_outlined,
                                          theme.overlay),
                                    ],
                                  ),
                                ),
                              )
                            else
                              Positioned(
                                bottom: 18,
                                left: 18,
                                right: 18,
                                child: IgnorePointer(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 10),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: List.generate(
                                        4,
                                        (_) => Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.72),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color: Colors.black
                                                  .withValues(alpha: 0.08),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Ngang ${(_config.centerX * 100).round()}%   Dọc ${(_config.centerY * 100).round()}%   Cỡ ${(_config.scale * 100).round()}%',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
      ],
    );
  }

  Widget _lockMockButton(IconData icon, Color color) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 16, color: color),
    );
  }

  Widget _buildControls() {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final scalePct = (_config.scale * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Hiệu ứng xé tờ lịch sau 00:00',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: _thuXeSangNgayMai,
              icon: const Icon(Icons.layers_clear_outlined, size: 18),
              label: const Text('Thử xé sang ngày mai'),
            ),
            if (_dayIndex != 1)
              OutlinedButton(
                onPressed: _resetDay,
                child: const Text('Về hôm nay'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Lần đầu mở màn hình sau 00:00, tờ lịch cũ uốn cong tách răng cưa và chao lượn rơi (~1,9 giây), sau đó đứng yên ở 0 FPS để tiết kiệm pin.',
          style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
        const Divider(height: 28),
        Text('Hình nền có sẵn',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment<bool>(value: false, label: Text('Màu sắc')),
            ButtonSegment<bool>(value: true, label: Text('12 con giáp')),
          ],
          selected: {_showZodiacTab},
          showSelectedIcon: false,
          onSelectionChanged: (sel) {
            if (sel.isNotEmpty) setState(() => _showZodiacTab = sel.first);
          },
        ),
        const SizedBox(height: 10),
        if (!_showZodiacTab)
          GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.1,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: WallpaperThemeSpec.colors.map((spec) {
              final selected = spec.id == _config.themeId;
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _updateConfig(
                  _config.copyWith(themeId: spec.id),
                  syncNow: true,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: selected
                        ? cs.surfaceContainerHighest
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? cs.primary : cs.outlineVariant,
                      width: selected ? 1.8 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: spec.swatch,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.2),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          spec.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          )
        else if (!_zodiacInstalled)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Bộ 12 hình nền con giáp (Tý–Hợi) được lưu trên GitHub để giữ dung lượng app nhẹ (${WallpaperPackService.zodiacPackSizeLabel}). Tải một lần để dùng offline mãi mãi.',
                  style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                if (_downloadingPack) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: _downloadProgress > 0 ? _downloadProgress : null,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _downloadProgress > 0
                        ? 'Đang tải: ${(_downloadProgress * 100).round()}%'
                        : 'Đang kết nối GitHub...',
                    style: textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
                if (_downloadError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _downloadError!,
                    style: textTheme.bodySmall?.copyWith(color: cs.error),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _downloadingPack ? null : _taiBoConGiap,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: Text(
                    _downloadingPack
                        ? 'Đang tải...'
                        : 'Tải bộ 12 con giáp (${WallpaperPackService.zodiacPackSizeLabel})',
                  ),
                ),
              ],
            ),
          )
        else ...[
          GridView.count(
            crossAxisCount: 4,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.68,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: WallpaperThemeSpec.zodiacs.map((spec) {
              final selected = spec.id == _config.themeId;
              final file = _zodiacFiles[spec.zodiacSlug!];
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _updateConfig(
                  _config.copyWith(themeId: spec.id),
                  syncNow: true,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? cs.primary : cs.outlineVariant,
                      width: selected ? 2.0 : 1.0,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8.5),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (file != null)
                          Image.file(
                            file,
                            fit: BoxFit.cover,
                            cacheWidth: 160,
                          ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.center,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Color(0xCC1A0404),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 4,
                          right: 4,
                          bottom: 5,
                          child: Text(
                            spec.label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _xoaBoConGiap,
              icon: const Icon(Icons.delete_outline, size: 16),
              label: const Text('Xóa bộ ảnh đã tải'),
            ),
          ),
        ],
        const Divider(height: 28),
        Row(
          children: [
            Text('Kích thước tờ lịch',
                style: textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const Spacer(),
            TextButton(
              onPressed: _resetPosition,
              child: const Text('Đưa về mặc định'),
            ),
          ],
        ),
        Row(
          children: [
            Text('Tỷ lệ', style: textTheme.bodySmall),
            Expanded(
              child: Slider(
                value: _config.scale,
                min: WallpaperConfig.minScale,
                max: WallpaperConfig.maxScale,
                divisions: 75,
                onChanged: (v) => _updateConfig(_config.copyWith(scale: v)),
                onChangeEnd: (v) =>
                    _updateConfig(_config.copyWith(scale: v), syncNow: true),
              ),
            ),
            SizedBox(
              width: 42,
              child: Text(
                '$scalePct%',
                textAlign: TextAlign.right,
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        Text(
          'Kéo 1 ngón trên bản xem trước để đặt vị trí tự do; chụm 2 ngón để phóng to hoặc thu nhỏ (50%–125%).',
          style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _applying ? null : _datHinhNenDong,
          icon: _applying
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.wallpaper_outlined),
          label: const Text('Đặt làm hình nền động'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentDay = _previewDays.isNotEmpty
        ? _previewDays[math.min(_dayIndex, _previewDays.length - 1)]
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Hình nền động Lịch bóc tường')),
      body: SafeArea(
        child: _loading || currentDay == null
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 680;
                  if (wide) {
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 880),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildPhonePreview(currentDay),
                              const SizedBox(width: 28),
                              Expanded(child: _buildControls()),
                            ],
                          ),
                        ),
                      ),
                    );
                  }
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(child: _buildPhonePreview(currentDay)),
                        const SizedBox(height: 24),
                        _buildControls(),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
