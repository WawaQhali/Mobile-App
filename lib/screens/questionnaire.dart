import 'package:flutter/material.dart';

import '../data/cuestionario.dart';
import '../routes.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/shared.dart';

/// 07 · Cuestionario, paso 2 (US04, US05): `assets/preguntas.json` v1, una por pantalla.
/// Primero las 8 de riesgo (antes del modelo): un «Sí» va directo a emergencia.
/// Luego las 6 normales, que deciden la severidad entre leve y moderada. Si la posible
/// causa es «Un medicamento», se pide cuál fue antes de seguir (D44).
/// En pantalla NO se distingue el tipo (sin «Signo de alarma» ni «Síntomas», y el «Sí»
/// se ve igual en todas): leerlo puede asustar al papá o la mamá. El tipo solo se usa
/// por dentro, para mandar a emergencia y calcular la severidad.
class CuestionarioScreen extends StatefulWidget {
  const CuestionarioScreen({super.key});

  @override
  State<CuestionarioScreen> createState() => _CuestionarioScreenState();
}

class _CuestionarioScreenState extends State<CuestionarioScreen> {
  // Las 14 del cuestionario v1 y, al final, «¿Ves ronchas?» (D42, no se envía al backend).
  final _preguntas = Cuestionario.instancia.preguntasEnPantalla;
  int _i = 0;

  /// D44: después de elegir «Un medicamento» se pide cuál fue, antes de la siguiente pregunta.
  bool _pidiendoMedicamento = false;
  final _medicamento = TextEditingController();

  Episodio get _episodio => AppState.instance.episodio;

  @override
  void dispose() {
    _medicamento.dispose();
    super.dispose();
  }

  void _responder(Pregunta pregunta, Object valor) {
    final id = pregunta.id;
    if (pregunta.esRiesgo && valor == true) {
      AppState.instance.marcarAlarma(id);
      Navigator.pushNamed(context, Rutas.emergencia);
      return;
    }
    if (_episodio.alarma == id) _episodio.alarma = null; // volvió de emergencia y corrigió
    if (id == Cuestionario.preguntaRonchas.id) {
      _episodio.veRonchas = valor as String;
    } else {
      _episodio.respuestas[id] = valor;
    }

    if (Cuestionario.pideMedicamento(id, valor)) {
      _medicamento.text = _episodio.medicamento ?? '';
      setState(() => _pidiendoMedicamento = true);
      return;
    }
    if (id == Cuestionario.idDesencadenante) _episodio.medicamento = null; // cambió de causa
    _siguiente();
  }

  /// D44: guarda el nombre escrito (o null con «No recuerdo el nombre») y sigue.
  void _guardarMedicamento(String? nombre) {
    final limpio = nombre?.trim() ?? '';
    _episodio.medicamento = limpio.isEmpty ? null : limpio;
    FocusScope.of(context).unfocus();
    setState(() => _pidiendoMedicamento = false);
    _siguiente();
  }

  void _siguiente() {
    if (_i < _preguntas.length - 1) {
      setState(() => _i++);
    } else {
      Navigator.pushNamed(context, Rutas.analisis);
    }
  }

  void _atras() {
    if (_pidiendoMedicamento) {
      FocusScope.of(context).unfocus();
      setState(() => _pidiendoMedicamento = false); // vuelve a «¿Notaste algo que pudo causarlas?»
    } else if (_i > 0) {
      setState(() => _i--);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pregunta = _preguntas[_i];
    final elegida =
        pregunta.id == Cuestionario.preguntaRonchas.id ? _episodio.veRonchas : _episodio.respuestas[pregunta.id];

    return PopScope(
      canPop: _i == 0 && !_pidiendoMedicamento,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _atras();
      },
      child: Scaffold(
        body: PantallaScroll(
          children: [
            EncabezadoPaso(paso: 2, nombre: 'Preguntas', onVolver: _atras),
            const SizedBox(height: 22),
            Text(
              'Pregunta ${_i + 1} de ${_preguntas.length}',
              style: AppText.cuerpo(12.5, weight: FontWeight.w600, color: AppColors.textoSuave),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (_i + 1) / _preguntas.length,
                minHeight: 5,
                backgroundColor: AppColors.borde,
              ),
            ),
            const SizedBox(height: 30),
            if (_pidiendoMedicamento)
              ..._campoMedicamento()
            else
              ..._opciones(pregunta, elegida),
          ],
        ),
      ),
    );
  }

  List<Widget> _campoMedicamento() {
    final bordeBase = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.borde, width: 1.5),
    );
    return [
      Text('¿Qué medicamento le diste?', style: AppText.titulo(27)),
      const SizedBox(height: 10),
      Text(
        'Escribe el nombre como aparece en la caja o en la receta. Se lo mostraremos al médico en el resumen.',
        style: AppText.cuerpo(14, color: AppColors.textoSuave, height: 1.5),
      ),
      const SizedBox(height: 18),
      TextField(
        controller: _medicamento,
        autofocus: true,
        maxLength: Cuestionario.maxCaracteresMedicamento,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        style: AppText.cuerpo(16, weight: FontWeight.w600),
        onSubmitted: (texto) {
          if (texto.trim().isNotEmpty) _guardarMedicamento(texto);
        },
        decoration: InputDecoration(
          hintText: 'Por ejemplo: amoxicilina',
          hintStyle: AppText.cuerpo(16, color: AppColors.textoSuave),
          filled: true,
          fillColor: AppColors.superficie,
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          enabledBorder: bordeBase,
          border: bordeBase,
          focusedBorder: bordeBase.copyWith(borderSide: const BorderSide(color: AppColors.caramelo, width: 2)),
        ),
      ),
      const Spacer(),
      const SizedBox(height: 24),
      ValueListenableBuilder(
        valueListenable: _medicamento,
        builder: (context, valor, _) => BotonPrincipal(
          label: 'Continuar',
          onPressed: valor.text.trim().isEmpty ? null : () => _guardarMedicamento(valor.text),
        ),
      ),
      const SizedBox(height: 10),
      BotonSecundario(label: 'No recuerdo el nombre', onPressed: () => _guardarMedicamento(null)),
    ];
  }

  List<Widget> _opciones(Pregunta pregunta, Object? elegida) {
    return [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: Text(
          pregunta.texto,
          key: ValueKey(_i),
          style: AppText.titulo(pregunta.texto.length > 55 ? 23 : 27),
        ),
      ),
      const Spacer(),
      const SizedBox(height: 24),
      for (final (label, valor) in pregunta.botones) ...[
        _BotonOpcion(
          label: label,
          elegida: elegida == valor,
          onTap: () => _responder(pregunta, valor),
        ),
        const SizedBox(height: 12),
      ],
    ];
  }
}

class _BotonOpcion extends StatelessWidget {
  const _BotonOpcion({required this.label, required this.elegida, required this.onTap});

  final String label;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = elegida ? AppColors.sobreAccion : AppColors.tinta;
    final borde = elegida ? AppColors.tinta : AppColors.borde;

    return SizedBox(
      height: 60,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          backgroundColor: elegida ? AppColors.tinta : AppColors.superficie,
          side: BorderSide(color: borde, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: AppText.cuerpo(16, weight: FontWeight.w600),
        ),
        child: Text(label),
      ),
    );
  }
}
