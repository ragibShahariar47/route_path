import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/auth_service.dart';
import '../services/company_service.dart';
import '../services/operator_sharing_service.dart';
import '../theme/app_theme.dart';

/// Second step of operator registration: after choosing the transport
/// company, the operator picks the bus they drive. The saved bus
/// (busId + routeId + stops) is written to their Firestore profile via
/// AuthService.saveTransportBus, and the home map can then draw the
/// polyline of the route that bus operates on.
class BusSelectionScreen extends StatefulWidget {
  final AuthService authService;
  final CompanyService companyService;
  final OperatorSharingService operatorSharing;

  const BusSelectionScreen({
    super.key,
    required this.authService,
    required this.companyService,
    required this.operatorSharing,
  });

  @override
  State<BusSelectionScreen> createState() => _BusSelectionScreenState();
}

class _BusSelectionScreenState extends State<BusSelectionScreen> {
  bool _isSaving = false;

  Future<void> _select(BuildContext context, TransportBus bus) async {
    if (_isSaving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Select ${bus.name}?'),
        content: Text(
          'You will operate ${bus.name} on ${bus.route}. '
          'You can change this later from your profile.',
        ),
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
      // The old bus must not stay visible after switching.
      await widget.operatorSharing.stop();
      await widget.authService.saveTransportBus(
        busId: bus.id,
        busName: bus.name,
        routeId: bus.routeId,
        route: bus.route,
        stops: bus.stops,
        operatingHours: bus.operatingHours,
        serviceType: bus.serviceType,
        companyId: bus.companyId ?? widget.authService.transportCompanyId,
        companyName:
            bus.companyName ?? widget.authService.transportCompanyName,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bus selected. Tap Share to be visible on this bus.'),
          ),
        );
        context.goNamed('home');
      }
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save bus (${error.code}): '
              '${error.message ?? 'permission denied'}',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save bus: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final companyName =
        widget.authService.transportCompanyName ?? 'your company';
    return Scaffold(
      appBar: AppBar(title: const Text('Choose your bus')),
      body: Stack(
        children: [
          StreamBuilder<List<TransportBus>>(
            stream: widget.companyService.watchBuses(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text('Could not load buses. ${snapshot.error}'),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final companyId = widget.authService.transportCompanyId;
              final companyNameForMatch =
                  widget.authService.transportCompanyName;
              final buses = snapshot.data!.where((bus) {
                if (companyId != null && bus.companyId == companyId) {
                  return true;
                }
                return bus.companyName == companyNameForMatch;
              }).toList();
              if (buses.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      'No buses are registered for $companyName yet. '
                      'Add buses in the Firestore "buses" collection, '
                      'then come back.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: buses.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final bus = buses[index];
                  final subtitle = StringBuffer(bus.route);
                  if (bus.serviceType != null &&
                      bus.serviceType!.isNotEmpty) {
                    subtitle.write(' · ${bus.serviceType}');
                  }
                  if (bus.operatingHours != null &&
                      bus.operatingHours!.isNotEmpty) {
                    subtitle.write(' · ${bus.operatingHours}');
                  }
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.directions_bus),
                      title: Text(bus.name),
                      subtitle: Text(subtitle.toString()),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _isSaving ? null : () => _select(context, bus),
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
