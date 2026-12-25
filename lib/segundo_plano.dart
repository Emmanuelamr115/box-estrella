import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// En Android mantiene el timer sonando con la pantalla apagada y muestra los
/// controles en las notificaciones (ver ServicioTimer.kt). En la versión web
/// no hace nada.
class SegundoPlano {
  static const _canal = MethodChannel('box_estrella/segundo_plano');

  /// Recibe los botones de la notificación: 'pausar', 'reanudar',
  /// 'anterior', 'siguiente' o 'reiniciar'.
  static void escuchar(void Function(String accion) alTocar) {
    if (kIsWeb) return;
    _canal.setMethodCallHandler((llamada) async {
      if (llamada.method == 'accion') alTocar('${llamada.arguments}');
    });
  }

  static Future<void> mostrar({
    required String titulo,
    required String texto,
    required bool corriendo,
    required int duracion, // milisegundos
    required int posicion,
  }) => _llamar('mostrar', {
    'titulo': titulo,
    'texto': texto,
    'corriendo': corriendo,
    'duracion': duracion,
    'posicion': posicion,
  });

  static Future<void> detener() => _llamar('detener');

  static Future<void> _llamar(String metodo, [Object? datos]) async {
    if (kIsWeb) return;
    try {
      await _canal.invokeMethod<void>(metodo, datos);
    } catch (e) {
      debugPrint('Segundo plano ($metodo): $e');
    }
  }
}
