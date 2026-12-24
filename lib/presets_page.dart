import 'package:flutter/material.dart';

import 'comunes.dart';
import 'datos.dart';
import 'logica.dart';

class PresetsPage extends StatelessWidget {
  const PresetsPage({super.key});

  Future<void> _nuevo(BuildContext context) async {
    final n = await pedirTexto(context, 'Nombre del preset');
    if (n == null || n.trim().isEmpty) return;
    almacen.presets.add(Preset(nombre: n.trim(), rounds: [Round(180, 60)]));
    almacen.activo = almacen.presets.length - 1;
    almacen.guardar();
  }

  @override
  Widget build(BuildContext context) {
    final p = almacen.preset;
    final color = Theme.of(context).colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Titulo('Presets', sub: 'Arma cada round a tu gusto'),
        for (var i = 0; i < almacen.presets.length; i++)
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: i == almacen.activo ? color : Colors.transparent,
                width: 2,
              ),
            ),
            child: ListTile(
              title: Text(almacen.presets[i].nombre),
              subtitle: Text('${almacen.presets[i].rounds.length} rounds'),
              trailing: i == almacen.activo ? const Text('activo') : null,
              onTap: () {
                almacen.activo = i;
                almacen.guardar();
              },
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => _nuevo(context),
          icon: const Icon(Icons.add),
          label: const Text('Nuevo preset'),
        ),
        Etiqueta('Editar: ${p.nombre}'),
        for (var i = 0; i < p.rounds.length; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'ROUND ${i + 1}',
                          style: const TextStyle(
                            fontFamily: 'Oswald',
                            fontSize: 18,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Quitar round',
                        onPressed: p.rounds.length == 1
                            ? null
                            : () {
                                p.rounds.removeAt(i);
                                almacen.guardar();
                              },
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  Duracion('Tiempo', p.rounds[i].segundos, (v) {
                    p.rounds[i].segundos = v;
                    almacen.guardar();
                  }, minimo: 5),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Descanso después'),
                    value: p.rounds[i].descanso > 0,
                    onChanged: (v) {
                      p.rounds[i].descanso = v ? 60 : 0;
                      almacen.guardar();
                    },
                  ),
                  if (p.rounds[i].descanso > 0)
                    Duracion('Descanso', p.rounds[i].descanso, (v) {
                      p.rounds[i].descanso = v;
                      almacen.guardar();
                    }, minimo: 5),
                ],
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () {
            final u = p.rounds.last;
            p.rounds.add(Round(u.segundos, u.descanso));
            almacen.guardar();
          },
          icon: const Icon(Icons.add),
          label: const Text('Añadir round'),
        ),
        const Etiqueta('Opciones'),
        Duracion('Cuenta antes de empezar', p.preparacion, (v) {
          p.preparacion = v;
          almacen.guardar();
        }),
        Duracion('Aviso antes del final', p.aviso, (v) {
          p.aviso = v;
          almacen.guardar();
        }),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Sonido cada 30 segundos'),
          value: p.cada30,
          onChanged: (v) {
            p.cada30 = v;
            almacen.guardar();
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Combinaciones por voz'),
          subtitle: const Text('Las puedes editar en Ajustes'),
          value: p.combos,
          onChanged: (v) {
            p.combos = v;
            almacen.guardar();
          },
        ),
        if (p.combos)
          Duracion(
            'Una combinación cada',
            p.cadaCombo,
            (v) {
              p.cadaCombo = v;
              almacen.guardar();
            },
            minimo: 3,
            paso: 1,
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: () async {
                  final n = await pedirTexto(
                    context,
                    'Nombre del preset',
                    inicial: p.nombre,
                  );
                  if (n == null || n.trim().isEmpty) return;
                  p.nombre = n.trim();
                  almacen.guardar();
                },
                child: const Text('Cambiar nombre'),
              ),
            ),
            Expanded(
              child: TextButton(
                onPressed: almacen.presets.length == 1
                    ? null
                    : () async {
                        if (!await confirmar(
                          context,
                          '¿Borrar el preset "${p.nombre}"?',
                        ))
                          return;
                        almacen.presets.remove(p);
                        almacen.activo = 0;
                        almacen.guardar();
                      },
                child: const Text('Borrar preset'),
              ),
            ),
          ],
        ),
        const Text(
          'Los cambios se guardan solos.',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
