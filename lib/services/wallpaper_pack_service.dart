import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import 'wallpaper_service.dart';
import 'wallpaper_settings.dart';

class WallpaperPackService {
  static const String zodiacPackUrl =
      'https://raw.githubusercontent.com/toanbbpro/vie_lich/assets-wallpapers/con_giap_v1.zip';
  static const String expectedZodiacPackSha256 =
      '97b74b936dca816dcd735202270bec10960beaaee4ec2ccb0ab5bbc88d892df9';
  static const String zodiacPackSizeLabel = '~4,5 MB';

  static const int maxPackBytes = 15 * 1024 * 1024;
  static const int maxSingleImageBytes = 2 * 1024 * 1024;

  static const Set<String> _trustedHosts = {
    'raw.githubusercontent.com',
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  static const List<int> _pngMagic = [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  ];

  static final Set<String> _allowedSlugs =
      WallpaperThemeSpec.zodiacs.map((e) => e.zodiacSlug!).toSet();

  static bool isTrustedUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.scheme == 'https' &&
        _trustedHosts.contains(uri.host.toLowerCase());
  }

  static String sha256Hex(Uint8List bytes) {
    final digest = Sha256.of(bytes);
    final sb = StringBuffer();
    for (final b in digest) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static Future<Directory> zodiacDir({Directory? rootDir}) async {
    final base = rootDir ?? await getApplicationSupportDirectory();
    return Directory('${base.path}/wallpapers/con_giap');
  }

  static Future<Map<String, File>> loadInstalledZodiacFiles({
    Directory? rootDir,
  }) async {
    final dir = await zodiacDir(rootDir: rootDir);
    if (!await dir.exists()) return const {};
    final map = <String, File>{};
    for (final slug in _allowedSlugs) {
      final f = File('${dir.path}/$slug.png');
      if (await f.exists() && await f.length() > _pngMagic.length) {
        map[slug] = f;
      }
    }
    return map;
  }

  static Future<bool> isZodiacPackInstalled({Directory? rootDir}) async {
    final files = await loadInstalledZodiacFiles(rootDir: rootDir);
    return files.length == _allowedSlugs.length;
  }

  static bool _hasPngHeader(Uint8List bytes) {
    if (bytes.length < _pngMagic.length) return false;
    for (int i = 0; i < _pngMagic.length; i++) {
      if (bytes[i] != _pngMagic[i]) return false;
    }
    return true;
  }

  static Future<int> extractVerifiedPackBytes(
    Uint8List zipBytes, {
    required Directory targetDir,
    String? expectedSha256,
  }) async {
    if (zipBytes.isEmpty || zipBytes.length > maxPackBytes) {
      throw const FormatException('Dung lượng gói hình nền không hợp lệ.');
    }
    if (expectedSha256 != null && expectedSha256.isNotEmpty) {
      final actual = sha256Hex(zipBytes);
      if (actual != expectedSha256.toLowerCase()) {
        throw const FormatException('Mã kiểm tra SHA-256 không khớp.');
      }
    }

    final archive = ZipDecoder().decodeBytes(zipBytes);
    final found = <String, Uint8List>{};

    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      final name = entry.name;
      if (name.contains('/') || name.contains('\\') || name.contains('..')) {
        throw FormatException('Tên file không an toàn trong gói: $name');
      }
      if (!name.endsWith('.png')) {
        throw FormatException('Định dạng file không được phép: $name');
      }
      final slug = name.substring(0, name.length - 4);
      if (!_allowedSlugs.contains(slug)) {
        throw FormatException('Tệp ngoài danh sách cho phép: $name');
      }
      final data = entry.content;
      if (data.length <= _pngMagic.length ||
          data.length > maxSingleImageBytes) {
        throw FormatException('Kích thước ảnh không hợp lệ: $name');
      }
      if (!_hasPngHeader(data)) {
        throw FormatException('Nội dung không phải ảnh PNG hợp lệ: $name');
      }
      found[slug] = data;
    }

    if (found.length != _allowedSlugs.length) {
      throw const FormatException('Gói hình nền không đủ 12 con giáp.');
    }

    final staging = Directory('${targetDir.path}.staging');
    if (await staging.exists()) {
      await staging.delete(recursive: true);
    }
    await staging.create(recursive: true);

    try {
      for (final kv in found.entries) {
        final outFile = File('${staging.path}/${kv.key}.png');
        await outFile.writeAsBytes(kv.value, flush: true);
      }

      if (!await targetDir.parent.exists()) {
        await targetDir.parent.create(recursive: true);
      }
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
      try {
        await staging.rename(targetDir.path);
      } catch (_) {
        await targetDir.create(recursive: true);
        for (final slug in found.keys) {
          final src = File('${staging.path}/$slug.png');
          await src.copy('${targetDir.path}/$slug.png');
        }
        await staging.delete(recursive: true);
      }
      return found.length;
    } catch (_) {
      if (await staging.exists()) {
        await staging.delete(recursive: true);
      }
      rethrow;
    }
  }

  static Future<void> downloadZodiacPack({
    void Function(double progress)? onProgress,
    Directory? rootDir,
  }) async {
    if (!isTrustedUrl(zodiacPackUrl)) {
      throw const FormatException('Nguồn tải không hợp lệ.');
    }

    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 90),
      ),
    );
    final cancelToken = CancelToken();

    final response = await dio.get<List<int>>(
      zodiacPackUrl,
      cancelToken: cancelToken,
      options: Options(responseType: ResponseType.bytes),
      onReceiveProgress: (received, total) {
        if (received > maxPackBytes) {
          cancelToken.cancel('Gói tải vượt quá giới hạn dung lượng.');
          return;
        }
        if (total > 0 && onProgress != null) {
          onProgress((received / total).clamp(0.0, 1.0));
        }
      },
    );

    final raw = response.data;
    if (raw == null || raw.isEmpty) {
      throw const FormatException('Không nhận được dữ liệu gói hình nền.');
    }
    final bytes = raw is Uint8List ? raw : Uint8List.fromList(raw);
    final dir = await zodiacDir(rootDir: rootDir);
    await extractVerifiedPackBytes(
      bytes,
      targetDir: dir,
      expectedSha256: expectedZodiacPackSha256,
    );

    if (rootDir == null) {
      await WallpaperService.syncWallpaperData();
    }
  }

  static Future<void> deleteZodiacPack({Directory? rootDir}) async {
    final dir = await zodiacDir(rootDir: rootDir);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    if (rootDir == null) {
      await WallpaperService.syncWallpaperData();
    }
  }
}
