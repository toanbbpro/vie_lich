import 'dart:convert';
import 'dart:io' show File, Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import '../models/su_kien.dart';
import '../utils/am_lich_helper.dart';
import '../utils/app_constants.dart';
import 'wallpaper_settings.dart';

class WallpaperDayData {
  final String dateKey;
  final int solarDay;
  final int solarMonth;
  final int solarYear;
  final String weekday;
  final int lunarDay;
  final int lunarMonth;
  final bool isLeapMonth;
  final String canChiDay;
  final String canChiYear;
  final String dayBadge;
  final bool isAuspicious;
  final String eventTitle;
  final String eventMeta;

  const WallpaperDayData({
    required this.dateKey,
    required this.solarDay,
    required this.solarMonth,
    required this.solarYear,
    required this.weekday,
    required this.lunarDay,
    required this.lunarMonth,
    required this.isLeapMonth,
    required this.canChiDay,
    required this.canChiYear,
    required this.dayBadge,
    required this.isAuspicious,
    required this.eventTitle,
    required this.eventMeta,
  });

  String get lunarMonthLabel =>
      'Tháng $lunarMonth${isLeapMonth ? ' nhuận' : ''} âm';

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'solarDay': solarDay,
        'solarMonth': solarMonth,
        'solarYear': solarYear,
        'weekday': weekday,
        'lunarDay': lunarDay,
        'lunarMonth': lunarMonth,
        'isLeapMonth': isLeapMonth,
        'canChiDay': canChiDay,
        'canChiYear': canChiYear,
        'dayBadge': dayBadge,
        'isAuspicious': isAuspicious,
        'eventTitle': eventTitle,
        'eventMeta': eventMeta,
      };

  factory WallpaperDayData.fromJson(Map<String, dynamic> json) {
    return WallpaperDayData(
      dateKey: json['dateKey'] as String? ?? '',
      solarDay: (json['solarDay'] as num?)?.toInt() ?? 1,
      solarMonth: (json['solarMonth'] as num?)?.toInt() ?? 1,
      solarYear: (json['solarYear'] as num?)?.toInt() ?? 2026,
      weekday: json['weekday'] as String? ?? 'Thứ Hai',
      lunarDay: (json['lunarDay'] as num?)?.toInt() ?? 1,
      lunarMonth: (json['lunarMonth'] as num?)?.toInt() ?? 1,
      isLeapMonth: json['isLeapMonth'] as bool? ?? false,
      canChiDay: json['canChiDay'] as String? ?? '',
      canChiYear: json['canChiYear'] as String? ?? '',
      dayBadge: json['dayBadge'] as String? ?? '',
      isAuspicious: json['isAuspicious'] as bool? ?? false,
      eventTitle: json['eventTitle'] as String? ?? '',
      eventMeta: json['eventMeta'] as String? ?? '',
    );
  }
}

class _ResolvedEvent {
  final DateTime date;
  final String title;
  const _ResolvedEvent(this.date, this.title);
}

class WallpaperService {
  static const MethodChannel _channel =
      MethodChannel('com.toanbb.vie_lich/wallpaper');

  static const List<String> _thuNames = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ Nhật',
  ];

  static String formatDateKey(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static String _countdownLabel(int diffDays) {
    if (diffDays <= 0) return 'Hôm nay';
    if (diffDays == 1) return 'Ngày mai';
    return 'Còn $diffDays ngày';
  }

  /// Builds [daysCount] consecutive calendar sheets starting from yesterday
  /// so the live wallpaper always has yesterday's page ready for the tear-off animation.
  static List<WallpaperDayData> buildDaysPayload({
    DateTime? anchorDate,
    int daysCount = 180,
    List<SuKien> danhSachSuKien = const [],
  }) {
    final anchor = anchorDate ?? DateTime.now();
    final startDate =
        DateTime(anchor.year, anchor.month, anchor.day).subtract(const Duration(days: 1));
    final totalScanDays = daysCount + 62;

    final startLunar = AmLichHelper.duongSangAm(startDate);
    final baseLunarYear = startLunar?.year ?? startDate.year;

    // Pre-resolve user events once for fast lookup across the full horizon.
    final userEvents = <_ResolvedEvent>[];
    for (final sk in danhSachSuKien) {
      if (sk.namAm != null) {
        final solar = AmLichHelper.amSangDuong(sk.namAm!, sk.thangAm, sk.ngayAm);
        if (solar != null) {
          userEvents.add(
              _ResolvedEvent(DateTime(solar.year, solar.month, solar.day), sk.ten));
        }
      } else {
        for (int offset = 0; offset <= 2; offset++) {
          final solar = AmLichHelper.amSangDuong(
              baseLunarYear + offset, sk.thangAm, sk.ngayAm);
          if (solar != null) {
            userEvents.add(_ResolvedEvent(
                DateTime(solar.year, solar.month, solar.day), sk.ten));
          }
        }
      }
    }
    userEvents.sort((a, b) => a.date.compareTo(b.date));

    // Pre-compute lunar metadata & holidays once across [startDate .. startDate + totalScanDays).
    final holidayEvents = <_ResolvedEvent>[];
    final lunarCache = <int, dynamic>{};
    final holidaysCache = <int, List<String>>{};

    for (int i = 0; i < totalScanDays; i++) {
      final day = DateTime(startDate.year, startDate.month, startDate.day + i);
      final lunar = AmLichHelper.duongSangAm(day);
      lunarCache[i] = lunar;
      final holidays =
          lunar != null ? AmLichHelper.layNgayLe(day, lunar) : const <String>[];
      holidaysCache[i] = holidays;
      if (holidays.isNotEmpty) {
        holidayEvents.add(_ResolvedEvent(day, holidays.first));
      }
    }

    int userCursor = 0;
    int holidayCursor = 0;
    final result = <WallpaperDayData>[];

    for (int i = 0; i < daysCount; i++) {
      final day = DateTime(startDate.year, startDate.month, startDate.day + i);
      final lunar = lunarCache[i];
      final holidays = holidaysCache[i] ?? const <String>[];
      final isLucky = lunar != null && AmLichHelper.laNgayHoangDao(lunar);
      final dayBadge = holidays.isNotEmpty
          ? holidays.first
          : (isLucky ? 'Ngày Hoàng đạo' : 'Ngày Hắc đạo');
      final isAuspicious = holidays.isNotEmpty || isLucky;

      while (userCursor < userEvents.length &&
          userEvents[userCursor].date.isBefore(day)) {
        userCursor++;
      }
      while (holidayCursor < holidayEvents.length &&
          holidayEvents[holidayCursor].date.isBefore(day)) {
        holidayCursor++;
      }

      String eventTitle;
      String eventMeta;

      if (userCursor < userEvents.length) {
        final ev = userEvents[userCursor];
        final diff = ev.date.difference(day).inDays;
        eventTitle = ev.title;
        eventMeta = _countdownLabel(diff);
      } else if (holidayCursor < holidayEvents.length &&
          holidayEvents[holidayCursor].date.difference(day).inDays <= 60) {
        final ev = holidayEvents[holidayCursor];
        final diff = ev.date.difference(day).inDays;
        eventTitle = ev.title;
        eventMeta = _countdownLabel(diff);
      } else {
        final tietKhi = AmLichHelper.layTietKhi(day);
        eventTitle = tietKhi.isNotEmpty ? 'Tiết $tietKhi' : 'Âm lịch Việt Nam';
        eventMeta = '';
      }

      result.add(
        WallpaperDayData(
          dateKey: formatDateKey(day),
          solarDay: day.day,
          solarMonth: day.month,
          solarYear: day.year,
          weekday: _thuNames[day.weekday - 1],
          lunarDay: lunar?.day ?? 0,
          lunarMonth: lunar?.month ?? 0,
          isLeapMonth: lunar?.isLeap ?? false,
          canChiDay: lunar != null ? AmLichHelper.layCanChiNgay(lunar) : '',
          canChiYear: lunar != null ? AmLichHelper.layCanChiNam(lunar) : '',
          dayBadge: dayBadge,
          isAuspicious: isAuspicious,
          eventTitle: eventTitle,
          eventMeta: eventMeta,
        ),
      );
    }

    return result;
  }

  static Future<void> _writeAtomic(String path, String contents) async {
    final tmp = File('$path.tmp');
    await tmp.writeAsString(contents, flush: true);
    await tmp.rename(path);
  }

  static Future<void> syncWallpaperData({
    List<SuKien>? danhSachSuKien,
    WallpaperConfig? config,
  }) async {
    if (!Platform.isAndroid) return;

    try {
      final supportDir = await getApplicationSupportDirectory();
      final cfg = config ?? await WallpaperSettings.load();

      List<SuKien> events;
      if (danhSachSuKien != null) {
        events = danhSachSuKien;
      } else {
        final box = Hive.isBoxOpen(AppConstants.boxSuKien)
            ? Hive.box<SuKien>(AppConstants.boxSuKien)
            : await Hive.openBox<SuKien>(AppConstants.boxSuKien);
        events = box.values.toList();
      }

      final days = buildDaysPayload(danhSachSuKien: events);
      await _writeAtomic(
        '${supportDir.path}/wallpaper_config.json',
        jsonEncode(cfg.toJson()),
      );
      await _writeAtomic(
        '${supportDir.path}/wallpaper_days.json',
        jsonEncode(days.map((d) => d.toJson()).toList()),
      );

      try {
        await _channel.invokeMethod('notifyConfigChanged');
      } catch (e) {
        debugPrint('⚠️ [Wallpaper] notifyConfigChanged lỗi: $e');
      }
    } catch (e) {
      debugPrint('❌ [Wallpaper] Lỗi đồng bộ dữ liệu Live Wallpaper: $e');
    }
  }

  static Future<bool> openLiveWallpaperPicker(WallpaperConfig config) async {
    await WallpaperSettings.save(config);
    await syncWallpaperData(config: config);
    if (!Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openLiveWallpaperPicker');
      return ok ?? false;
    } catch (e) {
      debugPrint('❌ [Wallpaper] Lỗi mở trình chọn Live Wallpaper: $e');
      return false;
    }
  }
}
