import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// En Android mantiene el timer sonando con la pantalla apagada
/// (ver ServicioTimer.kt). En la versión web no hace nada.
class SegundoPlano {
  static const _canal = MethodChannel('box_estrella/segundo_plano');

  static Future<void> iniciar() => _llamar('iniciar');
  static Future<void> detener() => _llamar('detener');

  static Future<void> _llamar(String metodo) async {
    if (kIsWeb) return;
    try {
      await _canal.invokeMethod<void>(metodo);
    } catch (e) {
      debugPrint('Segundo plano ($metodo): $e');
    }
  }
}
