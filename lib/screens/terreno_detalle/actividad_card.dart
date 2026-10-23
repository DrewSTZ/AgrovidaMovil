part of '../terreno_detalle_page.dart';

class _ActividadCard extends StatelessWidget {
  const _ActividadCard({
    required this.actividad,
    required this.onMarkAsDone,
    required this.onDelete,
  });

  final Actividad actividad;
  final VoidCallback? onMarkAsDone;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final date = actividad.fecha.toLocal();
    final fechaTexto =
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} · '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    final realizada = actividad.estado == EstadoActividad.realizada;
    final colorEstado = realizada
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.tertiary;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              realizada ? Icons.task_alt : Icons.schedule_outlined,
              color: colorEstado,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          actividad.titulo.isEmpty
                              ? actividad.tipoLabel
                              : actividad.titulo,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      _ActividadStatus(estado: actividad.estado),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 7,
                    runSpacing: 6,
                    children: [
                      _ActividadTag(
                        icon: Icons.agriculture_outlined,
                        label: actividad.tipoLabel,
                      ),
                      _ActividadPriority(prioridad: actividad.prioridad),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    actividad.descripcion,
                    style: const TextStyle(height: 1.35),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    fechaTexto,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (actividad.evidenciaRuta != null) ...[
                    const SizedBox(height: 10),
                    _EvidenciaPreview(ruta: actividad.evidenciaRuta!),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'done') onMarkAsDone?.call();
                if (value == 'delete') onDelete();
              },
              itemBuilder: (context) => [
                if (onMarkAsDone != null)
                  const PopupMenuItem(
                    value: 'done',
                    child: Text('Marcar realizada'),
                  ),
                const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActividadTag extends StatelessWidget {
  const _ActividadTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colors.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActividadPriority extends StatelessWidget {
  const _ActividadPriority({required this.prioridad});

  final PrioridadActividad prioridad;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = switch (prioridad) {
      PrioridadActividad.alta => colors.error,
      PrioridadActividad.media => const Color(0xFF9A6700),
      PrioridadActividad.baja => colors.primary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag_outlined, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            prioridad.label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActividadStatus extends StatelessWidget {
  const _ActividadStatus({required this.estado});

  final EstadoActividad estado;

  @override
  Widget build(BuildContext context) {
    final realizada = estado == EstadoActividad.realizada;
    final backgroundColor = realizada
        ? Theme.of(context).colorScheme.primaryContainer
        : Theme.of(context).colorScheme.tertiaryContainer;
    final foregroundColor = realizada
        ? Theme.of(context).colorScheme.onPrimaryContainer
        : Theme.of(context).colorScheme.onTertiaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        estado.label,
        style: TextStyle(color: foregroundColor, fontSize: 12),
      ),
    );
  }
}
