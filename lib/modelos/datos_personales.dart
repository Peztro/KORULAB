import 'package:material_ui/material_ui.dart';

/// Fecha de nacimiento y género: lo que se pide al crear la cuenta.
///
/// La edad se calcula con la fecha (la base hace lo mismo, ver
/// supabase/migrations/20261217000000_nacimiento_y_korublog_korulab.sql).

/// Valores que guarda la base y cómo se muestran.
const opcionesGenero = {
  'female': 'Femenino',
  'male': 'Masculino',
  'non_binary': 'No binario',
  'unspecified': 'Prefiero no decirlo',
};

const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// "15 de marzo de 2012".
String fechaLarga(DateTime d) =>
    '${d.day} de ${_meses[d.month - 1]} de ${d.year}';

/// Años cumplidos en [hoy] (por defecto, ahora).
int edadEn(DateTime nacimiento, [DateTime? hoy]) {
  final h = hoy ?? DateTime.now();
  var edad = h.year - nacimiento.year;
  if (h.month < nacimiento.month ||
      (h.month == nacimiento.month && h.day < nacimiento.day)) {
    edad--;
  }
  return edad;
}

/// Edad razonable para una cuenta (de 4 a 100 años).
bool edadValida(DateTime nacimiento, [DateTime? hoy]) {
  final edad = edadEn(nacimiento, hoy);
  return edad >= 4 && edad <= 100;
}

/// "2012-03-15", como la guarda la base.
String fechaIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Calendario para elegir la fecha de nacimiento (empieza por el año).
Future<DateTime?> elegirFechaNacimiento(
  BuildContext context, {
  DateTime? inicial,
}) {
  final hoy = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: inicial ?? DateTime(hoy.year - 12, hoy.month, hoy.day),
    firstDate: DateTime(hoy.year - 100),
    lastDate: hoy,
    initialDatePickerMode: DatePickerMode.year,
    helpText: 'Fecha de nacimiento',
  );
}
