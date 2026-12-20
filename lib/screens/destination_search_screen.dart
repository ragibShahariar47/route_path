import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/destination_service.dart';
import '../services/places_service.dart';
import '../theme/app_theme.dart';

class DestinationSearchScreen extends StatefulWidget {
  final PlacesService placesService;
  final DestinationService destinationService;
  const DestinationSearchScreen({
    super.key,
    required this.placesService,
    required this.destinationService,
  });

  @override
  State<DestinationSearchScreen> createState() =>
      _DestinationSearchScreenState();
}

class _DestinationSearchScreenState extends State<DestinationSearchScreen> {
  final _controller = TextEditingController();
  List<String> _suggestions = [];
  List<String> _popular = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.placesService
        .autocomplete('')
        .then((names) {
          if (mounted) setState(() => _popular = names);
        })
        .catchError((Object error) {
          if (mounted) setState(() => _error = 'Could not load stops.');
        });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) async {
    setState(() {});
    try {
      final results = await widget.placesService.autocomplete(value);
      // Ignore answers to text that has since changed.
      if (mounted && value == _controller.text) {
        setState(() {
          _suggestions = results;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load stops.');
    }
  }

  Future<void> _selectDestination(String name) async {
    try {
      final stops = await widget.placesService.getRouteStops([name]);
      final location = stops.isEmpty ? null : stops.first.location;
      await widget.destinationService.setDestination(name, location);
      if (!mounted) return;
      context.goNamed('route-details');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not set destination: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Search destination',
            border: InputBorder.none,
          ),
          onChanged: _onChanged,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _SuggestionTile(
            icon: Icons.clear,
            label: 'No destination',
            onTap: () {
              widget.destinationService.clear();
              context.goNamed('home');
            },
          ),
          if (_controller.text.isEmpty) ...[
            Text(
              'Popular stops',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            ..._popular.map(
              (r) => _SuggestionTile(
                icon: Icons.directions_bus_outlined,
                label: r,
                onTap: () => _selectDestination(r),
              ),
            ),
          ] else ...[
            if (_suggestions.isEmpty && _error == null)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text(
                  'No bus stop matches "${_controller.text}".',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ..._suggestions.map(
              (s) => _SuggestionTile(
                icon: Icons.place_outlined,
                label: s,
                onTap: () => _selectDestination(s),
              ),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                _error!,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SuggestionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppColors.onSurfaceVariant),
      title: Text(label, style: Theme.of(context).textTheme.bodyLarge),
      onTap: onTap,
    );
  }
}
