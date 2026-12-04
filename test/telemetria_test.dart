import 'package:flutter_test/flutter_test.dart';
import 'package:wawa_qhali/services/telemetria.dart';

/// US19, escenario 02: ningún evento puede llevar imágenes, respuestas ni datos personales.
void main() {
  // Palabras que no pueden aparecer en el nombre de un evento ni de un parámetro.
  const prohibidas = [
    'foto', 'imagen', 'respuesta', 'pregunta', 'edad', 'sexo', 'installation', 'usuario',
    'nombre_', 'medicamento', 'lat', 'lon', 'ubicacion', 'gps', 'clase', 'confianza', 'severidad',
  ];

  test('el catálogo no tiene eventos ni parámetros con datos personales o clínicos', () {
    for (final e in Evento.values) {
      for (final texto in [e.nombre, ...e.parametros]) {
        for (final p in prohibidas) {
          expect(texto.contains(p), isFalse, reason: '«$texto» (${e.name}) contiene «$p»');
        }
      }
    }
  });

  test('los nombres cumplen las reglas de Firebase', () {
    final formato = RegExp(r'^[a-z][a-z0-9_]{0,39}$');
    for (final e in Evento.values) {
      expect(formato.hasMatch(e.nombre), isTrue, reason: e.nombre);
      expect(e.nombre.startsWith('firebase_') || e.nombre.startsWith('google_'), isFalse);
      for (final p in e.parametros) {
        expect(formato.hasMatch(p), isTrue, reason: p);
      }
    }
    expect(Evento.values.map((e) => e.nombre).toSet().length, Evento.values.length);
  });

  test('se descartan los parámetros fuera del catálogo', () {
    final limpio = Evento.clasificacionHecha.limpiar({
      'version_modelo': '1.1.1',
      'origen_modelo': 'descargado',
      'clase': 'compatible',
      'edad': '3',
    });
    expect(limpio, {'version_modelo': '1.1.1', 'origen_modelo': 'descargado'});
  });

  test('no pasan un UUID, un base64 ni un texto libre', () {
    const uuid = '3f6c1a2e-9b4d-4c8e-a1f2-0d9e8b7c6a5f';
    for (final valor in [uuid, 'iVBORw0KGgoAAAANSUhEUgAA+/=', 'tiene ronchas en el brazo', '']) {
      expect(Evento.modeloRevisado.limpiar({'resultado': valor}), isEmpty, reason: valor);
    }
    expect(Evento.modeloRevisado.limpiar({'resultado': 'sinConexion'}), {'resultado': 'sinConexion'});
  });

  test('sin Firebase, la telemetría no hace nada ni falla', () {
    expect(Telemetria.activa, isFalse);
    Telemetria.evento(Evento.donacionEnviada);
    Telemetria.fijarVersionModelo('1.1.1');
    Telemetria.errorNoFatal(StateError('x'), null, 'prueba');
    expect(Telemetria.forzarError(), isFalse);
  });
}
