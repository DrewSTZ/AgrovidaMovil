import 'package:flutter/material.dart';

class PropietarioSelectorField extends StatefulWidget {
  const PropietarioSelectorField({
    super.key,
    required this.controller,
    required this.propietarios,
    this.validator,
  });

  final TextEditingController controller;
  final List<String> propietarios;
  final FormFieldValidator<String>? validator;

  @override
  State<PropietarioSelectorField> createState() =>
      _PropietarioSelectorFieldState();
}

class _PropietarioSelectorFieldState extends State<PropietarioSelectorField> {
  late final List<String> _propietarios;
  late bool _addingNew;
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    final names = <String, String>{};
    for (final name in [...widget.propietarios, widget.controller.text]) {
      final cleaned = _cleanName(name);
      if (cleaned.isNotEmpty) {
        names.putIfAbsent(cleaned.toLowerCase(), () => cleaned);
      }
    }
    _propietarios = names.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final current = _cleanName(widget.controller.text).toLowerCase();
    final index = _propietarios.indexWhere(
      (name) => name.toLowerCase() == current,
    );
    _selectedIndex = index >= 0 ? index : null;
    _addingNew = _propietarios.isEmpty;
    if (_selectedIndex != null) {
      widget.controller.text = _propietarios[_selectedIndex!];
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_addingNew) {
      return DropdownButtonFormField<int>(
        key: const ValueKey('owner-existing-selector'),
        initialValue: _selectedIndex,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Propietario o responsable',
          prefixIcon: Icon(Icons.person_outline_rounded),
        ),
        hint: const Text('Seleccione un propietario'),
        items: [
          for (var index = 0; index < _propietarios.length; index++)
            DropdownMenuItem(
              value: index,
              child: Text(
                _propietarios[index],
                overflow: TextOverflow.ellipsis,
              ),
            ),
          const DropdownMenuItem(
            value: -1,
            child: Row(
              children: [
                Icon(Icons.person_add_alt_outlined, size: 20),
                SizedBox(width: 8),
                Expanded(child: Text('Agregar nuevo propietario')),
              ],
            ),
          ),
        ],
        validator: (_) => widget.validator?.call(widget.controller.text),
        onChanged: (index) {
          if (index == null) return;
          setState(() {
            _addingNew = index == -1;
            _selectedIndex = _addingNew ? null : index;
            widget.controller.text = _addingNew ? '' : _propietarios[index];
          });
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          key: const ValueKey('owner-new-name'),
          controller: widget.controller,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Propietario o responsable',
            hintText: 'Escriba el nombre',
            prefixIcon: Icon(Icons.person_add_alt_outlined),
            helperText: 'Podrá elegirlo al registrar otros terrenos.',
            helperMaxLines: 2,
          ),
          validator: widget.validator,
        ),
        if (_propietarios.isNotEmpty)
          TextButton.icon(
            key: const ValueKey('owner-choose-existing'),
            onPressed: () {
              setState(() {
                _addingNew = false;
                _selectedIndex = null;
                widget.controller.clear();
              });
            },
            icon: const Icon(Icons.people_outline_rounded, size: 18),
            label: const Text('Elegir un propietario existente'),
          ),
      ],
    );
  }

  String _cleanName(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ');
}
