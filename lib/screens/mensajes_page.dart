import 'dart:async';

import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../data/chat_local_repository.dart';
import '../data/contactos_chat_local.dart';
import '../models/chat_local.dart';
import '../models/grupo_chat_parcela.dart';
import '../state/chat_parcelas_sync.dart';
import '../state/terreno_store.dart';
import '../theme/agrovida_motion.dart';
import '../widgets/app_section_header.dart';
import 'mensajes/chat_conversacion_page.dart';
import 'mensajes/observacion_campo_dialog.dart';
import 'mensajes/selector_contacto_chat.dart';

part 'mensajes/mensajes_observacion.dart';

class MensajesPage extends StatefulWidget {
  const MensajesPage({
    super.key,
    required this.authenticatedUser,
    required this.onOpenAccount,
    this.chatRepository,
    this.contactosLocal,
    this.onActualizarContactos,
    this.terrenoStore,
    this.chatParcelasSync,
  });

  final AuthenticatedUser authenticatedUser;
  final VoidCallback onOpenAccount;
  final ChatLocalRepository? chatRepository;
  final ContactosChatLocal? contactosLocal;
  final Future<String?> Function()? onActualizarContactos;
  final TerrenoStore? terrenoStore;
  final ChatParcelasSync? chatParcelasSync;

  @override
  State<MensajesPage> createState() => _MensajesPageState();
}

class _MensajesPageState extends State<MensajesPage> {
  final _busqueda = TextEditingController();
  String _query = '';
  bool _onlyUnread = false;
  bool _creandoObservacion = false;
  late Future<List<ConversacionLocal>> _consulta;

  ChatLocalRepository get _repository =>
      widget.chatRepository ?? ChatLocalRepository.instance;

  ContactoChat? get _cuenta => ContactoChat.desdeDatos(
    widget.authenticatedUser.publicId,
    widget.authenticatedUser.displayName,
  );

  ContactoChat? get _cuentaGrupo => ContactoChat.desdeDatos(
    widget.authenticatedUser.workerPublicId,
    widget.authenticatedUser.displayName,
  );

  @override
  void initState() {
    super.initState();
    _consulta = _listar();
  }

  @override
  void didUpdateWidget(covariant MensajesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authenticatedUser.publicId !=
            widget.authenticatedUser.publicId ||
        oldWidget.chatRepository != widget.chatRepository) {
      _busqueda.clear();
      _query = '';
      _onlyUnread = false;
      _consulta = _listar();
    }
  }

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<List<ConversacionLocal>> _listar() {
    final cuenta = _cuenta;
    return cuenta == null
        ? Future.value(const [])
        : _repository.listar(cuenta.publicId);
  }

  void _recargar() => setState(() {
    _consulta = _listar();
  });

  @override
  Widget build(BuildContext context) {
    final cuenta = _cuenta;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppSectionHeader(
            title: 'Mensajes',
            user: widget.authenticatedUser,
            onOpenAccount: widget.onOpenAccount,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('messages-search-field'),
                        controller: _busqueda,
                        onChanged: (value) => setState(() => _query = value),
                        decoration: const InputDecoration(
                          hintText: 'Buscar conversación',
                          prefixIcon: Icon(Icons.search_rounded),
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    if (widget.terrenoStore case final store?)
                      ListenableBuilder(
                        listenable: store,
                        builder: (context, _) => IconButton(
                          tooltip: 'Actualizar grupos de parcelas',
                          onPressed: store.cargando || store.sincronizando
                              ? null
                              : store.refrescar,
                          icon: const Icon(Icons.refresh),
                        ),
                      ),
                    if (cuenta != null)
                      IconButton(
                        key: const ValueKey('messages-new-conversation'),
                        tooltip: 'Nueva conversación',
                        onPressed: () => _nueva(cuenta),
                        icon: const Icon(Icons.person_add_alt_1_outlined),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _FilterPill(
                      key: const ValueKey('messages-filter-all'),
                      label: 'Todos',
                      selected: !_onlyUnread,
                      onTap: () => setState(() => _onlyUnread = false),
                    ),
                    const SizedBox(width: 8),
                    _FilterPill(
                      key: const ValueKey('messages-filter-unread'),
                      label: 'No leídos',
                      selected: _onlyUnread,
                      onTap: () => setState(() => _onlyUnread = true),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([widget.terrenoStore]),
              builder: (context, _) => FutureBuilder<List<ConversacionLocal>>(
                key: ValueKey(cuenta?.publicId),
                future: _consulta,
                builder: (context, snapshot) {
                  if (cuenta == null) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Vuelve a iniciar sesión para identificar tu cuenta en Mensajes.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  final filtro = _query.trim().toLowerCase();
                  final cuentaGrupo = _cuentaGrupo;
                  final grupos = _onlyUnread
                      ? const <GrupoChatParcela>[]
                      : _grupos(cuentaGrupo, filtro);
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData &&
                      grupos.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError && grupos.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'No se pudieron leer las conversaciones guardadas.',
                          ),
                          TextButton(
                            onPressed: _recargar,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    );
                  }
                  final conversaciones = _onlyUnread
                      ? const <ConversacionLocal>[]
                      : (snapshot.data ?? const <ConversacionLocal>[])
                            .where(
                              (item) => item.contacto.nombre
                                  .toLowerCase()
                                  .contains(filtro),
                            )
                            .toList(growable: false);
                  if (conversaciones.isEmpty && grupos.isEmpty) {
                    return _EmptyMessagesState(
                      hasSearch: filtro.isNotEmpty,
                      onlyUnread: _onlyUnread,
                      avisoGrupos: _avisoGrupos(cuentaGrupo),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: grupos.length + conversaciones.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      if (index < grupos.length) {
                        final grupo = grupos[index];
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            contentPadding: const EdgeInsets.fromLTRB(
                              12,
                              8,
                              8,
                              8,
                            ),
                            leading: const CircleAvatar(
                              child: Icon(Icons.groups_outlined),
                            ),
                            title: Text(
                              grupo.nombre,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            subtitle: Text(
                              'Grupo de parcela · ${grupo.miembros.length} integrantes',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget
                                        .authenticatedUser
                                        .puedeCrearObservaciones &&
                                    grupo.destinatarios.isNotEmpty)
                                  IconButton(
                                    key: ValueKey(
                                      'messages-create-observation-${grupo.publicId}',
                                    ),
                                    tooltip:
                                        'Crear observación en ${grupo.nombre}',
                                    onPressed: _creandoObservacion
                                        ? null
                                        : () => _crearObservacion(grupo),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                const Icon(Icons.chevron_right),
                              ],
                            ),
                            onTap: () => _abrirGrupo(grupo),
                          ),
                        );
                      }
                      final item = conversaciones[index - grupos.length];
                      final ultimo = item.mensajes.last;
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(
                            item.contacto.nombre,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            ultimo.esPropio(cuenta.publicId) &&
                                    !ultimo.entregado
                                ? 'Pendiente · ${ultimo.texto}'
                                : ultimo.texto,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              _abrir(cuenta, item.contacto, item.mensajes),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<GrupoChatParcela> _grupos(ContactoChat? cuenta, String filtro) {
    if (cuenta == null) return const [];
    final grupos = <String, GrupoChatParcela>{};
    for (final terreno in widget.terrenoStore?.terrenos ?? const []) {
      final grupo = GrupoChatParcela.paraTrabajador(
        terreno,
        cuenta,
        cuentaLogin: _cuenta,
      );
      if (grupo != null && grupo.nombre.toLowerCase().contains(filtro)) {
        grupos[grupo.publicId] = grupo;
      }
    }
    return grupos.values.toList(growable: false);
  }

  Future<void> _abrirGrupo(GrupoChatParcela grupo) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChatGrupoParcelaPage(
          grupo: grupo,
          cuenta: grupo.cuenta,
          sincronizacion: widget.chatParcelasSync,
        ),
      ),
    );
  }

  String? _avisoGrupos(ContactoChat? cuenta) {
    final store = widget.terrenoStore;
    if (store == null) return null;
    if (store.cargando || store.sincronizando) {
      return 'Actualizando grupos de parcelas…';
    }
    if (store.syncMessage case final error?) return error;
    if (store.error case final error?) return error;
    if (!widget.authenticatedUser.esAdministrador ||
        store.lastSyncedAt == null) {
      return null;
    }

    final usuarioId = ContactoChat.normalizarId(
      widget.authenticatedUser.publicId,
    );
    if (usuarioId != null &&
        usuarioId != cuenta?.publicId &&
        store.terrenos.any(
          (terreno) =>
              ContactoChat.normalizarId(terreno.creador?.publicId) == usuarioId,
        )) {
      return 'El UUID de login del creador debe venir en el campo creadoPor.';
    }
    if (store.terrenos.any(
      (terreno) =>
          ContactoChat.normalizarId(terreno.creador?.publicId) == null &&
          ContactoChat.normalizarId(terreno.creadoPorUsuarioPublicId) == null,
    )) {
      return 'Algunas parcelas llegaron sin información de su creador.';
    }
    return null;
  }

  Future<void> _nueva(ContactoChat cuenta) async {
    final usuario = widget.authenticatedUser;
    final directorio = widget.contactosLocal ?? ContactosChatLocal.instance;
    final contacto = await elegirContactoChat(
      context,
      cuenta: cuenta,
      leer: () =>
          directorio.leer(cuentaPublicId: cuenta.publicId, rol: usuario.role),
      actualizar: widget.onActualizarContactos,
    );
    if (!mounted ||
        contacto == null ||
        _cuenta?.publicId != cuenta.publicId ||
        widget.authenticatedUser.role != usuario.role) {
      return;
    }
    try {
      final conversaciones = await _consulta;
      if (!mounted || _cuenta?.publicId != cuenta.publicId) return;
      final anterior = conversaciones
          .where((item) => item.contacto.publicId == contacto.publicId)
          .firstOrNull;
      await _abrir(cuenta, contacto, anterior?.mensajes ?? const []);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudieron recuperar los mensajes guardados.'),
          ),
        );
      }
    }
  }

  Future<void> _abrir(
    ContactoChat cuenta,
    ContactoChat contacto,
    List<MensajeChat> mensajes,
  ) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChatConversacionPage(
          cuenta: cuenta,
          contacto: contacto,
          mensajes: mensajes,
          repository: _repository,
        ),
      ),
    );
    if (mounted && _cuenta?.publicId == cuenta.publicId) _recargar();
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      animationDuration: AgroVidaMotion.duration(context, AgroVidaMotion.state),
      color: selected ? colors.primary : colors.surface,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? colors.primary : colors.outline),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 9),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: selected ? colors.onPrimary : colors.onSurfaceVariant,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyMessagesState extends StatelessWidget {
  const _EmptyMessagesState({
    required this.hasSearch,
    required this.onlyUnread,
    this.avisoGrupos,
  });

  final bool hasSearch;
  final bool onlyUnread;
  final String? avisoGrupos;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final filtered = hasSearch || onlyUnread;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                filtered
                    ? Icons.search_off_rounded
                    : Icons.chat_bubble_outline_rounded,
                size: 31,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              filtered
                  ? 'No hay conversaciones que mostrar'
                  : 'Todavía no hay conversaciones',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              filtered
                  ? 'Prueba con otra búsqueda o cambia el filtro seleccionado.'
                  : avisoGrupos ??
                        'Elige un contacto para iniciar una conversación.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
