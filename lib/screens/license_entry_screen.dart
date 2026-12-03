import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/app_theme.dart';

class LicenseEntryScreen extends StatefulWidget {
  const LicenseEntryScreen({super.key});

  @override
  State<LicenseEntryScreen> createState() => _LicenseEntryScreenState();
}

class _LicenseEntryScreenState extends State<LicenseEntryScreen> {
  final _plateCtrl = TextEditingController();
  final _routeCtrl = TextEditingController();
  bool _submitting = false;

  Future<void> _submit() async {
    if (_plateCtrl.text.isEmpty || _routeCtrl.text.isEmpty) return;
    setState(() => _submitting = true);
    // TODO(api): write to FirebaseFirestore.instance.collection('operators')
    //   .doc(uid).set({'plate': _plateCtrl.text, 'route': _routeCtrl.text,
    //   'verified': false}); A verified flag lets an admin approve operators
    // before they can broadcast live location, which matters for the
    // "hijacking via fake driver" concern raised in your report.
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    context.goNamed('operator-dashboard');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Operator details')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Register your transport',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'This information is verified before you can share live location.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _plateCtrl,
              decoration: const InputDecoration(
                hintText: 'License plate number',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _routeCtrl,
              decoration: const InputDecoration(
                hintText: 'Assigned route (e.g. A-102)',
              ),
            ),
            const Spacer(),
            ElevatedButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Submit for verification'),
            ),
          ],
        ),
      ),
    );
  }
}
