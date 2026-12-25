import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'datos.dart';
import 'logica.dart';

const eventos = {
  'cuenta': 'Preparación (tablas)',
  'inicio': 'Inicio de round',
  'aviso': 'Aviso: va a terminar',
  'fin': 'Fin de round',
  'treinta': 'Cada 30 segundos',
};
const _porDefecto = {
  'inicio': 'sonidos/inicio.wav',
  'aviso': 'sonidos/madera.wav',
  'fin': 'sonidos/fin.wav',
  'cuenta': 'sonidos/madera.wav',
  'treinta': 'sonidos/marca.wav',
};

/// Si suena música (Spotify, etc.) le baja el volumen, sin pausarla.
/// Se llama una vez al arrancar la app.
Future<void> prepararAudio() async {
  try {
    await AudioPlayer.global.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          contentType: AndroidContentType.sonification,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {AVAudioSessionOptions.mixWithOthers},
        ),
      ),
    );
  } catch (e) {
    debugPrint('No se pudo configurar el audio: $e');
  }
}

class Sonidos {
  // Un reproductor por evento para que no se corten entre sí.
  final _jugadores = <String, AudioPlayer>{};
  final _voz = FlutterTts();
  final _veces = <String, int>{};

  Map<String, String>? _vozElegida;

  /// Se asegura de hablar en español antes de cada frase: al arrancar la app
  /// el motor de voz puede no estar listo y se quedaba la voz en inglés.
  Future<void> _enEspanol() async {
    await _voz.setLanguage('es-MX');
    _vozElegida ??= vozEnEspanol(await _voz.getVoices as List? ?? []);
    if (_vozElegida != null) await _voz.setVoice(_vozElegida!);
    await _voz.setSpeechRate(0.45); // un poco más lenta que lo normal
  }

  /// Toca el sonido y termina cuando acaba de sonar.
  Future<void> tocar(String evento) async {
    final vez = _veces[evento] = (_veces[evento] ?? 0) + 1;
    try {
      final j = _jugadores.putIfAbsent(evento, () => AudioPlayer());
      await j.stop();
      final propio = almacen.sonidos[evento];
      final acabo = j.onPlayerComplete.first
          .then<void>((_) {})
          .timeout(const Duration(seconds: 15), onTimeout: () {});
      await j.play(
        propio != null
            ? BytesSource(base64Decode(propio.base64))
            : AssetSource(_porDefecto[evento]!),
      );
      await acabo;
      // Al detenerlo, la música recupera su volumen.
      if (_veces[evento] == vez) await j.stop();
    } catch (e) {
      debugPrint('No se pudo reproducir $evento: $e');
    }
  }

  Future<void> decir(String texto) async {
    try {
      try {
        await _enEspanol();
      } catch (e) {
        debugPrint('No se pudo elegir la voz en español: $e');
      }
      // focus: la música baja mientras habla y luego vuelve sola.
      await _voz.speak(texto, focus: true);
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
