import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vie_lich/models/su_kien.dart';
import 'package:vie_lich/services/wallpaper_pack_service.dart';
import 'package:vie_lich/services/wallpaper_service.dart';
import 'package:vie_lich/services/wallpaper_settings.dart';
import 'package:vie_lich/widgets/calendar_wallpaper_ui.dart';

// Minimal valid 1x1 transparent PNG
const List<int> _kTinyPng = [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
];

Uint8List _buildTestZodiacZip({
  String? overrideName,
  List<int>? overrideContent,
}) {
  final archive = Archive();
  final slugs = WallpaperThemeSpec.zodiacs.map((e) => e.zodiacSlug!).toList();
  for (int i = 0; i < slugs.length; i++) {
    final name = (i == 0 && overrideName != null) ? overrideName : '${slugs[i]}.png';
    final data = (i == 0 && overrideContent != null) ? overrideContent : _kTinyPng;
    archive.addFile(ArchiveFile.noCompress(name, data.length, data));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

double _sagitta(PaperVertex p0, PaperVertex pm, PaperVertex p1) {
  final dx = p1.sx - p0.sx;
  final dy = p1.sy - p0.sy;
  final len = math.sqrt(dx * dx + dy * dy);
  if (len < 1e-6) return 0;
  return ((pm.sx - p0.sx) * (-dy) + (pm.sy - p0.sy) * dx).abs() / len;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WallpaperConfig & WallpaperSettings', () {
    test('uses requested default scale 0.80 and min scale 0.50', () {
      const cfg = WallpaperConfig();
      expect(cfg.themeId, 'giay_do');
      expect(cfg.centerX, 0.50);
      expect(cfg.centerY, 0.55);
      expect(cfg.scale, 0.80);
      expect(WallpaperConfig.minScale, 0.50);
      expect(WallpaperConfig.maxScale, 1.25);
    });

    test('clamps out-of-range, NaN, and unknown theme values', () {
      final safe = WallpaperConfig.clamped(
        themeId: 'unknown_theme',
        centerX: double.nan,
        centerY: 9.0,
        scale: 0.20,
      );
      expect(safe.themeId, 'giay_do');
      expect(safe.centerX, 0.50);
      expect(safe.centerY, WallpaperConfig.maxCenterY);
      expect(safe.scale, 0.50);

      final upper = safe.copyWith(scale: 2.0, centerX: -1.0);
      expect(upper.scale, 1.25);
      expect(upper.centerX, WallpaperConfig.minCenterX);
    });

    test('saves and loads persisted preferences', () async {
      SharedPreferences.setMockInitialValues({});
      const cfg = WallpaperConfig(
        themeId: 'men_ngoc',
        centerX: 0.42,
        centerY: 0.61,
        scale: 0.55,
      );
      await WallpaperSettings.save(cfg);
      final loaded = await WallpaperSettings.load();
      expect(loaded, cfg);

      const zodiacCfg = WallpaperConfig(themeId: 'con_giap_ngo', scale: 0.80);
      await WallpaperSettings.save(zodiacCfg);
      expect(await WallpaperSettings.load(), zodiacCfg);
    });

    test('exposes 4 color themes and 12 zodiac themes with slugs', () {
      expect(WallpaperThemeSpec.colors.length, 4);
      expect(WallpaperThemeSpec.zodiacs.length, 12);
      expect(WallpaperThemeSpec.all.length, 16);
      for (final spec in WallpaperThemeSpec.zodiacs) {
        expect(spec.isZodiac, isTrue);
        expect(spec.zodiacSlug, isNotNull);
        expect(spec.zodiacSlug, isNotEmpty);
      }
    });
  });

  group('WallpaperPackService', () {
    test('allows only trusted HTTPS GitHub hosts', () {
      expect(
        WallpaperPackService.isTrustedUrl(WallpaperPackService.zodiacPackUrl),
        isTrue,
      );
      expect(
        WallpaperPackService.isTrustedUrl(
            'http://raw.githubusercontent.com/toanbbpro/vie_lich/assets-wallpapers/con_giap_v1.zip'),
        isFalse,
      );
      expect(
        WallpaperPackService.isTrustedUrl('https://evil.example.com/pack.zip'),
        isFalse,
      );
    });

    test('verifies SHA-256, extracts 12 PNGs, rejects tampering and deletes cleanly',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vie_lich_wp_test_');
      try {
        final validZip = _buildTestZodiacZip();
        final validSha = WallpaperPackService.sha256Hex(validZip);
        final targetDir = await WallpaperPackService.zodiacDir(rootDir: tmp);

        // Wrong SHA-256 rejected
        await expectLater(
          () => WallpaperPackService.extractVerifiedPackBytes(
            validZip,
            targetDir: targetDir,
            expectedSha256: '0' * 64,
          ),
          throwsA(isA<FormatException>()),
        );

        // Path traversal rejected
        final badPathZip = _buildTestZodiacZip(overrideName: '../ty.png');
        await expectLater(
          () => WallpaperPackService.extractVerifiedPackBytes(
            badPathZip,
            targetDir: targetDir,
          ),
          throwsA(isA<FormatException>()),
        );

        // Non-PNG content rejected
        final badPngZip =
            _buildTestZodiacZip(overrideContent: 'not-a-png-file-payload'.codeUnits);
        await expectLater(
          () => WallpaperPackService.extractVerifiedPackBytes(
            badPngZip,
            targetDir: targetDir,
          ),
          throwsA(isA<FormatException>()),
        );

        // Valid 12-PNG pack installs cleanly
        final count = await WallpaperPackService.extractVerifiedPackBytes(
          validZip,
          targetDir: targetDir,
          expectedSha256: validSha,
        );
        expect(count, 12);
        expect(await WallpaperPackService.isZodiacPackInstalled(rootDir: tmp), isTrue);

        // Delete removes pack cleanly
        await WallpaperPackService.deleteZodiacPack(rootDir: tmp);
        expect(await WallpaperPackService.isZodiacPackInstalled(rootDir: tmp), isFalse);
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });
  });

  group('WallpaperService.buildDaysPayload', () {
    test('builds 180 consecutive days starting from yesterday with event countdown', () {
      final anchor = DateTime(2026, 12, 30);
      final events = [
        SuKien(
          id: 'ev1',
          ten: 'Giỗ ông nội',
          ngayAm: 25,
          thangAm: 11,
          namAm: 2026,
        ),
      ];
      final days = WallpaperService.buildDaysPayload(
        anchorDate: anchor,
        daysCount: 180,
        danhSachSuKien: events,
      );

      expect(days.length, 180);
      expect(days.first.dateKey, '2026-12-29'); // yesterday for tear-off
      expect(days[1].dateKey, '2026-12-30');
      expect(days[1].solarDay, 30);
      expect(days[1].solarMonth, 12);
      expect(days[1].lunarDay, 22);
      expect(days[1].lunarMonth, 11);
      expect(days[1].canChiDay, isNotEmpty);
      expect(days[1].canChiYear, isNotEmpty);
      expect(days[1].eventTitle, 'Giỗ ông nội');
      expect(days[1].eventMeta, 'Còn 3 ngày');
      expect(days[4].eventMeta, 'Hôm nay'); // 2027-01-02 = 25/11 AL
    });
  });

  group('3D flexible thin-paper physics', () {
    const w = kCanonicalBlocWidth;
    const h = 246.0;

    test('starts flat at ms=0 and stays continuous across tear/fall boundary', () {
      final c0 = flutterPose(0, w, h);
      final tl = paperPoint3D(0, 0, 0, w, h, c0);
      final br = paperPoint3D(1, 1, 0, w, h, c0);
      expect(tl.sx, closeTo(0, 1e-4));
      expect(tl.sy, closeTo(0, 1e-4));
      expect(br.sx, closeTo(w, 1e-4));
      expect(br.sy, closeTo(h, 1e-4));

      final cb1 = flutterPose(kTearMs - 0.1, w, h);
      final cb2 = flutterPose(kTearMs + 0.1, w, h);
      final p1 = paperPoint3D(0.9, 0.85, kTearMs - 0.1, w, h, cb1);
      final p2 = paperPoint3D(0.9, 0.85, kTearMs + 0.1, w, h, cb2);
      expect((p2.sx - p1.sx).abs(), lessThan(1.0));
      expect((p2.sy - p1.sy).abs(), lessThan(1.0));
    });

    test('bends visibly during flutter, reverses horizontally, and fades out at end', () {
      for (final ms in [600.0, 920.0, 1240.0]) {
        final c = flutterPose(ms, w, h);
        final tl = paperPoint3D(0, 0, ms, w, h, c);
        final tm = paperPoint3D(0.5, 0, ms, w, h, c);
        final tr = paperPoint3D(1, 0, ms, w, h, c);
        final bl = paperPoint3D(0, 1, ms, w, h, c);
        final bm = paperPoint3D(0.5, 1, ms, w, h, c);
        final br = paperPoint3D(1, 1, ms, w, h, c);
        expect(_sagitta(tl, tm, tr), greaterThan(5.0));
        expect(_sagitta(bl, bm, br), greaterThan(5.0));
      }

      int reversals = 0;
      double prevX = flutterPose(kTearMs, w, h).x;
      double prevSign = 0;
      for (double ms = kTearMs + 40; ms <= kTotalTearMs; ms += 40) {
        final x = flutterPose(ms, w, h).x;
        final dx = x - prevX;
        final sign = dx.abs() < 0.05 ? prevSign : (dx > 0 ? 1.0 : -1.0);
        if (prevSign != 0 && sign != prevSign) reversals++;
        prevSign = sign;
        prevX = x;
      }
      expect(reversals, greaterThanOrEqualTo(2));

      final endPose = flutterPose(kTotalTearMs, w, h);
      expect(endPose.y, greaterThan(220));
      expect(endPose.op, 0.0);
    });
  });

  group('BlocCalendarCard widget rendering', () {
    const sampleDay = WallpaperDayData(
      dateKey: '2026-12-30',
      solarDay: 30,
      solarMonth: 12,
      solarYear: 2026,
      weekday: 'Thứ Tư',
      lunarDay: 22,
      lunarMonth: 11,
      isLeapMonth: false,
      canChiDay: 'Bính Thìn',
      canChiYear: 'Bính Ngọ',
      dayBadge: 'Ngày Hoàng đạo',
      isAuspicious: true,
      eventTitle: 'Tết Dương lịch',
      eventMeta: 'Còn 2 ngày',
    );

    testWidgets('renders all 4 Hallmark themes at scales 0.50, 0.80, 1.25 without overflow',
        (tester) async {
      for (final theme in WallpaperThemeSpec.colors) {
        for (final scale in [0.50, 0.80, 1.25]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: WallpaperBackdrop(
                  theme: theme,
                  child: Center(
                    child: Transform.scale(
                      scale: scale,
                      child: BlocCalendarCard(day: sampleDay, theme: theme),
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(find.text('30'), findsOneWidget);
          expect(find.text('VIE Lịch'), findsOneWidget);
        }
      }
    });

    testWidgets('renders zodiac wallpaper fallback and downloaded file at scale 0.80',
        (tester) async {
      final zodiac = WallpaperThemeSpec.byId('con_giap_ngo');
      expect(zodiac.isZodiac, isTrue);

      // Fallback gradient when pack is not downloaded yet
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WallpaperBackdrop(
              theme: zodiac,
              child: Center(
                child: Transform.scale(
                  scale: 0.80,
                  child: BlocCalendarCard(day: sampleDay, theme: zodiac),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(Image), findsNothing);
      expect(find.text('30'), findsOneWidget);

      // With local downloaded PNG file
      final tmpDir = Directory.systemTemp.createTempSync('vie_lich_wp_img_');
      final tmpFile = File('${tmpDir.path}/ngo.png')..writeAsBytesSync(_kTinyPng);
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: WallpaperBackdrop(
                theme: zodiac,
                backgroundFile: tmpFile,
                child: Center(
                  child: Transform.scale(
                    scale: 0.80,
                    child: BlocCalendarCard(day: sampleDay, theme: zodiac),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('30'), findsOneWidget);
      } finally {
        tmpDir.deleteSync(recursive: true);
      }
    });
  });
}
