part of '../diagnostico_page.dart';

void mostrarDiagnosticosGuardados(
  BuildContext context,
  DiagnosticosOffline repositorio,
) {
  Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => _DiagnosticosGuardadosPage(repositorio: repositorio),
    ),
  );
}

class _DiagnosticosGuardadosPage extends StatelessWidget {
  const _DiagnosticosGuardadosPage({required this.repositorio});

  final DiagnosticosOffline repositorio;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repositorio,
    builder: (context, _) {
      final guardados = repositorio.guardados;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Diagnósticos guardados'),
          actions: [
            IconButton(
              tooltip: 'Sincronizar pendientes',
              onPressed:
                  guardados.any(
                    (item) => item.estado == EstadoDiagnosticoLocal.pendiente,
                  )
                  ? repositorio.sincronizar
                  : null,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: repositorio.sincronizar,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (repositorio.aviso case final aviso?)
                  _ErrorCard(message: aviso),
                if (guardados.isEmpty)
                  const ListTile(
                    title: Text('Todavía no hay diagnósticos guardados.'),
                  ),
                for (final registro in guardados)
                  Card(
                    child: ListTile(
                      title: Text(registro.upload.diagnosis.title),
                      subtitle: Text(
                        '${_parcelaGuardada(registro)}\n${registro.estado.etiqueta}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => _DiagnosticoGuardadoDetalle(
                            repositorio: repositorio,
                            id: registro.id,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _DiagnosticoGuardadoDetalle extends StatelessWidget {
  const _DiagnosticoGuardadoDetalle({
    required this.repositorio,
    required this.id,
  });

  final DiagnosticosOffline repositorio;
  final String id;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Diagnóstico guardado')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: repositorio,
        builder: (context, _) {
          final registro = repositorio.obtener(id);
          if (registro == null) {
            return const Center(
              child: Text('El diagnóstico ya no está disponible.'),
            );
          }
          final foto = File(registro.upload.imagePath);
          final estado = registro.estado;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                _parcelaGuardada(registro),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(AgroVidaFormat.fechaYHora(registro.upload.capturedAt)),
              const SizedBox(height: 12),
              if (foto.existsSync())
                ExpandablePhoto(image: FileImage(foto))
              else
                const _ErrorCard(
                  message: 'La fotografía guardada ya no está disponible.',
                ),
              const SizedBox(height: 12),
              _DiagnosisResultCard(result: registro.upload.diagnosis),
              const SizedBox(height: 12),
              Text(
                estado.etiqueta,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (registro.detalle case final detalle?) Text(detalle),
              if (estado == EstadoDiagnosticoLocal.rechazado ||
                  estado == EstadoDiagnosticoLocal.porConfirmar)
                TextButton(
                  onPressed: () => _solicitarReenvio(context, estado),
                  child: const Text('Reintentar envío'),
                ),
            ],
          );
        },
      ),
    ),
  );

  Future<void> _solicitarReenvio(
    BuildContext context,
    EstadoDiagnosticoLocal estado,
  ) async {
    if (estado == EstadoDiagnosticoLocal.porConfirmar) {
      final autorizado = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Reenviar el diagnóstico?'),
          content: const Text(
            'El servidor pudo guardarlo durante el primer intento. Revisa el registro en el servidor antes de reenviar para evitar una copia.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Volver'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reenviar'),
            ),
          ],
        ),
      );
      if (autorizado != true) return;
    }
    await repositorio.reintentar(id);
  }
}

String _parcelaGuardada(DiagnosticoGuardado registro) =>
    registro.upload.parcelaNombre.isEmpty
    ? 'Parcela del diagnóstico'
    : registro.upload.parcelaNombre;
