import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/app_routes.dart';
import '../core/ui_helpers.dart';
import '../data/place_data.dart';
import '../models/models.dart';
import 'app_text_field.dart';

/// A form field that opens the place search screen when tapped and shows the
/// chosen place. (A read-only TextFormField, so the whole field is tappable.)
class PlacePickerField extends StatefulWidget {
  const PlacePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.icon = Icons.place_outlined,
    this.required = true,
  });

  final String label;
  final String? value;
  final ValueChanged<String> onChanged;
  final IconData icon;
  final bool required;

  @override
  State<PlacePickerField> createState() => _PlacePickerFieldState();
}

class _PlacePickerFieldState extends State<PlacePickerField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value ?? '',
  );

  @override
  void didUpdateWidget(PlacePickerField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _controller.text = widget.value ?? '';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openPicker() async {
    FocusScope.of(context).unfocus();
    // The search screen sends the chosen place back with Navigator.pop.
    final picked = await Navigator.pushNamed(
      context,
      AppRoutes.placePicker,
      arguments: widget.label,
    );
    if (picked is String && mounted) {
      _controller.text = picked;
      widget.onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      readOnly: true,
      showCursor: false,
      onTap: _openPicker,
      validator: (text) {
        if (widget.required && (text == null || text.isEmpty)) {
          return 'Choose a place';
        }
        return null;
      },
      style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
      decoration: appInputDecoration(
        widget.label,
        widget.icon,
        hint: 'Tap to choose',
      ).copyWith(
        suffixIcon: Icon(Icons.search, color: AppColors.textSecondary),
      ),
    );
  }
}

/// Lets a ride request use a listed place or a custom place with a listed
/// nearby anchor for the approximate fare calculation.
class RouteLocationPickerField extends StatefulWidget {
  const RouteLocationPickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.icon = Icons.place_outlined,
  });

  final String label;
  final RouteLocation? value;
  final ValueChanged<RouteLocation?> onChanged;
  final IconData icon;

  @override
  State<RouteLocationPickerField> createState() => _RouteLocationPickerFieldState();
}

class _RouteLocationPickerFieldState extends State<RouteLocationPickerField> {
  late final TextEditingController _customNameController = TextEditingController(
    text: widget.value?.isCustom == true ? widget.value!.name : '',
  );
  bool _isCustom = false;
  String? _anchor;

  @override
  void initState() {
    super.initState();
    _isCustom = widget.value?.isCustom ?? false;
    _anchor = widget.value?.isCustom == true ? widget.value!.anchor : null;
  }

  @override
  void dispose() {
    _customNameController.dispose();
    super.dispose();
  }

  bool _isListedName(String value) => kPlaces.any(
        (place) => place.name.toLowerCase() == value.trim().toLowerCase(),
  );

  void _notifyCustomChange() {
    final name = _customNameController.text.trim();
    if (name.isEmpty || _anchor == null || _isListedName(name)) {
      widget.onChanged(null);
      return;
    }
    widget.onChanged(RouteLocation.custom(name: name, anchor: _anchor!));
  }

  @override
  Widget build(BuildContext context) {
    if (!_isCustom) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlacePickerField(
            label: widget.label,
            value: widget.value?.name,
            icon: widget.icon,
            onChanged: (place) => widget.onChanged(RouteLocation.listed(place)),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                setState(() => _isCustom = true);
                widget.onChanged(null);
              },
              child: const Text("Can't find it? Enter a custom place"),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          controller: _customNameController,
          label: 'Custom ${widget.label.toLowerCase()} name',
          icon: widget.icon,
          hint: 'Enter the place name',
          autovalidateMode: AutovalidateMode.onUserInteraction,
          onChanged: (_) => _notifyCustomChange(),
          validator: (value) {
            final name = value?.trim() ?? '';
            if (name.isEmpty) return 'Enter a custom place name';
            if (_isListedName(name)) {
              return 'This place is already listed. Choose it from the place list instead.';
            }
            return null;
          },
        ),
        const SizedBox(height: 10),
        PlacePickerField(
          label: 'Nearest listed location along your route',
          value: _anchor,
          icon: Icons.near_me_outlined,
          onChanged: (place) {
            _anchor = place;
            _notifyCustomChange();
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () {
              final typed = _customNameController.text.trim().toLowerCase();
              String? listed;
              for (final place in kPlaces) {
                if (place.name.toLowerCase() == typed) {
                  listed = place.name;
                  break;
                }
              }
              setState(() => _isCustom = false);
              widget.onChanged(listed == null ? null : RouteLocation.listed(listed));
            },
            child: Text(
              'Choose a listed ${widget.label.toLowerCase()} instead',
            ),
          ),
        ),
      ],
    );
  }
}