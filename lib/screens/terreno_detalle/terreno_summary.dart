part of '../terreno_detalle_page.dart';

class _TerrenoSummary extends StatelessWidget {
  const _TerrenoSummary({required this.terreno});

  final Terreno terreno;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.grid_view_outlined,
              size: 38,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    terreno.nombre,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text('Responsable: ${terreno.propietario}'),
                  const SizedBox(height: 3),
                  Text(
                    '${terreno.latitud.toStringAsFixed(6)}, '
                    '${terreno.longitud.toStringAsFixed(6)}',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
