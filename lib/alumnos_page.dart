import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cobro.dart';
import 'comunes.dart';
import 'datos.dart';
import 'logica.dart';

class Estado {
  final DateTime? fin; // último día pagado
  final bool semanal; // su último pago fue por semana
  final int clases;
  final double deuda;
  Estado(this.fin, this.clases, this.deuda, {this.semanal = false});

  bool get vencida => fin != null && fin!.isBefore(soloDia(DateTime.now()));
  bool get porVencer => fin != null && !vencida && clases <= (semanal ? 1 : 3);
}

DateTime finDe(Cargo c) => finConReposicion(
  deClave(c.fecha),
  almacen.diasClase,
  almacen.cancelados,
  periodo: c.periodo,
  cantidad: c.cantidad,
);

Estado estadoDe(Alumno a) {
  final mens = a.cargos.where((c) => c.mensualidad).toList()
    ..sort((x, y) => x.fecha.compareTo(y.fecha));
  final deuda = totalDeuda(a.cargos);
  if (mens.isEmpty) return Estado(null, 0, deuda);
  // Si ya se cobró otro periodo por adelantado, se suman las clases.
  var clases = 0;
  for (final c in mens) {
    clases += clasesRestantes(
      DateTime.now(),
      deClave(c.fecha),
      finDe(c),
      almacen.diasClase,
      almacen.cancelados,
    );
  }
  final fin = mens.map(finDe).reduce((x, y) => x.isAfter(y) ? x : y);
  return Estado(fin, clases, deuda, semanal: mens.last.periodo == 'semana');
}

String textoClases(Estado e) =>
    e.vencida ? 'Vencida' : 'Quedan ${e.clases} clases';

(String, Color) resumen(Estado e) {
  if (e.deuda > 0) return ('Debe ${pesos(e.deuda)}', const Color(0xFFFF6B60));
  if (e.fin == null) return ('Sin pago de clases', Colors.white60);
  if (e.vencida) return ('Vencida', const Color(0xFFFF6B60));
  if (e.porVencer)
    return ('Quedan ${e.clases} clases', const Color(0xFFD9B25F));
  return ('Quedan ${e.clases} clases', const Color(0xFF7FD18B));
}

class AlumnosPage extends StatelessWidget {
  const AlumnosPage({super.key});

  Future<void> _nuevo(BuildContext context) async {
    final n = await pedirTexto(context, 'Nombre del alumno');
    if (n == null || n.trim().isEmpty) return;
    almacen.alumnos.add(
      Alumno(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        nombre: n.trim(),
      ),
    );
    almacen.guardar();
  }

  @override
  Widget build(BuildContext context) {
    final deudaTotal = almacen.alumnos.fold(
      0.0,
      (s, a) => s + totalDeuda(a.cargos),
    );
    final hoy = clave(DateTime.now());
    final cobradoHoy = almacen.alumnos
        .expand((a) => a.pagos)
        .where((p) => p.fecha.startsWith(hoy))
        .fold(0.0, (s, p) => s + p.abonado);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Titulo(
          'Alumnos',
          sub:
              '${almacen.alumnos.length} ${almacen.alumnos.length == 1 ? 'alumno' : 'alumnos'} · por cobrar ${pesos(deudaTotal)} · cobrado hoy ${pesos(cobradoHoy)}',
        ),
        for (final a in almacen.alumnos)
          Builder(
            builder: (context) {
              final e = estadoDe(a);
              final (texto, color) = resumen(e);
              return Card(
                child: ListTile(
                  title: Text(a.nombre),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        texto,
                        style: TextStyle(
                          fontSize: 16,
                          color: color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      // Aunque deba, también se ven sus clases.
                      if (e.deuda > 0 && e.fin != null)
                        Text(
                          textoClases(e),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => FichaAlumno(a.id)),
                  ),
                ),
              );
            },
          ),
        FilledButton.icon(
          onPressed: () => _nuevo(context),
          icon: const Icon(Icons.person_add),
          label: const Text('Agregar alumno'),
        ),
      ],
    );
  }
}

class FichaAlumno extends StatelessWidget {
  final String id;
  const FichaAlumno(this.id, {super.key});

  static const productos = [
    'Vendas',
    'Agua',
    'Bucal',
    'Guantes',
    'Sudadera',
    'Playera',
    'Otro',
  ];

  /// Pide cuánto dio el alumno, lo aplica y lo deja en el historial.
  Future<void> _pago(
    BuildContext context,
    Alumno a, {
    String cancelar = 'Cancelar',
  }) async {
    final deuda = totalDeuda(a.cargos);
    if (deuda <= 0) {
      mensaje(context, 'No debe nada. Primero cobra clases o una venta.');
      return;
    }
    final dio = await tecladoDinero(
      context,
      titulo: '¿Cuánto te da ${a.nombre}?',
      debe: deuda,
      boton: 'Guardar pago',
      cancelar: cancelar,
    );
    if (dio == null) return;
    final pago = cobrar(a.cargos, dio, DateTime.now());
    a.pagos.add(pago);
    almacen.guardar();
    if (context.mounted) await mostrarRecibo(context, pago);
  }

  Future<void> _mensualidad(BuildContext context, Alumno a) async {
    final p = await elegirPeriodo(
      context,
      porSemana: almacen.cuotaSemana,
      porMes: almacen.cuota,
    );
    if (p == null || !context.mounted) return;
    final semanal = p.periodo == 'semana';
    final concepto = p.cantidad > 1
        ? '${p.cantidad} ${semanal ? 'semanas' : 'meses'}'
        : (semanal ? 'Semana' : 'Mensualidad');

    // Propone empezar al día siguiente del periodo anterior, si sigue vigente.
    final e = estadoDe(a);
    final hoy = soloDia(DateTime.now());
    final sugerido = e.fin != null && !e.fin!.isBefore(hoy)
        ? sumarDias(e.fin!, 1)
        : hoy;
    final inicio = await showDatePicker(
      context: context,
      helpText: '¿Desde qué día cuenta?',
      initialDate: sugerido,
      firstDate: DateTime(2025),
      lastDate: DateTime(2040),
    );
    if (inicio == null) return;
    // Se recuerda el precio por unidad solo cuando se cobra una: si se cobran
    // varias puede ser con descuento.
    if (p.cantidad == 1 && p.precio > 0) {
      if (semanal) {
        almacen.cuotaSemana = p.precio;
      } else {
        almacen.cuota = p.precio;
      }
    }
    a.cargos.add(
      Cargo(
        concepto: concepto,
        precio: p.precio,
        fecha: clave(inicio),
        mensualidad: true,
        periodo: p.periodo,
        cantidad: p.cantidad,
      ),
    );
    almacen.guardar();
    if (context.mounted && p.precio > 0) {
      await _pago(context, a, cancelar: 'Paga después');
    }
  }

  Future<void> _venta(BuildContext context, Alumno a) async {
    var concepto = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final p in productos)
              ListTile(title: Text(p), onTap: () => Navigator.pop(context, p)),
          ],
        ),
      ),
    );
    if (concepto == null || !context.mounted) return;
    if (concepto == 'Otro') {
      concepto = await pedirTexto(context, '¿Qué se vendió?');
      if (concepto == null || concepto.trim().isEmpty || !context.mounted)
        return;
    }
    final precio = await tecladoDinero(
      context,
      titulo: 'Precio de $concepto',
      boton: 'Continuar',
    );
    if (precio == null) return;
    a.cargos.add(
      Cargo(
        concepto: concepto.trim(),
        precio: precio,
        fecha: clave(DateTime.now()),
      ),
    );
    almacen.guardar();
    if (context.mounted) await _pago(context, a, cancelar: 'Paga después');
  }

  Future<void> _whatsapp(BuildContext context, Alumno a) async {
    var tel = a.telefono.replaceAll(RegExp(r'\D'), '');
    if (tel.length == 10) tel = '52$tel'; // México
    if (tel.length < 11) {
      mensaje(context, 'Primero escribe su teléfono (10 dígitos).');
      return;
    }
    final e = estadoDe(a);
    var texto = 'Hola ${a.nombre}, te escribimos de Club de Box Estrella. ';
    if (e.deuda > 0)
      texto += 'Tienes un saldo pendiente de ${pesos(e.deuda)}. ';
    if (e.fin != null) {
      texto += e.vencida
          ? 'Tu pago de clases venció el ${fechaCorta(e.fin!)}.'
          : 'Tu pago de clases vence el ${fechaCorta(e.fin!)}.';
    }
    final ok = await launchUrl(
      Uri.https('wa.me', '/$tel', {'text': texto}),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) mensaje(context, 'No se pudo abrir WhatsApp.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final i = almacen.alumnos.indexWhere((x) => x.id == id);
      if (i < 0) return const Scaffold();
      final a = almacen.alumnos[i];
      final e = estadoDe(a);
      final (texto, color) = resumen(e);
      final cargos = [...a.cargos]..sort((x, y) => y.fecha.compareTo(x.fecha));

      return Scaffold(
        appBar: AppBar(title: Text(a.nombre)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              texto,
              style: TextStyle(
                fontFamily: 'Oswald',
                fontSize: 28,
                color: color,
              ),
            ),
            if (e.deuda > 0 && e.fin != null)
              Text(
                textoClases(e),
                style: const TextStyle(fontFamily: 'Oswald', fontSize: 28),
              ),
            if (e.fin != null) Text('Periodo hasta el ${fechaCorta(e.fin!)}'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: e.deuda > 0 ? () => _pago(context, a) : null,
              icon: const Icon(Icons.payments),
              label: Text(
                e.deuda > 0
                    ? 'El alumno da dinero (debe ${pesos(e.deuda)})'
                    : 'No debe nada',
              ),
            ),
            OutlinedButton(
              onPressed: () => _mensualidad(context, a),
              child: const Text('+ Cobrar semana o mes'),
            ),
            OutlinedButton(
              onPressed: () => _venta(context, a),
              child: const Text('+ Venta (vendas, agua, guantes...)'),
            ),
            OutlinedButton.icon(
              onPressed: () => _whatsapp(context, a),
              icon: const Icon(Icons.chat),
              label: const Text('Recordar por WhatsApp'),
            ),
            ListTile(
              title: const Text('Teléfono'),
              subtitle: Text(
                a.telefono.isEmpty ? 'Toca para agregarlo' : a.telefono,
              ),
              onTap: () async {
                final t = await pedirTexto(
                  context,
                  'Teléfono (10 dígitos)',
                  inicial: a.telefono,
                );
                if (t == null) return;
                a.telefono = t.trim();
                almacen.guardar();
              },
            ),
            const Etiqueta('Cobros (clases y ventas)'),
            for (final c in cargos)
              Card(
                child: ListTile(
                  title: Text('${c.concepto} · ${pesos(c.precio)}'),
                  subtitle: Text(
                    c.mensualidad
                        ? '${fechaCorta(deClave(c.fecha))} al ${fechaCorta(finDe(c))}'
                        : fechaCorta(deClave(c.fecha)),
                  ),
                  trailing: Text(
                    c.debe > 0 ? 'Debe ${pesos(c.debe)}' : 'Pagado',
                  ),
                  onLongPress: () async {
                    if (!await confirmar(
                      context,
                      '¿Borrar "${c.concepto}" de ${pesos(c.precio)}? '
                      'El historial de pagos se conserva.',
                    ))
                      return;
                    a.cargos.remove(c);
                    almacen.guardar();
                  },
                ),
              ),
            if (cargos.isNotEmpty)
              const Text(
                'Deja presionado un cobro para borrarlo.',
                style: TextStyle(color: Colors.white60),
              ),
            const Etiqueta('Historial de pagos'),
            if (a.pagos.isEmpty)
              const Text(
                'Aquí quedará cada vez que el alumno te dé dinero.',
                style: TextStyle(color: Colors.white60),
              ),
            for (final p in a.pagos.reversed)
              Card(
                child: ListTile(
                  title: Text(
                    'Dio ${pesos(p.dio)} · Cambio ${pesos(p.cambio)} · '
                    'Resta ${pesos(p.resta)}',
                  ),
                  subtitle: Text(
                    '${fechaHora(p.fecha)}\nAbonó ${pesos(p.abonado)}: ${p.concepto}',
                  ),
                  onLongPress: () async {
                    if (!await confirmar(
                      context,
                      '¿Anular este pago de ${pesos(p.abonado)}? '
                      'Volverá a aparecer como deuda.',
                    ))
                      return;
                    deshacerPago(a.cargos, p);
                    a.pagos.remove(p);
                    almacen.guardar();
                  },
                ),
              ),
            if (a.pagos.isNotEmpty)
              const Text(
                'Deja presionado un pago para anularlo si te equivocaste.',
                style: TextStyle(color: Colors.white60),
              ),
            TextButton(
              onPressed: () async {
                if (!await confirmar(
                  context,
                  '¿Borrar a ${a.nombre} y todo su historial?',
                ))
                  return;
                if (!context.mounted) return;
                Navigator.pop(context);
                almacen.alumnos.removeWhere((x) => x.id == id);
                almacen.guardar();
              },
              child: const Text('Borrar alumno'),
            ),
          ],
        ),
      );
    },
  );
}
