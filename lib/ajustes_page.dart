import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'comunes.dart';
import 'datos.dart';
import 'logica.dart';
import 'sonidos.dart';

class AjustesPage extends StatelessWidget {
  const AjustesPage({super.key});

  static const colores = [
    0xFFD7261E,
    0xFFC99A2E,
    0xFF1F8A4C,
    0xFF2563C9,
    0xFF7C3AAD,
    0xFFD9480F,
  ];

  Future<void> _fondo(BuildContext context) async {
    const tipo = XTypeGroup(
      label: 'Imágenes',
      extensions: ['jpg', 'jpeg', 'png', 'webp'],
      mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
      uniformTypeIdentifiers: ['public.image'],
    );
    final f = await openFile(acceptedTypeGroups: [tipo]);
    if (f == null) return;
    final b = await f.readAsBytes();
    if (b.length > 1500000) {
      if (context.mounted) mensaje(context, 'La imagen pesa más de 1.5 MB.');
      return;
    }
    almacen.fondo = base64Encode(b);
    almacen.guardar();
  }

  Future<void> _sonido(BuildContext context, String evento) async {
    const tipo = XTypeGroup(
      label: 'Audio',
      extensions: ['mp3', 'wav', 'm4a', 'ogg'],
      mimeTypes: ['audio/*'],
      uniformTypeIdentifiers: ['public.audio'],
    );
    final f = await openFile(acceptedTypeGroups: [tipo]);
    if (f == null) return;
    final b = await f.readAsBytes();
    if (b.length > 1000000) {
      if (context.mounted)
        mensaje(
          context,
          'El audio pesa más de 1 MB. Recórtalo a pocos segundos.',
        );
      return;
    }
    almacen.sonidos[evento] = Sonido(f.name, base64Encode(b));
    almacen.guardar();
  }

  Future<void> _exportar() async {
    final nombre = 'respaldo-box-estrella-${clave(DateTime.now())}.json';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            utf8.encode(almacen.respaldo()),
            mimeType: 'application/json',
          ),
        ],
        fileNameOverrides: [nombre],
      ),
    );
  }

  Future<void> _importar(BuildContext context) async {
    final f = await openFile();
    if (f == null || !context.mounted) return;
    if (!await confirmar(
      context,
      'Se reemplazarán TODOS los datos actuales con los del respaldo. ¿Seguir?',
    )) {
      return;
    }
    try {
      await almacen.restaurar(utf8.decode(await f.readAsBytes()));
      if (context.mounted) mensaje(context, 'Respaldo restaurado.');
    } catch (e) {
      if (context.mounted)
        mensaje(context, 'Ese archivo no es un respaldo válido.');
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Titulo('Ajustes', sub: 'Hazla a tu estilo'),
      const Etiqueta('Días de clase'),
      Wrap(
        spacing: 8,
        children: [
          for (var d = 1; d <= 7; d++)
            FilterChip(
              label: Text(nombresDia[d - 1].substring(0, 3)),
              selected: almacen.diasClase.contains(d),
              onSelected: (v) {
                if (v) {
                  almacen.diasClase.add(d);
                } else {
                  almacen.diasClase.remove(d);
                }
                almacen.guardar();
              },
            ),
        ],
      ),
      const Etiqueta('Color del tema'),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (var i = 0; i < colores.length; i++)
            Semantics(
              label: 'Color ${i + 1}',
              button: true,
              child: InkWell(
                onTap: () {
                  almacen.color = colores[i];
                  almacen.guardar();
                },
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: Color(colores[i]),
                  child: almacen.color == colores[i]
                      ? const Icon(Icons.check, color: Colors.white)
                      : null,
                ),
              ),
            ),
        ],
      ),
      const Etiqueta('Fondo'),
      Card(
        child: ListTile(
          title: const Text('Foto de tu galería'),
          subtitle: Text(
            almacen.fondo == null ? 'Ahora: negro' : 'Ahora: tu foto',
          ),
          onTap: () => _fondo(context),
          trailing: almacen.fondo == null
              ? null
              : IconButton(
                  tooltip: 'Volver al negro',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    almacen.fondo = null;
                    almacen.guardar();
                  },
                ),
        ),
      ),
      const Etiqueta('Sonidos'),
      for (final e in eventos.entries)
        Card(
          child: ListTile(
            title: Text(e.value),
            subtitle: Text(
              almacen.sonidos[e.key]?.nombre ?? 'De box (incluido)',
            ),
            onTap: () => _sonido(context, e.key),
            leading: IconButton(
              tooltip: 'Escuchar',
              icon: const Icon(Icons.play_circle_outline),
              onPressed: () => sonidos.tocar(e.key),
            ),
            trailing: almacen.sonidos[e.key] == null
                ? const Icon(Icons.upload)
                : IconButton(
                    tooltip: 'Volver al incluido',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      almacen.sonidos.remove(e.key);
                      almacen.guardar();
                    },
                  ),
          ),
        ),
      const Etiqueta('Voz'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Voz que anuncia'),
        subtitle: const Text('Número de round, tiempo restante y descanso'),
        value: almacen.voz,
        onChanged: (v) {
          almacen.voz = v;
          almacen.guardar();
        },
      ),
      const Etiqueta('Combinaciones por voz'),
      Wrap(
        spacing: 8,
        children: [
          for (final c in almacen.combinaciones)
            InputChip(
              label: Text(c),
              onPressed: () => sonidos.decir(c),
              onDeleted: () {
                almacen.combinaciones.remove(c);
                almacen.guardar();
              },
            ),
          ActionChip(
            avatar: const Icon(Icons.add),
            label: const Text('Agregar'),
            onPressed: () async {
              final t = await pedirTexto(context, 'Nueva combinación');
              if (t == null || t.trim().isEmpty) return;
              almacen.combinaciones.add(t.trim());
              almacen.guardar();
            },
          ),
        ],
      ),
      const Etiqueta('Respaldo'),
      FilledButton.icon(
        onPressed: _exportar,
        icon: const Icon(Icons.save_alt),
        label: const Text('Guardar respaldo'),
      ),
      OutlinedButton.icon(
        onPressed: () => _importar(context),
        icon: const Icon(Icons.restore),
        label: const Text('Restaurar respaldo'),
      ),
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'Guarda el respaldo fuera del teléfono (Drive o WhatsApp a ti mismo), al menos una vez por semana. '
          'Contiene los datos de tus alumnos: no lo compartas con nadie más.',
          style: TextStyle(color: Colors.white60),
        ),
      ),
    ],
  );
}
