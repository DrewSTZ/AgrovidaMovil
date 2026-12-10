import 'package:flutter/material.dart';

import '../models/trabajador_asignable.dart';

Future<List<TrabajadorAsignable>?> showTrabajadoresAsignablesDialog(
  BuildContext context, {
  required CargarTrabajadoresAsignables cargar,
  required List<TrabajadorAsignable> seleccionados,
  String titulo = 'Asignar parcela',
  bool requiereSeleccion = false,
}) => showDialog<List<TrabajadorAsignable>>(
  context: context,
  builder: (_) => _TrabajadoresAsignablesDialog(
    cargar: cargar,
    seleccionados: seleccionados,
    titulo: titulo,
    requiereSeleccion: requiereSeleccion,
  ),
);

class _TrabajadoresAsignablesDialog extends StatefulWidget {
  const _TrabajadoresAsignablesDialog({
    required this.cargar,
    required this.seleccionados,
    required this.titulo,
    required this.requiereSeleccion,
  });

  final CargarTrabajadoresAsignables cargar;
  final List<TrabajadorAsignable> seleccionados;
  final String titulo;
  final bool requiereSeleccion;

  @override
  State<_TrabajadoresAsignablesDialog> createState() =>
      _TrabajadoresAsignablesDialogState();
}

class _TrabajadoresAsignablesDialogState
    extends State<_TrabajadoresAsignablesDialog> {
  late Future<List<TrabajadorAsignable>> _cuentas;
  late final Set<String> _seleccionados;
  String _consulta = '';

  @override
  void initState() {
    super.initState();
    _seleccionados = widget.seleccionados
        .map((cuenta) => cuenta.publicId)
        .toSet();
    _cuentas = widget.cargar();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TrabajadorAsignable>>(
      future: _cuentas,
      builder: (context, snapshot) {
        final cuentas = snapshot.connectionState == ConnectionState.done
            ? snapshot.data
            : null;
        final seleccion = cuentas
            ?.where((cuenta) => _seleccionados.contains(cuenta.publicId))
            .toList(growable: false);
        return AlertDialog(
          title: Text(widget.titulo),
          content: SizedBox(
            width: 420,
            height: 320,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const ValueKey('buscar-cuenta-asignable'),
                  enabled: cuentas != null,
                  decoration: const InputDecoration(
                    labelText: 'Buscar por nombre o usuario',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (value) =>
                      setState(() => _consulta = value.trim().toLowerCase()),
                ),
                const SizedBox(height: 8),
                Expanded(child: _contenido(snapshot, cuentas)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed:
                  seleccion == null ||
                      (widget.requiereSeleccion && seleccion.isEmpty)
                  ? null
                  : () => Navigator.pop(context, seleccion),
              child: Text(
                seleccion == null || seleccion.isEmpty
                    ? 'Confirmar'
                    : 'Confirmar (${seleccion.length})',
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _contenido(
    AsyncSnapshot<List<TrabajadorAsignable>> snapshot,
    List<TrabajadorAsignable>? cuentas,
  ) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(child: CircularProgressIndicator());
    }
    if (cuentas == null) {
      final error = snapshot.error;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error is CatalogoAsignablesException
                  ? error.mensaje
                  : 'No se pudieron cargar las cuentas.',
              textAlign: TextAlign.center,
            ),
            TextButton(
              onPressed: () => setState(() => _cuentas = widget.cargar()),
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }
    final visibles = cuentas
        .where(
          (cuenta) =>
              cuenta.nombreVisible.toLowerCase().contains(_consulta) ||
              cuenta.usuario.toLowerCase().contains(_consulta) ||
              cuenta.correo.toLowerCase().contains(_consulta),
        )
        .toList(growable: false);
    if (visibles.isEmpty) {
      return Center(
        child: Text(
          cuentas.isEmpty
              ? 'No hay trabajadores ni supervisores disponibles.'
              : 'No encontramos cuentas con esa búsqueda.',
          textAlign: TextAlign.center,
        ),
      );
    }
    return ListView.builder(
      itemCount: visibles.length,
      itemBuilder: (context, index) {
        final cuenta = visibles[index];
        return CheckboxListTile(
          key: ValueKey('cuenta-asignable-${cuenta.publicId}'),
          title: Text(cuenta.nombreVisible),
          subtitle: Text(
            [
              if (cuenta.identificadorVisible.isNotEmpty &&
                  cuenta.identificadorVisible != cuenta.nombreVisible)
                cuenta.identificadorVisible,
              cuenta.rol,
            ].join('\n'),
          ),
          value: _seleccionados.contains(cuenta.publicId),
          onChanged: (value) => setState(() {
            if (value == true) {
              _seleccionados.add(cuenta.publicId);
            } else {
              _seleccionados.remove(cuenta.publicId);
            }
          }),
        );
      },
    );
  }
}
