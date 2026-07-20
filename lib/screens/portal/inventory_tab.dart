import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../services/socket_service.dart';
import '../../widgets/portal/inventory_history_dialog.dart';
import '../../widgets/portal/portal_ui.dart';

class InventoryTab extends StatefulWidget {
  const InventoryTab({super.key});

  @override
  State<InventoryTab> createState() => _InventoryTabState();
}

class _InventoryTabState extends State<InventoryTab> {
  static const _bloodTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  String _filter = 'All';
  StreamSubscription<SocketEvent>? _socketSub;

  @override
  void initState() {
    super.initState();
    _load();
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
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ApiConfig.getInventory();
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _items = [];
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _totalUnits => _items.fold<int>(0, (sum, item) {
        return sum +
            (int.tryParse('${item['units'] ?? item['quantity'] ?? 0}') ?? 0);
      });

  Future<void> _showAddDialog({Map<String, dynamic>? editing}) async {
    var bloodType = editing?['bloodType']?.toString() ?? 'A+';
    final unitsController = TextEditingController(
      text: editing != null
          ? '${editing['units'] ?? editing['quantity'] ?? 0}'
          : '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(editing == null ? 'Add Inventory' : 'Update Inventory'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: bloodType,
                items: _bloodTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: editing == null
                    ? (v) => bloodType = v ?? bloodType
                    : null,
                decoration: const InputDecoration(labelText: 'Blood Type'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: unitsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Units'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: portalPrimaryButtonStyle(),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved != true) return;

    final units = int.tryParse(unitsController.text.trim()) ?? 0;
    if (units <= 0) return;

    try {
      if (editing == null) {
        await ApiConfig.addInventory(bloodType, units);
      } else {
        await ApiConfig.updateInventory(bloodType, units);
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _delete(String bloodType) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete inventory?'),
        content: Text('Remove all units for $bloodType?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiConfig.deleteInventory(bloodType);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'All') return _items;
    return _items
        .where((i) => (i['bloodType'] ?? '').toString() == _filter)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _SummaryStrip(
                  totalUnits: _totalUnits,
                  bloodTypes: _items.length,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          PortalToolbar(
            leading: SizedBox(
              width: 160,
              child: DropdownButtonFormField<String>(
                initialValue: _filter,
                decoration: const InputDecoration(
                  labelText: 'Blood Type',
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: ['All', ..._bloodTypes]
                    .map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 14))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _filter = v);
                },
              ),
            ),
            actions: [
              OutlinedButton(
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  final userDataStr = prefs.getString('userData');
                  String? orgName;
                  if (userDataStr != null) {
                    final userData = jsonDecode(userDataStr) as Map<String, dynamic>;
                    orgName = userData['organizationName']?.toString();
                  }
                  if (context.mounted) {
                    InventoryHistoryDialog.show(context, showExport: true, orgName: orgName);
                  }
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.error),
                  foregroundColor: AppColors.error,
                  padding: const EdgeInsets.all(12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Icon(Icons.assessment_rounded, size: 18),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => _showAddDialog(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.all(12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Icon(Icons.add_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _error != null
                    ? PortalEmptyState(
                        icon: Icons.error_outline,
                        title: 'Could not load inventory',
                        subtitle: _error!,
                      )
                    : _filtered.isEmpty
                    ? const PortalEmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: 'No inventory records',
                        subtitle: 'Add blood units to get started',
                      )
                    : GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 200,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 0.9,
                        ),
                        itemCount: _filtered.length,
                        itemBuilder: (context, index) {
                          final item = _filtered[index];
                          final type = item['bloodType']?.toString() ?? '-';
                          final units = int.tryParse(
                                '${item['units'] ?? item['quantity'] ?? 0}',
                              ) ??
                              0;
                          final color = bloodTypeColor(type);

                          const maxCapacity = 100.0;
                          final progress =
                              (units / maxCapacity * 100).clamp(0, 100).toDouble();

                          return Container(
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: color.withValues(alpha: 0.30),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.06),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      AspectRatio(
                                        aspectRatio: 1,
                                        child: PieChart(
                                          PieChartData(
                                            sectionsSpace: 0,
                                            centerSpaceRadius: 30,
                                            startDegreeOffset: -90,
                                            sections: [
                                              PieChartSectionData(
                                                value: progress == 0
                                                    ? 0.001
                                                    : progress,
                                                color: color,
                                                radius: 8,
                                                showTitle: false,
                                              ),
                                              PieChartSectionData(
                                                value: (100 - progress) == 0
                                                    ? 0.001
                                                    : (100 - progress),
                                                color:
                                                    color.withValues(alpha: 0.10),
                                                radius: 7,
                                                showTitle: false,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Text(
                                        type,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          color: color,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '$units',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                  ),
                                ),
                                Text(
                                  'units',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary
                                        .withValues(alpha: 0.8),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _IconAction(
                                      icon: Icons.edit_outlined,
                                      onPressed: () =>
                                          _showAddDialog(editing: item),
                                    ),
                                    const SizedBox(width: 8),
                                    _IconAction(
                                      icon: Icons.delete_outline,
                                      color: AppColors.error,
                                      onPressed: () => _delete(type),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({
    required this.totalUnits,
    required this.bloodTypes,
  });

  final int totalUnits;
  final int bloodTypes;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 500) {
          return Column(
            children: [
              _SummaryTile(
                icon: Icons.water_drop_outlined,
                label: 'Total Units',
                value: '$totalUnits',
                color: AppColors.primary,
              ),
              const SizedBox(height: 12),
              _SummaryTile(
                icon: Icons.bloodtype_outlined,
                label: 'Blood Types',
                value: '$bloodTypes',
                color: const Color(0xFF2563EB),
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(
              child: _SummaryTile(
                icon: Icons.water_drop_outlined,
                label: 'Total Units',
                value: '$totalUnits',
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _SummaryTile(
                icon: Icons.bloodtype_outlined,
                label: 'Blood Types',
                value: '$bloodTypes',
                color: const Color(0xFF2563EB),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return PortalCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary.withValues(alpha: 0.9),
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 18, color: color ?? AppColors.textSecondary),
        ),
      ),
    );
  }
}
