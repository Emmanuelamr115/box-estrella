import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'logica.dart';

class Preset {
  String nombre;
  List<Round> rounds;
  int preparacion;
  int aviso;
  bool combos;
  int cadaCombo;
  bool cada30;

  Preset({
    required this.nombre,
    required this.rounds,
    this.preparacion = 10,
    this.aviso = 10,
    this.combos = false,
    this.cadaCombo = 8,
    this.cada30 = true,
  });

  Map<String, dynamic> aJson() => {
    'nombre': nombre,
    'rounds': rounds.map((r) => r.aJson()).toList(),
    'preparacion': preparacion,
    'aviso': aviso,
    'combos': combos,
    'cadaCombo': cadaCombo,
    'cada30': cada30,
  };

  factory Preset.deJson(Map<String, dynamic> j) => Preset(
    nombre: j['nombre'] as String,
    rounds: (j['rounds'] as List)
        .map((r) => Round.deJson(r as Map<String, dynamic>))
        .toList(),
    preparacion: j['preparacion'] as int,
    aviso: j['aviso'] as int,
    combos: j['combos'] as bool,
    cadaCombo: j['cadaCombo'] as int,
    cada30: j['cada30'] as bool? ?? true,
  );
}

class Dia {
  String rutina;
  String notas;
  List<String> fotos; // base64
  bool cancelado;
  Set<String> asistentes;

  Dia({
    this.rutina = '',
    this.notas = '',
    List<String>? fotos,
    this.cancelado = false,
    Set<String>? asistentes,
  }) : fotos = fotos ?? [],
       asistentes = asistentes ?? {};

  Map<String, dynamic> aJson() => {
    'rutina': rutina,
    'notas': notas,
    'fotos': fotos,
    'cancelado': cancelado,
    'asistentes': asistentes.toList(),
  };

  factory Dia.deJson(Map<String, dynamic> j) => Dia(
    rutina: j['rutina'] as String,
    notas: j['notas'] as String,
    fotos: (j['fotos'] as List).cast<String>().toList(),
    cancelado: j['cancelado'] as bool,
    asistentes: (j['asistentes'] as List).cast<String>().toSet(),
  );
}

class Alumno {
  String id;
  String nombre;
  String telefono;
  List<Cargo> cargos;
  List<Pago> pagos; // historial de dinero recibido

  Alumno({
    required this.id,
    required this.nombre,
    this.telefono = '',
    List<Cargo>? cargos,
    List<Pago>? pagos,
  }) : cargos = cargos ?? [],
       pagos = pagos ?? [];

  Map<String, dynamic> aJson() => {
    'id': id,
    'nombre': nombre,
    'telefono': telefono,
    'cargos': cargos.map((c) => c.aJson()).toList(),
    'pagos': pagos.map((p) => p.aJson()).toList(),
  };

  factory Alumno.deJson(Map<String, dynamic> j) => Alumno(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    telefono: j['telefono'] as String,
    cargos: (j['cargos'] as List)
        .map((c) => Cargo.deJson(c as Map<String, dynamic>))
        .toList(),
    pagos: (j['pagos'] as List? ?? [])
        .map((p) => Pago.deJson(p as Map<String, dynamic>))
        .toList(),
  );
}

class Sonido {
  String nombre;
  String base64;
  Sonido(this.nombre, this.base64);
}

/// Todo lo que guarda la app. Vive en el propio teléfono.
class Almacen extends ChangeNotifier {
  static const _llave = 'box_estrella_v1';

  late SharedPreferences _prefs;

  List<Preset> presets = [];
  int activo = 0;
  Map<String, Dia> dias = {};
  List<Alumno> alumnos = [];
  Set<int> diasClase = {1, 2, 3, 4, 5};
  double cuota = 400; // precio por mes
  double cuotaSemana = 100;
  bool voz = true; // la voz anuncia rounds y descansos
  int color = 0xFFD7261E;
  String? fondo; // base64
  Map<String, Sonido> sonidos = {}; // ver 'eventos' en sonidos.dart
  List<String> combinaciones = [
    'Jab, cross',
    'Jab, jab, cross',
    'Jab, cross, gancho',
    'Cross, gancho, cross',
    'Jab, uppercut, cross',
  ];
  String? aviso; // error de guardado para mostrar en pantalla

  Preset get preset {
    if (activo < 0 || activo >= presets.length) activo = 0;
    return presets[activo];
  }

  Set<String> get cancelados => {
    for (final e in dias.entries)
      if (e.value.cancelado) e.key,
  };

  Dia dia(DateTime d) => dias[clave(d)] ?? Dia();

  Dia editarDia(DateTime d) => dias.putIfAbsent(clave(d), () => Dia());

  Future<void> cargar() async {
    _prefs = await SharedPreferences.getInstance();
    final texto = _prefs.getString(_llave);
    if (texto != null) {
      try {
        _leer(jsonDecode(texto) as Map<String, dynamic>);
      } catch (e) {
        // No se pisa lo guardado: se aparta una copia.
        await _prefs.setString('${_llave}_danado', texto);
        aviso = 'No se pudieron leer los datos guardados.';
      }
    }
    if (presets.isEmpty) {
      presets = [
        Preset(
          nombre: 'Box clásico',
          rounds: List.generate(6, (_) => Round(180, 60)),
        ),
        Preset(
          nombre: 'Explosivo',
          rounds: List.generate(8, (_) => Round(30, 0)),
        ),
      ];
    }
  }

  Map<String, dynamic> aJson() => {
    'app': 'box_estrella',
    'version': 1,
    'presets': presets.map((p) => p.aJson()).toList(),
    'activo': activo,
    'dias': dias.map((k, v) => MapEntry(k, v.aJson())),
    'alumnos': alumnos.map((a) => a.aJson()).toList(),
    'diasClase': diasClase.toList(),
    'cuota': cuota,
    'cuotaSemana': cuotaSemana,
    'voz': voz,
    'color': color,
    'fondo': fondo,
    'sonidos': sonidos.map(
      (k, v) => MapEntry(k, {'nombre': v.nombre, 'datos': v.base64}),
    ),
    'combinaciones': combinaciones,
  };

  /// Primero convierte todo y solo al final lo asigna: si algo falla,
  /// no queda a medias.
  void _leer(Map<String, dynamic> j) {
    if (j['app'] != 'box_estrella') {
      throw const FormatException('No es un respaldo de Box Estrella');
    }
    final p = (j['presets'] as List)
        .map((e) => Preset.deJson(e as Map<String, dynamic>))
        .toList();
    if (p.isEmpty || p.any((x) => x.rounds.isEmpty)) {
      throw const FormatException('Respaldo sin presets');
    }
    final d = (j['dias'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, Dia.deJson(v as Map<String, dynamic>)),
    );
    final a = (j['alumnos'] as List)
        .map((e) => Alumno.deJson(e as Map<String, dynamic>))
        .toList();
    final s = (j['sonidos'] as Map<String, dynamic>).map(
      (k, v) =>
          MapEntry(k, Sonido(v['nombre'] as String, v['datos'] as String)),
    );
    final dc = (j['diasClase'] as List).cast<int>().toSet();
    final combos = (j['combinaciones'] as List).cast<String>().toList();
    final cuotaNueva = (j['cuota'] as num).toDouble();
    final cuotaSemanaNueva = (j['cuotaSemana'] as num?)?.toDouble() ?? 100;
    final vozNueva = j['voz'] as bool? ?? true;
    final colorNuevo = j['color'] as int;
    final fondoNuevo = j['fondo'] as String?;
    final activoNuevo = j['activo'] as int;

    presets = p;
    dias = d;
    alumnos = a;
    sonidos = s;
    diasClase = dc;
    combinaciones = combos;
    cuota = cuotaNueva;
    cuotaSemana = cuotaSemanaNueva;
    voz = vozNueva;
    color = colorNuevo;
    fondo = fondoNuevo;
    activo = activoNuevo;
  }

  /// Guarda y redibuja. Se llama después de cada cambio.
  Future<void> guardar() async {
    notifyListeners();
    try {
      final ok = await _prefs.setString(_llave, jsonEncode(aJson()));
      if (!ok) throw Exception('sin espacio');
      aviso = null;
    } catch (e) {
      aviso = 'No se pudo guardar (¿fotos o sonidos muy pesados?).';
      notifyListeners();
    }
  }

  String respaldo() => jsonEncode(aJson());

  Future<void> restaurar(String texto) async {
    _leer(jsonDecode(texto) as Map<String, dynamic>);
    await guardar();
  }
}

final almacen = Almacen();
