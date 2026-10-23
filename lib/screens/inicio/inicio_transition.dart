part of '../inicio_page.dart';

class _EntranceTransition extends StatelessWidget {
  const _EntranceTransition({
    required this.animation,
    required this.child,
    this.verticalOffset = 16,
  });

  final Animation<double> animation;
  final Widget child;
  final double verticalOffset;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final value = animation.value;
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, verticalOffset * (1 - value)),
            child: child,
          ),
        );
      },
    );
  }
}

Terreno? _latestTerrain(List<Terreno> terrains) {
  if (terrains.isEmpty) return null;

  return terrains.reduce(
    (current, candidate) =>
        candidate.creadoEn.isAfter(current.creadoEn) ? candidate : current,
  );
}

String _relativeDate(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final value = DateTime(date.year, date.month, date.day);
  final days = today.difference(value).inDays;

  if (days <= 0) return 'Hoy';
  if (days == 1) return 'Ayer';
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}';
}

String _firstName(String displayName) {
  final normalized = displayName.trim();
  if (normalized.isEmpty) return 'productor';
  return normalized.split(RegExp(r'\s+')).first;
}

String _formattedDate(DateTime date) {
  const weekdays = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];
  const months = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  return '${weekdays[date.weekday - 1]}, ${date.day} de '
      '${months[date.month - 1]} de ${date.year}';
}
