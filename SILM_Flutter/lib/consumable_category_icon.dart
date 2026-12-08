import 'package:material_ui/material_ui.dart';

IconData consumableCategoryIcon(String name) {
  final lower = name.trim().toLowerCase();
  if (lower.contains('nozzle') ||
      lower.contains('boquilla') ||
      lower.contains('hotend') ||
      lower.contains('bloque') ||
      lower.contains('garganta')) {
    return Icons.hardware_rounded;
  } else if (lower.contains('alcohol') ||
      lower.contains('isoprop') ||
      lower.contains('pegamento') ||
      lower.contains('adhesivo') ||
      lower.contains('laca') ||
      lower.contains('resina') ||
      lower.contains('limpiador')) {
    return Icons.sanitizer_rounded;
  } else if (lower.contains('cuchilla') || lower.contains('despegue')) {
    return Icons.content_cut_rounded;
  } else if (lower.contains('cama') ||
      lower.contains('bed') ||
      lower.contains('pei') ||
      lower.contains('vidrio') ||
      lower.contains('placa') ||
      lower.contains('lamina')) {
    return Icons.crop_portrait_rounded;
  } else if (lower.contains('tubo') ||
      lower.contains('ptfe') ||
      lower.contains('bowden') ||
      lower.contains('manguera')) {
    return Icons.linear_scale_rounded;
  } else if (lower.contains('termistor') ||
      lower.contains('sensor') ||
      lower.contains('resistencia') ||
      lower.contains('cable') ||
      lower.contains('motor') ||
      lower.contains('placa base')) {
    return Icons.electric_bolt_rounded;
  } else if (lower.contains('ventilador') ||
      lower.contains('fan') ||
      lower.contains('cooler') ||
      lower.contains('disipador')) {
    return Icons.air_rounded;
  } else if (lower.contains('correa') ||
      lower.contains('polea') ||
      lower.contains('rodamiento') ||
      lower.contains('guia') ||
      lower.contains('husillo') ||
      lower.contains('tornillo')) {
    return Icons.settings_rounded;
  } else if (lower.contains('filtro') ||
      lower.contains('hepa') ||
      lower.contains('carbon')) {
    return Icons.filter_alt_outlined;
  } else if (lower.contains('espatula') ||
      lower.contains('pinza') ||
      lower.contains('alicates') ||
      lower.contains('llave') ||
      lower.contains('herramienta') ||
      lower.contains('calibrador')) {
    return Icons.handyman_rounded;
  }
  return Icons.build_circle_outlined;
}
