import 'package:material_ui/material_ui.dart';

import '../models/user_model.dart';

/// Shared add/edit form used by Profile & Settings and the profile manager.
///
/// Returns the entered profile, or null when the user cancels. The id and
/// creation date are preserved for edits.
Future<UserProfile?> showProfileFormDialog(
  BuildContext context, {
  UserProfile? profile,
  String title = 'Edit profile',
}) {
  return showDialog<UserProfile>(
    context: context,
    builder: (_) => _ProfileFormDialog(profile: profile, title: title),
  );
}

class _ProfileFormDialog extends StatefulWidget {
  const _ProfileFormDialog({this.profile, required this.title});

  final UserProfile? profile;
  final String title;

  @override
  State<_ProfileFormDialog> createState() => _ProfileFormDialogState();
}

class _ProfileFormDialogState extends State<_ProfileFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _ageController;
  late final TextEditingController _relationController;
  late final TextEditingController _bloodGroupController;
  late final TextEditingController _emergencyContactController;
  String? _error;

  bool get _isEditing => widget.profile != null;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _nameController = TextEditingController(text: profile?.name ?? '');
    _emailController = TextEditingController(text: profile?.email ?? '');
    _ageController = TextEditingController(
      text: profile?.age?.toString() ?? '',
    );
    _relationController = TextEditingController(text: profile?.relation ?? '');
    _bloodGroupController = TextEditingController(
      text: profile?.bloodGroup ?? '',
    );
    _emergencyContactController = TextEditingController(
      text: profile?.emergencyContact ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _ageController.dispose();
    _relationController.dispose();
    _bloodGroupController.dispose();
    _emergencyContactController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final ageText = _ageController.text.trim();
    final age = ageText.isEmpty ? null : int.tryParse(ageText);
    if (ageText.isNotEmpty && (age == null || age < 0)) {
      setState(() => _error = 'Age must be a whole number.');
      return;
    }
    final email = _emailController.text.trim();
    final relation = _relationController.text.trim();
    final bloodGroup = _bloodGroupController.text.trim();
    final emergencyContact = _emergencyContactController.text.trim();
    Navigator.pop(
      context,
      UserProfile(
        id: widget.profile?.id,
        name: _nameController.text.trim(),
        email: email.isEmpty ? null : email,
        age: age,
        relation: relation.isEmpty ? null : relation,
        emergencyContact: emergencyContact.isEmpty ? null : emergencyContact,
        bloodGroup: bloodGroup.isEmpty ? null : bloodGroup,
        createdAt: widget.profile?.createdAt ?? DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a profile name'
                    : null,
              ),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
              ),
              TextFormField(
                controller: _ageController,
                decoration: const InputDecoration(labelText: 'Age'),
                keyboardType: TextInputType.number,
              ),
              TextFormField(
                controller: _relationController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Relation (optional)',
                  hintText: 'Self, mother, child...',
                ),
              ),
              TextFormField(
                controller: _bloodGroupController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Blood group (optional)',
                  hintText: 'A+, O-, ...',
                ),
              ),
              TextFormField(
                controller: _emergencyContactController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Emergency contact (optional)',
                  hintText: 'Name and/or phone number',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(_isEditing ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
