import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../services/socket_service.dart';

class InventoryHistoryDialog extends StatefulWidget {
  const InventoryHistoryDialog({super.key, this.showExport = false, this.orgName});

  final bool showExport;
  final String? orgName;

  static Future<void> show(BuildContext context, {bool showExport = false, String? orgName}) {
    return showDialog(
      context: context,
      builder: (_) => InventoryHistoryDialog(showExport: showExport, orgName: orgName),
    );
  }

  @override
  State<InventoryHistoryDialog> createState() => _InventoryHistoryDialogState();
}

class _InventoryHistoryDialogState extends State<InventoryHistoryDialog> {
  static const _bloodTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
  static const _pageSize = 9;

  bool _loading = true;
  bool _exporting = false;
  List<Map<String, dynamic>> _history = [];
  DateTime _from = DateTime.now().subtract(const Duration(days: 30));
  DateTime _to = DateTime.now();
  String _bloodTypeFilter = 'All';
  int _page = 0;
  StreamSubscription<SocketEvent>? _socketSub;

  @override
  void initState() {
    super.initState();
    _load();
    // Listen for real-time inventory updates
    _socketSub = SocketService.instance.events.listen((event) {
      if (event.name == 'inventoryUpdated') {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final history = await ApiConfig.getInventoryHistory();
      if (mounted) setState(() => _history = history);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _allFiltered {
    final start = DateTime(_from.year, _from.month, _from.day);
    final end = DateTime(_to.year, _to.month, _to.day, 23, 59, 59);
    return _history.where((item) {
      final date = DateTime.tryParse(
        '${item['createdAt'] ?? item['CreatedAt'] ?? ''}',
      );
      if (date == null) return false;
      if (date.isBefore(start) || date.isAfter(end)) return false;
      if (_bloodTypeFilter != 'All') {
        final type = (item['bloodType'] ?? item['BloodType'] ?? '').toString();
        if (type != _bloodTypeFilter) return false;
      }
      return true;
    }).toList();
  }

  List<Map<String, dynamic>> get _filtered {
    final all = _allFiltered;
    final start = _page * _pageSize;
    final end = (start + _pageSize).clamp(0, all.length);
    if (start >= all.length) return [];
    return all.sublist(start, end);
  }

  int get _totalPages {
    final total = _allFiltered.length;
    if (total == 0) return 1;
    return (total / _pageSize).ceil();
  }

  Future<void> _pickDate(bool isFrom) async {
    final initial = isFrom ? _from : _to;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _from = picked;
      } else {
        _to = picked;
      }
      _page = 0;
    });
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    final date = DateTime.tryParse(raw);
    if (date == null) return raw;
    final local = date.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _exportExcel() async {
    final data = _filtered;
    if (data.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No data to export')),
        );
      }
      return;
    }

    setState(() => _exporting = true);
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Inventory History'];

      sheet.appendRow([
        TextCellValue('Blood Type'),
        TextCellValue('Units Changed'),
        TextCellValue('Action'),
        TextCellValue('Previous Total'),
        TextCellValue('New Total'),
        TextCellValue('Date'),
      ]);

      for (final item in data) {
        final type = item['bloodType'] ?? item['BloodType'] ?? '-';
        final units = item['unitsChanged'] ?? item['units'] ?? item['Units'] ?? 0;
        final action = item['actionType'] ?? item['action'] ?? item['Action'] ?? 'update';
        final prevTotal = item['previousTotal'] ?? item['PreviousTotal'] ?? '-';
        final newTotal = item['newTotal'] ?? item['NewTotal'] ?? '-';
        final date = item['createdAt'] ?? item['CreatedAt'] ?? '';
        sheet.appendRow([
          TextCellValue(type.toString()),
          IntCellValue(int.tryParse(units.toString()) ?? 0),
          TextCellValue(action.toString()),
          IntCellValue(int.tryParse(prevTotal.toString()) ?? 0),
          IntCellValue(int.tryParse(newTotal.toString()) ?? 0),
          TextCellValue(_formatDate(date.toString())),
        ]);
      }

      final fileBytes = excel.save();
      if (fileBytes == null) throw Exception('Failed to generate Excel');

      final output = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Inventory Report',
        fileName: 'inventory_history_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );

      if (output == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Export cancelled or failed to open save dialog')),
          );
        }
        return;
      }

      final file = File(output);
      await file.writeAsBytes(fileBytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved to $output')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportPdf() async {
    final data = _filtered;
    if (data.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No data to export')),
        );
      }
      return;
    }

    setState(() => _exporting = true);
    try {
      final pdf = pw.Document();

      final orgName = widget.orgName ?? 'Organization';

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) => [
            // ── Header: BloodBuddy (left) + org name (right) ──
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('BloodBuddy',
                    style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.red)),
                pw.Text(orgName,
                    style: pw.TextStyle(
                        fontSize: 16, fontWeight: pw.FontWeight.bold)),
              ],
            ),
            pw.SizedBox(height: 4),
            // ── Subtitle: Inventory Management System ──
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Text('Inventory Management System',
                    style: const pw.TextStyle(fontSize: 12)),
              ],
            ),
            pw.SizedBox(height: 12),
            // ── Red line ──
            pw.Container(
              height: 2,
              width: double.infinity,
              decoration: const pw.BoxDecoration(color: PdfColors.red),
            ),
            pw.SizedBox(height: 16),
            // ── Report title ──
            pw.Center(
              child: pw.Text('INVENTORY TRANSACTION REPORT',
                  style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.red)),
            ),
            pw.SizedBox(height: 8),
            // ── Date range ──
            pw.Center(
              child: pw.Text(
                'from ${_from.day}/${_from.month}/${_from.year} to ${_to.day}/${_to.month}/${_to.year}'
                '${_bloodTypeFilter != 'All' ? '  |  Blood Type: $_bloodTypeFilter' : ''}',
                style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
              ),
            ),
            pw.SizedBox(height: 20),
            // ── Table with red header ──
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 10,
                  color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.red),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerAlignment: pw.Alignment.centerLeft,
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerLeft,
              },
              headers: ['Blood Type', 'Units', 'Action', 'Prev Total', 'New Total', 'Date'],
              data: data.map((item) {
                return [
                  item['bloodType'] ?? item['BloodType'] ?? '-',
                  '${item['unitsChanged'] ?? item['units'] ?? item['Units'] ?? 0}',
                  item['actionType'] ?? item['action'] ?? item['Action'] ?? 'update',
                  '${item['previousTotal'] ?? item['PreviousTotal'] ?? '-'}',
                  '${item['newTotal'] ?? item['NewTotal'] ?? '-'}',
                  _formatDate('${item['createdAt'] ?? item['CreatedAt'] ?? ''}'),
                ];
              }).toList(),
            ),
            // ── Footer ──
            pw.SizedBox(height: 40),
            pw.Center(
              child: pw.Text(
                'Generated on ${DateTime.now().year}/${DateTime.now().month.toString().padLeft(2, '0')}/${DateTime.now().day.toString().padLeft(2, '0')} '
                '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}\n'
                'All rights are reserved by BloodBuddy',
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ),
      );

      final fileBytes = await pdf.save();

      final output = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Inventory Report',
        fileName: 'inventory_history_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );

      if (output == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Export cancelled or failed to open save dialog')),
          );
        }
        return;
      }

      final file = File(output);
      await file.writeAsBytes(fileBytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved to $output')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.history_rounded, size: 22, color: AppColors.primary),
          const SizedBox(width: 8),
          const Text('Inventory History'),
          const Spacer(),
          if (_loading)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
      content: SizedBox(
        width: 720,
        height: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Filters row ─────────────────────────────────────
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 130,
                  child: DropdownButtonFormField<String>(
                    initialValue: _bloodTypeFilter,
                    decoration: const InputDecoration(
                      labelText: 'Blood Type',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: ['All', ..._bloodTypes]
                        .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t,
                                style: const TextStyle(fontSize: 13))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() {
                        _bloodTypeFilter = v;
                        _page = 0;
                      });
                    },
                  ),
                ),
                Text(
                  '${_allFiltered.length} records',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickDate(true),
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text('From: ${_from.toString().split(' ').first}'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickDate(false),
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text('To: ${_to.toString().split(' ').first}'),
                ),
                if (widget.showExport && !_exporting)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _exportExcel,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF107C41),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.grid_on_rounded, size: 16, color: Colors.white),
                        label: const Text('Excel', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton.icon(
                        onPressed: _exportPdf,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE53935),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 16, color: Colors.white),
                        label: const Text('PDF', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                    ],
                  ),
                if (_exporting)
                  const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            // ── Table header ────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
              ),
              child: const Row(
                children: [
                  Expanded(flex: 2, child: Text('Blood Type', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                  Expanded(flex: 2, child: Text('Units', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                  Expanded(flex: 2, child: Text('Action', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                  Expanded(flex: 2, child: Text('Prev → New', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                  Expanded(flex: 3, child: Text('Date', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                ],
              ),
            ),
            // ── Table body ──────────────────────────────────────
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : _allFiltered.isEmpty
                      ? const Center(child: Text('No history in this range'))
                      : ListView.separated(
                          itemCount: _filtered.length,
                          separatorBuilder: (_, _) =>
                              const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = _filtered[index];
                            final type =
                                item['bloodType'] ?? item['BloodType'] ?? '-';
                            final units = item['unitsChanged'] ??
                                item['units'] ??
                                item['Units'] ??
                                0;
                            final action = item['actionType'] ??
                                item['action'] ??
                                item['Action'] ??
                                'update';
                            final prevTotal = item['previousTotal'] ??
                                item['PreviousTotal'] ??
                                '-';
                            final newTotal = item['newTotal'] ??
                                item['NewTotal'] ??
                                '-';
                            final dateRaw =
                                '${item['createdAt'] ?? item['CreatedAt'] ?? ''}';

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      type.toString(),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: _actionColor(action.toString()),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '$units',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: _ActionChip(action: action.toString()),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '$prevTotal → $newTotal',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      _formatDate(dateRaw),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary
                                            .withValues(alpha: 0.9),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
            // ── Pagination ─────────────────────────────────────
            if (_allFiltered.isNotEmpty && _totalPages > 1)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: _page > 0 ? () => setState(() => _page--) : null,
                      icon: const Icon(Icons.chevron_left_rounded, size: 20),
                      style: IconButton.styleFrom(
                        foregroundColor: _page > 0 ? AppColors.primary : AppColors.textSecondary,
                        backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.all(8),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Page ${_page + 1} of $_totalPages',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      onPressed: _page < _totalPages - 1 ? () => setState(() => _page++) : null,
                      icon: const Icon(Icons.chevron_right_rounded, size: 20),
                      style: IconButton.styleFrom(
                        foregroundColor: _page < _totalPages - 1 ? AppColors.primary : AppColors.textSecondary,
                        backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.all(8),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Color _actionColor(String action) {
    switch (action.toLowerCase()) {
      case 'add':
        return AppColors.success;
      case 'remove':
        return AppColors.error;
      case 'update':
        return const Color(0xFF2563EB);
      case 'booking':
        return const Color(0xFFF59E0B);
      case 'donation':
        return AppColors.primary;
      default:
        return AppColors.textPrimary;
    }
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.action});

  final String action;

  Color get _color {
    switch (action.toLowerCase()) {
      case 'add':
        return AppColors.success;
      case 'remove':
        return AppColors.error;
      case 'update':
        return const Color(0xFF2563EB);
      case 'booking':
        return const Color(0xFFF59E0B);
      case 'donation':
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: _color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          action,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _color,
          ),
        ),
      ),
    );
  }
}
