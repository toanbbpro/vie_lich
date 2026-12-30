import 'dart:io' show File;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../services/wallpaper_service.dart';
import '../services/wallpaper_settings.dart';

const double kCanonicalBlocWidth = 204.0;
const double kCanonicalStageWidth = 288.0;

// Shared 3D flexible thin-paper physics constants (1:1 with wallpaper_preview.html & Kotlin)
const double kTearMs = 420.0;
const double kFallMs = 1500.0;
const double kTotalTearMs = kTearMs + kFallMs;
const double kFocal = 760.0;
const int kMeshNx = 12;
const int kMeshNy = 14;

class FlutterPose {
  final double x;
  final double y;
  final double z;
  final double rz;
  final double rx;
  final double ry;
  final double op;

  const FlutterPose({
    required this.x,
    required this.y,
    required this.z,
    required this.rz,
    required this.rx,
    required this.ry,
    required this.op,
  });
}

class PaperVertex {
  final double wx;
  final double wy;
  final double wz;
  final double sx;
  final double sy;

  const PaperVertex({
    required this.wx,
    required this.wy,
    required this.wz,
    required this.sx,
    required this.sy,
  });
}

/// Falling trajectory after Andersen, Pesavento & Wang (J. Fluid Mech. 2005).
FlutterPose flutterPose(double ms, double w, double h) {
  final cx = w / 2.0;
  final cy = h / 2.0;
  final k = (ms / kTearMs).clamp(0.0, 1.0);
  final a = 14.0 * (k * k + 0.04 * math.sin(k * math.pi * 4.0) * (1.0 - k));
  final r = a * math.pi / 180.0;
  final hx = math.cos(r) * cx - math.sin(r) * cy - cx;
  final hy = math.sin(r) * cx + math.cos(r) * cy - cy;
  if (ms <= kTearMs) {
    return FlutterPose(
      x: hx,
      y: hy,
      z: 22.0 * k,
      rz: a,
      rx: 16.0 * k,
      ry: -14.0 * k,
      op: 1.0,
    );
  }
  final t = (ms - kTearMs) / 1000.0;
  final w0 = 2.0 * math.pi / 0.82;
  final ph = w0 * t;
  final g = 1.0 - math.exp(-t / 0.28);
  const v = 300.0;
  const tau = 0.2;
  return FlutterPose(
    x: hx - 64.0 * g * math.sin(ph) + 14.0 * t,
    y: hy +
        v * (t - tau * (1.0 - math.exp(-t / tau))) +
        g * 1.2 * v * math.sin(2.0 * ph) / (2.0 * w0),
    z: 22.0 + 110.0 * g,
    rz: a * math.exp(-t / 0.22) - 24.0 * g * math.cos(ph + 0.45),
    rx: 16.0 + 46.0 * (1.0 - math.exp(-t / 0.28)) + 9.0 * g * math.sin(2.0 * ph),
    ry: -14.0 * math.exp(-t / 0.3) + 22.0 * g * math.sin(ph),
    op: ((kFallMs / 1000.0 - t) / 0.3).clamp(0.0, 1.0),
  );
}

/// Isometric 3D thin-paper shell bending (diagonal peel curl -> aerodynamic U-camber & flutter wave).
PaperVertex paperPoint3D(
  double u,
  double v,
  double ms,
  double w,
  double h,
  FlutterPose c,
) {
  final k = (ms / kTearMs).clamp(0.0, 1.0);
  final t = math.max(0.0, (ms - kTearMs) / 1000.0);
  final w0 = 2.0 * math.pi / 0.82;
  final ph = w0 * t;

  final wing = 2.0 * u - 1.0;
  final chord = 2.0 * v - 1.0;
  final peelEnv = math.sin(k * math.pi / 2.0) * math.exp(-t / 0.36);
  final aeroEnv = t > 0.0 ? (1.0 - math.exp(-t / 0.22)) : 0.0;

  var lx = (u - 0.5) * w;
  var ly = (v - 0.5) * h;
  var lz = 0.0;

  // 1) Spanwise isometric cylindrical U-camber
  final plunge = 0.70 + 0.36 * math.sin(2.0 * ph);
  final spanAlpha = peelEnv * 0.44 + aeroEnv * (0.58 * plunge);
  if (spanAlpha > 0.005) {
    final ru = (w * 0.5) / spanAlpha;
    final th = wing * spanAlpha;
    lx = ru * math.sin(th);
    lz += ru * (1.0 - math.cos(th)) - ru * (1.0 - math.cos(spanAlpha)) * 0.35;
  }

  // 2) Diagonal lower-right corner curl during peel, springing open on release
  if (peelEnv > 0.003) {
    const nx = 0.62;
    const ny = 0.785;
    final dist = (u * w * nx + v * h * ny) -
        (w * nx + h * ny) * (0.84 - 0.50 * math.pow(k, 0.65));
    if (dist > 0.0) {
      final radius = 76.0 / math.max(0.28, peelEnv);
      final th = math.min(1.42, dist / radius);
      final delta = radius * math.sin(th) - dist;
      lx += delta * nx;
      ly += delta * ny;
      lz += radius * (1.0 - math.cos(th));
    }
  }

  // 3) Freed top-right lip curls forward & droops down as perforation unzips right -> left
  final ripProgress = k + 0.04 * math.sin(k * math.pi * 4.0) * (1.0 - k);
  final ripFront = 1.0 - ripProgress.clamp(0.0, 1.0);
  if (peelEnv > 0.003) {
    final uFree = math.max(
        0.0, (u - ripFront * 0.85) / math.max(0.18, 1.0 - ripFront * 0.85));
    final topFlap = math.pow(1.0 - v, 1.8).toDouble() *
        math.pow(math.min(1.0, uFree), 1.25).toDouble();
    final flapAngle = peelEnv * 0.90 * topFlap;
    ly += 38.0 * (1.0 - math.cos(flapAngle));
    lz += 38.0 * math.sin(flapAngle);
  }

  // 4) Chordwise C-flex & torsional flutter ripple
  final chordBeta =
      peelEnv * 0.28 + aeroEnv * (0.44 * math.cos(ph * 0.95 - 0.3));
  if (chordBeta.abs() > 0.005) {
    final rv = (h * 0.5) / chordBeta;
    final tv = chord * chordBeta;
    ly = rv * math.sin(tv) + (ly - chord * h * 0.5);
    lz += rv * (1.0 - math.cos(tv)) - rv * (1.0 - math.cos(chordBeta)) * 0.35;
  }
  final twistZ = peelEnv * 12.0 * wing * chord +
      aeroEnv *
          (17.0 * wing * chord * math.sin(ph + 0.6) -
              11.0 * math.cos(ph) * wing * wing * wing);
  lz += twistZ;
  final wingSign = wing == 0.0 ? 0.0 : (wing > 0.0 ? 1.0 : -1.0);
  lx -= wingSign * (twistZ * twistZ) / (3.0 * w);

  final ry = c.ry * math.pi / 180.0;
  final rx = c.rx * math.pi / 180.0;
  final rz = c.rz * math.pi / 180.0;
  final cosY = math.cos(ry), sinY = math.sin(ry);
  final cosX = math.cos(rx), sinX = math.sin(rx);
  final cosZ = math.cos(rz), sinZ = math.sin(rz);

  final x1 = lx * cosY + lz * sinY;
  final z1 = -lx * sinY + lz * cosY;
  final y2 = ly * cosX - z1 * sinX;
  final z2 = ly * sinX + z1 * cosX;
  final x3 = x1 * cosZ - y2 * sinZ;
  final y3 = x1 * sinZ + y2 * cosZ;

  var wx = w / 2.0 + c.x + x3;
  var wy = h / 2.0 + c.y + y3;
  var wz = c.z + z2;

  if (ms < kTearMs) {
    final releaseFade = 1.0 - k * k * k;
    if (u <= ripFront + 0.08) {
      final uFactor = ((ripFront + 0.08 - u) / 0.16).clamp(0.0, 1.0);
      final pin = math.pow(1.0 - v, 2.3).toDouble() * uFactor * releaseFade;
      wx = wx * (1.0 - pin) + (u * w) * pin;
      wy = wy * (1.0 - pin) + (v * h) * pin;
      wz = wz * (1.0 - pin);
    }
    wz = math.max(0.0, wz);
  }

  final scale = kFocal / math.max(200.0, kFocal - wz);
  return PaperVertex(
    wx: wx,
    wy: wy,
    wz: wz,
    sx: w / 2.0 + (wx - w / 2.0) * scale,
    sy: h / 2.0 + (wy - h / 2.0) * scale,
  );
}

class WallpaperBackdrop extends StatelessWidget {
  final WallpaperThemeSpec theme;
  final File? backgroundFile;
  final Widget? child;

  const WallpaperBackdrop({
    super.key,
    required this.theme,
    this.backgroundFile,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-0.08, -1.0),
          end: const Alignment(0.08, 1.0),
          colors: [theme.wall1, theme.wall2],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (backgroundFile != null)
            Positioned.fill(
              child: IgnorePointer(
                child: Image.file(
                  backgroundFile!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            )
          else if (!theme.isZodiac)
            const IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _PaperGrainPainter()),
              ),
            ),
          if (child != null) child!,
        ],
      ),
    );
  }
}

class _PaperGrainPainter extends CustomPainter {
  const _PaperGrainPainter();

  static final List<Offset> _lightDots = _generateDots(11, 240);
  static final List<Offset> _darkDots = _generateDots(37, 260);

  static List<Offset> _generateDots(int seed, int count) {
    final rng = math.Random(seed);
    return List<Offset>.generate(
      count,
      (_) => Offset(rng.nextDouble(), rng.nextDouble()),
      growable: false,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final darkPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.04)
      ..strokeWidth = 1.0;
    final lightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.045)
      ..strokeWidth = 1.0;

    final darkPts = _darkDots
        .map((p) => Offset(p.dx * size.width, p.dy * size.height))
        .toList(growable: false);
    final lightPts = _lightDots
        .map((p) => Offset(p.dx * size.width, p.dy * size.height))
        .toList(growable: false);
    canvas.drawPoints(ui.PointMode.points, darkPts, darkPaint);
    canvas.drawPoints(ui.PointMode.points, lightPts, lightPaint);
  }

  @override
  bool shouldRepaint(covariant _PaperGrainPainter oldDelegate) => false;
}

class _DashedRulePainter extends CustomPainter {
  final Color color;
  const _DashedRulePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height - 0.5),
        Offset(math.min(x + 4.0, size.width), size.height - 0.5),
        paint,
      );
      x += 7.0;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRulePainter oldDelegate) =>
      oldDelegate.color != color;
}

class BlocCalendarSheet extends StatelessWidget {
  final WallpaperDayData day;
  final WallpaperThemeSpec theme;
  final bool showStackShadow;

  const BlocCalendarSheet({
    super.key,
    required this.day,
    required this.theme,
    this.showStackShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final dayStr = day.solarDay.toString().padLeft(2, '0');

    return MediaQuery.withNoTextScaling(
      child: Container(
        width: kCanonicalBlocWidth,
        decoration: BoxDecoration(
          color: theme.paper,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(3)),
          border: Border(
            left: BorderSide(color: theme.rule, width: 1),
            right: BorderSide(color: theme.rule, width: 1),
            bottom: BorderSide(color: theme.rule, width: 1),
          ),
          boxShadow: showStackShadow
              ? [
                  BoxShadow(color: theme.paperStack1, offset: const Offset(0, 3)),
                  BoxShadow(color: theme.rule, offset: const Offset(0, 4)),
                  BoxShadow(color: theme.paperStack2, offset: const Offset(0, 7)),
                  BoxShadow(color: theme.rule, offset: const Offset(0, 8)),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 24,
                    offset: const Offset(0, 14),
                  ),
                ]
              : null,
        ),
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: theme.rule, width: 1)),
              ),
              child: Row(
                children: [
                  Text(
                    'Tháng ${day.solarMonth}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.ink,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${day.solarYear}',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.inkMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  Text(
                    dayStr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 74,
                      fontWeight: FontWeight.w700,
                      height: 0.92,
                      letterSpacing: -2.0,
                      color: theme.accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    day.weekday,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.ink,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: theme.rule, width: 1),
                  bottom: BorderSide(color: theme.rule, width: 1),
                ),
              ),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        border:
                            Border(right: BorderSide(color: theme.rule, width: 1)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${day.lunarDay}',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              height: 1.0,
                              color: theme.ink,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            day.lunarMonthLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (day.canChiDay.isNotEmpty)
                            Text(
                              'Ngày ${day.canChiDay}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: theme.ink,
                              ),
                            ),
                          if (day.canChiYear.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Năm ${day.canChiYear}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: theme.inkMuted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text(
                            day.dayBadge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: day.isAuspicious
                                  ? theme.auspicious
                                  : theme.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      day.eventTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: theme.ink,
                      ),
                    ),
                  ),
                  if (day.eventMeta.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(
                      day.eventMeta,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.inkMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BlocCalendarCard extends StatelessWidget {
  final WallpaperDayData day;
  final WallpaperThemeSpec theme;
  final Widget? sheetWidget;

  const BlocCalendarCard({
    super.key,
    required this.day,
    required this.theme,
    this.sheetWidget,
  });

  Widget _rivet() {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: theme.rivet,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withNoTextScaling(
      child: SizedBox(
        width: kCanonicalBlocWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
              decoration: BoxDecoration(
                color: theme.spine,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
              ),
              child: Row(
                children: [
                  _rivet(),
                  Expanded(
                    child: Text(
                      'VIE Lịch',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: theme.spineInk,
                      ),
                    ),
                  ),
                  _rivet(),
                ],
              ),
            ),
            Container(
              height: 6,
              decoration: BoxDecoration(
                color: theme.paper,
                border: Border(
                  left: BorderSide(color: theme.rule, width: 1),
                  right: BorderSide(color: theme.rule, width: 1),
                ),
              ),
              child: CustomPaint(painter: _DashedRulePainter(theme.rule)),
            ),
            sheetWidget ?? BlocCalendarSheet(day: day, theme: theme),
          ],
        ),
      ),
    );
  }
}

class AnimatedTearOffBloc extends StatefulWidget {
  final WallpaperDayData day;
  final WallpaperThemeSpec theme;

  const AnimatedTearOffBloc({
    super.key,
    required this.day,
    required this.theme,
  });

  @override
  State<AnimatedTearOffBloc> createState() => AnimatedTearOffBlocState();
}

class AnimatedTearOffBlocState extends State<AnimatedTearOffBloc>
    with SingleTickerProviderStateMixin {
  final GlobalKey _sheetKey = GlobalKey();
  late final AnimationController _controller;

  ui.Image? _oldImage;
  bool _isTearing = false;
  bool _reducedMotion = false;
  WallpaperDayData? _displayedDay;

  @override
  void initState() {
    super.initState();
    _displayedDay = widget.day;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: kTotalTearMs.round()),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _clearTearState();
        }
      });
  }

  @override
  void didUpdateWidget(covariant AnimatedTearOffBloc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isTearing && widget.day.dateKey != _displayedDay?.dateKey) {
      _displayedDay = widget.day;
    }
  }

  void _clearTearState() {
    _oldImage?.dispose();
    _oldImage = null;
    if (mounted) {
      setState(() {
        _isTearing = false;
        _displayedDay = widget.day;
      });
    }
  }

  Future<void> triggerTear(WallpaperDayData nextDay) async {
    if (_isTearing || !mounted) return;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final boundary =
        _sheetKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;

    if (boundary == null) {
      setState(() => _displayedDay = nextDay);
      return;
    }

    ui.Image? captured;
    try {
      captured = await boundary.toImage(pixelRatio: 2.0);
    } catch (_) {
      captured = null;
    }
    if (!mounted) {
      captured?.dispose();
      return;
    }
    if (captured == null) {
      setState(() => _displayedDay = nextDay);
      return;
    }

    _oldImage?.dispose();
    _oldImage = captured;
    _reducedMotion = disableAnimations;
    _controller.duration = Duration(
      milliseconds: disableAnimations ? 260 : kTotalTearMs.round(),
    );

    setState(() {
      _isTearing = true;
      _displayedDay = nextDay;
    });
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _oldImage?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentDay = _displayedDay ?? widget.day;
    return BlocCalendarCard(
      day: currentDay,
      theme: widget.theme,
      sheetWidget: Stack(
        clipBehavior: Clip.none,
        children: [
          RepaintBoundary(
            key: _sheetKey,
            child: BlocCalendarSheet(
              day: currentDay,
              theme: widget.theme,
              showStackShadow: true,
            ),
          ),
          if (_isTearing && _oldImage != null)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    if (_reducedMotion) {
                      return Opacity(
                        opacity: (1.0 - _controller.value).clamp(0.0, 1.0),
                        child: RawImage(
                          image: _oldImage,
                          fit: BoxFit.fill,
                        ),
                      );
                    }
                    final ms = _controller.value * kTotalTearMs;
                    return CustomPaint(
                      painter: _TearMeshPainter(
                        frontImage: _oldImage!,
                        theme: widget.theme,
                        ms: ms,
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TriItem {
  final PaperVertex p0;
  final PaperVertex p1;
  final PaperVertex p2;
  final double u0;
  final double v0;
  final double u1;
  final double v1;
  final double u2;
  final double v2;
  final double z;

  const _TriItem(
    this.p0,
    this.p1,
    this.p2,
    this.u0,
    this.v0,
    this.u1,
    this.v1,
    this.u2,
    this.v2,
    this.z,
  );
}

class _TearMeshPainter extends CustomPainter {
  final ui.Image frontImage;
  final WallpaperThemeSpec theme;
  final double ms;

  _TearMeshPainter({
    required this.frontImage,
    required this.theme,
    required this.ms,
  });

  static final Float64List _identity = Matrix4.identity().storage;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final c = flutterPose(ms, w, h);
    if (c.op <= 0.005) return;

    final grid = List.generate(
      kMeshNy + 1,
      (j) {
        final v = j / kMeshNy;
        return List.generate(
          kMeshNx + 1,
          (i) => paperPoint3D(i / kMeshNx, v, ms, w, h, c),
          growable: false,
        );
      },
      growable: false,
    );

    double sumZ = 0.0;
    for (final row in grid) {
      for (final p in row) {
        sumZ += p.wz;
      }
    }
    final avgZ = sumZ / ((kMeshNx + 1) * (kMeshNy + 1));

    // 1) Curved blurred wall shadow
    final shAlpha = 0.26 * (1.0 - avgZ / 155.0).clamp(0.0, 1.0) * c.op;
    if (shAlpha > 0.008) {
      final path = Path();
      void addPt(PaperVertex p, bool first) {
        final px = p.wx + p.wz * 0.22;
        final py = p.wy + p.wz * 0.44;
        if (first) {
          path.moveTo(px, py);
        } else {
          path.lineTo(px, py);
        }
      }

      for (int i = 0; i <= kMeshNx; i++) {
        addPt(grid[0][i], i == 0);
      }
      for (int j = 1; j <= kMeshNy; j++) {
        addPt(grid[j][kMeshNx], false);
      }
      for (int i = kMeshNx - 1; i >= 0; i--) {
        addPt(grid[kMeshNy][i], false);
      }
      for (int j = kMeshNy - 1; j >= 1; j--) {
        addPt(grid[j][0], false);
      }
      path.close();

      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.black.withValues(alpha: shAlpha)
          ..maskFilter =
              MaskFilter.blur(BlurStyle.normal, 2.5 + avgZ * 0.14),
      );
    }

    // 2) Sort mesh triangles back-to-front by mean wz
    final tw = frontImage.width.toDouble();
    final th = frontImage.height.toDouble();
    final tris = <_TriItem>[];
    for (int j = 0; j < kMeshNy; j++) {
      final v0 = (j / kMeshNy) * th;
      final v1 = ((j + 1) / kMeshNy) * th;
      for (int i = 0; i < kMeshNx; i++) {
        final u0 = (i / kMeshNx) * tw;
        final u1 = ((i + 1) / kMeshNx) * tw;
        final p00 = grid[j][i];
        final p10 = grid[j][i + 1];
        final p01 = grid[j + 1][i];
        final p11 = grid[j + 1][i + 1];

        tris.add(_TriItem(p00, p10, p11, u0, v0, u1, v0, u1, v1,
            (p00.wz + p10.wz + p11.wz) / 3.0));
        tris.add(_TriItem(p00, p11, p01, u0, v0, u1, v1, u0, v1,
            (p00.wz + p11.wz + p01.wz) / 3.0));
      }
    }
    tris.sort((a, b) => a.z.compareTo(b.z));

    final frontPos = <Offset>[];
    final frontTex = <Offset>[];
    final shadePos = <Offset>[];
    final shadeCol = <Color>[];
    final backPos = <Offset>[];
    final backCol = <Color>[];

    final backBase = Color.lerp(theme.paperStack1, theme.paper, 0.55)!;
    const lx = -0.36;
    const ly = -0.50;
    const lz = 0.79;

    Offset expandPt(double x, double y, double cx, double cy) {
      final dx = x - cx;
      final dy = y - cy;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d < 1e-4) return Offset(x, y);
      return Offset(x + (dx / d) * 0.55, y + (dy / d) * 0.55);
    }

    for (final t in tris) {
      final x0 = t.p0.sx, y0 = t.p0.sy;
      final x1 = t.p1.sx, y1 = t.p1.sy;
      final x2 = t.p2.sx, y2 = t.p2.sy;

      final cross2D = (x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0);
      if (cross2D.abs() < 0.2) continue;

      final ax = t.p1.wx - t.p0.wx;
      final ay = t.p1.wy - t.p0.wy;
      final az = t.p1.wz - t.p0.wz;
      final bx = t.p2.wx - t.p0.wx;
      final by = t.p2.wy - t.p0.wy;
      final bz = t.p2.wz - t.p0.wz;
      var nx = ay * bz - az * by;
      var ny = az * bx - ax * bz;
      var nz = ax * by - ay * bx;
      final nLen = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (nLen > 1e-4) {
        final sign = cross2D < 0 ? 1.0 : -1.0;
        nx = (nx / nLen) * sign;
        ny = (ny / nLen) * sign;
        nz = (nz / nLen) * sign;
      } else {
        nx = 0;
        ny = 0;
        nz = 1;
      }

      final shade = ((nx * lx + ny * ly + nz * lz) - 0.62) * 0.42;
      final cx = (x0 + x1 + x2) / 3.0;
      final cy = (y0 + y1 + y2) / 3.0;
      final ep0 = expandPt(x0, y0, cx, cy);
      final ep1 = expandPt(x1, y1, cx, cy);
      final ep2 = expandPt(x2, y2, cx, cy);

      if (cross2D < 0) {
        final overlay = shade >= 0
            ? Colors.white.withValues(alpha: shade.clamp(0.0, 0.28))
            : const Color(0xFF1C140E)
                .withValues(alpha: (-shade).clamp(0.0, 0.24));
        final tinted = Color.alphaBlend(overlay, backBase)
            .withValues(alpha: c.op);
        backPos
          ..add(ep0)
          ..add(ep1)
          ..add(ep2);
        backCol
          ..add(tinted)
          ..add(tinted)
          ..add(tinted);
      } else {
        frontPos
          ..add(ep0)
          ..add(ep1)
          ..add(ep2);
        frontTex
          ..add(Offset(t.u0, t.v0))
          ..add(Offset(t.u1, t.v1))
          ..add(Offset(t.u2, t.v2));
        if (shade.abs() > 0.01) {
          final overlay = shade >= 0
              ? Colors.white.withValues(alpha: shade.clamp(0.0, 0.28) * c.op)
              : const Color(0xFF1C140E)
                  .withValues(alpha: (-shade).clamp(0.0, 0.24) * c.op);
          shadePos
            ..add(ep0)
            ..add(ep1)
            ..add(ep2);
          shadeCol
            ..add(overlay)
            ..add(overlay)
            ..add(overlay);
        }
      }
    }

    if (backPos.isNotEmpty) {
      canvas.drawVertices(
        ui.Vertices(ui.VertexMode.triangles, backPos, colors: backCol),
        BlendMode.srcOver,
        Paint(),
      );
    }

    if (frontPos.isNotEmpty) {
      final shader = ui.ImageShader(
        frontImage,
        TileMode.clamp,
        TileMode.clamp,
        _identity,
      );
      canvas.drawVertices(
        ui.Vertices(
          ui.VertexMode.triangles,
          frontPos,
          textureCoordinates: frontTex,
        ),
        BlendMode.srcOver,
        Paint()
          ..shader = shader
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(alpha: c.op),
      );
    }

    if (shadePos.isNotEmpty) {
      canvas.drawVertices(
        ui.Vertices(ui.VertexMode.triangles, shadePos, colors: shadeCol),
        BlendMode.srcOver,
        Paint(),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TearMeshPainter oldDelegate) =>
      oldDelegate.ms != ms ||
      oldDelegate.frontImage != frontImage ||
      oldDelegate.theme.id != theme.id;
}
