import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vie_lich/models/su_kien.dart';
import 'package:vie_lich/services/data_transfer_service.dart';
import 'package:vie_lich/services/deep_link_service.dart';

void main() {
  group('DataTransferService .vielich package with media', () {
    test('round-trips events with images/videos and deduplicates shared media',
        () async {
      final tempRoot =
          await Directory.systemTemp.createTemp('vielich_transfer_test_');
      addTearDown(() => tempRoot.delete(recursive: true));

      final srcDir = Directory('${tempRoot.path}/src')..createSync();
      final imgFile = File('${srcDir.path}/anh_gio.jpg')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);
      final vidFile = File('${srcDir.path}/clip_le.mp4')
        ..writeAsBytesSync([0x00, 0x00, 0x00, 0x18, 5, 6, 7, 8, 9]);

      final events = [
        SuKien(
          id: 'evt-1',
          ten: 'Giỗ Ông Nội',
          ngayAm: 15,
          thangAm: 7,
          ghiChu: 'Chuẩn bị mâm cúng',
          baoTruoc: 3,
          gioNhac: 8,
          phutNhac: 30,
          tag: 'Giỗ, Bên nội',
          dsMedia: [imgFile.path, vidFile.path, '${srcDir.path}/missing.jpg'],
        ),
        SuKien(
          id: 'evt-2',
          ten: 'Họp họ',
          ngayAm: 16,
          thangAm: 7,
          dsMedia: [imgFile.path],
        ),
      ];

      final pkgBytes = await DataTransferService.buildPackageBytes(events);

      final destDir = Directory('${tempRoot.path}/dest_media');
      final preview = await DataTransferService.previewPackageBytes(pkgBytes);
      expect(preview.events, hasLength(2));
      expect(preview.mediaCount, 2);
      expect(destDir.existsSync(), isFalse);

      final extracted =
          await DataTransferService.extractPackageBytes(pkgBytes, destDir);
      expect(extracted.events, hasLength(2));
      expect(extracted.mediaCount, 2);

      final first = extracted.events[0];
      final second = extracted.events[1];
      expect(first.ten, 'Giỗ Ông Nội');
      expect(first.ghiChu, 'Chuẩn bị mâm cúng');
      expect(first.tag, 'Giỗ, Bên nội');
      expect(first.danhSachMedia, hasLength(2));
      expect(
        File(first.danhSachMedia[0]).readAsBytesSync(),
        [0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4],
      );
      expect(
        File(first.danhSachMedia[1]).readAsBytesSync(),
        [0x00, 0x00, 0x00, 0x18, 5, 6, 7, 8, 9],
      );

      // Sự kiện thứ 2 dùng chung file ảnh đã giải nén
      expect(second.danhSachMedia, [first.danhSachMedia[0]]);
    });

    test('imports legacy JSON .vielich list and backup object formats',
        () async {
      final tempRoot =
          await Directory.systemTemp.createTemp('vielich_legacy_test_');
      addTearDown(() => tempRoot.delete(recursive: true));
      final destDir = Directory('${tempRoot.path}/media');

      final legacyListBytes = Uint8List.fromList(
        utf8.encode(
          jsonEncode([
            {'id': 'dup-id', 'ten': 'Lịch cũ 1', 'ngayAm': 1, 'thangAm': 1},
            {'id': 'dup-id', 'ten': 'Lịch cũ 2', 'ngayAm': 15, 'thangAm': 8},
          ]),
        ),
      );
      final parsedList = await DataTransferService.extractPackageBytes(
        legacyListBytes,
        destDir,
      );
      expect(parsedList.events, hasLength(2));
      expect(parsedList.mediaCount, 0);
      expect(parsedList.events[0].id, isNot(parsedList.events[1].id));

      final legacyBackupBytes = Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'version': 2,
            'events': [
              {'id': 'b1', 'ten': 'Từ backup', 'ngayAm': 10, 'thangAm': 3},
            ],
          }),
        ),
      );
      final parsedBackup = await DataTransferService.extractPackageBytes(
        legacyBackupBytes,
        destDir,
      );
      expect(parsedBackup.events, hasLength(1));
      expect(parsedBackup.events.first.ten, 'Từ backup');
    });

    test('ignores path traversal and non-media extensions inside zip',
        () async {
      final tempRoot =
          await Directory.systemTemp.createTemp('vielich_sec_test_');
      addTearDown(() => tempRoot.delete(recursive: true));
      final destDir = Directory('${tempRoot.path}/media');

      final archive = Archive()
        ..addFile(ArchiveFile.string(
          'events.json',
          jsonEncode({
            'version': 2,
            'events': [
              {
                'id': 'sec-1',
                'ten': 'Kiểm tra bảo mật',
                'ngayAm': 5,
                'thangAm': 5,
                'mediaFiles': [
                  'media/../evil.jpg',
                  '../outside.png',
                  'media/payload.exe',
                  'media/valid.png',
                ],
              },
            ],
          }),
        ))
        ..addFile(ArchiveFile.bytes('media/../evil.jpg', [1, 2]))
        ..addFile(ArchiveFile.bytes('../outside.png', [3, 4]))
        ..addFile(ArchiveFile.bytes('media/payload.exe', [5, 6]))
        ..addFile(ArchiveFile.bytes('media/valid.png', [7, 8, 9]));

      final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
      final res =
          await DataTransferService.extractPackageBytes(zipBytes, destDir);

      expect(res.events, hasLength(1));
      expect(res.mediaCount, 1);
      expect(res.events.first.danhSachMedia, hasLength(1));
      expect(
        res.events.first.danhSachMedia.first.startsWith(destDir.path),
        isTrue,
      );
      expect(
        File('${tempRoot.path}/evil.jpg').existsSync(),
        isFalse,
      );
      expect(
        File('${tempRoot.path}/outside.png').existsSync(),
        isFalse,
      );
    });
  });

  group('DeepLinkService.resolveVieLichFilePath', () {
    test('resolves file://, Windows drive, and plain .vielich paths only', () {
      expect(
        DeepLinkService.resolveVieLichFilePath(
          Uri.parse('file:///tmp/nhac_lich.vielich'),
        ),
        endsWith('nhac_lich.vielich'),
      );
      expect(
        DeepLinkService.resolveVieLichFilePath(
          Uri.parse('C:/Users/Test/nhac_lich.vielich'),
        ),
        equalsIgnoringCase('C:/Users/Test/nhac_lich.vielich'),
      );
      expect(
        DeepLinkService.resolveVieLichFilePath(
          Uri.parse('file:///tmp/other.json'),
        ),
        isNull,
      );
      expect(
        DeepLinkService.resolveVieLichFilePath(
          Uri.parse('vielich://share?data=abc'),
        ),
        isNull,
      );
    });

    test('resolves Windows file:/// URIs including percent-encoded UTF-8 paths',
        () {
      expect(
        DeepLinkService.resolveVieLichFilePath(
          Uri.parse('file:///C:/Users/Test/vielich_3_su_kien.vielich'),
        ),
        endsWith('vielich_3_su_kien.vielich'),
      );
      final decoded = DeepLinkService.resolveVieLichFilePath(
        Uri.parse(
          'file:///C:/Users/Test/T%E1%BA%A3i%20xu%E1%BB%91ng/l%E1%BB%8Bch%20%231%20100%25.vielich',
        ),
      );
      expect(decoded, isNotNull);
      expect(decoded, contains('Tải xuống'));
      expect(decoded, contains('lịch #1 100%'));
      expect(decoded, endsWith('.vielich'));
    });
  });
}
