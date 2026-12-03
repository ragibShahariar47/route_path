import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/company_service.dart';
import '../theme/app_theme.dart';
import '../widgets/map_markers.dart';

class CompanySelectionScreen extends StatefulWidget {
  final AuthService authService;
  final CompanyService companyService;

  const CompanySelectionScreen({
    super.key,
    required this.authService,
    required this.companyService,
  });

  @override
  State<CompanySelectionScreen> createState() => _CompanySelectionScreenState();
}

class _CompanySelectionScreenState extends State<CompanySelectionScreen> {
  bool _isSaving = false;

  Future<void> _select(BuildContext context, TransportCompany company) async {
    if (_isSaving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Select ${company.name}?'),
        content: Text('Are you sure you drive or work for ${company.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, select'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSaving = true);
    try {
      await widget.authService.saveTransportCompany(
        companyId: company.id,
        companyName: company.name,
        logoUrl: company.logoUrl,
      );
      if (context.mounted) context.goNamed('bus-selection');
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save transportation (${error.code}): ${error.message ?? 'permission denied'}',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save transportation: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose your transport company')),
      body: Stack(
        children: [
          StreamBuilder<List<TransportCompany>>(
            stream: widget.companyService.watchCompanies(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Could not load transportation. ${snapshot.error}',
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final companies = snapshot.data!;
              if (companies.isEmpty) {
                return const Center(
                  child: Text('No transportation is available yet.'),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: companies.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final company = companies[index];
                  return Card(
                    child: ListTile(
                      leading: CompanyBadge(
                        logoUrl: company.logoUrl,
                        name: company.name,
                        size: 44,
                      ),
                      title: Text(company.name),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _isSaving ? null : () => _select(context, company),
                    ),
                  );
                },
              );
            },
          ),
          if (_isSaving)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black26,
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}
