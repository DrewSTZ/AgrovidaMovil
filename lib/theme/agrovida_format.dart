abstract final class AgroVidaFormat {
  static const _meses = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  static String fecha(DateTime instante) {
    final local = instante.toLocal();
    final mes = _meses[local.month - 1];
    final anio = local.year == DateTime.now().year ? '' : ' ${local.year}';
    return '${local.day} $mes$anio';
  }

  static String hora(DateTime instante) {
    final local = instante.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  static String fechaYHora(DateTime instante) =>
      '${fecha(instante)} · ${hora(instante)}';
}
