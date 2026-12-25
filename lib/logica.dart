// Lógica pura (sin Flutter): fechas, mensualidades, pagos y fases del timer.

DateTime soloDia(DateTime d) => DateTime(d.year, d.month, d.day);

String clave(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime deClave(String s) => DateTime.parse(s);

/// Suma días de calendario (sin problemas con cambios de horario).
DateTime sumarDias(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Último día de [n] meses pagados a partir de [inicio].
/// Respeta meses de 28, 29, 30 y 31 días (años bisiestos incluidos).
DateTime finDeMeses(DateTime inicio, int n) {
  final diasDestino = DateTime(inicio.year, inicio.month + n + 1, 0).day;
  if (inicio.day > diasDestino) {
    return DateTime(inicio.year, inicio.month + n, diasDestino);
  }
  return DateTime(inicio.year, inicio.month + n, inicio.day - 1);
}

DateTime finDeMes(DateTime inicio) => finDeMeses(inicio, 1);

/// Último día del periodo pagado: [cantidad] semanas ('semana') o meses ('mes').
DateTime finDePeriodo(DateTime inicio, String periodo, int cantidad) =>
    periodo == 'semana'
    ? sumarDias(inicio, 7 * cantidad - 1)
    : finDeMeses(inicio, cantidad);

bool esDiaDeClase(DateTime d, Set<int> diasClase, Set<String> cancelados) =>
    diasClase.contains(d.weekday) && !cancelados.contains(clave(d));

/// Fin real del periodo pagado: por cada día de clase cancelado dentro del
/// periodo se agrega el siguiente día de clase.
DateTime finConReposicion(
  DateTime inicio,
  Set<int> diasClase,
  Set<String> cancelados, {
  String periodo = 'mes',
  int cantidad = 1,
}) {
  var fin = finDePeriodo(inicio, periodo, cantidad);
  if (diasClase.isEmpty) return fin;
  var pendientes = 0;
  for (var d = inicio; !d.isAfter(fin); d = sumarDias(d, 1)) {
    if (diasClase.contains(d.weekday) && cancelados.contains(clave(d))) {
      pendientes++;
    }
  }
  while (pendientes > 0) {
    fin = sumarDias(fin, 1);
    if (esDiaDeClase(fin, diasClase, cancelados)) pendientes--;
  }
  return fin;
}

/// Días de clase que quedan entre hoy (incluido) y [fin].
int clasesRestantes(
  DateTime hoy,
  DateTime inicio,
  DateTime fin,
  Set<int> diasClase,
  Set<String> cancelados,
) {
  var d = soloDia(hoy);
  if (d.isBefore(inicio)) d = inicio;
  var n = 0;
  for (; !d.isAfter(fin); d = sumarDias(d, 1)) {
    if (esDiaDeClase(d, diasClase, cancelados)) n++;
  }
  return n;
}

/// De las voces del teléfono, la mejor en español que ya esté descargada.
/// Sin esto, algunos teléfonos leen las frases con la voz en inglés.
Map<String, String>? vozEnEspanol(List<dynamic> voces) {
  const preferidas = ['es-mx', 'es-us', 'es-419', 'es-es'];
  int orden(Map<String, String> v) {
    final i = preferidas.indexOf(v['locale']!.toLowerCase());
    return (i < 0 ? preferidas.length : i) * 2 +
        (v['network_required'] == '1' ? 1 : 0);
  }

  final espanol = [
    for (final v in voces)
      if (v is Map &&
          v['name'] != null &&
          '${v['locale']}'.toLowerCase().startsWith('es') &&
          !'${v['features']}'.contains('notInstalled'))
        v.map((k, x) => MapEntry('$k', '$x')),
  ]..sort((a, b) => orden(a).compareTo(orden(b)));
  if (espanol.isEmpty) return null;
  return {'name': espanol.first['name']!, 'locale': espanol.first['locale']!};
}

/// Un pago recibido: cuánto dio el alumno, el cambio y lo que quedó debiendo.
class Pago {
  final String fecha; // fecha y hora (ISO)
  final double dio;
  final double cambio;
  final double resta;
  final Map<String, double> abonos; // id del cargo -> cantidad abonada
  final String concepto;

  Pago({
    required this.fecha,
    required this.dio,
    required this.cambio,
    required this.resta,
    required this.abonos,
    required this.concepto,
  });

  double get abonado => dio - cambio;

  Map<String, dynamic> aJson() => {
    'fecha': fecha,
    'dio': dio,
    'cambio': cambio,
    'resta': resta,
    'abonos': abonos,
    'concepto': concepto,
  };

  factory Pago.deJson(Map<String, dynamic> j) => Pago(
    fecha: j['fecha'] as String,
    dio: (j['dio'] as num).toDouble(),
    cambio: (j['cambio'] as num).toDouble(),
    resta: (j['resta'] as num).toDouble(),
    abonos: (j['abonos'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, (v as num).toDouble()),
    ),
    concepto: j['concepto'] as String,
  );
}

/// Aplica el pago a los cargos y regresa el registro para el historial.
Pago cobrar(List<Cargo> cargos, double dio, DateTime ahora) {
  final antes = {for (final c in cargos) c: c.pagado};
  final cambio = aplicarPago(cargos, dio);
  final abonos = <String, double>{};
  final conceptos = <String>[];
  for (final c in cargos) {
    final abono = ((c.pagado - antes[c]!) * 100).round() / 100;
    if (abono > 0) {
      abonos[c.id] = abono;
      conceptos.add(c.concepto);
    }
  }
  return Pago(
    fecha: ahora.toIso8601String(),
    dio: dio,
    cambio: cambio,
    resta: (totalDeuda(cargos) * 100).round() / 100,
    abonos: abonos,
    concepto: conceptos.join(', '),
  );
}

/// Deshace un pago capturado por error: los cargos vuelven a deberse.
void deshacerPago(List<Cargo> cargos, Pago p) {
  for (final c in cargos) {
    final abono = p.abonos[c.id];
    if (abono == null) continue;
    final nuevo = ((c.pagado - abono) * 100).round() / 100;
    c.pagado = nuevo < 0 ? 0 : nuevo;
  }
}

int _serie = 0;
String _nuevoId() => '${DateTime.now().microsecondsSinceEpoch}-${_serie++}';

/// Un cargo al alumno: semana(s), mes(es) o venta (vendas, agua, guantes...).
class Cargo {
  String concepto;
  double precio;
  double pagado;
  String fecha;
  bool mensualidad; // pago de clases (semanas o meses)
  String periodo; // 'mes' o 'semana'
  int cantidad;
  final String id;

  Cargo({
    required this.concepto,
    required this.precio,
    this.pagado = 0,
    required this.fecha,
    this.mensualidad = false,
    this.periodo = 'mes',
    this.cantidad = 1,
    String? id,
  }) : id = id ?? _nuevoId();

  double get debe => precio - pagado;

  Map<String, dynamic> aJson() => {
    'concepto': concepto,
    'precio': precio,
    'pagado': pagado,
    'fecha': fecha,
    'mensualidad': mensualidad,
    'periodo': periodo,
    'cantidad': cantidad,
    'id': id,
  };

  factory Cargo.deJson(Map<String, dynamic> j) => Cargo(
    concepto: j['concepto'] as String,
    precio: (j['precio'] as num).toDouble(),
    pagado: (j['pagado'] as num).toDouble(),
    fecha: j['fecha'] as String,
    mensualidad: j['mensualidad'] as bool? ?? false,
    periodo: j['periodo'] as String? ?? 'mes',
    cantidad: j['cantidad'] as int? ?? 1,
    id: j['id'] as String?,
  );
}

double totalDeuda(List<Cargo> cargos) =>
    cargos.fold(0.0, (suma, c) => suma + c.debe);

/// Aplica [recibido] a los cargos más antiguos primero. Regresa el cambio.
double aplicarPago(List<Cargo> cargos, double recibido) {
  var resto = (recibido * 100).round();
  final orden = [...cargos]..sort((a, b) => a.fecha.compareTo(b.fecha));
  for (final c in orden) {
    final debe = (c.debe * 100).round();
    if (debe <= 0 || resto <= 0) continue;
    final abono = resto < debe ? resto : debe;
    c.pagado = ((c.pagado * 100).round() + abono) / 100;
    resto -= abono;
  }
  return resto / 100;
}

class Round {
  int segundos;
  int descanso; // 0 = sin descanso después de este round

  Round(this.segundos, this.descanso);

  Map<String, dynamic> aJson() => {'s': segundos, 'd': descanso};

  factory Round.deJson(Map<String, dynamic> j) =>
      Round(j['s'] as int, j['d'] as int);
}

enum TipoFase { preparacion, round, descanso }

class Fase {
  final TipoFase tipo;
  final int segundos;
  final int round; // 0..n-1
  Fase(this.tipo, this.segundos, this.round);
}

/// El descanso del último round se omite: ahí termina el entrenamiento.
List<Fase> armarFases(List<Round> rounds, int preparacion) => [
  if (preparacion > 0) Fase(TipoFase.preparacion, preparacion, 0),
  for (var i = 0; i < rounds.length; i++) ...[
    Fase(TipoFase.round, rounds[i].segundos, i),
    if (rounds[i].descanso > 0 && i < rounds.length - 1)
      Fase(TipoFase.descanso, rounds[i].descanso, i),
  ],
];

String reloj(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
