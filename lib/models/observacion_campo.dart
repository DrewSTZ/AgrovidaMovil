enum CategoriaObservacionCampo {
  general('GENERAL', 'General'),
  sanidad('SANIDAD', 'Sanidad'),
  riego('RIEGO', 'Riego'),
  suelo('SUELO', 'Suelo'),
  cultivo('CULTIVO', 'Cultivo'),
  infraestructura('INFRAESTRUCTURA', 'Infraestructura'),
  otro('OTRO', 'Otro');

  const CategoriaObservacionCampo(this.codigo, this.nombre);

  final String codigo;
  final String nombre;
}

class ObservacionCampo {
  const ObservacionCampo({
    required this.parcelaPublicId,
    required this.titulo,
    required this.texto,
    required this.categoria,
    required this.requiereAtencion,
  });

  static const maximoTitulo = 150;
  static const maximoTexto = 2000;
  static final _caracteresInvalidos = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]');

  final String parcelaPublicId;
  final String titulo;
  final String texto;
  final CategoriaObservacionCampo categoria;
  final bool requiereAtencion;

  static String? validarTitulo(String? valor) =>
      _validar(valor, 'el título', maximoTitulo);
  static String? validarTexto(String? valor) =>
      _validar(valor, 'la descripción', maximoTexto);

  static String? _validar(String? valor, String campo, int maximo) {
    final texto = valor?.trim() ?? '';
    if (texto.isEmpty) return 'Escribe $campo.';
    if (texto.runes.length > maximo) return 'Usa hasta $maximo caracteres.';
    if (_caracteresInvalidos.hasMatch(texto)) {
      return 'Revisa los caracteres de $campo.';
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'parcelaPublicId': parcelaPublicId,
    'titulo': titulo,
    'texto': texto,
    'categoria': categoria.codigo,
    'requiereAtencion': requiereAtencion,
  };

  static ObservacionCampo? desdeJson(Object? datos, String parcelaPublicId) {
    if (datos is! Map) return null;
    final parcela = datos['parcelaPublicId'];
    final titulo = datos['titulo'];
    final texto = datos['texto'];
    final atencion = datos['requiereAtencion'];
    final categoria = CategoriaObservacionCampo.values
        .where((categoria) => categoria.codigo == datos['categoria'])
        .firstOrNull;
    if ((datos.containsKey('parcelaPublicId') && parcela != parcelaPublicId) ||
        titulo is! String ||
        texto is! String ||
        atencion is! bool ||
        categoria == null ||
        validarTitulo(titulo) != null ||
        validarTexto(texto) != null) {
      return null;
    }
    return ObservacionCampo(
      parcelaPublicId: parcelaPublicId,
      titulo: titulo.trim(),
      texto: texto.trim(),
      categoria: categoria,
      requiereAtencion: atencion,
    );
  }

  (String, String, String, CategoriaObservacionCampo, bool) get _campos =>
      (parcelaPublicId, titulo, texto, categoria, requiereAtencion);

  @override
  bool operator ==(Object other) =>
      other is ObservacionCampo && other._campos == _campos;

  @override
  int get hashCode => _campos.hashCode;
}
