import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'datos.dart';
import 'logica.dart';
import 'segundo_plano.dart';
import 'sonidos.dart';

class TimerPage extends StatefulWidget {
  const TimerPage({super.key});

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> {
  Timer? _tic;
  List<Fase> _fases = [];
  int _i = 0;
  bool _corriendo = false;
  bool _enSesion = false;
  bool _terminado = false;
  bool _avisado = false;
  Duration _resta = Duration.zero;
  DateTime _finFase = DateTime.now();
  DateTime _siguienteCombo = DateTime.now();
  bool _cuentaHecha = false;
  Future<void>? _campanaFinal;
  int _ultimaMarca = 0;
  int _turno = 0; // cambia al pausar o cambiar de fase
  Preset? _preset; // el que se está corriendo

  @override
  void initState() {
    super.initState();
    SegundoPlano.escuchar(_accion);
  }

  /// Botones de la notificación.
  void _accion(String accion) {
    if (!mounted) return;
    switch (accion) {
      case 'pausar':
        if (_corriendo) _pausar();
      case 'reanudar':
        _iniciar();
      case 'siguiente':
        _saltar();
      case 'anterior':
        _anterior();
      case 'reiniciar':
        _reiniciar(quitarAviso: false);
    }
  }

  /// Pone al día la notificación con la fase actual.
  void _aviso() {
    final preset = _enSesion ? _preset! : almacen.preset;
    final fase = _enSesion ? _fases[_i] : null;
    final titulo = fase == null
        ? (_terminado ? '¡Terminado!' : 'Listo para empezar')
        : switch (fase.tipo) {
            TipoFase.preparacion => 'Prepárate',
            TipoFase.round =>
              'Round ${fase.round + 1} de ${preset.rounds.length}',
            TipoFase.descanso => 'Descanso',
          };
    final duracion = (fase?.segundos ?? 0) * 1000;
    SegundoPlano.mostrar(
      titulo: titulo,
      texto: 'Box Estrella · ${preset.nombre}',
      corriendo: _corriendo,
      duracion: duracion,
      posicion: (duracion - _resta.inMilliseconds).clamp(0, duracion).toInt(),
    );
  }

  @override
  void dispose() {
    _tic?.cancel();
    _pantalla(false);
    SegundoPlano.detener();
    super.dispose();
  }

  Future<void> _pantalla(bool encendida) async {
    try {
      await WakelockPlus.toggle(enable: encendida);
    } catch (_) {
      // Algunos navegadores no lo permiten.
    }
  }

  int get _segundos => (_resta.inMilliseconds / 1000).ceil();

  void _iniciar() {
    if (_corriendo) return;
    if (!_enSesion) {
      _preset = Preset.deJson(almacen.preset.aJson());
      _fases = armarFases(_preset!.rounds, _preset!.preparacion);
      if (_fases.isEmpty) return;
      _i = 0;
      _terminado = false;
      _enSesion = true;
      _empezarFase();
    }
    _finFase = DateTime.now().add(_resta);
    _siguienteCombo = DateTime.now().add(const Duration(seconds: 3));
    _tic = Timer.periodic(const Duration(milliseconds: 100), (_) => _avanzar());
    _pantalla(true);
    setState(() => _corriendo = true);
    _aviso();
  }

  void _pausar() {
    _tic?.cancel();
    _turno++;
    _resta = _finFase.difference(DateTime.now());
    sonidos.callar();
    _pantalla(false);
    setState(() => _corriendo = false);
    _aviso();
  }

  void _reiniciar({bool quitarAviso = true}) {
    _tic?.cancel();
    _turno++;
    sonidos.callar();
    _pantalla(false);
    setState(() {
      _corriendo = false;
      _enSesion = false;
      _terminado = false;
    });
    if (quitarAviso) {
      SegundoPlano.detener();
    } else {
      _aviso();
    }
  }

  /// Primero [antes] (la campana anterior), luego el efecto [evento] y al
  /// final la voz, para que no se encimen. Se corta si se pausa o cambia de fase.
  Future<void> _sonar({
    Future<void>? antes,
    String? evento,
    String? voz,
  }) async {
    final turno = _turno;
    bool vigente() => mounted && _turno == turno;
    if (antes != null) await antes;
    if (!vigente()) return;
    if (evento != null) await sonidos.tocar(evento);
    if (voz == null || !almacen.voz || !vigente()) return;
    // Un respiro entre el efecto y la voz para que no se mezclen.
    if (evento != null || antes != null) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    if (vigente()) await sonidos.decir(voz);
  }

  void _empezarFase() {
    final f = _fases[_i];
    _resta = Duration(seconds: f.segundos);
    _avisado = false;
    _cuentaHecha = false;
    _ultimaMarca = 0;
    _turno++;
    final antes = _campanaFinal;
    _campanaFinal = null;
    switch (f.tipo) {
      case TipoFase.preparacion:
        _sonar(evento: 'cuenta', voz: 'Prepárense');
      case TipoFase.round:
        _sonar(antes: antes, evento: 'inicio', voz: 'Ronda ${f.round + 1}');
      case TipoFase.descanso:
        _sonar(antes: antes, voz: 'Descanso');
    }
  }

  void _saltar() {
    if (!_enSesion) return;
    if (_i >= _fases.length - 1) return _terminar();
    setState(() {
      _i++;
      _empezarFase();
      _finFase = DateTime.now().add(_resta);
    });
    _aviso();
  }

  void _anterior() {
    if (!_enSesion) return;
    setState(() {
      if (_i > 0) _i--;
      _empezarFase();
      _finFase = DateTime.now().add(_resta);
    });
    _aviso();
  }

  void _terminar() {
    _tic?.cancel();
    _turno++;
    _pantalla(false);
    // Se espera a que suene la campana final antes de soltar el 2º plano.
    Future.delayed(const Duration(seconds: 8), () {
      if (mounted && _terminado) SegundoPlano.detener();
    });
    setState(() {
      _corriendo = false;
      _enSesion = false;
      _terminado = true;
    });
    _aviso();
  }

  void _avanzar() {
    final ahora = DateTime.now();
    var fase = _fases[_i];
    _resta = _finFase.difference(ahora);

    if (_resta <= Duration.zero) {
      final eraRound = fase.tipo == TipoFase.round;
      if (eraRound) _campanaFinal = sonidos.tocar('fin');
      if (_i >= _fases.length - 1) return _terminar();
      // El nuevo fin se calcula sobre el anterior para no acumular retraso.
      final finAnterior = _finFase;
      _i++;
      _empezarFase();
      _finFase = finAnterior.add(_resta);
      _resta = _finFase.difference(ahora);
      _aviso();
      _siguienteCombo = ahora.add(const Duration(seconds: 6));
    } else {
      final s = _segundos;
      final p = _preset!;
      if (fase.tipo == TipoFase.round) {
        if (!_avisado &&
            p.aviso > 0 &&
            fase.segundos > p.aviso &&
            s <= p.aviso) {
          _avisado = true;
          _sonar(evento: 'aviso', voz: '${p.aviso} segundos');
        }
        final pasados = fase.segundos - s;
        if (p.cada30 &&
            pasados >= 30 &&
            pasados ~/ 30 > _ultimaMarca &&
            s > p.aviso) {
          _ultimaMarca = pasados ~/ 30;
          sonidos.tocar('treinta');
          // Que la voz de una combinación no tape el pitido.
          final libre = ahora.add(const Duration(seconds: 2));
          if (_siguienteCombo.isBefore(libre)) _siguienteCombo = libre;
        }
        if (p.combos &&
            almacen.combinaciones.isNotEmpty &&
            s > p.aviso + 2 &&
            !ahora.isBefore(_siguienteCombo)) {
          _siguienteCombo = ahora.add(Duration(seconds: p.cadaCombo));
          sonidos.decir(
            almacen.combinaciones[Random().nextInt(
              almacen.combinaciones.length,
            )],
          );
        }
      } else if (s <= 3 && fase.segundos > 6 && !_cuentaHecha) {
        _cuentaHecha = true;
        sonidos.tocar('cuenta');
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final preset = _enSesion ? _preset! : almacen.preset;
    final color = Theme.of(context).colorScheme.primary;
    final fase = _enSesion ? _fases[_i] : null;

    var titulo = 'LISTO';
    if (_terminado) titulo = '¡TERMINADO!';
    if (fase != null) {
      titulo = switch (fase.tipo) {
        TipoFase.preparacion => 'PREPÁRATE',
        TipoFase.round => 'ROUND ${fase.round + 1} DE ${preset.rounds.length}',
        TipoFase.descanso => 'DESCANSO',
      };
    }
    final total = fase?.segundos ?? preset.rounds.first.segundos;
    final mostrar = fase == null ? (_terminado ? 0 : total) : _segundos;
    final avance = fase == null
        ? (_terminado ? 0.0 : 1.0)
        : (_resta.inMilliseconds / (total * 1000)).clamp(0.0, 1.0).toDouble();
    final siguiente = _enSesion && _i + 1 < _fases.length
        ? _fases[_i + 1]
        : null;

    return LayoutBuilder(
      builder: (context, c) {
        final lado = min(c.maxWidth * .82, c.maxHeight * .46);
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      Image.asset('assets/logo.png', width: 72, height: 72),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'CLUB DE BOX ESTRELLA',
                              style: TextStyle(
                                fontFamily: 'Oswald',
                                fontSize: 20,
                              ),
                            ),
                            Text(
                              'Preset: ${preset.nombre}',
                              style: const TextStyle(color: Color(0xFFD9B25F)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  titulo,
                  style: TextStyle(
                    fontFamily: 'Oswald',
                    fontSize: 28,
                    letterSpacing: 3,
                    color: color,
                  ),
                ),
                SizedBox(
                  width: lado,
                  height: lado,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: avance,
                        strokeWidth: 14,
                        color: fase?.tipo == TipoFase.descanso
                            ? const Color(0xFFD9B25F)
                            : color,
                        backgroundColor: Colors.white12,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: FittedBox(
                          child: Text(
                            reloj(mostrar),
                            style: const TextStyle(fontFamily: 'Oswald'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  siguiente == null
                      ? '${preset.rounds.length} rounds'
                      : 'Sigue: ${siguiente.tipo == TipoFase.descanso ? 'descanso' : 'round ${siguiente.round + 1}'} ${reloj(siguiente.segundos)}',
                  style: const TextStyle(color: Colors.white70),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.outlined(
                        tooltip: 'Reiniciar',
                        iconSize: 32,
                        onPressed: _reiniciar,
                        icon: const Icon(Icons.replay),
                      ),
                      const SizedBox(width: 24),
                      IconButton.filled(
                        tooltip: _corriendo ? 'Pausar' : 'Iniciar',
                        iconSize: 56,
                        onPressed: _corriendo ? _pausar : _iniciar,
                        icon: Icon(_corriendo ? Icons.pause : Icons.play_arrow),
                      ),
                      const SizedBox(width: 24),
                      IconButton.outlined(
                        tooltip: 'Saltar',
                        iconSize: 32,
                        onPressed: _corriendo ? _saltar : null,
                        icon: const Icon(Icons.skip_next),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
