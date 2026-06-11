import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';

class InventoryHistoryDialog extends StatefulWidget {
  const InventoryHistoryDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      builder: (_) => const InventoryHistoryDialog(),
    );
  }

  @override
  State<InventoryHistoryDialog> createState() => _InventoryHistoryDialogState();
}

class _InventoryHistoryDialogState extends State<InventoryHistoryDialog> {
  bool _loading = true;
  List<Map<String, dynamic>> _history = [];
  DateTime _from = DateTime.now().subtract(const Duration(days: 30));
  DateTime _to = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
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

  List<Map<String, dynamic>> get _filtered {
    final start = DateTime(_from.year, _from.month, _from.day);
    final end = DateTime(_to.year, _to.month, _to.day, 23, 59, 59);
    return _history.where((item) {
      final date = DateTime.tryParse(
        '${item['createdAt'] ?? item['CreatedAt'] ?? ''}',
      );
      if (date == null) return false;
      return !date.isBefore(start) && !date.isAfter(end);
    }).toList();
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
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;

    return AlertDialog(
      title: const Text('Inventory History'),
      content: SizedBox(
        width: 640,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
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
                Text(
                  '${filtered.length} records',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : filtered.isEmpty
                      ? const Center(child: Text('No history in this range'))
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            final type =
                                item['bloodType'] ?? item['BloodType'] ?? '-';
                            final units =
                                item['units'] ?? item['Units'] ?? 0;
                            final action =
                                item['action'] ?? item['Action'] ?? 'update';
                            final date = DateTime.tryParse(
                              '${item['createdAt'] ?? item['CreatedAt'] ?? ''}',
                            );
                            return ListTile(
                              dense: true,
                              title: Text('$type — $units units'),
                              subtitle: Text(
                                date != null
                                    ? '${action.toString()} · ${date.toLocal()}'
                                    : action.toString(),
                              ),
                            );
                          },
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
}
