import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// US19 · Reporte de errores (Crashlytics) y analítica de uso anónima (Analytics), D45.
///
/// Reglas de privacidad:
/// - Solo se registran los eventos de [Evento] (catálogo cerrado) con sus parámetros permitidos.
///   Los valores pasan por [Evento.limpiar]: textos cortos sin guiones, así que un UUID
///   (como el `installation_id`), una imagen en base64 o un texto libre no pasan.
/// - Nunca se envían imágenes, respuestas del cuestionario, edad, sexo, medicamento,
///   resultado del modelo, severidad, `installation_id` ni ubicación.
/// - Los errores llevan solo datos técnicos: pantalla, versión de la app y versión del modelo.
/// - El padre lo puede apagar en Ajustes. En modo depuración no se envía nada.
///
/// Si Firebase no está configurado (sin `google-services.json`, o en las pruebas), todo
/// queda en silencio: ninguna función falla.
enum Evento {
  /// El modelo clasificó una foto. No incluye la clase ni la confianza.
  clasificacionHecha('clasificacion_hecha', {'version_modelo', 'origen_modelo'}),

  /// El modelo devolvió NaN o valores fuera de rango.
  modeloSalidaInvalida('modelo_salida_invalida', {'version_modelo'}),

  /// Resultado de revisar el manifiesto: actualizado, alDia, sinConexion, rechazado o sinModelo.
  modeloRevisado('modelo_revisado', {'resultado'}),

  /// Las recomendaciones salieron del backend (`rag`) o del respaldo local (`local`).
  recomendacionesMostradas('recomendaciones_mostradas', {'origen'}),

  /// Se enviaron donaciones de la cola (sin contenido ni cantidad).
  donacionEnviada('donacion_enviada', {});

  const Evento(this.nombre, this.parametros);

  /// Nombre en Firebase: minúsculas y guion bajo, hasta 40 caracteres.
  final String nombre;

  /// Únicos parámetros que puede llevar.
  final Set<String> parametros;

  /// Valores permitidos: letras, números, punto y guion bajo, hasta 24 caracteres.
  static final valorPermitido = RegExp(r'^[A-Za-z0-9_.]{1,24}$');

  /// Quita los parámetros que no están en el catálogo y los valores que no cumplen el formato.
  Map<String, Object> limpiar(Map<String, String> datos) => {
    for (final e in datos.entries)
      if (parametros.contains(e.key) && valorPermitido.hasMatch(e.value)) e.key: e.value,
  };
}

abstract final class Telemetria {
  static bool _listo = false; // Firebase se inicializó
  static bool _activa = false; // y además está permitido enviar

  /// true si se está enviando a Firebase.
  static bool get activa => _activa;

  /// Pantalla actual (nombre de la ruta), para los reportes de error.
  static String pantalla = '';

  /// Al abrir la app. [permitida] es la preferencia guardada en Ajustes.
  static Future<void> iniciar({required bool permitida, required String versionApp}) async {
    try {
      await Firebase.initializeApp();
    } catch (error) {
      debugPrint('Telemetría: Firebase no está configurado ($error)');
      return;
    }
    _listo = true;
    try {
      // Nada de publicidad: solo la medición de uso.
      await FirebaseAnalytics.instance.setConsent(
        adStorageConsentGranted: false,
        adUserDataConsentGranted: false,
        adPersonalizationSignalsConsentGranted: false,
        analyticsStorageConsentGranted: true,
      );
      await activar(permitida);
      await FirebaseCrashlytics.instance.setCustomKey('version_app', versionApp);
    } catch (error) {
      debugPrint('Telemetría: no se pudo configurar ($error)');
    }

    final anterior = FlutterError.onError;
    FlutterError.onError = (detalles) {
      if (_activa) FirebaseCrashlytics.instance.recordFlutterFatalError(detalles);
      anterior?.call(detalles);
    };
    PlatformDispatcher.instance.onError = (error, pila) {
      if (!_activa) return false; // se deja el manejo por defecto
      FirebaseCrashlytics.instance.recordError(error, pila, fatal: true);
      return true;
    };
  }

  /// Desde Ajustes: prende o apaga el envío (Firebase guarda la preferencia).
  static Future<void> activar(bool permitida) async {
    if (!_listo) return;
    final enviar = permitida && !kDebugMode;
    try {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(enviar);
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(enviar);
      _activa = enviar;
    } catch (error) {
      debugPrint('Telemetría: no se pudo cambiar el envío ($error)');
    }
  }

  /// Registra un evento del catálogo. Los parámetros que no cumplen las reglas se descartan.
  static void evento(Evento evento, [Map<String, String> datos = const {}]) {
    final parametros = evento.limpiar(datos);
    if (!_activa) return;
    unawaited(
      FirebaseAnalytics.instance
          .logEvent(name: evento.nombre, parameters: parametros.isEmpty ? null : parametros)
          .catchError((Object _) {}),
    );
  }

  /// Versión del modelo que se está usando, para los reportes de error.
  static void fijarVersionModelo(String version) {
    if (!_activa || !Evento.valorPermitido.hasMatch(version)) return;
    unawaited(FirebaseCrashlytics.instance.setCustomKey('version_modelo', version).catchError((Object _) {}));
  }

  /// Un error que la app manejó pero que conviene ver. [motivo] es un texto fijo del código.
  static void errorNoFatal(Object error, StackTrace? pila, String motivo) {
    if (!_activa) return;
    unawaited(
      FirebaseCrashlytics.instance.recordError(error, pila, reason: motivo, fatal: false).catchError((Object _) {}),
    );
  }

  /// Prueba de aceptación de US19 (botón oculto en Ajustes). Devuelve false si no se envía.
  static bool forzarError() {
    if (!_activa) return false;
    errorNoFatal(StateError('Error de prueba de US19 (forzado desde Ajustes)'), StackTrace.current, 'prueba_us19');
    return true;
  }

  static void _cambioDePantalla(Route<dynamic>? ruta) {
    final nombre = ruta?.settings.name;
    if (nombre == null || !nombre.startsWith('/')) return; // diálogos y hojas: sin nombre
    pantalla = nombre;
    if (!_activa) return;
    unawaited(FirebaseCrashlytics.instance.setCustomKey('pantalla', nombre).catchError((Object _) {}));
    unawaited(FirebaseAnalytics.instance.logScreenView(screenName: nombre).catchError((Object _) {}));
  }

  /// Para `MaterialApp.navigatorObservers`.
  static final NavigatorObserver observador = _ObservadorPantallas();
}

class _ObservadorPantallas extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => Telemetria._cambioDePantalla(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => Telemetria._cambioDePantalla(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => Telemetria._cambioDePantalla(newRoute);
}
