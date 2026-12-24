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

/// Un cargo al alumno: semana(s), mes(es) o venta (vendas, agua, guantes...).
class Cargo {
  String concepto;
  double precio;
  double pagado;
  String fecha;
  bool mensualidad; // pago de clases (semanas o meses)
  String periodo; // 'mes' o 'semana'
  int cantidad;

  Cargo({
    required this.concepto,
    required this.precio,
    this.pagado = 0,
    required this.fecha,
    this.mensualidad = false,
    this.periodo = 'mes',
    this.cantidad = 1,
  });

  double get debe => precio - pagado;

  Map<String, dynamic> aJson() => {
    'concepto': concepto,
    'precio': precio,
    'pagado': pagado,
    'fecha': fecha,
    'mensualidad': mensualidad,
    'periodo': periodo,
    'cantidad': cantidad,
  };

  factory Cargo.deJson(Map<String, dynamic> j) => Cargo(
    concepto: j['concepto'] as String,
    precio: (j['precio'] as num).toDouble(),
    pagado: (j['pagado'] as num).toDouble(),
    fecha: j['fecha'] as String,
    mensualidad: j['mensualidad'] as bool? ?? false,
    periodo: j['periodo'] as String? ?? 'mes',
    cantidad: j['cantidad'] as int? ?? 1,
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
