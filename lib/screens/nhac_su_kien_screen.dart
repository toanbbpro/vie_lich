import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../models/su_kien.dart';
import '../providers/su_kien_provider.dart';
import '../services/calendar_export.dart';
import '../services/data_transfer_service.dart';
import '../services/deep_link_service.dart';
import '../services/notification_service.dart';
import '../services/ram_mung1_settings.dart';
import 'them_sua_su_kien_screen.dart';
import 'qr_scanner_screen.dart';
import 'qr_share_screen.dart';

class NhacSuKienScreen extends StatefulWidget {
  const NhacSuKienScreen({super.key});
  @override
  State<NhacSuKienScreen> createState() => _NhacSuKienScreenState();
}

class _NhacSuKienScreenState extends State<NhacSuKienScreen> {
  final Set<String> _selectedTags = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isSelecting = false;
  final Set<String> _selectedIds = {};
  RamMung1Config _ramConfig = const RamMung1Config();

  @override
  void initState() {
    super.initState();
    _taiCauHinhRamMung1();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _taiCauHinhRamMung1() async {
    final cfg = await RamMung1Settings.load();
    if (!mounted) return;
    setState(() => _ramConfig = cfg);
  }

  Future<void> _toggleNhanhRamMung1(bool val) async {
    var next = _ramConfig.copyWith(enabled: val);
    if (val && !next.before1Day && !next.onDay) {
      next = next.copyWith(before1Day: true, onDay: true);
    }
    setState(() => _ramConfig = next);
    await RamMung1Settings.save(next);
    await NotificationService.lenLichRamMung1(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          val
              ? 'Đã bật nhắc Mùng 1 & Rằm âm lịch hằng tháng'
              : 'Đã tắt nhắc Mùng 1 & Rằm âm lịch',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _moCaiDatRamMung1() async {
    RamMung1Config draft = _ramConfig;

    final saved = await showDialog<RamMung1Config>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> chonGio({required bool laTruoc1Ngay}) async {
              final initTime = laTruoc1Ngay
                  ? TimeOfDay(
                      hour: draft.beforeHour, minute: draft.beforeMinute)
                  : TimeOfDay(hour: draft.onDayHour, minute: draft.onDayMinute);
              final picked = await showTimePicker(
                context: ctx,
                initialTime: initTime,
                builder: (c, child) => MediaQuery(
                  data:
                      MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
                  child: child!,
                ),
              );
              if (picked != null) {
                setModalState(() {
                  draft = laTruoc1Ngay
                      ? draft.copyWith(
                          beforeHour: picked.hour, beforeMinute: picked.minute)
                      : draft.copyWith(
                          onDayHour: picked.hour, onDayMinute: picked.minute);
                });
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.brightness_3, color: Colors.amber),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Nhắc Mùng 1 & Rằm',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Tự động nhắc mỗi tháng âm lịch',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: const Text(
                          'Áp dụng cho cả tháng thiếu (29 ngày) và tháng nhuận',
                          style: TextStyle(fontSize: 12)),
                      value: draft.enabled,
                      onChanged: (v) {
                        setModalState(() {
                          draft = draft.copyWith(enabled: v);
                          if (v && !draft.before1Day && !draft.onDay) {
                            draft =
                                draft.copyWith(before1Day: true, onDay: true);
                          }
                        });
                      },
                    ),
                    const Divider(),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: draft.before1Day,
                      onChanged: draft.enabled
                          ? (v) => setModalState(
                              () => draft = draft.copyWith(before1Day: v ?? false))
                          : null,
                      title: const Text('Nhắc trước 1 ngày',
                          style: TextStyle(fontSize: 14)),
                      subtitle: const Text('Chiều ngày 14 & cuối tháng âm',
                          style: TextStyle(fontSize: 12)),
                      secondary: OutlinedButton(
                        onPressed: draft.enabled && draft.before1Day
                            ? () => chonGio(laTruoc1Ngay: true)
                            : null,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(64, 34),
                        ),
                        child: Text(RamMung1Config.fmtGio(
                            draft.beforeHour, draft.beforeMinute)),
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: draft.onDay,
                      onChanged: draft.enabled
                          ? (v) => setModalState(
                              () => draft = draft.copyWith(onDay: v ?? false))
                          : null,
                      title: const Text('Nhắc sáng đúng ngày',
                          style: TextStyle(fontSize: 14)),
                      subtitle: const Text('Sáng Mùng 1 & ngày Rằm (15 âm)',
                          style: TextStyle(fontSize: 12)),
                      secondary: OutlinedButton(
                        onPressed: draft.enabled && draft.onDay
                            ? () => chonGio(laTruoc1Ngay: false)
                            : null,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(64, 34),
                        ),
                        child: Text(RamMung1Config.fmtGio(
                            draft.onDayHour, draft.onDayMinute)),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () {
                    var finalCfg = draft;
                    if (finalCfg.enabled &&
                        !finalCfg.before1Day &&
                        !finalCfg.onDay) {
                      finalCfg = finalCfg.copyWith(enabled: false);
                    }
                    Navigator.pop(ctx, finalCfg);
                  },
                  child: const Text('Lưu cấu hình'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == null || !mounted) return;
    setState(() => _ramConfig = saved);
    await RamMung1Settings.save(saved);
    await NotificationService.lenLichRamMung1(saved);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã lưu cấu hình nhắc Mùng 1 & Rằm'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  List<String> _layDanhSachTagDong(List<SuKien> ds) {
    final Set<String> tags = {};
    for (var sk in ds) {
      if (sk.tag != null && sk.tag!.trim().isNotEmpty) {
        final list = sk.tag!.split(',').map((e) => e.trim());
        tags.addAll(list);
      }
    }
    final sortedTags = tags.toList()..sort();
    return ['Tất cả', ...sortedTags, 'Chưa gắn thẻ'];
  }

  void _batCheDoChon([String? initialId]) {
    setState(() {
      _isSelecting = true;
      _selectedIds.clear();
      if (initialId != null) {
        _selectedIds.add(initialId);
      }
    });
  }

  void _tatCheDoChon() {
    setState(() {
      _isSelecting = false;
      _selectedIds.clear();
    });
  }

  void _toggleChonItem(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _xoaCacSuKienDaChon() async {
    if (_selectedIds.isEmpty) {
      return;
    }
    final soLuong = _selectedIds.length;
    final xacNhan = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa lịch'),
        content: Text(
            'Bạn có chắc muốn xóa $soLuong lịch đã chọn?\nHành động này không thể hoàn tác.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Xóa')),
        ],
      ),
    );

    if (xacNhan != true || !mounted) {
      return;
    }
    final provider = Provider.of<SuKienProvider>(context, listen: false);
    final idsCanXoa = List<String>.from(_selectedIds);
    for (final id in idsCanXoa) {
      await provider.xoaSuKien(id);
    }
    if (!mounted) {
      return;
    }
    _tatCheDoChon();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Đã xóa $soLuong lịch')));
  }

  Future<void> _xuatVieLichDaChon(List<SuKien> dsGoc) async {
    final dsChon = dsGoc.where((e) => _selectedIds.contains(e.id)).toList();
    if (dsChon.isEmpty) return;
    final ok = await DataTransferService.exportAndShare(dsChon);
    if (ok && mounted) {
      _tatCheDoChon();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Đã xuất ${dsChon.length} sự kiện (kèm ảnh/video) ra file .vielich'),
        ),
      );
    }
  }

  Future<void> _xuatIcsDaChon(List<SuKien> dsGoc) async {
    final dsChon = dsGoc.where((e) => _selectedIds.contains(e.id)).toList();
    if (dsChon.isEmpty) return;
    final ok = await CalendarExport.hienDialogXuatLich(context, dsChon);
    if (ok && mounted) {
      _tatCheDoChon();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xuất ${dsChon.length} sự kiện ra file .ics')),
      );
    }
  }

  Future<void> _chiaSeQuaQR(List<SuKien> dsGoc) async {
    final dsChon = dsGoc.where((e) => _selectedIds.contains(e.id)).toList();
    if (dsChon.isEmpty) {
      return;
    }
    if (dsChon.length > 25) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Chỉ nên chia sẻ tối đa 25 lịch mỗi lần qua mã QR.')));
      return;
    }

    try {
      final List<Map<String, dynamic>> jsonList = dsChon.map((e) {
        final map = e.toJson();
        map['duongDanAnh'] = null;
        return map;
      }).toList();

      final String jsonString = jsonEncode(jsonList);
      final bytes = utf8.encode(jsonString);
      final compressed = gzip.encode(bytes);
      final base64Str = base64Encode(compressed);
      final qrData = 'VL_QR:$base64Str';
      final base64UrlStr = base64UrlEncode(compressed);
      final shareLink = 'vielich://share?data=$base64UrlStr';

      if (!mounted) {
        return;
      }
      _tatCheDoChon();

      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => QrShareScreen(
                qrData: qrData, shareLink: shareLink, dsSuKien: dsChon)),
      );
    } catch (e) {
      debugPrint('Lỗi tạo QR: $e');
    }
  }

  Future<void> _quetMaQR() async {
    final result = await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const QrScannerScreen()));
    if (result != null &&
        result is String &&
        result.startsWith('VL_QR:') &&
        mounted) {
      try {
        final dsMoi = DeepLinkService.parseSharedEvents(
          result.substring(6),
          allowUncompressed: false,
        );

        if (dsMoi.isEmpty || !mounted) {
          return;
        }

        final xacNhan = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            title: const Text('Phát hiện lịch mới 🪄',
                style: TextStyle(fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'Hệ thống tìm thấy ${dsMoi.length} lịch từ mã QR. Bạn có muốn lưu vào máy không?'),
                  const SizedBox(height: 8),
                  ...dsMoi.take(5).map(
                        (sk) => Text(
                          '• ${sk.ten} (${sk.ngayAm}/${sk.thangAm} âm)',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  if (dsMoi.length > 5)
                    Text('... và ${dsMoi.length - 5} sự kiện khác',
                        style: const TextStyle(
                            fontSize: 12, fontStyle: FontStyle.italic)),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Hủy bỏ')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Lưu ngay')),
            ],
          ),
        );

        if (xacNhan == true && mounted) {
          final provider = Provider.of<SuKienProvider>(context, listen: false);
          for (var sk in dsMoi) {
            await provider.themSuKien(sk);
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('🎉 Đã lưu thành công ${dsMoi.length} lịch!')));
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Mã QR không hợp lệ hoặc bị lỗi!')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.of(context).size.shortestSide >= 600;

    return Consumer<SuKienProvider>(
      builder: (context, provider, _) {
        final dsGoc = provider.danhSachSuKien;
        final dsTag = _layDanhSachTagDong(dsGoc);

        var ds = dsGoc;
        if (_selectedTags.isNotEmpty) {
          ds = ds.where((sk) {
            final raw = sk.tag?.trim() ?? '';
            final itemTags = raw.isEmpty
                ? <String>{}
                : raw.split(',').map((e) => e.trim()).toSet();
            if (_selectedTags.contains('Chưa gắn thẻ') && itemTags.isEmpty) {
              return true;
            }
            final regularTags = _selectedTags.where((t) => t != 'Chưa gắn thẻ');
            if (regularTags.isEmpty) {
              return false;
            }
            return regularTags.every((t) => itemTags.contains(t));
          }).toList();
        }

        final q = _searchQuery.trim().toLowerCase();
        if (q.isNotEmpty) {
          ds = ds.where((sk) {
            final matchTen = sk.ten.toLowerCase().contains(q);
            final matchGhiChu = (sk.ghiChu ?? '').toLowerCase().contains(q);
            final matchTag = (sk.tag ?? '').toLowerCase().contains(q);
            final matchNgay = '${sk.ngayAm}/${sk.thangAm}'.contains(q);
            return matchTen || matchGhiChu || matchTag || matchNgay;
          }).toList();
        }

        final dsSapXep = List<SuKien>.from(ds);
        dsSapXep.sort((a, b) {
          final na = CalendarExport.tinhNgaySuKien(a);
          final nb = CalendarExport.tinhNgaySuKien(b);
          if (na == null && nb == null) {
            return 0;
          }
          if (na == null) {
            return 1;
          }
          if (nb == null) {
            return -1;
          }
          return na.compareTo(nb);
        });

        return Scaffold(
          appBar: _isSelecting
              ? AppBar(
                  leading: IconButton(
                      iconSize: isTablet ? 32 : 24,
                      icon: const Icon(Icons.close),
                      onPressed: _tatCheDoChon),
                  title: Text('Đã chọn ${_selectedIds.length}'),
                  actions: [
                    IconButton(
                      iconSize: isTablet ? 32 : 24,
                      icon: const Icon(Icons.select_all),
                      tooltip: 'Chọn tất cả',
                      onPressed: () {
                        setState(() {
                          if (_selectedIds.length == dsSapXep.length) {
                            _selectedIds.clear();
                          } else {
                            _selectedIds.addAll(dsSapXep.map((e) => e.id));
                          }
                        });
                      },
                    ),
                    if (_selectedIds.isNotEmpty)
                      IconButton(
                          iconSize: isTablet ? 32 : 24,
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Xóa lịch đã chọn',
                          color: Colors.red,
                          onPressed: _xoaCacSuKienDaChon),
                    IconButton(
                        iconSize: isTablet ? 32 : 24,
                        icon: const Icon(Icons.perm_media_outlined),
                        tooltip: 'Chia sẻ file kèm ảnh/video (.vielich)',
                        onPressed: _selectedIds.isEmpty
                            ? null
                            : () => _xuatVieLichDaChon(dsGoc)),
                    IconButton(
                        iconSize: isTablet ? 32 : 24,
                        icon: const Icon(Icons.calendar_month_outlined),
                        tooltip: 'Xuất file lịch (.ics)',
                        onPressed: _selectedIds.isEmpty
                            ? null
                            : () => _xuatIcsDaChon(dsGoc)),
                    IconButton(
                        iconSize: isTablet ? 32 : 24,
                        icon: const Icon(Icons.share),
                        tooltip: 'Chia sẻ mã QR',
                        onPressed: _selectedIds.isEmpty
                            ? null
                            : () => _chiaSeQuaQR(dsGoc)),
                  ],
                )
              : AppBar(
                  title: const Text('Lịch cần nhắc'),
                  centerTitle: true,
                  actions: [
                    IconButton(
                        iconSize: isTablet ? 32 : 24,
                        icon: const Icon(Icons.drive_folder_upload_outlined),
                        tooltip: 'Nhập lịch nhắc (.vielich)',
                        onPressed: () =>
                            DataTransferService.hienDialogNhapVieLich(context)),
                    IconButton(
                        iconSize: isTablet ? 32 : 24,
                        icon: const Icon(Icons.qr_code_scanner),
                        tooltip: 'Quét mã QR nhận lịch',
                        onPressed: _quetMaQR),
                    if (dsGoc.isNotEmpty)
                      IconButton(
                          iconSize: isTablet ? 32 : 24,
                          icon: const Icon(Icons.checklist_rtl),
                          tooltip: 'Chọn nhiều',
                          onPressed: () => _batCheDoChon()),
                  ],
                ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CardRamMung1(
                    config: _ramConfig,
                    onToggle: _toggleNhanhRamMung1,
                    onTap: _moCaiDatRamMung1,
                  ),
                  if (dsGoc.isEmpty)
                    Expanded(child: _EmptyState())
                  else ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'Tìm tên sự kiện, ghi chú, thẻ...',
                          isDense: true,
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      child: Row(
                        children: dsTag.map((tag) {
                          final bool isSelected = tag == 'Tất cả'
                              ? _selectedTags.isEmpty
                              : _selectedTags.contains(tag);
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(tag,
                                  style:
                                      TextStyle(fontSize: isTablet ? 16 : 13)),
                              selected: isSelected,
                              showCheckmark: tag != 'Tất cả',
                              onSelected: (val) {
                                setState(() {
                                  if (tag == 'Tất cả') {
                                    _selectedTags.clear();
                                  } else {
                                    if (val) {
                                      _selectedTags.add(tag);
                                    } else {
                                      _selectedTags.remove(tag);
                                    }
                                  }
                                });
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    if (dsSapXep.isEmpty)
                      const Expanded(
                          child: Center(
                              child:
                                  Text('Không tìm thấy lịch phù hợp bộ lọc.')))
                    else
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.only(bottom: 88, top: 4),
                          itemCount: dsSapXep.length,
                          itemBuilder: (context, index) {
                            final item = dsSapXep[index];
                            final isChecked = _selectedIds.contains(item.id);
                            return _ItemSuKien(
                              suKien: item,
                              isSelecting: _isSelecting,
                              isSelected: isChecked,
                              isTablet: isTablet,
                              onToggleSelect: () => _toggleChonItem(item.id),
                              onLongPress: () {
                                if (!_isSelecting) {
                                  _batCheDoChon(item.id);
                                }
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          floatingActionButton: _isSelecting
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ThemSuaSuKienScreen())),
                  icon: Icon(Icons.add, size: isTablet ? 28 : 24),
                  label: Text('Thêm lịch',
                      style: TextStyle(
                          fontSize: isTablet ? 18 : 14,
                          fontWeight: FontWeight.bold)),
                  extendedPadding: isTablet
                      ? const EdgeInsets.symmetric(horizontal: 24, vertical: 16)
                      : null,
                ),
        );
      },
    );
  }
}

class _CardRamMung1 extends StatelessWidget {
  final RamMung1Config config;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;

  const _CardRamMung1({
    required this.config,
    required this.onToggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: config.enabled
                    ? Colors.amber.shade100
                    : theme.colorScheme.surfaceContainerHighest,
                child: Icon(
                  Icons.brightness_3,
                  color: config.enabled
                      ? Colors.amber.shade800
                      : Colors.grey.shade600,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Nhắc Mùng 1 & Rằm hằng tháng',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      config.moTaNgan,
                      style: TextStyle(
                        fontSize: 12,
                        color: config.enabled
                            ? theme.colorScheme.primary
                            : Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Switch(
                value: config.enabled,
                onChanged: onToggle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notifications_none,
                size: 80,
                color: theme.colorScheme.primary.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text('Chưa có lịch riêng nào',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary)),
            const SizedBox(height: 8),
            Text(
                'Nhấn nút "Thêm lịch" bên dưới để tạo lịch nhắc ngày giỗ, sinh nhật, lễ theo âm lịch.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }
}

class _ItemSuKien extends StatelessWidget {
  final SuKien suKien;
  final bool isSelecting;
  final bool isSelected;
  final bool isTablet;
  final VoidCallback onToggleSelect;
  final VoidCallback onLongPress;

  const _ItemSuKien(
      {required this.suKien,
      required this.isSelecting,
      required this.isSelected,
      required this.isTablet,
      required this.onToggleSelect,
      required this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ngaySuKien = CalendarExport.tinhNgaySuKien(suKien);
    final ngayBao = CalendarExport.tinhNgayBao(suKien);

    String ngayText = '${suKien.ngayAm}/${suKien.thangAm} âm lịch';
    if (ngaySuKien != null) {
      ngayText += '  •  ${DateFormat('dd/MM/yyyy', 'vi').format(ngaySuKien)}';
    }

    final gioText =
        'Nhắc lúc ${suKien.gioNhac.toString().padLeft(2, '0')}:${suKien.phutNhac.toString().padLeft(2, '0')}';
    String baoText = suKien.baoTruoc == 0
        ? 'Không báo'
        : 'Báo trước ${suKien.baoTruoc} ngày';
    if (ngayBao != null) {
      baoText += ' (${DateFormat('dd/MM', 'vi').format(ngayBao)})';
    }

    List<String> eventTags = [];
    if (suKien.tag != null && suKien.tag!.trim().isNotEmpty) {
      eventTags = suKien.tag!.split(',').map((e) => e.trim()).toList();
    }

    final double avatarSize = isTablet ? 110.0 : 84.0;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          if (isSelecting) {
            onToggleSelect();
          } else {
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ThemSuaSuKienScreen(suKien: suKien)));
          }
        },
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (isSelecting)
                SizedBox(
                    width: avatarSize,
                    height: avatarSize,
                    child: Center(
                        child: Checkbox(
                            value: isSelected,
                            onChanged: (_) => onToggleSelect())))
              else
                _AvatarSuKien(duongDanAnh: suKien.anhDaiDien, size: avatarSize),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                            child: Text(suKien.ten,
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: isTablet ? 20 : 16),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis)),
                        if (suKien.daXuatLich)
                          Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Icon(Icons.event_available,
                                  size: isTablet ? 20 : 16,
                                  color: Colors.green.shade600)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(ngayText,
                        style: TextStyle(
                            fontSize: isTablet ? 16 : 13, color: Colors.red)),
                    const SizedBox(height: 2),
                    Text('$gioText  •  $baoText',
                        style: TextStyle(
                            fontSize: isTablet ? 15 : 12,
                            color: theme.colorScheme.primary)),
                    if (eventTags.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: eventTags
                              .map((t) => Text('#$t',
                                  style: TextStyle(
                                      fontSize: isTablet ? 15 : 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.orange.shade700)))
                              .toList(),
                        ),
                      ),
                  ],
                ),
              ),
              if (!isSelecting)
                const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: Icon(Icons.chevron_right, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarSuKien extends StatelessWidget {
  final String? duongDanAnh;
  final double size;
  const _AvatarSuKien({required this.duongDanAnh, this.size = 84.0});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget child;

    if (duongDanAnh != null && File(duongDanAnh!).existsSync()) {
      child = Image.file(File(duongDanAnh!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(theme));
    } else {
      child = _placeholder(theme);
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              width: 1)),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _placeholder(ThemeData theme) {
    return Container(
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
      child:
          Icon(Icons.event, size: size * 0.4, color: theme.colorScheme.primary),
    );
  }
}
