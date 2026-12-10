part of '../terreno_detalle_page.dart';

class _TerrenoEquipo extends StatefulWidget {
  const _TerrenoEquipo({
    required this.terreno,
    this.cargarAsignables,
    this.agregarPersonal,
  });

  final Terreno terreno;
  final CargarTrabajadoresAsignables? cargarAsignables;
  final AgregarPersonalTerreno? agregarPersonal;

  @override
  State<_TerrenoEquipo> createState() => _TerrenoEquipoState();
}

class _TerrenoEquipoState extends State<_TerrenoEquipo> {
  bool _enCurso = false;
  String? _error;
  List<TrabajadorAsignable> _seleccion = const [];

  @override
  Widget build(BuildContext context) {
    final miembros = widget.terreno.trabajadoresAsignados;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              'Personal asignado',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (widget.cargarAsignables != null &&
                widget.agregarPersonal != null)
              TextButton.icon(
                onPressed: _enCurso ? null : _agregar,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Agregar personal'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_error case final mensaje?) ...[
          Text(
            mensaje,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
        ],
        Card(
          child: Column(
            children: [
              if (miembros == null || miembros.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    miembros == null
                        ? 'El servidor aún no informa quién está asignado.'
                        : 'Esta parcela no tiene personal asignado.',
                  ),
                )
              else
                for (final persona in miembros)
                  ListTile(
                    leading: const Icon(Icons.person_outline_rounded),
                    title: Text(
                      persona.nombre.isEmpty
                          ? 'Nombre no disponible'
                          : persona.nombre,
                    ),
                    subtitle: persona.rol.isEmpty ? null : Text(persona.rol),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _agregar() async {
    final cargar = widget.cargarAsignables;
    final agregar = widget.agregarPersonal;
    if (_enCurso || cargar == null || agregar == null) return;
    setState(() {
      _enCurso = true;
      _error = null;
    });
    try {
      final seleccion = await showTrabajadoresAsignablesDialog(
        context,
        titulo: 'Agregar personal',
        requiereSeleccion: true,
        seleccionados: _seleccion,
        cargar: () async {
          final cuentas = await cargar();
          final asignados = {
            for (final miembro
                in widget.terreno.trabajadoresAsignados ??
                    const <AsignadoParcela>[])
              miembro.publicId.trim().toLowerCase(),
          };
          return cuentas
              .where((cuenta) {
                final rol = cuenta.rol.trim().toLowerCase();
                return (rol == 'trabajador' || rol == 'supervisor') &&
                    !asignados.contains(cuenta.publicId.trim().toLowerCase());
              })
              .toList(growable: false);
        },
      );
      if (!mounted || seleccion == null || seleccion.isEmpty) return;
      _seleccion = seleccion;
      final resultado = await agregar(
        widget.terreno,
        seleccion
            .map((cuenta) => cuenta.publicId.trim().toLowerCase())
            .toList(),
      );
      if (!mounted) return;
      if (resultado.isSuccess) {
        _seleccion = const [];
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(resultado.message)));
      } else {
        _error = resultado.message;
      }
    } on Exception {
      if (mounted) {
        _error = 'No se pudo agregar el personal. Inténtalo nuevamente.';
      }
    } finally {
      if (mounted) setState(() => _enCurso = false);
    }
  }
}
