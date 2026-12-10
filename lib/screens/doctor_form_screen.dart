import 'package:material_ui/material_ui.dart';

import '../models/doctor_model.dart';
import '../services/doctor_service.dart';
import '../services/profile_session.dart';
import '../utils/app_colors.dart';
import '../widgets/app_header.dart';

/// Add or edit one doctor in the active profile's contact list.
class DoctorFormScreen extends StatefulWidget {
  const DoctorFormScreen({super.key, this.doctor});

  final Doctor? doctor;

  @override
  State<DoctorFormScreen> createState() => _DoctorFormScreenState();
}

class _DoctorFormScreenState extends State<DoctorFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _specialtyController = TextEditingController();
  final _phoneController = TextEditingController();
  final _noteController = TextEditingController();
  final _service = DoctorService();
  bool _saving = false;

  bool get _isEditing => widget.doctor != null;

  @override
  void initState() {
    super.initState();
    final doctor = widget.doctor;
    if (doctor != null) {
      _nameController.text = doctor.name;
      _specialtyController.text = doctor.specialty ?? '';
      _phoneController.text = doctor.phone ?? '';
      _noteController.text = doctor.note ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _specialtyController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String? _optional(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final existing = widget.doctor;
      final doctor = Doctor(
        id: existing?.id,
        profileId: existing?.profileId ?? ProfileSession.instance.activeId,
        name: _nameController.text.trim(),
        specialty: _optional(_specialtyController.text),
        phone: _optional(_phoneController.text),
        email: existing?.email,
        clinic: existing?.clinic,
        address: existing?.address,
        note: _optional(_noteController.text),
        isActive: existing?.isActive ?? true,
        createdAt: existing?.createdAt ?? DateTime.now(),
      );

      await _service.saveDoctor(doctor);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save doctor: '
              '${error.toString().replaceFirst('Bad state: ', '')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text(
              _isEditing ? 'Edit doctor' : 'Add doctor',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              _isEditing
                  ? 'Update the doctor contact details.'
                  : 'Save a doctor for the active profile.',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Name *',
                hintText: 'e.g. Dr. Sara Hassan',
              ),
              textCapitalization: TextCapitalization.words,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Enter the doctor name';
                if (text.length > 120) return 'Keep the name under 120 characters';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _specialtyController,
              decoration: const InputDecoration(
                labelText: 'Specialty',
                hintText: 'e.g. Cardiology',
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'Phone',
                hintText: 'e.g. +20 100 000 0000',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Notes',
                hintText: 'Optional, e.g. clinic hours or referral details',
              ),
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined, size: 18),
              label: Text(_saving ? 'Saving…' : 'Save doctor'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
