import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'datos.dart';

const eventos = {
  'inicio': 'Inicio de round',
  'aviso': 'Aviso: va a terminar',
  'fin': 'Fin de round',
};
const _porDefecto = {
  'inicio': 'sonidos/campana.wav',
  'aviso': 'sonidos/madera.wav',
  'fin': 'sonidos/campana_triple.wav',
  'cuenta': 'sonidos/pitido.wav',
};

class Sonidos {
  // Un reproductor por evento para que no se corten entre sí.
  final _jugadores = <String, AudioPlayer>{};
  final _voz = FlutterTts();

  Future<void> tocar(String evento) async {
    try {
      final j = _jugadores.putIfAbsent(evento, () => AudioPlayer());
      await j.stop();
      final propio = almacen.sonidos[evento];
      await j.play(
        propio != null
            ? BytesSource(base64Decode(propio.base64))
            : AssetSource(_porDefecto[evento]!),
      );
    } catch (e) {
      debugPrint('No se pudo reproducir $evento: $e');
    }
  }

  Future<void> decir(String texto) async {
    try {
      await _voz.setLanguage('es-MX');
      await _voz.speak(texto);
    } catch (e) {
      debugPrint('No se pudo hablar: $e');
    }
  }

  Future<void> callar() async {
    try {
      for (final j in _jugadores.values) {
        await j.stop();
      }
      await _voz.stop();
    } catch (e) {
      debugPrint('No se pudo detener el audio: $e');
    }
  }
}

final sonidos = Sonidos();
