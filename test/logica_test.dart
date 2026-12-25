import 'package:box_estrella/logica.dart';
import 'package:flutter_test/flutter_test.dart';

void es(Object a, Object b, String que) => expect('$a', '$b', reason: que);

void main() {
  test('mensualidades, pagos y fases', () {
    es(
      clave(finDeMes(DateTime(2026, 12, 23))),
      '2027-01-22',
      'mes que cruza de año',
    );
    es(clave(finDeMes(DateTime(2027, 1, 31))), '2027-02-28', '31 ene 2027');
    es(clave(finDeMes(DateTime(2028, 1, 31))), '2028-02-29', '31 ene bisiesto');
    es(clave(finDeMes(DateTime(2027, 3, 1))), '2027-03-31', 'mes completo');
    final lv = {1, 2, 3, 4, 5};
    es(
      clave(finConReposicion(DateTime(2026, 12, 23), lv, {})),
      '2027-01-22',
      'sin cancelar',
    );
    es(
      clave(finConReposicion(DateTime(2026, 12, 23), lv, {'2026-12-25'})),
      '2027-01-25',
      'un viernes cancelado pasa al lunes',
    );
    es(
      clave(finConReposicion(DateTime(2026, 12, 23), lv, {'2026-12-26'})),
      '2027-01-22',
      'cancelar sábado no suma',
    );
    es(
      clave(
        finConReposicion(DateTime(2026, 12, 23), lv, {
          '2026-12-25',
          '2027-01-25',
        }),
      ),
      '2027-01-26',
      'reposición cancelada se recorre',
    );
    es(clave(finDeMeses(DateTime(2026, 12, 23), 3)), '2027-03-22', '3 meses');
    es(clave(finDeMeses(DateTime(2026, 11, 30), 3)), '2027-02-28', 'fin corto');
    es(
      clave(finDePeriodo(DateTime(2026, 12, 23), 'semana', 1)),
      '2026-12-29',
      'una semana',
    );
    es(
      clave(
        finConReposicion(DateTime(2026, 12, 23), lv, {
          '2026-12-25',
        }, periodo: 'semana'),
      ),
      '2026-12-30',
      'semana con festivo se recorre',
    );
    es(
      clave(finDePeriodo(DateTime(2026, 12, 23), 'semana', 2)),
      '2027-01-05',
      'dos semanas',
    );
    final viejo = Cargo.deJson({
      'concepto': 'Mensualidad',
      'precio': 400,
      'pagado': 0,
      'fecha': '2026-12-23',
      'mensualidad': true,
    });
    es('${viejo.periodo} ${viejo.cantidad}', 'mes 1', 'datos de la 1.0');
    final c = [
      Cargo(concepto: 'Guantes', precio: 600, fecha: '2026-12-24'),
      Cargo(
        concepto: 'Mensualidad',
        precio: 400,
        fecha: '2026-12-23',
        mensualidad: true,
      ),
    ];
    es(aplicarPago(c, 500), 0.0, 'abono sin cambio');
    es(c[1].pagado, 400.0, 'primero lo más antiguo');
    es(totalDeuda(c), 500.0, 'deuda');
    es(aplicarPago(c, 600), 100.0, 'cambio');
    final f = armarFases([Round(240, 0), Round(180, 60), Round(180, 60)], 10);
    es(f.map((x) => x.segundos).toList(), [10, 240, 180, 60, 180], 'fases');
  });

  test('historial de pagos: cambio, resto y anular', () {
    final c = [
      Cargo(concepto: 'Mensualidad', precio: 400, fecha: '2026-12-01'),
      Cargo(concepto: 'Agua', precio: 15, fecha: '2026-12-02'),
    ];
    final p1 = cobrar(c, 200, DateTime(2026, 12, 24, 18));
    es(p1.cambio, 0.0, 'sin cambio');
    es(p1.resta, 215.0, 'resta');
    final p2 = cobrar(c, 500, DateTime(2026, 12, 24, 19));
    es(p2.cambio, 285.0, 'cambio');
    es(p2.resta, 0.0, 'liquidado');
    es(p2.concepto, 'Mensualidad, Agua', 'conceptos');
    final copia = c.map((x) => Cargo.deJson(x.aJson())).toList();
    deshacerPago(copia, Pago.deJson(p2.aJson()));
    es(totalDeuda(copia), 215.0, 'al anular vuelve la deuda');
  });

  test('elige una voz en español', () {
    Map<String, String> v(
      String n,
      String l, [
      String red = '0',
      String f = '',
    ]) => {'name': n, 'locale': l, 'network_required': red, 'features': f};
    final voces = [
      v('en', 'en-US'),
      v('espana', 'es-ES'),
      v('mx-red', 'es-MX', '1'),
      v('mx', 'es-MX'),
      v('mx-falta', 'es-MX', '0', 'notInstalled'),
    ];
    es(vozEnEspanol(voces)!['name']!, 'mx', 'prefiere México sin internet');
    es('${vozEnEspanol([v('en', 'en-US')])}', 'null', 'sin español');
  });
}
