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
  final _recent = ['Farmgate Bus Stand', 'New Market', 'Uttara Sector 7'];

  void _onChanged(String value) async {
    final results = await widget.placesService.autocomplete(value);
    if (mounted) setState(() => _suggestions = results);
  }

  Future<void> _selectDestination(String name) async {
    final stops = await widget.placesService.getRouteStops([name]);
    final location = stops.isEmpty ? null : stops.first.location;
    await widget.destinationService.setDestination(name, location);
    if (!mounted) return;
    context.goNamed('route-details');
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
              'Recent searches',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            ..._recent.map(
              (r) => _SuggestionTile(
                icon: Icons.history,
                label: r,
                onTap: () => _selectDestination(r),
              ),
            ),
          ] else
            ..._suggestions.map(
              (s) => _SuggestionTile(
                icon: Icons.place_outlined,
                label: s,
                onTap: () => _selectDestination(s),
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
