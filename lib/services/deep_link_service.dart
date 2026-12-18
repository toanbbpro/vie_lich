import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, Platform, gzip;
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/su_kien.dart';
import '../providers/su_kien_provider.dart';
import 'data_transfer_service.dart';
import 'widget_service.dart';
import '../main.dart';

class _BoundedByteSink implements Sink<List<int>> {
  final int maxBytes;
  final List<int> bytes = [];
  _BoundedByteSink(this.maxBytes);

  @override
  void add(List<int> data) {
    if (bytes.length + data.length > maxBytes) {
      throw const FormatException('Dữ liệu nén vượt quá giới hạn an toàn');
    }
    bytes.addAll(data);
  }

  @override
  void close() {}
}

class DeepLinkService {
  static final _appLinks = AppLinks();
  static bool _isInitialized = false;
  static String? _lastHandledUri;
  static VoidCallback? onActivateWindow;

  static const int _maxEncodedChars = 65536;
  static const int _maxDecodedBytes = 262144; // 256 KB
  static const int _maxSharedEvents = 100;

  static void init([List<String> args = const []]) {
    if (_isInitialized) return;
    _isInitialized = true;

    debugPrint("📱 [DeepLink] Bắt đầu lắng nghe ngầm...");

    // Xử lý tham số dòng lệnh trực tiếp (Cold start trên Linux/Windows)
    for (final arg in args) {
      if (arg.startsWith('vielich://')) {
        final uri = Uri.tryParse(arg);
        if (uri != null) {
          _lastHandledUri = uri.toString();
          debugPrint("🔗 [DeepLink] Nhận link từ tham số khởi chạy: $uri");
          _xuLyUri(uri);
          break;
        }
      } else if (arg.startsWith('file://') ||
          arg.toLowerCase().endsWith('.vielich')) {
        final uri = arg.startsWith('file://')
            ? Uri.tryParse(arg)
            : Uri.file(arg);
        if (uri != null) {
          _lastHandledUri = uri.toString();
          debugPrint("📦 [DeepLink] Nhận file .vielich từ tham số khởi chạy: $uri");
          _xuLyUri(uri);
          break;
        }
      }
    }

    _appLinks.uriLinkStream.listen((Uri? uri) {
      debugPrint("🔗 [DeepLink] App được đánh thức, nhận Stream Link: $uri");
      if (uri != null) _xuLyUri(uri);
    }, onError: (err) {
      debugPrint("❌ [DeepLink] Lỗi Stream Link: $err");
    });

    _appLinks.getInitialLink().then((Uri? uri) {
      if (uri != null && uri.toString() != _lastHandledUri) {
        _lastHandledUri = uri.toString();
        debugPrint("🔗 [DeepLink] App mở mới hoàn toàn bằng Link: $uri");
        _xuLyUri(uri);
      }
    });
  }

  static void _xuLyUri(Uri uri) {
    debugPrint("🔍 [DeepLink] Scheme: ${uri.scheme} | Host: ${uri.host}");

    // XỬ LÝ CHUYỂN TAB TỪ WIDGET
    if (uri.scheme == 'vielich' && uri.host == 'open') {
      onActivateWindow?.call();
      final tab = uri.queryParameters['tab'];
      if (tab == 'day') {
        tabNotifier.value = 0; // Chuyển sang Lịch Ngày
        debugPrint("📅 [DeepLink] Chuyển sang tab Lịch Ngày");
      } else if (tab == 'month') {
        tabNotifier.value = 1; // Chuyển sang Lịch Tháng
        debugPrint("📅 [DeepLink] Chuyển sang tab Lịch Tháng");
      }
      return;
    }

    // XỬ LÝ MỞ FILE .vielich TỪ HỆ ĐIỀU HÀNH (Android/iOS/macOS/Linux/Windows)
    if (uri.scheme == 'content') {
      _xuLyContentUri(uri);
      return;
    }
    final localPath = resolveVieLichFilePath(uri);
    if (localPath != null) {
      onActivateWindow?.call();
      _xuLyFileVieLich(localPath);
      return;
    }

    // XỬ LÝ CHIA SẺ LỊCH (Cũ)
    if (uri.scheme == 'vielich' && uri.host == 'share') {
      onActivateWindow?.call();
      final data = uri.queryParameters['data'];
      if (data != null) {
        _xuLyDuLieuShare(data);
      } else {
        debugPrint("⚠️ [DeepLink] Thiếu tham số data trong link!");
      }
    }
  }

  /// Trích xuất đường dẫn cục bộ nếu [uri] trỏ đến file `.vielich`.
  static String? resolveVieLichFilePath(Uri uri) {
    if (uri.scheme == 'file') {
      try {
        final path = uri.toFilePath();
        return path.toLowerCase().endsWith('.vielich') ? path : null;
      } catch (_) {
        return null;
      }
    }
    // Trên Windows, đường dẫn dạng C:\...\file.vielich khi parse thành Uri có scheme 1 ký tự
    if (uri.scheme.length == 1) {
      final raw = Uri.decodeFull(uri.toString());
      return raw.toLowerCase().endsWith('.vielich') ? raw : null;
    }
    if (uri.scheme.isEmpty && uri.path.isNotEmpty) {
      final raw = Uri.decodeFull(uri.path);
      return raw.toLowerCase().endsWith('.vielich') ? raw : null;
    }
    return null;
  }

  static Future<BuildContext?> _doiUiSanSang() async {
    for (int i = 0; i < 6; i++) {
      final context = navigatorKey.currentContext;
      if (context != null && context.mounted) return context;
      await Future.delayed(const Duration(milliseconds: 500));
    }
    return null;
  }

  static Future<void> _xuLyFileVieLich(String filePath) async {
    final context = await _doiUiSanSang();
    if (context == null || !context.mounted) return;
    await DataTransferService.hienDialogNhapTuFile(context, filePath);
  }

  static Future<void> _xuLyContentUri(Uri uri) async {
    if (!Platform.isAndroid) return;
    const channel = MethodChannel('com.toanbb.vie_lich/media_store');
    String? tempPath;
    try {
      tempPath = await channel.invokeMethod<String>(
        'copyContentUri',
        {'uri': uri.toString()},
      );
      if (tempPath == null || tempPath.isEmpty) return;
      final bytes = await File(tempPath).readAsBytes();
      final context = await _doiUiSanSang();
      if (context == null || !context.mounted) return;
      await DataTransferService.hienDialogNhapTuBytes(context, bytes);
    } catch (e) {
      debugPrint('❌ [DeepLink] Lỗi đọc content URI: $e');
    } finally {
      if (tempPath != null) {
        try {
          final f = File(tempPath);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
    }
  }

  static String taoLinkChiaSe(SuKien sk) {
    final map = {
      'ten': sk.ten,
      'ngayAm': sk.ngayAm,
      'thangAm': sk.thangAm,
      'namAm': sk.namAm,
      'gioNhac': sk.gioNhac,
      'phutNhac': sk.phutNhac,
      'baoTruoc': sk.baoTruoc,
      'tag': sk.tag ?? 'event',
    };
    final jsonString = jsonEncode(map);
    final base64Data = base64UrlEncode(utf8.encode(jsonString));
    return 'vielich://share?data=$base64Data';
  }

  /// Giải mã an toàn chuỗi base64 (có nén gzip) dùng chung cho Deep Link và QR.
  /// Giới hạn kích thước giải nén để chặn gzip bomb và luôn cấp UUID mới.
  static List<SuKien> parseSharedEvents(
    String base64Data, {
    bool allowUncompressed = true,
  }) {
    if (base64Data.isEmpty || base64Data.length > _maxEncodedChars) {
      throw const FormatException('Dữ liệu chia sẻ vượt quá giới hạn kích thước');
    }

    var normalized = base64Data;
    while (normalized.length % 4 != 0) {
      normalized += '=';
    }

    List<int> bytes;
    try {
      bytes = base64Url.decode(normalized);
    } catch (_) {
      bytes = base64.decode(normalized);
    }

    List<int> plainBytes;
    final looksLikeGzip =
        bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b;
    if (looksLikeGzip || !allowUncompressed) {
      final sink = _BoundedByteSink(_maxDecodedBytes);
      final conv = gzip.decoder.startChunkedConversion(sink);
      for (int i = 0; i < bytes.length; i += 256) {
        final end = (i + 256 < bytes.length) ? i + 256 : bytes.length;
        conv.add(bytes.sublist(i, end));
      }
      conv.close();
      plainBytes = sink.bytes;
    } else {
      if (bytes.length > _maxDecodedBytes) {
        throw const FormatException('Dữ liệu giải mã vượt quá giới hạn');
      }
      plainBytes = bytes;
    }

    final decoded = jsonDecode(utf8.decode(plainBytes));
    const uuid = Uuid();
    List<SuKien> result;
    if (decoded is List) {
      result = decoded
          .whereType<Map<String, dynamic>>()
          .take(_maxSharedEvents)
          .map((e) {
        final sk = SuKien.fromJson(e);
        sk.id = uuid.v4();
        return sk;
      }).toList();
    } else if (decoded is Map<String, dynamic>) {
      final sk = SuKien.fromJson(decoded);
      sk.id = uuid.v4();
      result = [sk];
    } else {
      throw const FormatException('Định dạng JSON không hợp lệ');
    }
    return result;
  }

  static void _xuLyDuLieuShare(String base64Data) {
    try {
      final dsSuKien = parseSharedEvents(base64Data);
      if (dsSuKien.isEmpty) return;

      debugPrint("✅ [DeepLink] Giải mã thành công ${dsSuKien.length} sự kiện");
      _hienThiDialogXacNhan(dsSuKien);
    } catch (e) {
      debugPrint("❌ [DeepLink] Lỗi giải mã Base64/JSON: $e");
      _hienThiThongBaoLoi();
    }
  }

  static void _hienThiDialogXacNhan(List<SuKien> dsSuKien) async {
    BuildContext? context;

    for (int i = 0; i < 6; i++) {
      context = navigatorKey.currentContext;
      if (context != null && context.mounted) break;
      debugPrint("⏳ [DeepLink] UI chưa sẵn sàng, đang đợi 0.5s...");
      await Future.delayed(const Duration(milliseconds: 500));
    }

    if (context == null || !context.mounted) {
      debugPrint("❌ [DeepLink] Quá giờ, không tìm thấy UI!");
      return;
    }

    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }

    final bool isMulti = dsSuKien.length > 1;
    final SuKien skDau = dsSuKien.first;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          title: Text(
            isMulti
                ? 'Có người chia sẻ ${dsSuKien.length} lịch cho bạn!'
                : 'Có người chia sẻ lịch cho bạn!',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isMulti) ...[
                  Text(
                    'Sự kiện: ${skDau.ten}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ngày âm: ${skDau.ngayAm}/${skDau.thangAm}'
                    '${skDau.namAm != null ? '/${skDau.namAm}' : ' (Hàng năm)'}',
                  ),
                  Text(
                    'Nhắc lúc: ${skDau.gioNhac.toString().padLeft(2, '0')}:'
                    '${skDau.phutNhac.toString().padLeft(2, '0')}',
                  ),
                ] else ...[
                  Text(
                    'Danh sách ${dsSuKien.length} sự kiện:',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...dsSuKien.take(5).map(
                        (sk) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• ${sk.ten} (${sk.ngayAm}/${sk.thangAm} âm)',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                  if (dsSuKien.length > 5)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '... và ${dsSuKien.length - 5} sự kiện khác',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Bỏ qua', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (ctx.mounted) {
                  final provider =
                      Provider.of<SuKienProvider>(ctx, listen: false);

                  for (final sk in dsSuKien) {
                    final skMoi = SuKien(
                      id: const Uuid().v4(),
                      ten: sk.ten,
                      ngayAm: sk.ngayAm,
                      thangAm: sk.thangAm,
                      namAm: sk.namAm,
                      ghiChu: sk.ghiChu,
                      duongDanAnh: null,
                      baoTruoc: sk.baoTruoc,
                      daXuatLich: false,
                      gioNhac: sk.gioNhac,
                      phutNhac: sk.phutNhac,
                      tag: sk.tag,
                    );
                    await provider.themSuKien(skMoi);
                  }

                  await WidgetService.capNhatWidget();

                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Đã thêm ${dsSuKien.length} sự kiện thành công!',
                        ),
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: Text(
                isMulti
                    ? 'Lưu tất cả ${dsSuKien.length} sự kiện'
                    : 'Lưu vào lịch của tôi',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  static void _hienThiThongBaoLoi() async {
    BuildContext? context;
    for (int i = 0; i < 6; i++) {
      context = navigatorKey.currentContext;
      if (context != null && context.mounted) break;
      await Future.delayed(const Duration(milliseconds: 500));
    }

    if (context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Mã liên kết sự kiện không hợp lệ hoặc bị hỏng!')),
      );
    }
  }
}
