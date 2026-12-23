import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'datos.dart';
import 'logica.dart';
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
  int _ultimoPitido = -1;
  Preset? _preset; // el que se está corriendo

  @override
  void dispose() {
    _tic?.cancel();
    _pantalla(false);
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
  }

  void _pausar() {
    _tic?.cancel();
    _resta = _finFase.difference(DateTime.now());
    sonidos.callar();
    _pantalla(false);
    setState(() => _corriendo = false);
  }

  void _reiniciar() {
    _tic?.cancel();
    sonidos.callar();
    _pantalla(false);
    setState(() {
      _corriendo = false;
      _enSesion = false;
      _terminado = false;
    });
  }

  void _empezarFase({bool trasRound = false}) {
    final f = _fases[_i];
    _resta = Duration(seconds: f.segundos);
    _avisado = false;
    _ultimoPitido = -1;
    if (f.tipo == TipoFase.round) {
      if (trasRound) {
        // Sin descanso: deja que se oiga la campana final antes de la inicial.
        final indice = _i;
        Future.delayed(const Duration(milliseconds: 2200), () {
          if (mounted && _corriendo && _i == indice) sonidos.tocar('inicio');
        });
      } else {
        sonidos.tocar('inicio');
      }
    }
  }

  void _saltar() {
    if (!_enSesion) return;
    final eraRound = _fases[_i].tipo == TipoFase.round;
    if (_i >= _fases.length - 1) return _terminar();
    setState(() {
      _i++;
      _empezarFase(trasRound: eraRound);
      _finFase = DateTime.now().add(_resta);
    });
  }

  void _terminar() {
    _tic?.cancel();
    _pantalla(false);
    setState(() {
      _corriendo = false;
      _enSesion = false;
      _terminado = true;
    });
  }

  void _avanzar() {
    final ahora = DateTime.now();
    var fase = _fases[_i];
    _resta = _finFase.difference(ahora);

    if (_resta <= Duration.zero) {
      final eraRound = fase.tipo == TipoFase.round;
      if (eraRound) sonidos.tocar('fin');
      if (_i >= _fases.length - 1) return _terminar();
      // El nuevo fin se calcula sobre el anterior para no acumular retraso.
      final finAnterior = _finFase;
      _i++;
      _empezarFase(trasRound: eraRound);
      _finFase = finAnterior.add(_resta);
      _siguienteCombo = ahora.add(const Duration(seconds: 3));
    } else {
      final s = _segundos;
      final p = _preset!;
      if (fase.tipo == TipoFase.round) {
        if (!_avisado &&
            p.aviso > 0 &&
            fase.segundos > p.aviso &&
            s <= p.aviso) {
          _avisado = true;
          sonidos.tocar('aviso');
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
      } else if (s <= 3 && s != _ultimoPitido) {
        _ultimoPitido = s;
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
