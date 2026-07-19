import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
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
            leading: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All', ..._bloodTypes].map((type) {
                  final selected = _filter == type;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(type),
                      selected: selected,
                      onSelected: (_) => setState(() => _filter = type),
                      selectedColor: AppColors.primary.withValues(alpha: 0.12),
                      checkmarkColor: AppColors.primary,
                      labelStyle: TextStyle(
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            actions: [
              OutlinedButton.icon(
                onPressed: () => InventoryHistoryDialog.show(context),
                style: portalOutlinedButtonStyle(),
                icon: const Icon(Icons.history_rounded, size: 18),
                label: const Text('History'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _load,
                style: portalOutlinedButtonStyle(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Refresh'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => _showAddDialog(),
                style: portalPrimaryButtonStyle(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Inventory'),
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
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 300,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          childAspectRatio: 1.35,
                        ),
                        itemCount: _filtered.length,
                        itemBuilder: (context, index) {
                          final item = _filtered[index];
                          final type = item['bloodType']?.toString() ?? '-';
                          final units =
                              item['units'] ?? item['quantity'] ?? 0;
                          final color = bloodTypeColor(type);

                          return PortalCard(
                            accentColor: color,
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        type,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: color,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Icon(
                                      Icons.water_drop,
                                      color: color.withValues(alpha: 0.5),
                                      size: 20,
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                Text(
                                  '$units',
                                  style: const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    height: 1,
                                  ),
                                ),
                                Text(
                                  'units available',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary
                                        .withValues(alpha: 0.9),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _IconAction(
                                      icon: Icons.edit_outlined,
                                      onPressed: () =>
                                          _showAddDialog(editing: item),
                                    ),
                                    const SizedBox(width: 4),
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
