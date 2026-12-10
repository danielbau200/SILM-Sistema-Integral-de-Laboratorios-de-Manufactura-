import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'consumable_category_icon.dart';
import 'theme.dart';

// ============================================================================
// CONSTANTES DE COLOR Y ESTILO DEL REDISEÑO "LISTA TIPO AJUSTES"
// ============================================================================

class AnalyticsPalette {
  static bool get isDark => isVoxelDarkMode;

  static Color get background => isDark ? bgBase : const Color(0xFFF7F8FA);
  static Color get cardBg => isDark ? surfaceCard : const Color(0xFFFFFFFF);
  static Color get border => isDark ? borderSubtle : const Color(0xFFE6E8EE);
  static Color get textPrimary =>
      isDark ? const Color(0xFFF4F4F5) : const Color(0xFF111827);
  static Color get textSecondary =>
      isDark ? const Color(0xFFA1A1AA) : const Color(0xFF5B6472);
  static Color get accent =>
      isDark ? const Color(0xFF4F75FF) : const Color(0xFF2F5BEA);
  static Color get accentLight =>
      isDark ? const Color(0xFF1E2540) : const Color(0xFFEEF2FF);
  static Color get accentDark =>
      isDark ? const Color(0xFF8DA4FF) : const Color(0xFF2347C5);

  // Estados
  static Color get greenText =>
      isDark ? const Color(0xFF4ADE80) : const Color(0xFF17663A);
  static Color get greenBg =>
      isDark ? const Color(0xFF132D21) : const Color(0xFFE7F5EC);
  static Color get amberText =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
  static Color get amberBg =>
      isDark ? const Color(0xFF332410) : const Color(0xFFFEF3C7);
  static Color get redText =>
      isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
  static Color get redBg =>
      isDark ? const Color(0xFF361818) : const Color(0xFFFEE2E2);

  // Pista de barras e iconos neutros
  static Color get track =>
      isDark ? const Color(0xFF22242B) : const Color(0xFFECEFF4);
  static Color get distributionOutline =>
      isDark ? const Color(0xFFD4D4D8) : const Color(0xFF475569);

  static const distributionColors = [
    Color(0xFF3B82F6),
    Color(0xFFEC4899),
    Color(0xFFF97316),
    Color(0xFF10B981),
    Color(0xFF8B5CF6),
    Color(0xFFEAB308),
    Color(0xFF06B6D4),
    Color(0xFFEF4444),
    Color(0xFF84CC16),
    Color(0xFFF43F5E),
  ];

  // Fondo para segmentos activos
  static Color get segmentActiveBg =>
      isDark ? const Color(0xFF262933) : const Color(0xFFFFFFFF);

  // Sombra sutil requerida
  static List<BoxShadow> get cardShadow => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color.fromRGBO(16, 24, 40, 0.04),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ];
}

// ============================================================================
// ENUM DE SECCIONES DE NAVEGACIÓN
// ============================================================================

enum AnalyticsSection {
  resumen,
  evolucion,
  composicion,
  proyectos,
  impresoras,
  almacen,
  comunidad,
}

// ============================================================================
// WIDGET 1: HEADER SUPERIOR (AnalisisHeader)
// ============================================================================

class AnalisisHeader extends StatelessWidget {
  final String periodLabel;
  final int totalOrders;
  final Widget cicloSelector;
  final VoidCallback onSearch;
  final bool isCompact;
  final Widget? leading;

  const AnalisisHeader({
    super.key,
    required this.periodLabel,
    required this.totalOrders,
    required this.cicloSelector,
    required this.onSearch,
    this.isCompact = false,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    if (isCompact) {
      return ColoredBox(
        color: AnalyticsPalette.background,
        child: Stack(
          children: [
            if (SilmWindowControls.isCustomFrameSupported)
              const Positioned.fill(
                child: WindowDragArea(child: SizedBox.expand()),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (leading != null) ...[
                        leading!,
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Análisis de Producción',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                color: AnalyticsPalette.textPrimary,
                                fontFamily: 'Inter',
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Laboratorio · $periodLabel · $totalOrders ${totalOrders == 1 ? 'pedido' : 'pedidos'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: AnalyticsPalette.textSecondary,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.search_rounded,
                            color: AnalyticsPalette.textSecondary),
                        tooltip: 'Buscar ⌘F',
                        onPressed: onSearch,
                      ),
                      if (SilmWindowControls.isCustomFrameSupported) ...[
                        const SizedBox(width: 6),
                        WindowCaptionButtons(
                          iconColor: AnalyticsPalette.textSecondary,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  cicloSelector,
                ],
              ),
            ),
          ],
        ),
      );
    }

    return ColoredBox(
      color: AnalyticsPalette.background,
      child: Stack(
        children: [
          if (SilmWindowControls.isCustomFrameSupported)
            const Positioned.fill(
              child: WindowDragArea(child: SizedBox.expand()),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 6, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            if (leading != null) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: leading!,
              ),
              const SizedBox(width: 12),
            ],
            // Título e info de periodo
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Análisis de Producción',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: AnalyticsPalette.textPrimary,
                        fontFamily: 'Inter',
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Laboratorio de Manufactura · $periodLabel · $totalOrders ${totalOrders == 1 ? 'pedido' : 'pedidos'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: AnalyticsPalette.textSecondary,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(width: 16),

            // Controles de la derecha (Wrap evita overflow en ventanas medianas/pequeñas)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Align(
                  alignment: Alignment.topRight,
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // 1. Selector segmentado de ciclo
                      cicloSelector,

                      // 2. Botón "Buscar ⌘F"
                      OutlinedButton.icon(
                        onPressed: onSearch,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          side: BorderSide(
                              color: AnalyticsPalette.border, width: 1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          foregroundColor: AnalyticsPalette.textPrimary,
                        ),
                        icon: Icon(Icons.search_rounded,
                            size: 15, color: AnalyticsPalette.textSecondary),
                        label: const Text(
                          'Buscar ⌘F',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (SilmWindowControls.isCustomFrameSupported) ...[
              const SizedBox(width: 12),
              WindowCaptionButtons(
                iconColor: AnalyticsPalette.textSecondary,
              ),
            ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// WIDGET 2: SELECTOR DE CICLO (CicloSelector)
// ============================================================================

class CicloSelector extends StatelessWidget {
  final String activeSemesterLabel;
  final bool isCurrent;
  final bool isPrevious;
  final bool isHistory;
  final VoidCallback onSelectCurrent;
  final VoidCallback onSelectPrevious;
  final ValueChanged<String> onSelectHistory;
  final List<({String key, String label})> historyOptions;

  const CicloSelector({
    super.key,
    required this.activeSemesterLabel,
    required this.isCurrent,
    required this.isPrevious,
    required this.isHistory,
    required this.onSelectCurrent,
    required this.onSelectPrevious,
    required this.onSelectHistory,
    required this.historyOptions,
  });

  @override
  Widget build(BuildContext context) {
    final segments = [
      _buildItem(
        label: 'Sem. actual',
        isSelected: isCurrent,
        onTap: onSelectCurrent,
      ),
      _buildItem(
        label: 'Sem. anterior',
        isSelected: isPrevious,
        onTap: onSelectPrevious,
      ),
      PopupMenuButton<String>(
        tooltip: 'Historial de semestres',
        color: AnalyticsPalette.cardBg,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AnalyticsPalette.border, width: 0.8),
        ),
        offset: const Offset(0, 36),
        onSelected: onSelectHistory,
        itemBuilder: (context) {
          return [
            PopupMenuItem<String>(
              value: 'TODOS',
              child: Row(
                children: [
                  Icon(Icons.history_rounded,
                      size: 16, color: AnalyticsPalette.accent),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Ver todo el histórico',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AnalyticsPalette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(height: 1),
            ...historyOptions.map(
              (opt) => PopupMenuItem<String>(
                value: opt.key,
                child: Text(
                  opt.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AnalyticsPalette.textPrimary,
                  ),
                ),
              ),
            ),
          ];
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isHistory
                ? AnalyticsPalette.segmentActiveBg
                : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            boxShadow: isHistory ? AnalyticsPalette.cardShadow : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Historial',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isHistory ? FontWeight.w600 : FontWeight.w500,
                  color: isHistory
                      ? AnalyticsPalette.textPrimary
                      : AnalyticsPalette.textSecondary,
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.arrow_drop_down_rounded,
                size: 16,
                color: isHistory
                    ? AnalyticsPalette.textPrimary
                    : AnalyticsPalette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AnalyticsPalette.track,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AnalyticsPalette.border, width: 0.8),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        runSpacing: 2,
        children: segments,
      ),
    );
  }

  Widget _buildItem({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? AnalyticsPalette.segmentActiveBg
              : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: isSelected ? AnalyticsPalette.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? AnalyticsPalette.textPrimary
                : AnalyticsPalette.textSecondary,
            fontFamily: 'Inter',
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// WIDGET 3: ITEM DE NAVEGACIÓN IZQUIERDO (NavSeccionItem)
// ============================================================================

class NavSeccionItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String previewText;
  final bool isSelected;
  final VoidCallback onTap;

  const NavSeccionItem({
    super.key,
    required this.icon,
    required this.label,
    required this.previewText,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color:
                isSelected ? AnalyticsPalette.accentLight : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              // Cuadro del icono (32x32 px, radio 9)
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AnalyticsPalette.accent
                      : AnalyticsPalette.track,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: isSelected
                      ? Colors.white
                      : AnalyticsPalette.textSecondary,
                ),
              ),

              const SizedBox(width: 12),

              // Etiqueta de la sección
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: AnalyticsPalette.textPrimary,
                    fontFamily: 'Inter',
                  ),
                ),
              ),

              // Vista previa dinámica
              Flexible(
                child: Text(
                  previewText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected
                        ? AnalyticsPalette.accentDark
                        : AnalyticsPalette.textSecondary,
                    fontFamily: 'Inter',
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),

              const SizedBox(width: 6),

              // Chevron ›
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: isSelected
                    ? AnalyticsPalette.accent
                    : AnalyticsPalette.textSecondary.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// WIDGET 4: LISTA DE NAVEGACIÓN COMPLETA (NavSeccionesLista)
// ============================================================================

class NavSeccionesLista extends StatelessWidget {
  final AnalyticsSection selectedSection;
  final ValueChanged<AnalyticsSection> onSelectSection;
  final String previewResumen;
  final String previewEvolucion;
  final String previewComposicion;
  final String previewProyectos;
  final String previewImpresoras;
  final String previewAlmacen;
  final String previewComunidad;

  const NavSeccionesLista({
    super.key,
    required this.selectedSection,
    required this.onSelectSection,
    required this.previewResumen,
    required this.previewEvolucion,
    required this.previewComposicion,
    required this.previewProyectos,
    required this.previewImpresoras,
    required this.previewAlmacen,
    required this.previewComunidad,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AnalyticsPalette.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AnalyticsPalette.border, width: 1),
        boxShadow: AnalyticsPalette.cardShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Resumen (sin encabezado superior)
          NavSeccionItem(
            icon: Icons.grid_view_rounded,
            label: 'Resumen',
            previewText: previewResumen,
            isSelected: selectedSection == AnalyticsSection.resumen,
            onTap: () => onSelectSection(AnalyticsSection.resumen),
          ),

          const SizedBox(height: 14),
          _buildGroupHeader('PRODUCCIÓN'),
          const SizedBox(height: 4),

          NavSeccionItem(
            icon: Icons.trending_up_rounded,
            label: 'Evolución',
            previewText: previewEvolucion,
            isSelected: selectedSection == AnalyticsSection.evolucion,
            onTap: () => onSelectSection(AnalyticsSection.evolucion),
          ),
          NavSeccionItem(
            icon: Icons.pie_chart_outline_rounded,
            label: 'Composición',
            previewText: previewComposicion,
            isSelected: selectedSection == AnalyticsSection.composicion,
            onTap: () => onSelectSection(AnalyticsSection.composicion),
          ),
          NavSeccionItem(
            icon: Icons.format_list_bulleted_rounded,
            label: 'Proyectos',
            previewText: previewProyectos,
            isSelected: selectedSection == AnalyticsSection.proyectos,
            onTap: () => onSelectSection(AnalyticsSection.proyectos),
          ),

          const SizedBox(height: 14),
          _buildGroupHeader('RECURSOS'),
          const SizedBox(height: 4),

          NavSeccionItem(
            icon: Icons.print_outlined,
            label: 'Impresoras',
            previewText: previewImpresoras,
            isSelected: selectedSection == AnalyticsSection.impresoras,
            onTap: () => onSelectSection(AnalyticsSection.impresoras),
          ),
          NavSeccionItem(
            icon: Icons.inventory_2_outlined,
            label: 'Almacén',
            previewText: previewAlmacen,
            isSelected: selectedSection == AnalyticsSection.almacen,
            onTap: () => onSelectSection(AnalyticsSection.almacen),
          ),

          const SizedBox(height: 14),
          _buildGroupHeader('PERSONAS'),
          const SizedBox(height: 4),

          NavSeccionItem(
            icon: Icons.group_outlined,
            label: 'Comunidad',
            previewText: previewComunidad,
            isSelected: selectedSection == AnalyticsSection.comunidad,
            onTap: () => onSelectSection(AnalyticsSection.comunidad),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 14, bottom: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: AnalyticsPalette.textSecondary,
          fontFamily: 'Inter',
        ),
      ),
    );
  }
}

// ============================================================================
// WIDGET 5: BLOQUE DE KPI REUTILIZABLE (KpiBloque)
// ============================================================================

class KpiBloque extends StatelessWidget {
  final String label;
  final Widget? labelWidget;
  final String value;
  final String unit;
  final String sublabel;
  final String? comparisonBadge;
  final bool isPositiveComparison;
  final bool compact;

  const KpiBloque({
    super.key,
    required this.label,
    this.labelWidget,
    required this.value,
    required this.unit,
    required this.sublabel,
    this.comparisonBadge,
    this.isPositiveComparison = true,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        labelWidget ??
            Text(
              label,
              style: TextStyle(
                fontSize: compact ? 12 : 13,
                fontWeight: compact ? FontWeight.w600 : FontWeight.w500,
                color: AnalyticsPalette.textSecondary,
                fontFamily: 'Inter',
              ),
            ),
        SizedBox(height: compact ? 4 : 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: compact ? 34 : 42,
                  fontWeight: FontWeight.w600,
                  color: AnalyticsPalette.textPrimary,
                  fontFamily: 'Inter',
                  letterSpacing: -1.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: TextStyle(
                  fontSize: compact ? 13 : 15,
                  fontWeight: FontWeight.w500,
                  color: AnalyticsPalette.textSecondary,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 3 : 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              sublabel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11.5 : 12,
                color: AnalyticsPalette.textSecondary,
                fontFamily: 'Inter',
              ),
            ),
            if (comparisonBadge != null) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isPositiveComparison
                      ? AnalyticsPalette.greenBg
                      : AnalyticsPalette.redBg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  comparisonBadge!,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isPositiveComparison
                        ? AnalyticsPalette.greenText
                        : AnalyticsPalette.redText,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

// ============================================================================
// WIDGET 6: BARRA DE PROGRESO REUTILIZABLE (BarraProgreso)
// ============================================================================

class BarraProgreso extends StatelessWidget {
  final double percentage; // 0.0 a 1.0
  final Color? fillColor;
  final double height;
  final Color? borderColor;
  final double borderWidth;

  const BarraProgreso({
    super.key,
    required this.percentage,
    this.fillColor,
    this.height = 6.0,
    this.borderColor,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = percentage.clamp(0.0, 1.0);
    final barHeight = borderColor == null ? height : height - borderWidth * 2;
    final bar = Container(
      height: barHeight,
      decoration: BoxDecoration(
        color: AnalyticsPalette.track,
        borderRadius: BorderRadius.circular(barHeight / 2),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: clamped,
        child: Container(
          height: barHeight,
          decoration: BoxDecoration(
            color: fillColor ?? AnalyticsPalette.accent,
            borderRadius: BorderRadius.circular(barHeight / 2),
          ),
        ),
      ),
    );
    if (borderColor == null) return bar;
    return Container(
      height: height,
      padding: EdgeInsets.all(borderWidth),
      decoration: BoxDecoration(
        color: borderColor,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: bar,
    );
  }
}

// ============================================================================
// WIDGET 7: INSIGNIA DE ESTADO / PILL (InsigniaEstado)
// ============================================================================

class InsigniaEstado extends StatelessWidget {
  final String text;
  final Color textColor;
  final Color bgColor;

  const InsigniaEstado({
    super.key,
    required this.text,
    required this.textColor,
    required this.bgColor,
  });

  factory InsigniaEstado.positivo(String text) => InsigniaEstado(
        text: text,
        textColor: AnalyticsPalette.greenText,
        bgColor: AnalyticsPalette.greenBg,
      );

  factory InsigniaEstado.alerta(String text) => InsigniaEstado(
        text: text,
        textColor: AnalyticsPalette.amberText,
        bgColor: AnalyticsPalette.amberBg,
      );

  factory InsigniaEstado.critico(String text) => InsigniaEstado(
        text: text,
        textColor: AnalyticsPalette.redText,
        bgColor: AnalyticsPalette.redBg,
      );

  factory InsigniaEstado.info(String text) => InsigniaEstado(
        text: text,
        textColor: AnalyticsPalette.accentDark,
        bgColor: AnalyticsPalette.accentLight,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textColor,
          fontFamily: 'Inter',
        ),
      ),
    );
  }
}

// ============================================================================
// WIDGET 8: DETALLE RESUMEN (DetalleResumen)
// ============================================================================

class DetalleResumen extends StatelessWidget {
  final String periodDescription;
  final double totalInversion;
  final double totalKg;
  final int totalTandas;
  final int totalPiezas;
  final int totalPedidos;
  final int totalPedidoItems;
  final double avgPiezasPorTanda;
  final String peakMonth;
  final double peakInvestment;
  final Widget chartWidget;
  final Widget? filterBanner;
  final String? comparisonInversionDelta;
  final bool isComparisonInversionPositive;
  final int investmentTypeIndex;
  final ValueChanged<int> onInvestmentTypeChanged;
  final String investmentSublabel;
  final int summaryChartMode; // 0 = Inversión, 1 = Consumo, 2 = Piezas
  final ValueChanged<int>? onSummaryChartModeChanged;
  final double peakConsumptionGrams;
  final String peakConsumptionMonth;
  final int peakPiecesCount;
  final String peakPiecesMonth;
  final List<({String label, double grams, Color color, double percentage})>
      topMaterials;
  final List<
      ({
        String name,
        double grams,
        int tandas,
        int pieces,
        double percentage,
      })> topPrinters;
  final ValueChanged<AnalyticsSection>? onNavigateSection;

  const DetalleResumen({
    super.key,
    required this.periodDescription,
    required this.totalInversion,
    required this.totalKg,
    required this.totalTandas,
    required this.totalPiezas,
    required this.totalPedidos,
    required this.totalPedidoItems,
    required this.avgPiezasPorTanda,
    required this.peakMonth,
    required this.peakInvestment,
    required this.chartWidget,
    this.filterBanner,
    this.comparisonInversionDelta,
    this.isComparisonInversionPositive = true,
    required this.investmentTypeIndex,
    required this.onInvestmentTypeChanged,
    required this.investmentSublabel,
    this.summaryChartMode = 0,
    this.onSummaryChartModeChanged,
    this.peakConsumptionGrams = 0,
    this.peakConsumptionMonth = '',
    this.peakPiecesCount = 0,
    this.peakPiecesMonth = '',
    this.topMaterials = const [],
    this.topPrinters = const [],
    this.onNavigateSection,
  });

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: const ValueKey('analytics_evolution_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final title = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Resumen del ciclo',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AnalyticsPalette.textPrimary,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    periodDescription,
                    style: TextStyle(
                      fontSize: 12,
                      color: AnalyticsPalette.textSecondary,
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
              );
              if (constraints.maxWidth < 560) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    const SizedBox(height: 10),
                    _buildInvestmentToggle(),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: 16),
                  _buildInvestmentToggle(),
                ],
              );
            },
          ),

          if (filterBanner != null) ...[
            const SizedBox(height: 12),
            filterBanner!,
          ],

          const SizedBox(height: 18),

          // KPI cards wrap when the analytics detail column is narrow.
          LayoutBuilder(
            builder: (context, constraints) {
              final kpis = <Widget>[
                KpiBloque(
                  label: 'INVERSIÓN',
                  value: '\$${totalInversion.toStringAsFixed(2)}',
                  unit: 'MXN',
                  sublabel: investmentSublabel,
                  comparisonBadge: comparisonInversionDelta,
                  isPositiveComparison: isComparisonInversionPositive,
                  compact: true,
                ),
                KpiBloque(
                  label: 'MATERIAL CONSUMIDO',
                  value: totalKg.toStringAsFixed(2),
                  unit: 'kg',
                  sublabel: 'en $totalTandas tandas',
                  compact: true,
                ),
                KpiBloque(
                  label: 'PIEZAS FABRICADAS',
                  value: '$totalPiezas',
                  unit: 'uds',
                  sublabel:
                      '~${avgPiezasPorTanda.toStringAsFixed(1)} por tanda',
                  compact: true,
                ),
                KpiBloque(
                  label: 'PEDIDOS',
                  value: '$totalPedidos',
                  unit: totalPedidos == 1 ? 'pedido' : 'pedidos',
                  sublabel: '$totalPedidoItems artículos',
                  compact: true,
                ),
              ];

              if (constraints.maxWidth < 1000) {
                final columns = constraints.maxWidth < 620 ? 1 : 2;
                const spacing = 20.0;
                final itemWidth =
                    (constraints.maxWidth - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: 20,
                  children: [
                    for (final kpi in kpis)
                      SizedBox(
                        width: itemWidth,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: kpi,
                        ),
                      ),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var index = 0; index < kpis.length; index++) ...[
                    if (index > 0) const SizedBox(width: 24),
                    Expanded(child: kpis[index]),
                  ],
                ],
              );
            },
          ),

          const SizedBox(height: 22),
          Divider(color: AnalyticsPalette.border, height: 1),
          const SizedBox(height: 16),

          // Subtítulo Evolución mensual + selector de métrica real
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Evolución mensual',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AnalyticsPalette.textPrimary,
                      fontFamily: 'Inter',
                    ),
                  ),
                  if (summaryChartMode == 0 &&
                      peakMonth.isNotEmpty &&
                      peakInvestment > 0)
                    InsigniaEstado.info(
                        'Mes pico · $peakMonth · \$${peakInvestment.toStringAsFixed(2)}')
                  else if (summaryChartMode == 1 &&
                      peakConsumptionMonth.isNotEmpty &&
                      peakConsumptionGrams > 0)
                    InsigniaEstado.info(
                        'Mes pico · $peakConsumptionMonth · ${peakConsumptionGrams >= 1000 ? '${(peakConsumptionGrams / 1000).toStringAsFixed(2)} kg' : '${peakConsumptionGrams.toStringAsFixed(0)} g'}')
                  else if (summaryChartMode == 2 &&
                      peakPiecesMonth.isNotEmpty &&
                      peakPiecesCount > 0)
                    InsigniaEstado.info(
                        'Mes pico · $peakPiecesMonth · $peakPiecesCount uds'),
                ],
              ),
              if (onSummaryChartModeChanged != null)
                _buildSummaryChartToggle()
              else
                InsigniaEstado.info('Pedidos · MXN'),
            ],
          ),

          const SizedBox(height: 12),

          // Gráfica de curva suave
          chartWidget,

          const SizedBox(height: 10),

          // Nota instructiva
          Text(
            'Haz clic en un mes para filtrar todo el panel. Vuelve a hacer clic para ver el ciclo completo.',
            style: TextStyle(
              fontSize: 12,
              color: AnalyticsPalette.textSecondary,
              fontFamily: 'Inter',
            ),
          ),

          if (topMaterials.isNotEmpty || topPrinters.isNotEmpty) ...[
            const SizedBox(height: 20),
            Divider(color: AnalyticsPalette.border, height: 1),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final matCard = _buildSummaryMaterialsCard();
                final printerCard = _buildSummaryPrintersCard();
                if (constraints.maxWidth < 680) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      matCard,
                      const SizedBox(height: 16),
                      printerCard,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: matCard),
                    const SizedBox(width: 20),
                    Expanded(child: printerCard),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryChartToggle() {
    return Container(
      height: 26,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AnalyticsPalette.track,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AnalyticsPalette.border, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildChartModeOption(0, 'Inversión'),
          _buildChartModeOption(1, 'Consumo'),
          _buildChartModeOption(2, 'Piezas'),
        ],
      ),
    );
  }

  Widget _buildChartModeOption(int index, String label) {
    final isSelected = summaryChartMode == index;
    return InkWell(
      key: ValueKey('summary_chart_mode_$index'),
      onTap: () => onSummaryChartModeChanged?.call(index),
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isSelected
              ? AnalyticsPalette.segmentActiveBg
              : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          boxShadow: isSelected ? AnalyticsPalette.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? AnalyticsPalette.textPrimary
                : AnalyticsPalette.textSecondary,
            fontFamily: 'Inter',
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryMaterialsCard() {
    final visible = topMaterials.take(4).toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AnalyticsPalette.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AnalyticsPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Distribución de consumo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AnalyticsPalette.textPrimary,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
              if (onNavigateSection != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => onNavigateSection!(AnalyticsSection.composicion),
                  borderRadius: BorderRadius.circular(4),
                  child: Text(
                    'Ver detalle ›',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AnalyticsPalette.accent,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (visible.isEmpty)
            Text(
              'Sin consumo registrado en el periodo',
              style: TextStyle(
                fontSize: 12,
                color: AnalyticsPalette.textSecondary,
                fontFamily: 'Inter',
              ),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: [
                    for (var i = 0; i < visible.length; i++)
                      Expanded(
                        flex: math.max(1, (visible[i].percentage * 100).round()),
                        child: Container(
                          color: visible[i].color,
                          margin: EdgeInsets.only(
                              right: i < visible.length - 1 ? 1.5 : 0),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) const SizedBox(height: 7),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: visible[i].color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      visible[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AnalyticsPalette.textPrimary,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                  Text(
                    visible[i].grams >= 1000
                        ? '${(visible[i].grams / 1000).toStringAsFixed(2)} kg'
                        : '${visible[i].grams.toStringAsFixed(0)} g',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AnalyticsPalette.textPrimary,
                      fontFamily: 'Inter',
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '${(visible[i].percentage * 100).toStringAsFixed(0)}%',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AnalyticsPalette.textSecondary,
                        fontFamily: 'Inter',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryPrintersCard() {
    final visible = topPrinters.take(4).toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AnalyticsPalette.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AnalyticsPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Carga por impresora',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AnalyticsPalette.textPrimary,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
              if (onNavigateSection != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => onNavigateSection!(AnalyticsSection.impresoras),
                  borderRadius: BorderRadius.circular(4),
                  child: Text(
                    'Ver detalle ›',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AnalyticsPalette.accent,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (visible.isEmpty)
            Text(
              'Sin actividad de impresoras en el periodo',
              style: TextStyle(
                fontSize: 12,
                color: AnalyticsPalette.textSecondary,
                fontFamily: 'Inter',
              ),
            )
          else
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      visible[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AnalyticsPalette.textPrimary,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                  Text(
                    '${visible[i].tandas} ${visible[i].tandas == 1 ? 'tanda' : 'tandas'} · ${visible[i].grams >= 1000 ? '${(visible[i].grams / 1000).toStringAsFixed(2)} kg' : '${visible[i].grams.toStringAsFixed(0)} g'}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AnalyticsPalette.textPrimary,
                      fontFamily: 'Inter',
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              BarraProgreso(
                percentage: visible[i].percentage,
                fillColor: AnalyticsPalette.accent,
                height: 5,
              ),
            ],
        ],
      ),
    );
  }

  Widget _buildInvestmentToggle() {
    return Container(
      height: 26,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AnalyticsPalette.track,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AnalyticsPalette.border, width: 0.8),
      ),
      child: FittedBox(
        alignment: Alignment.centerLeft,
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildInvestmentOption(2, 'Total'),
            _buildInvestmentOption(0, 'Filamento'),
            _buildInvestmentOption(1, 'Consumibles'),
          ],
        ),
      ),
    );
  }

  Widget _buildInvestmentOption(int index, String label) {
    final isSelected = investmentTypeIndex == index;
    return InkWell(
      key: ValueKey('analytics_investment_type_$index'),
      onTap: () => onInvestmentTypeChanged(index),
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: isSelected
              ? AnalyticsPalette.segmentActiveBg
              : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          boxShadow: isSelected ? AnalyticsPalette.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? AnalyticsPalette.textPrimary
                : AnalyticsPalette.textSecondary,
            fontFamily: 'Inter',
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// WIDGET 9: DETALLE PROYECTOS DE MAYOR DEMANDA (DetalleProyectos)
// ============================================================================

class DetalleProyectos extends StatelessWidget {
  final List<
      ({
        String name,
        int pieces,
        int tandas,
        double grams,
        double percentage,
      })> projects;
  final ValueChanged<String> onSelectProject;
  final bool showAll;
  final VoidCallback? onToggleShowAll;

  const DetalleProyectos({
    super.key,
    required this.projects,
    required this.onSelectProject,
    this.showAll = false,
    this.onToggleShowAll,
  });

  @override
  Widget build(BuildContext context) {
    final displayed = showAll ? projects : projects.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Encabezado
        Text(
          'Proyectos de mayor demanda',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AnalyticsPalette.textPrimary,
            fontFamily: 'Inter',
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Ordenados por material consumido',
          style: TextStyle(
            fontSize: 12,
            color: AnalyticsPalette.textSecondary,
            fontFamily: 'Inter',
          ),
        ),

        const SizedBox(height: 20),

        if (projects.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No hay proyectos registrados en este periodo',
                style: TextStyle(
                  fontSize: 13,
                  color: AnalyticsPalette.textSecondary,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: displayed.length,
            separatorBuilder: (_, __) =>
                Divider(color: AnalyticsPalette.border, height: 1),
            itemBuilder: (context, index) {
              final proj = displayed[index];
              final weightStr = proj.grams >= 1000
                  ? '${(proj.grams / 1000).toStringAsFixed(2)} kg'
                  : '${proj.grams.toStringAsFixed(0)} g';
              final pctStr = '${(proj.percentage * 100).toStringAsFixed(0)}%';

              return InkWell(
                onTap: () => onSelectProject(proj.name),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  child: Row(
                    children: [
                      // Nombre y tandas
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              proj.name,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AnalyticsPalette.textPrimary,
                                fontFamily: 'Inter',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${proj.pieces} piezas · ${proj.tandas} tandas',
                              style: TextStyle(
                                fontSize: 12,
                                color: AnalyticsPalette.textSecondary,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 16),

                      // Barra fina de porcentaje
                      Expanded(
                        flex: 4,
                        child: BarraProgreso(
                          percentage: proj.percentage,
                          fillColor: AnalyticsPalette.accent,
                          height: 6,
                        ),
                      ),

                      const SizedBox(width: 16),

                      // Peso
                      SizedBox(
                        width: 70,
                        child: Text(
                          weightStr,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AnalyticsPalette.textPrimary,
                            fontFamily: 'Inter',
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      // Porcentaje
                      SizedBox(
                        width: 40,
                        child: Text(
                          pctStr,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 13,
                            color: AnalyticsPalette.textSecondary,
                            fontFamily: 'Inter',
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),

                      const SizedBox(width: 6),

                      // Chevron
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AnalyticsPalette.textSecondary,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

        if (projects.length > 6 && onToggleShowAll != null) ...[
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: onToggleShowAll,
              child: Text(
                showAll
                    ? 'Ver menos ▴'
                    : 'Ver los ${projects.length} proyectos (${projects.length - 6} más) ▾',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AnalyticsPalette.accent,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ),
        ],

        const SizedBox(height: 16),

        // Nota instructiva
        Text(
          'Selecciona una pieza para ver en qué impresora se fabricó, su costo por unidad, fechas y especificaciones.',
          style: TextStyle(
            fontSize: 12,
            color: AnalyticsPalette.textSecondary,
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// WIDGET 10: DETALLE PARQUE DE IMPRESORAS (DetalleImpresoras)
// ============================================================================

class DetalleImpresoras extends StatelessWidget {
  final int activePrintersCount;
  final List<
      ({
        String name,
        double grams,
        int tandas,
        int pieces,
        double percentage,
      })> printers;
  final bool showAll;
  final VoidCallback onToggleShowAll;

  const DetalleImpresoras({
    super.key,
    required this.activePrintersCount,
    required this.printers,
    required this.showAll,
    required this.onToggleShowAll,
  });

  @override
  Widget build(BuildContext context) {
    final displayed = showAll ? printers : printers.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Encabezado
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Parque de impresoras',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AnalyticsPalette.textPrimary,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Distribución de carga por equipo',
                  style: TextStyle(
                    fontSize: 12,
                    color: AnalyticsPalette.textSecondary,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
            const Spacer(),
            InsigniaEstado.info('$activePrintersCount activas'),
          ],
        ),

        const SizedBox(height: 22),

        if (printers.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No hay actividad registrada en impresoras para este periodo',
                style: TextStyle(
                  fontSize: 13,
                  color: AnalyticsPalette.textSecondary,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: displayed.length,
            separatorBuilder: (_, __) =>
                Divider(color: AnalyticsPalette.border, height: 1),
            itemBuilder: (context, index) {
              final p = displayed[index];
              final isTop = index == 0;
              final weightStr = p.grams >= 1000
                  ? '${(p.grams / 1000).toStringAsFixed(2)} kg'
                  : '${p.grams.toStringAsFixed(0)} g';
              final pctStr =
                  '${(p.percentage * 100).toStringAsFixed(0)}% del laboratorio';

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fila 1: Nombre (+ etiqueta verde Mayor carga) y peso
                    Row(
                      children: [
                        Text(
                          p.name,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AnalyticsPalette.textPrimary,
                            fontFamily: 'Inter',
                          ),
                        ),
                        if (isTop) ...[
                          const SizedBox(width: 8),
                          InsigniaEstado.positivo('Mayor carga'),
                        ],
                        const Spacer(),
                        Text(
                          weightStr,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AnalyticsPalette.textPrimary,
                            fontFamily: 'Inter',
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    // Fila 2: Barra fina de progreso
                    BarraProgreso(
                      percentage: p.percentage,
                      fillColor: AnalyticsPalette.accent,
                      height: 6,
                    ),

                    const SizedBox(height: 6),

                    // Fila 3: Tandas/piezas a la izquierda, % del laboratorio a la derecha
                    Row(
                      children: [
                        Text(
                          '${p.tandas} tandas · ${p.pieces} piezas',
                          style: TextStyle(
                            fontSize: 12,
                            color: AnalyticsPalette.textSecondary,
                            fontFamily: 'Inter',
                          ),
                        ),
                        const Spacer(),
                        Text(
                          pctStr,
                          style: TextStyle(
                            fontSize: 12,
                            color: AnalyticsPalette.textSecondary,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),

        if (printers.length > 4) ...[
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: onToggleShowAll,
              child: Text(
                showAll
                    ? 'Ver menos ▴'
                    : 'Ver las ${printers.length} Impresoras (${printers.length - 4} más) ▾',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AnalyticsPalette.accent,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ============================================================================
// WIDGET 11: DETALLE ALMACÉN Y BOBINAS (DetalleAlmacen)
// ============================================================================

class DetalleAlmacen extends StatelessWidget {
  final String statusText;
  final int statusVariant; // 0 = óptimo, 1 = advertencia, 2 = crítico
  final double estimatedAutonomyWeeks;
  final double availableKg;
  final int activeSpoolsCount;
  final List<
      ({
        String name,
        Color color,
        bool isConsumable,
        double remainingGrams,
        double percentage,
      })> spools;
  final bool showAll;
  final VoidCallback onToggleShowAll;

  const DetalleAlmacen({
    super.key,
    required this.statusText,
    required this.statusVariant,
    required this.estimatedAutonomyWeeks,
    required this.availableKg,
    required this.activeSpoolsCount,
    required this.spools,
    required this.showAll,
    required this.onToggleShowAll,
  });

  @override
  Widget build(BuildContext context) {
    final displayed = showAll ? spools : spools.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Encabezado
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Almacén y bobinas',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AnalyticsPalette.textPrimary,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Estado del inventario de filamento',
                  style: TextStyle(
                    fontSize: 12,
                    color: AnalyticsPalette.textSecondary,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
            const Spacer(),
            if (statusVariant == 0)
              InsigniaEstado.positivo(statusText)
            else if (statusVariant == 1)
              InsigniaEstado.alerta(statusText)
            else
              InsigniaEstado.critico(statusText),
          ],
        ),

        const SizedBox(height: 24),

        // 3 KPIs
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: KpiBloque(
                label: 'Autonomía estimada',
                value: '~${estimatedAutonomyWeeks.toInt()}',
                unit: 'semanas',
                sublabel: 'al ritmo actual de consumo',
              ),
            ),
            _buildDivider(),
            Expanded(
              child: KpiBloque(
                label: 'Reserva disponible',
                value: availableKg.toStringAsFixed(2),
                unit: 'kg',
                sublabel: 'lista para usarse',
              ),
            ),
            _buildDivider(),
            Expanded(
              child: KpiBloque(
                label: 'Carretes activos',
                value: '$activeSpoolsCount',
                unit: 'bobinas',
                sublabel: 'en inventario',
              ),
            ),
          ],
        ),

        const SizedBox(height: 28),
        Divider(color: AnalyticsPalette.border, height: 1),
        const SizedBox(height: 20),

        // Título de lista
        Text(
          'Filamentos en uso',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AnalyticsPalette.textPrimary,
            fontFamily: 'Inter',
          ),
        ),

        const SizedBox(height: 14),

        if (spools.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'No hay bobinas activas registradas',
              style: TextStyle(
                fontSize: 13,
                color: AnalyticsPalette.textSecondary,
                fontFamily: 'Inter',
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: displayed.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final sp = displayed[index];
              final pctStr = '${(sp.percentage * 100).toStringAsFixed(0)}%';

              return Row(
                children: [
                  if (sp.isConsumable)
                    Container(
                      key: ValueKey('analytics_consumable_icon_$index'),
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: AnalyticsPalette.accentLight,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Icon(
                        consumableCategoryIcon(sp.name),
                        size: 15,
                        color: AnalyticsPalette.accent,
                      ),
                    )
                  else
                    Container(
                      key: ValueKey('analytics_spool_color_dot_$index'),
                      width: 14,
                      height: 14,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AnalyticsPalette.isDark
                              ? Colors.white.withValues(alpha: 0.9)
                              : Colors.black.withValues(alpha: 0.35),
                          width: 1.5,
                        ),
                      ),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: sp.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),

                  const SizedBox(width: 10),

                  // Nombre
                  SizedBox(
                    width: 150,
                    child: Text(
                      sp.name,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AnalyticsPalette.textPrimary,
                        fontFamily: 'Inter',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  const SizedBox(width: 14),

                  // Barra verde fina
                  Expanded(
                    child: BarraProgreso(
                      percentage: sp.percentage,
                      fillColor: const Color(0xFF10B981),
                      height: 6,
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Gramos restantes
                  SizedBox(
                    width: 60,
                    child: Text(
                      '${sp.remainingGrams.toStringAsFixed(0)} g',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13,
                        color: AnalyticsPalette.textPrimary,
                        fontFamily: 'Inter',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),

                  const SizedBox(width: 14),

                  // Porcentaje
                  SizedBox(
                    width: 44,
                    child: Text(
                      pctStr,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13,
                        color: AnalyticsPalette.textSecondary,
                        fontFamily: 'Inter',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

        if (spools.length > 4) ...[
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: onToggleShowAll,
              child: Text(
                showAll
                    ? 'Ver menos ▴'
                    : 'Ver las ${spools.length} bobinas (${spools.length - 4} más) ▾',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AnalyticsPalette.accent,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 72,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      color: AnalyticsPalette.border,
    );
  }
}

// ============================================================================
// WIDGET 12: DETALLE COMUNIDAD (DetalleComunidad)
// ============================================================================

class DetalleComunidad extends StatelessWidget {
  final int totalUsers;
  final int studentsCount;
  final int facultyCount;
  final int othersCount;

  const DetalleComunidad({
    super.key,
    required this.totalUsers,
    required this.studentsCount,
    required this.facultyCount,
    required this.othersCount,
  });

  @override
  Widget build(BuildContext context) {
    final sPct = totalUsers > 0 ? studentsCount / totalUsers : 0.0;
    final fPct = totalUsers > 0 ? facultyCount / totalUsers : 0.0;
    final oPct = totalUsers > 0 ? othersCount / totalUsers : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Encabezado
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Comunidad atendida',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AnalyticsPalette.textPrimary,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Estudiantes, docentes y departamentos beneficiados',
                  style: TextStyle(
                    fontSize: 12,
                    color: AnalyticsPalette.textSecondary,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 24),

        LayoutBuilder(
          builder: (context, constraints) {
            final summary = KpiBloque(
              label: 'Usuarios activos en el ciclo',
              value: '$totalUsers',
              unit: 'personas',
              sublabel: 'que han solicitado o impreso proyectos',
              compact: true,
            );
            final distribution = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Distribución por tipo',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AnalyticsPalette.textPrimary,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Porcentaje del total',
                      style: TextStyle(
                        fontSize: 11,
                        color: AnalyticsPalette.textSecondary,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildUserTypeRow(
                  key: 'students',
                  icon: Icons.school_outlined,
                  color: AnalyticsPalette.accent,
                  title: 'Alumnos / Estudiantes',
                  count: studentsCount,
                  percentage: sPct,
                ),
                Divider(color: AnalyticsPalette.border, height: 1),
                _buildUserTypeRow(
                  key: 'faculty',
                  icon: Icons.psychology_outlined,
                  color: const Color(0xFF10B981),
                  title: 'Docentes / Investigadores',
                  count: facultyCount,
                  percentage: fPct,
                ),
                if (othersCount > 0) ...[
                  Divider(color: AnalyticsPalette.border, height: 1),
                  _buildUserTypeRow(
                    key: 'others',
                    icon: Icons.person_outline_rounded,
                    color: const Color(0xFFF59E0B),
                    title: 'Otros solicitantes / Externos',
                    count: othersCount,
                    percentage: oPct,
                  ),
                ],
              ],
            );

            if (constraints.maxWidth < 720) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  summary,
                  const SizedBox(height: 22),
                  distribution,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 230, child: summary),
                const SizedBox(width: 24),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.only(left: 24),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: AnalyticsPalette.border),
                      ),
                    ),
                    child: distribution,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildUserTypeRow({
    required String key,
    required IconData icon,
    required Color color,
    required String title,
    required int count,
    required double percentage,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AnalyticsPalette.textPrimary,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$count ${count == 1 ? 'usuario' : 'usuarios'}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AnalyticsPalette.textPrimary,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '${(percentage * 100).round()}%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: color,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                BarraProgreso(
                  key: ValueKey('community_bar_$key'),
                  percentage: percentage,
                  fillColor: color,
                  height: 6,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// WIDGET 13: DETALLE EVOLUCIÓN (DetalleEvolucion)
// ============================================================================

class DetalleEvolucion extends StatelessWidget {
  final String peakMonth;
  final double peakVal;
  final int metricIndex;
  final ValueChanged<int> onMetricChanged;
  final Widget chartWidget;
  final Widget? filterBanner;

  const DetalleEvolucion({
    super.key,
    required this.peakMonth,
    required this.peakVal,
    required this.metricIndex,
    required this.onMetricChanged,
    required this.chartWidget,
    this.filterBanner,
  });

  @override
  Widget build(BuildContext context) {
    final peakValStr = metricIndex == 0
        ? (peakVal >= 1000
            ? '${(peakVal / 1000).toStringAsFixed(2)} kg'
            : '${peakVal.toStringAsFixed(0)} g')
        : '${peakVal.toInt()} uds';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Encabezado
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Evolución de la producción',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AnalyticsPalette.textPrimary,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Tendencia temporal de material y piezas fabricadas',
                  style: TextStyle(
                    fontSize: 12,
                    color: AnalyticsPalette.textSecondary,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
            const Spacer(),
            if (peakMonth.isNotEmpty && peakVal > 0)
              InsigniaEstado.info('Pico en $peakMonth ($peakValStr)'),
            const SizedBox(width: 10),
            _buildMetricToggle(),
          ],
        ),

        if (filterBanner != null) ...[
          const SizedBox(height: 12),
          filterBanner!,
        ],

        const SizedBox(height: 24),

        // Gráfica de mayor tamaño
        chartWidget,

        const SizedBox(height: 16),

        Text(
          'Haz clic en un mes para filtrar todo el panel. Vuelve a hacer clic para ver el ciclo completo.',
          style: TextStyle(
            fontSize: 12,
            color: AnalyticsPalette.textSecondary,
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }

  Widget _buildMetricToggle() {
    return Container(
      height: 28,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AnalyticsPalette.track,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AnalyticsPalette.border, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildToggleOption(0, 'Material'),
          _buildToggleOption(1, 'Piezas'),
        ],
      ),
    );
  }

  Widget _buildToggleOption(int index, String label) {
    final isSelected = metricIndex == index;
    return InkWell(
      onTap: () => onMetricChanged(index),
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: isSelected
              ? AnalyticsPalette.segmentActiveBg
              : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          boxShadow: isSelected ? AnalyticsPalette.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? AnalyticsPalette.textPrimary
                : AnalyticsPalette.textSecondary,
            fontFamily: 'Inter',
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// WIDGET 14: DETALLE COMPOSICIÓN (DetalleComposicion)
// ============================================================================

class DetalleComposicion extends StatelessWidget {
  final int tabIndex; // 0 = Material, 1 = Categoría, 2 = Color
  final ValueChanged<int> onTabChanged;
  final List<({String label, double grams, Color color, double percentage})>
      slices;
  final double totalGrams;
  final String dominantLabel;
  final double dominantPercentage;

  const DetalleComposicion({
    super.key,
    required this.tabIndex,
    required this.onTabChanged,
    required this.slices,
    required this.totalGrams,
    required this.dominantLabel,
    required this.dominantPercentage,
  });

  @override
  Widget build(BuildContext context) {
    final pctStr = '${(dominantPercentage * 100).toStringAsFixed(0)}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Encabezado
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Composición',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AnalyticsPalette.textPrimary,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Distribución de material, categorías y colores',
                  style: TextStyle(
                    fontSize: 12,
                    color: AnalyticsPalette.textSecondary,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
            const Spacer(),
            // Pestañas Material / Categoría / Color
            _buildTabSelector(),
          ],
        ),

        const SizedBox(height: 28),

        if (slices.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Text(
                'No hay datos de composición para este periodo',
                style: TextStyle(
                  fontSize: 13,
                  color: AnalyticsPalette.textSecondary,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Dona con porcentaje dominante al centro
              SizedBox(
                width: 170,
                height: 170,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(160, 160),
                      painter: _SimpleDonutPainter(
                        slices: slices,
                        totalGrams: totalGrams,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          pctStr,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AnalyticsPalette.textPrimary,
                            fontFamily: 'Inter',
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          dominantLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AnalyticsPalette.textSecondary,
                            fontFamily: 'Inter',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 32),

              // Lista de desglose
              Expanded(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: slices.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final sl = slices[index];
                    final gStr = sl.grams >= 1000
                        ? '${(sl.grams / 1000).toStringAsFixed(2)} kg'
                        : '${sl.grams.toStringAsFixed(0)} g';
                    final slPctStr =
                        '${(sl.percentage * 100).toStringAsFixed(0)}%';

                    return Row(
                      children: [
                        // Punto de color
                        Container(
                          key: ValueKey('composition_color_dot_$index'),
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: sl.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AnalyticsPalette.distributionOutline,
                              width: 2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Nombre
                        Expanded(
                          flex: 3,
                          child: Text(
                            sl.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AnalyticsPalette.textPrimary,
                              fontFamily: 'Inter',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Barra
                        Expanded(
                          flex: 4,
                          child: BarraProgreso(
                            key: ValueKey('composition_bar_$index'),
                            percentage: sl.percentage,
                            fillColor: sl.color,
                            height: 14,
                            borderColor: AnalyticsPalette.distributionOutline,
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Masa
                        SizedBox(
                          width: 60,
                          child: Text(
                            gStr,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 13,
                              color: AnalyticsPalette.textPrimary,
                              fontFamily: 'Inter',
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Porcentaje
                        SizedBox(
                          width: 40,
                          child: Text(
                            slPctStr,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 13,
                              color: AnalyticsPalette.textSecondary,
                              fontFamily: 'Inter',
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildTabSelector() {
    return Container(
      height: 28,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AnalyticsPalette.track,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AnalyticsPalette.border, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTabItem(0, 'Material'),
          _buildTabItem(1, 'Categoría'),
          _buildTabItem(2, 'Color'),
        ],
      ),
    );
  }

  Widget _buildTabItem(int index, String label) {
    final isSelected = tabIndex == index;
    return InkWell(
      onTap: () => onTabChanged(index),
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: isSelected
              ? AnalyticsPalette.segmentActiveBg
              : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          boxShadow: isSelected ? AnalyticsPalette.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? AnalyticsPalette.textPrimary
                : AnalyticsPalette.textSecondary,
            fontFamily: 'Inter',
          ),
        ),
      ),
    );
  }
}

class _SimpleDonutPainter extends CustomPainter {
  final List<({String label, double grams, Color color, double percentage})>
      slices;
  final double totalGrams;

  _SimpleDonutPainter({required this.slices, required this.totalGrams});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    const strokeWidth = 16.0;

    final bgPaint = Paint()
      ..color = AnalyticsPalette.track
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius - strokeWidth / 2, bgPaint);

    if (totalGrams <= 0 || slices.isEmpty) return;

    var startAngle = -math.pi / 2;
    final rect =
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2);

    for (final slice in slices) {
      final sweepAngle = (slice.grams / totalGrams) * 2 * math.pi;
      if (sweepAngle <= 0.001) continue;

      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      final separatorPaint = Paint()
        ..color = AnalyticsPalette.distributionOutline
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 4
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(rect, startAngle, sweepAngle, false, separatorPaint);
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _SimpleDonutPainter oldDelegate) => true;
}
