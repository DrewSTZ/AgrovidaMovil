part of 'chat_conversacion_page.dart';

class ChatGrupoParcelaPage extends StatefulWidget {
  const ChatGrupoParcelaPage({
    super.key,
    required this.grupo,
    required this.cuenta,
    this.sincronizacion,
  });

  final GrupoChatParcela grupo;
  final ContactoChat cuenta;
  final ChatParcelasSync? sincronizacion;

  @override
  State<ChatGrupoParcelaPage> createState() => _ChatGrupoParcelaPageState();
}

class _ChatGrupoParcelaPageState extends State<ChatGrupoParcelaPage> {
  final _texto = TextEditingController();
  late final _repository =
      widget.sincronizacion?.repositorio(widget.grupo.publicId) ??
      ChatLocalRepository(parcelaPublicId: widget.grupo.publicId);
  late Future<List<MensajeGrupoChat>> _consulta = _repository.listarGrupo(
    widget.cuenta.publicId,
  );
  late final _chat = ChatGrupoCercano(
    cuenta: widget.cuenta,
    parcelaPublicId: widget.grupo.publicId,
    integrantes: widget.grupo.destinatarios,
    repository: _repository,
  )..addListener(_recargar);
  bool _guardando = false;
  String? _error;

  List<ContactoChat> get _destinatarios => widget.grupo.destinatarios;

  @override
  void initState() {
    super.initState();
    if (widget.sincronizacion case final sincronizacion?) {
      sincronizacion.addListener(_recargar);
      unawaited(sincronizacion.abrir(widget.grupo.publicId));
    }
  }

  @override
  void dispose() {
    widget.sincronizacion?.removeListener(_recargar);
    widget.sincronizacion?.cerrar(widget.grupo.publicId);
    _chat.removeListener(_recargar);
    _chat.dispose();
    _texto.dispose();
    super.dispose();
  }

  void _recargar() {
    if (!mounted) return;
    setState(() {
      _consulta = _repository.listarGrupo(widget.cuenta.publicId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final hayDestinatarios = _destinatarios.isNotEmpty;
    final avisoSync = widget.sincronizacion?.aviso(widget.grupo.publicId);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.grupo.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${widget.grupo.miembros.length} integrantes',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Integrantes de la parcela',
            icon: const Icon(Icons.groups_outlined),
            onPressed: _mostrarIntegrantes,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (hayDestinatarios) _conexionGrupo(),
            Expanded(
              child: FutureBuilder<List<MensajeGrupoChat>>(
                future: _consulta,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: TextButton(
                        onPressed: _recargar,
                        child: const Text('Reintentar carga de mensajes'),
                      ),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final mensajes = snapshot.data!
                      .where((mensaje) => mensaje.observacion == null)
                      .toList(growable: false);
                  if (mensajes.isEmpty) {
                    return Center(
                      child: Text(
                        hayDestinatarios
                            ? 'Todavía no hay mensajes'
                            : 'Todavía no hay otros integrantes',
                      ),
                    );
                  }
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: mensajes.length,
                    itemBuilder: (context, index) {
                      final mensaje = mensajes[mensajes.length - index - 1];
                      final propio = mensaje.esPropio(widget.cuenta.publicId);
                      return _MensajeBurbuja(
                        texto: mensaje.texto,
                        creadoEn: mensaje.creadoEn,
                        propio: propio,
                        autor: propio ? null : mensaje.remitenteNombre,
                        confirmacion: propio ? _estado(mensaje) : null,
                      );
                    },
                  );
                },
              ),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (avisoSync != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Text(
                  avisoSync,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            _EscribirMensaje(
              texto: _texto,
              guardando: _guardando,
              habilitado: hayDestinatarios,
              onEnviar: _guardar,
            ),
          ],
        ),
      ),
    );
  }

  String _estado(MensajeGrupoChat mensaje) {
    if (mensaje.servidor != null) return 'Enviado por internet';
    final envios = mensaje.enviosCercanos;
    final confirmados = envios.where((envio) => envio.entregado).length;
    return confirmados == 0
        ? 'Pendiente'
        : '$confirmados de ${envios.length} por cercanía';
  }

  Future<void> _guardar() async {
    if (_guardando || _texto.text.trim().isEmpty) return;
    final sincronizacion = widget.sincronizacion;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final mensajes = await _repository.guardarGrupo(
        cuentaPublicId: widget.cuenta.publicId,
        destinatarios: _destinatarios,
        texto: _texto.text,
      );
      if (sincronizacion != null) unawaited(sincronizacion.sincronizar());
      if (!mounted) return;
      _texto.clear();
      _chat.agregarPendientes(mensajes);
    } on ArgumentError catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } on Exception {
      if (mounted) {
        setState(() => _error = 'No se pudo guardar el mensaje del grupo.');
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _mostrarIntegrantes() => showDialog<void>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Integrantes de la parcela'),
      children: [
        for (final miembro in widget.grupo.miembros)
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(miembro.nombre),
            subtitle: miembro.publicId == widget.grupo.creadorId
                ? const Text('Creador de la parcela')
                : null,
          ),
        if (widget.grupo.creadorId == null)
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: Text(
              'El servidor todavía no informó quién creó esta parcela.',
            ),
          ),
      ],
    ),
  );

  Widget _conexionGrupo() {
    final tema = Theme.of(context);
    final verificar = _chat.porVerificar;
    final conectados = _chat.conectados;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      color: tema.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Column(
          children: [
            if (verificar != null)
              Text(
                'Compara el código ${verificar.codigo} con ${verificar.contacto.nombre}.',
                textAlign: TextAlign.center,
              )
            else if (_chat.activo)
              Text(switch (conectados) {
                0 => 'Buscando integrantes de esta parcela cerca…',
                1 => '1 integrante conectado cerca',
                _ => '$conectados integrantes conectados cerca',
              }),
            if (_chat.aviso case final aviso?)
              Text(aviso, style: tema.textTheme.bodySmall),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                if (verificar != null) ...[
                  TextButton(
                    onPressed: () => verificar.verificar(false),
                    child: const Text('Rechazar'),
                  ),
                  FilledButton(
                    onPressed: () => verificar.verificar(true),
                    child: const Text('Coincide'),
                  ),
                ] else if (_chat.activo)
                  TextButton(
                    onPressed: _chat.detener,
                    child: const Text('Desconectar'),
                  )
                else
                  TextButton.icon(
                    onPressed: _chat.iniciar,
                    icon: const Icon(Icons.sensors),
                    label: const Text('Conectar cerca'),
                  ),
                if (_chat.requierePermisos)
                  TextButton(
                    onPressed: Geolocator.openAppSettings,
                    child: const Text('Abrir permisos'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
