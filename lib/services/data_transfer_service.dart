import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../models/su_kien.dart';
import '../providers/su_kien_provider.dart';

class VieLichPackageData {
  final List<SuKien> events;
  final int mediaCount;

  const VieLichPackageData({required this.events, required this.mediaCount});
}

class DataTransferService {
  static const int maxPackageBytes = 200 * 1024 * 1024; // 200 MB
  static const int maxLegacyJsonBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxSingleMediaBytes = 100 * 1024 * 1024; // 100 MB
  static const int maxTotalExtractedBytes = 250 * 1024 * 1024; // 250 MB
  static const int maxImportedEvents = 1000;
  static const Uuid _uuid = Uuid();

  static const Set<String> _allowedMediaExts = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
    '.heic',
    '.heif',
    '.bmp',
    '.jfif',
    '.avif',
    '.mp4',
    '.mov',
    '.m4v',
    '.webm',
    '.mkv',
    '.avi',
    '.3gp',
    '.mpeg',
    '.mpg',
  };

  /// Đóng gói danh sách sự kiện + toàn bộ file media (ảnh/video) thành bytes ZIP (.vielich).
  static Future<Uint8List> buildPackageBytes(List<SuKien> dsSuKien) async {
    final archive = Archive();
    final packedBySource = <String, String>{};
    final eventMaps = <Map<String, dynamic>>[];
    int mediaIdx = 0;

    for (final sk in dsSuKien) {
      final mediaEntries = <String>[];
      for (final srcPath in sk.danhSachMedia) {
        final existingEntry = packedBySource[srcPath];
        if (existingEntry != null) {
          mediaEntries.add(existingEntry);
          continue;
        }
        final file = File(srcPath);
        if (!await file.exists()) continue;
        final len = await file.length();
        if (len <= 0 || len > maxSingleMediaBytes) continue;

        final safeName = _sanitizeMediaFileName(srcPath);
        if (safeName == null) continue;

        final entryName = 'media/${mediaIdx}_$safeName';
        mediaIdx++;
        final data = await file.readAsBytes();
        archive.addFile(ArchiveFile.noCompress(entryName, data.length, data));
        packedBySource[srcPath] = entryName;
        mediaEntries.add(entryName);
      }

      final map = sk.toJson();
      if (mediaEntries.isNotEmpty) {
        map['mediaFiles'] = mediaEntries;
      }
      eventMaps.add(map);
    }

    final payload = jsonEncode({
      'version': 2,
      'timestamp': DateTime.now().toIso8601String(),
      'events': eventMaps,
    });
    archive.addFile(ArchiveFile.string('events.json', payload));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  /// Đọc trước thông tin gói .vielich (hoặc JSON cũ) mà chưa ghi media ra ổ đĩa.
  static Future<VieLichPackageData> previewPackageBytes(Uint8List bytes) =>
      _parsePackage(bytes, extractToDir: null);

  /// Giải nén gói .vielich (hoặc JSON cũ), lưu media an toàn vào [mediaDestDir] và gắn lại vào sự kiện.
  static Future<VieLichPackageData> extractPackageBytes(
    Uint8List bytes,
    Directory mediaDestDir,
  ) =>
      _parsePackage(bytes, extractToDir: mediaDestDir);

  static Future<VieLichPackageData> _parsePackage(
    Uint8List bytes, {
    required Directory? extractToDir,
  }) async {
    if (bytes.isEmpty || bytes.length > maxPackageBytes) {
      throw const FormatException(
        'File không hợp lệ hoặc vượt quá giới hạn 200 MB',
      );
    }

    final isZip = bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4b &&
        bytes[2] == 0x03 &&
        bytes[3] == 0x04;

    if (!isZip) {
      if (bytes.length > maxLegacyJsonBytes) {
        throw const FormatException('File JSON vượt quá giới hạn 10 MB');
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      final rawList = _extractEventMaps(decoded);
      final events = _parseEventsWithUniqueIds(rawList);
      return VieLichPackageData(events: events, mediaCount: 0);
    }

    final archive = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? manifestFile;
    final mediaByEntry = <String, ArchiveFile>{};

    for (final entry in archive.files) {
      if (!entry.isFile || entry.isSymbolicLink || entry.isHardLink) continue;
      final name = entry.name.replaceAll('\\', '/');
      if (name == 'events.json') {
        manifestFile = entry;
      } else if (name.startsWith('media/') && !name.contains('..')) {
        mediaByEntry[name] = entry;
      }
    }

    if (manifestFile == null) {
      throw const FormatException('Gói .vielich thiếu dữ liệu events.json');
    }
    if (manifestFile.size > maxLegacyJsonBytes) {
      throw const FormatException('Dữ liệu sự kiện trong gói quá lớn');
    }
    final manifestBytes = manifestFile.readBytes();
    if (manifestBytes == null || manifestBytes.length > maxLegacyJsonBytes) {
      throw const FormatException('Không đọc được dữ liệu sự kiện trong gói');
    }

    final decoded = jsonDecode(utf8.decode(manifestBytes));
    final rawList = _extractEventMaps(decoded);
    final seenIds = <String>{};
    final extractedByEntry = <String, String>{};
    final countedEntries = <String>{};
    int totalExtracted = manifestBytes.length;
    int fileCounter = 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final events = <SuKien>[];

    for (final item in rawList) {
      final sk = _parseSingleWithUniqueId(item, seenIds);
      final rawMediaRefs = item['mediaFiles'];
      if (rawMediaRefs is List) {
        final paths = <String>[];
        for (final ref in rawMediaRefs.whereType<String>().take(50)) {
          final normRef = ref.replaceAll('\\', '/');
          if (!normRef.startsWith('media/') || normRef.contains('..')) continue;
          final archiveEntry = mediaByEntry[normRef];
          if (archiveEntry == null) continue;
          if (archiveEntry.size <= 0 ||
              archiveEntry.size > maxSingleMediaBytes) {
            continue;
          }

          final safeBase = _sanitizeMediaFileName(normRef);
          if (safeBase == null) continue;

          if (extractToDir == null) {
            countedEntries.add(normRef);
            continue;
          }

          final alreadySaved = extractedByEntry[normRef];
          if (alreadySaved != null) {
            paths.add(alreadySaved);
            countedEntries.add(normRef);
            continue;
          }

          final content = archiveEntry.readBytes();
          if (content == null ||
              content.isEmpty ||
              content.length > maxSingleMediaBytes) {
            continue;
          }
          totalExtracted += content.length;
          if (totalExtracted > maxTotalExtractedBytes) {
            throw const FormatException(
              'Tổng dung lượng giải nén vượt quá giới hạn an toàn',
            );
          }

          if (!await extractToDir.exists()) {
            await extractToDir.create(recursive: true);
          }
          final destPath =
              '${extractToDir.path}${Platform.pathSeparator}media_${nowMs}_${fileCounter}_$safeBase';
          fileCounter++;
          await File(destPath).writeAsBytes(content, flush: true);
          extractedByEntry[normRef] = destPath;
          countedEntries.add(normRef);
          paths.add(destPath);
        }
        if (paths.isNotEmpty) {
          sk.dsMedia = paths;
        }
      }
      events.add(sk);
    }

    return VieLichPackageData(
      events: events,
      mediaCount: countedEntries.length,
    );
  }

  /// Đóng gói sự kiện + media thành file .vielich và Lưu (Desktop) hoặc Chia sẻ (Mobile).
  static Future<bool> exportAndShare(
    List<SuKien> dsSuKien, {
    String? fileName,
  }) async {
    if (dsSuKien.isEmpty) return false;
    try {
      final bytes = await buildPackageBytes(dsSuKien);
      final safeName = fileName ??
          (dsSuKien.length == 1
              ? 'vielich_${_slugify(dsSuKien.first.ten)}.vielich'
              : 'vielich_${dsSuKien.length}_su_kien.vielich');

      if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
        if (Platform.isMacOS) {
          await FilePicker.skipEntitlementsChecks();
        }
        final savedUri = await FilePicker.saveFile(
          dialogTitle: 'Lưu gói chia sẻ lịch nhắc (.vielich)',
          fileName: safeName,
          bytes: bytes,
        );
        return savedUri != null;
      }

      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/$safeName');
      await file.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/octet-stream')],
          subject: 'Chia sẻ nhắc lịch VIE Lịch (${dsSuKien.length} sự kiện)',
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Lỗi export .vielich: $e');
      return false;
    }
  }

  /// Mở hộp thoại chọn file .vielich (hoặc file lịch nhắc JSON cũ), xác nhận và nhập đầy đủ sự kiện + media.
  static Future<void> hienDialogNhapVieLich(BuildContext context) async {
    try {
      if (Platform.isMacOS) {
        await FilePicker.skipEntitlementsChecks();
      }
      final result = await FilePicker.pickFiles(
        type: FileType.any,
        dialogTitle: 'Chọn file lịch nhắc (.vielich / .json)',
      );
      if (result.isEmpty || result.first.path == null || !context.mounted) {
        return;
      }

      final file = File(result.first.path!);
      if (await file.length() > maxPackageBytes) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File vượt quá giới hạn 200 MB')),
          );
        }
        return;
      }

      final bytes = await file.readAsBytes();
      if (!context.mounted) return;
      await hienDialogNhapTuBytes(context, bytes);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không đọc được file .vielich hoặc file bị lỗi'),
          ),
        );
      }
    }
  }

  /// Đọc file từ đường dẫn cục bộ và hiển thị hộp thoại xác nhận nhập gói .vielich.
  static Future<void> hienDialogNhapTuFile(
    BuildContext context,
    String filePath,
  ) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return;
      if (await file.length() > maxPackageBytes) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File vượt quá giới hạn 200 MB')),
          );
        }
        return;
      }
      final bytes = await file.readAsBytes();
      if (!context.mounted) return;
      await hienDialogNhapTuBytes(context, bytes);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không đọc được file .vielich hoặc file bị lỗi'),
          ),
        );
      }
    }
  }

  /// Xem trước, xác nhận và nhập đầy đủ sự kiện + media từ bytes gói .vielich (hoặc JSON cũ).
  static Future<void> hienDialogNhapTuBytes(
    BuildContext context,
    Uint8List bytes,
  ) async {
    try {
      final preview = await previewPackageBytes(bytes);
      if (!context.mounted) return;

      if (preview.events.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không tìm thấy lịch nhắc hợp lệ trong file'),
          ),
        );
        return;
      }

      final mediaNote = preview.mediaCount > 0
          ? ' (kèm ${preview.mediaCount} ảnh/video)'
          : '';
      final xacNhan = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text(
            'Nhập gói lịch nhắc',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tìm thấy ${preview.events.length} lịch nhắc$mediaNote. Bạn có muốn lưu vào máy không?',
                ),
                const SizedBox(height: 8),
                ...preview.events.take(5).map(
                      (sk) => Text(
                        '• ${sk.ten} (${sk.ngayAm}/${sk.thangAm} âm)',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                if (preview.events.length > 5)
                  Text(
                    '... và ${preview.events.length - 5} sự kiện khác',
                    style: const TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Nhập ngay'),
            ),
          ],
        ),
      );

      if (xacNhan != true || !context.mounted) return;

      final appDir = await getApplicationDocumentsDirectory();
      final mediaDir = Directory('${appDir.path}${Platform.pathSeparator}media');
      final extracted = await extractPackageBytes(bytes, mediaDir);
      if (!context.mounted) return;

      final provider = Provider.of<SuKienProvider>(context, listen: false);
      for (final sk in extracted.events) {
        await provider.capNhatSuKien(sk);
      }
      if (context.mounted) {
        final suffix = extracted.mediaCount > 0
            ? ' (kèm ${extracted.mediaCount} ảnh/video)'
            : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã nhập ${extracted.events.length} lịch nhắc$suffix!',
            ),
          ),
        );
      }
    } on FormatException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không đọc được file .vielich hoặc file bị lỗi'),
          ),
        );
      }
    }
  }

  static List<Map<String, dynamic>> _extractEventMaps(Object? decoded) {
    if (decoded is List) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .take(maxImportedEvents)
          .toList();
    }
    if (decoded is Map<String, dynamic>) {
      final rawEvents = decoded['events'];
      if (rawEvents is List) {
        return rawEvents
            .whereType<Map<String, dynamic>>()
            .take(maxImportedEvents)
            .toList();
      }
    }
    throw const FormatException('Định dạng dữ liệu lịch nhắc không hợp lệ');
  }

  static List<SuKien> _parseEventsWithUniqueIds(
    List<Map<String, dynamic>> rawList,
  ) {
    final seenIds = <String>{};
    return rawList.map((m) => _parseSingleWithUniqueId(m, seenIds)).toList();
  }

  static SuKien _parseSingleWithUniqueId(
    Map<String, dynamic> item,
    Set<String> seenIds,
  ) {
    final sk = SuKien.fromJson(item);
    final rawId = (item['id'] as String?)?.trim() ?? '';
    if (rawId.isEmpty || !seenIds.add(sk.id)) {
      sk.id = _uuid.v4();
      seenIds.add(sk.id);
    }
    return sk;
  }

  /// Chỉ lấy tên file an toàn (không chứa path) và kiểm tra đuôi media hợp lệ.
  static String? _sanitizeMediaFileName(String path) {
    final base = path.replaceAll('\\', '/').split('/').last.trim();
    if (base.isEmpty) return null;
    final dotIdx = base.lastIndexOf('.');
    if (dotIdx <= 0 || dotIdx == base.length - 1) return null;

    final ext = base.substring(dotIdx).toLowerCase();
    if (!_allowedMediaExts.contains(ext)) return null;

    var stem = base
        .substring(0, dotIdx)
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (stem.isEmpty) stem = 'file';
    if (stem.length > 60) stem = stem.substring(0, 60);
    return '$stem$ext';
  }

  static String _slugify(String input) {
    final cleaned = input
        .toLowerCase()
        .replaceAll(RegExp(r'[àáạảãâầấậẩẫăằắặẳẵ]'), 'a')
        .replaceAll(RegExp(r'[èéẹẻẽêềếệểễ]'), 'e')
        .replaceAll(RegExp(r'[ìíịỉĩ]'), 'i')
        .replaceAll(RegExp(r'[òóọỏõôồốộổỗơờớợởỡ]'), 'o')
        .replaceAll(RegExp(r'[ùúụủũưừứựửữ]'), 'u')
        .replaceAll(RegExp(r'[ỳýỵỷỹ]'), 'y')
        .replaceAll(RegExp(r'đ'), 'd')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.isEmpty) return 'su_kien';
    return cleaned.length > 36 ? cleaned.substring(0, 36) : cleaned;
  }
}
