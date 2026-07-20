import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../location_picker_dialog.dart';

class CreateCampaignDialog extends StatefulWidget {
  const CreateCampaignDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (_) => const CreateCampaignDialog(),
    );
  }

  @override
  State<CreateCampaignDialog> createState() => _CreateCampaignDialogState();
}

class _CreateCampaignDialogState extends State<CreateCampaignDialog> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _attendeesController = TextEditingController();
  final _unitsController = TextEditingController();

  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 7));
  TimeOfDay _startTime = TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = TimeOfDay(hour: 17, minute: 0);
  double? _latitude;
  double? _longitude;
  String? _posterPath;
  bool _saving = false;
  bool _isCollaborative = false;

  List<Map<String, dynamic>> _organizations = [];
  final Set<String> _selectedOrgIds = {};
  bool _loadingOrgs = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _attendeesController.dispose();
    _unitsController.dispose();
    super.dispose();
  }

  DateTime get _resolvedStart =>
      DateTime(_startDate.year, _startDate.month, _startDate.day, _startTime.hour, _startTime.minute);

  DateTime get _resolvedEnd =>
      DateTime(_endDate.year, _endDate.month, _endDate.day, _endTime.hour, _endTime.minute);

  Future<void> _loadOrganizations() async {
    setState(() => _loadingOrgs = true);
    try {
      final orgs = await ApiConfig.getOrganizations();
      if (mounted) setState(() => _organizations = orgs);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load organizations')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOrgs = false);
    }
  }

  Future<void> _pickLocation() async {
    final result = await LocationPickerDialog.show(
      context,
      initialLatitude: _latitude,
      initialLongitude: _longitude,
      initialLabel: _locationController.text.isEmpty
          ? null
          : _locationController.text,
    );
    if (result == null) return;
    setState(() {
      _latitude = result.latitude;
      _longitude = result.longitude;
      _locationController.text = result.label;
    });
  }

  Future<void> _pickPoster() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
    );
    if (result?.files.single.path == null) return;
    setState(() => _posterPath = result!.files.single.path);
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 1));
        }
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart ? _startTime : _endTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
    });
  }

  List<int> _selectedOrgIdsInt() {
    return _selectedOrgIds.map((id) => int.tryParse(id)).where((n) => n != null).cast<int>().toList();
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final location = _locationController.text.trim();
    if (title.isEmpty || description.isEmpty || location.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title, description and location are required')),
      );
      return;
    }

    if (_isCollaborative && _selectedOrgIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one collaborator blood bank')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ApiConfig.createCampaign(
        title: title,
        description: description,
        location: location,
        startDate: _resolvedStart,
        endDate: _resolvedEnd,
        targetAttendees: int.tryParse(_attendeesController.text.trim()),
        targetUnits: int.tryParse(_unitsController.text.trim()),
        latitude: _latitude,
        longitude: _longitude,
        posterPath: _posterPath,
        isCollaborative: _isCollaborative,
        collaboratorOrganizationIds: _selectedOrgIdsInt(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.campaign_rounded, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 12),
          const Text(
            'Create Campaign',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader('Basic Details'),
              const SizedBox(height: 10),
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Campaign Title',
                  hintText: 'e.g. Blood Donation Camp at City Hall',
                  prefixIcon: Icon(Icons.title_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Describe the campaign goals and details',
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 48),
                    child: Icon(Icons.description_outlined, size: 20),
                  ),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _locationController,
                readOnly: true,
                onTap: _pickLocation,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'Tap to pick a location on map',
                  prefixIcon: Icon(Icons.location_on_outlined, size: 20),
                  suffixIcon: Icon(Icons.map_outlined),
                ),
              ),
              const SizedBox(height: 22),
              _sectionHeader('Date & Time'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _dateTimePicker(
                      label: 'Start',
                      date: _startDate,
                      time: _startTime,
                      onDate: () => _pickDate(isStart: true),
                      onTime: () => _pickTime(isStart: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _dateTimePicker(
                      label: 'End',
                      date: _endDate,
                      time: _endTime,
                      onDate: () => _pickDate(isStart: false),
                      onTime: () => _pickTime(isStart: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              _sectionHeader('Targets'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _attendeesController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Target Attendees',
                        hintText: 'e.g. 100',
                        prefixIcon: Icon(Icons.people_outline, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _unitsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Target Units (blood)',
                        hintText: 'e.g. 50',
                        prefixIcon: Icon(Icons.bloodtype_outlined, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              _sectionHeader('Poster'),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickPoster,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  side: BorderSide(
                    color: _posterPath != null ? AppColors.primary : AppColors.textSecondary.withValues(alpha: 0.3),
                  ),
                ),
                icon: Icon(
                  _posterPath != null ? Icons.check_circle_outline : Icons.image_outlined,
                  size: 20,
                  color: _posterPath != null ? AppColors.primary : null,
                ),
                label: Text(
                  _posterPath == null ? 'Upload Campaign Poster' : 'Poster Selected',
                  style: TextStyle(
                    color: _posterPath != null ? AppColors.primary : null,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              _sectionHeader('Collaboration'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _isCollaborative
                      ? AppColors.primary.withValues(alpha: 0.04)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isCollaborative
                        ? AppColors.primary.withValues(alpha: 0.2)
                        : AppColors.textSecondary.withValues(alpha: 0.15),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.groups_rounded,
                          size: 20,
                          color: _isCollaborative ? AppColors.primary : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Collaborative Campaign',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                        ),
                        Switch(
                          value: _isCollaborative,
                          onChanged: (v) {
                            setState(() => _isCollaborative = v);
                            if (v && _organizations.isEmpty) _loadOrganizations();
                          },
                          activeThumbColor: AppColors.primary,
                        ),
                      ],
                    ),
                    if (_isCollaborative) ...[
                      const SizedBox(height: 12),
                      if (_loadingOrgs)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      else if (_organizations.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline, size: 16, color: AppColors.textSecondary.withValues(alpha: 0.6)),
                              const SizedBox(width: 8),
                              Text(
                                'No blood banks found',
                                style: TextStyle(fontSize: 13, color: AppColors.textSecondary.withValues(alpha: 0.8)),
                              ),
                            ],
                          ),
                        )
                      else
                        ...List.generate(_organizations.length, (i) {
                          final org = _organizations[i];
                          final orgId = '${org['id'] ?? org['userId'] ?? org['organizationId']}';
                          final name = org['organizationName']?.toString() ??
                              org['name']?.toString() ??
                              org['fullName']?.toString() ??
                              'Blood Bank ${i + 1}';
                          final location = org['location']?.toString() ?? org['address']?.toString() ?? '';
                          final selected = _selectedOrgIds.contains(orgId);
                          return Padding(
                            padding: EdgeInsets.only(top: i > 0 ? 4 : 0),
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  if (selected) {
                                    _selectedOrgIds.remove(orgId);
                                  } else {
                                    _selectedOrgIds.add(orgId);
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.primary.withValues(alpha: 0.06)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: selected ? AppColors.primary : Colors.transparent,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: selected ? AppColors.primary : AppColors.textSecondary.withValues(alpha: 0.4),
                                          width: selected ? 0 : 1.5,
                                        ),
                                      ),
                                      child: selected
                                          ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                                          : null,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14,
                                            ),
                                          ),
                                          if (location.isNotEmpty)
                                            Text(
                                              location,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSecondary.withValues(alpha: 0.8),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      if (_selectedOrgIds.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          '${_selectedOrgIds.length} blood bank${_selectedOrgIds.length == 1 ? '' : 's'} selected',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Create Campaign'),
        ),
      ],
    );
  }

  Widget _sectionHeader(String text) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 16,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _dateTimePicker({
    required String label,
    required DateTime date,
    required TimeOfDay time,
    required VoidCallback onDate,
    required VoidCallback onTime,
  }) {
    final dateStr = date.toString().split(' ').first;
    final timeStr = _formatTime(time);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.textSecondary.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onDate,
            child: Row(
              children: [
                Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(dateStr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: onTime,
            child: Row(
              children: [
                Icon(Icons.access_time_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(timeStr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(TimeOfDay t) {
    final hour = t.hour.toString().padLeft(2, '0');
    final minute = t.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
