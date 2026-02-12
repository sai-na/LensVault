import 'package:flutter/material.dart';
import 'package:lens_vault/services/clipboard_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/domain/entities/contact.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/services/business_card_parser.dart';

class BusinessCardViewScreen extends ConsumerStatefulWidget {
  final ScanResult scanResult;

  const BusinessCardViewScreen({super.key, required this.scanResult});

  @override
  ConsumerState<BusinessCardViewScreen> createState() =>
      _BusinessCardViewScreenState();
}

class _BusinessCardViewScreenState
    extends ConsumerState<BusinessCardViewScreen> {
  late Contact _contact;
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;
  late TextEditingController _companyController;
  late TextEditingController _jobTitleController;
  late TextEditingController _websiteController;
  late TextEditingController _addressController;
  bool _isSaved = false;

  @override
  void initState() {
    super.initState();
    final parser = BusinessCardParser();
    _contact = parser.parseBusinessCard(widget.scanResult.extractedText);

    _nameController = TextEditingController(text: _contact.name);
    _phoneController = TextEditingController(text: _contact.phone ?? '');
    _emailController = TextEditingController(text: _contact.email ?? '');
    _companyController = TextEditingController(text: _contact.company ?? '');
    _jobTitleController = TextEditingController(text: _contact.jobTitle ?? '');
    _websiteController = TextEditingController(text: _contact.website ?? '');
    _addressController = TextEditingController(text: _contact.address ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _companyController.dispose();
    _jobTitleController.dispose();
    _websiteController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Contact _buildContact() {
    return Contact(
      id: _contact.id,
      scanId: _contact.scanId,
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim().isEmpty
          ? null
          : _phoneController.text.trim(),
      email: _emailController.text.trim().isEmpty
          ? null
          : _emailController.text.trim(),
      company: _companyController.text.trim().isEmpty
          ? null
          : _companyController.text.trim(),
      jobTitle: _jobTitleController.text.trim().isEmpty
          ? null
          : _jobTitleController.text.trim(),
      website: _websiteController.text.trim().isEmpty
          ? null
          : _websiteController.text.trim(),
      address: _addressController.text.trim().isEmpty
          ? null
          : _addressController.text.trim(),
    );
  }

  Future<void> _saveContact() async {
    final contact = _buildContact();
    final scanRepo = await ref.read(scanRepositoryProvider.future);
    final contactRepo = await ref.read(contactRepositoryProvider.future);
    if (!mounted) return;

    final scanId = await scanRepo.saveScan(widget.scanResult);
    await contactRepo.saveContact(contact, scanId: scanId);

    if (!mounted) return;
    setState(() => _isSaved = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Contact saved'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _copyAsText() async {
    final contact = _buildContact();
    final msg =
        await ClipboardService.copyWithAutoClear(contact.toFormattedText());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Card'),
        actions: [
          IconButton(
            key: const ValueKey('copy_contact'),
            icon: const Icon(Icons.copy),
            tooltip: 'Copy as text',
            onPressed: _copyAsText,
          ),
          IconButton(
            key: const ValueKey('save_contact'),
            icon: Icon(_isSaved ? Icons.check : Icons.save),
            tooltip: _isSaved ? 'Saved' : 'Save contact',
            onPressed: _isSaved ? null : _saveContact,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Contact card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor:
                          theme.colorScheme.primaryContainer,
                      child: Text(
                        _nameController.text.isNotEmpty
                            ? _nameController.text[0].toUpperCase()
                            : '?',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildField(
                      key: 'name_field',
                      controller: _nameController,
                      label: 'Full Name',
                      icon: Icons.person,
                    ),
                    const SizedBox(height: 12),
                    _buildField(
                      key: 'job_title_field',
                      controller: _jobTitleController,
                      label: 'Job Title',
                      icon: Icons.work,
                    ),
                    const SizedBox(height: 12),
                    _buildField(
                      key: 'company_field',
                      controller: _companyController,
                      label: 'Company',
                      icon: Icons.business,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Contact info card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Contact Info',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.primary,
                        )),
                    const SizedBox(height: 12),
                    _buildField(
                      key: 'phone_field',
                      controller: _phoneController,
                      label: 'Phone',
                      icon: Icons.phone,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 12),
                    _buildField(
                      key: 'email_field',
                      controller: _emailController,
                      label: 'Email',
                      icon: Icons.email,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 12),
                    _buildField(
                      key: 'website_field',
                      controller: _websiteController,
                      label: 'Website',
                      icon: Icons.language,
                      keyboardType: TextInputType.url,
                    ),
                    const SizedBox(height: 12),
                    _buildField(
                      key: 'address_field',
                      controller: _addressController,
                      label: 'Address',
                      icon: Icons.location_on,
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildField({
    required String key,
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextField(
      key: ValueKey(key),
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
