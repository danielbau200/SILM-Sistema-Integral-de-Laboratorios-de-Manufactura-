import 'dart:async';
import 'dart:math' as math;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:excel/excel.dart' as excel_pkg;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart' as share_plus;
import 'bambu_file_parser.dart';
import 'controllers.dart';
import 'database.dart';
import 'models.dart';
import 'pedido_materiales.dart'
    show
        MaterialOrderInvestment,
        PedidoMaterialesWidget,
        PedidoMaterialesWidgetState,
        loadMaterialOrderInvestments,
        materialOrdersRevision;
import 'theme.dart';
import 'word_inventory_exporter.dart';
import 'institutional_settings.dart';
import 'templates/templates_panel.dart';
import 'production_analytics_widgets.dart';

void toast(BuildContext context, String message, {bool isError = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      backgroundColor: surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: isError ? semanticDanger : borderSubtle),
      ),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      content: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            color: isError ? semanticDanger : semanticSuccess,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
      duration: const Duration(seconds: 3),
    ));
}

void goBack(BuildContext context) => Navigator.of(context).maybePop();

Widget techButton(
  String text,
  VoidCallback? onPressed, {
  Color color = accentPetrol,
  Color? foreground,
  IconData? icon,
  bool isOutlined = false,
  double height = 40,
}) {
  final buttonForeground =
      foreground ?? (isOutlined ? textPrimary : Colors.white);
  return MouseRegion(
    cursor:
        onPressed != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
    child: SizedBox(
      height: height,
      child: isOutlined
          ? OutlinedButton.icon(
              onPressed: onPressed,
              icon:
                  Icon(icon ?? Icons.check, size: 16, color: buttonForeground),
              label: Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  letterSpacing: -0.1,
                  color: buttonForeground,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: buttonForeground,
                side: BorderSide(color: borderSubtle),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            )
          : ElevatedButton.icon(
              onPressed: onPressed,
              icon:
                  Icon(icon ?? Icons.check, size: 16, color: buttonForeground),
              label: Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  letterSpacing: -0.1,
                  color: buttonForeground,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: buttonForeground,
                elevation: 0,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
    ),
  );
}

String dateText(int milliseconds, {bool short = false}) {
  final d = DateTime.fromMillisecondsSinceEpoch(milliseconds);
  final day = d.day.toString().padLeft(2, '0');
  final month = d.month.toString().padLeft(2, '0');
  return short
      ? '$day/$month/${d.year.toString().substring(2)}'
      : '$day/$month/${d.year}';
}

// ==========================================
// 1. PANTALLA DE LOGIN
// ==========================================
class LoginScreen extends StatefulWidget {
  final ValueChanged<String> onLoginSuccess;
  const LoginScreen({super.key, required this.onLoginSuccess});
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> with RestorationMixin {
  final user = RestorableTextEditingController();
  final password = RestorableTextEditingController();
  final userFocus = FocusNode(), passwordFocus = FocusNode();
  bool _passwordVisible = false;

  @override
  String? get restorationId => 'login';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(user, 'user');
    registerForRestoration(password, 'password');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FocusManager.instance.primaryFocus?.unfocus();
    });
  }

  void _openKeyboard(FocusNode focusNode) {
    focusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && focusNode.hasFocus) {
        SystemChannels.textInput.invokeMethod<void>('TextInput.show');
      }
    });
  }

  void _login() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (user.value.text.trim().isEmpty || password.value.text.trim().isEmpty) {
      toast(context, 'Faltan datos de acceso', isError: true);
      return;
    }
    final enteredAccount = user.value.text.trim().toLowerCase();
    const acceptedAccounts = {'admin', 'admin@silm.com', 'admin@voxel.com'};
    final accountEmail = acceptedAccounts.contains(enteredAccount)
        ? enteredAccount.contains('@')
            ? enteredAccount
            : 'admin@silm.com'
        : null;
    if (accountEmail != null && password.value.text.trim() == 'admin123') {
      widget.onLoginSuccess(accountEmail);
      return;
    }
    toast(context, 'Credenciales incorrectas. Usa admin / admin123',
        isError: true);
  }

  @override
  void dispose() {
    user.dispose();
    password.dispose();
    userFocus.dispose();
    passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: bgBase,
        body: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.2),
                  radius: 1.2,
                  colors: [surfaceCard, bgBase],
                ),
              ),
              child: Center(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 390),
                    child: Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: surfaceCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderSubtle),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x55000000),
                            blurRadius: 20,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: surfaceElevated,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: accentPetrol.withValues(alpha: 0.35),
                                ),
                              ),
                              child: const Icon(
                                Icons.precision_manufacturing_outlined,
                                size: 28,
                                color: accentPetrol,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'SILM',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.0,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'SISTEMA DE CONTROL DE FABRICACIÓN',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 28),
                          TextField(
                            controller: user.value,
                            focusNode: userFocus,
                            keyboardType: TextInputType.text,
                            textCapitalization: TextCapitalization.none,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.next,
                            onTap: () => _openKeyboard(userFocus),
                            onEditingComplete: () =>
                                passwordFocus.requestFocus(),
                            style: TextStyle(color: textPrimary, fontSize: 13),
                            decoration: fieldDecoration(
                              'Operador / ID',
                              hint: 'admin',
                              prefix: Icon(Icons.person_outline,
                                  color: textSecondary, size: 18),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: password.value,
                            focusNode: passwordFocus,
                            keyboardType: TextInputType.visiblePassword,
                            autocorrect: false,
                            enableSuggestions: false,
                            obscureText: !_passwordVisible,
                            textInputAction: TextInputAction.done,
                            onTap: () => _openKeyboard(passwordFocus),
                            onSubmitted: (_) => _login(),
                            style: TextStyle(color: textPrimary, fontSize: 13),
                            decoration: fieldDecoration(
                              'Contraseña',
                              hint: 'admin123',
                              prefix: Icon(Icons.lock_outline,
                                  color: textSecondary, size: 18),
                              suffix: IconButton(
                                tooltip: _passwordVisible
                                    ? 'Ocultar contraseña'
                                    : 'Mostrar contraseña',
                                onPressed: () => setState(
                                    () => _passwordVisible = !_passwordVisible),
                                icon: Icon(
                                  _passwordVisible
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: textSecondary,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          techButton(
                            'ACCEDER AL TALLER',
                            _login,
                            icon: Icons.login,
                            height: 46,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (SilmWindowControls.isCustomFrameSupported)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 48,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: WindowDragArea(child: SizedBox.expand()),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: WindowCaptionButtons(),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
}

// ==========================================
// 2. PANTALLA PRINCIPAL (DASHBOARD)
// ==========================================
enum ActivePanel {
  welcome,
  printHistory,
  inventory,
  analytics,
  materialOrder,
  export,
  templates,
}

class _SidebarItemWidget extends StatefulWidget {
  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color primaryColor;
  final Color textPrimary;
  final Color textSecondary;
  final bool isDarkMode;

  const _SidebarItemWidget({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.primaryColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.isDarkMode,
  });

  @override
  State<_SidebarItemWidget> createState() => _SidebarItemWidgetState();
}

class _SidebarItemWidgetState extends State<_SidebarItemWidget> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final hoverBg = widget.isDarkMode
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.045);

    final selectedBg = widget.isDarkMode
        ? widget.primaryColor.withValues(alpha: 0.18)
        : widget.primaryColor.withValues(alpha: 0.11);

    final bgColor = widget.selected
        ? selectedBg
        : (_isHovered ? hoverBg : Colors.transparent);

    final iconBg = widget.selected
        ? widget.primaryColor
        : (widget.isDarkMode
            ? Colors.white.withValues(alpha: _isHovered ? 0.10 : 0.06)
            : Colors.black.withValues(alpha: _isHovered ? 0.07 : 0.04));

    final iconColor = widget.selected
        ? Colors.white
        : (_isHovered ? widget.textPrimary : widget.textSecondary);

    final textColor = widget.selected
        ? (widget.isDarkMode ? Colors.white : const Color(0xFF0F172A))
        : (_isHovered
            ? widget.textPrimary
            : widget.textPrimary.withValues(alpha: 0.85));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6.5),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Icon(
                    widget.icon,
                    size: 15.5,
                    color: iconColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 12.8,
                      fontWeight:
                          widget.selected ? FontWeight.w600 : FontWeight.w500,
                      letterSpacing: -0.15,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarUserButton extends StatefulWidget {
  final VoidCallback onTap;
  final String userName;
  final bool isMenuOpen;
  final bool isDarkMode;
  final Color textPrimary;
  final Color textSecondary;

  const _SidebarUserButton({
    super.key,
    required this.onTap,
    required this.userName,
    required this.isMenuOpen,
    required this.isDarkMode,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  State<_SidebarUserButton> createState() => _SidebarUserButtonState();
}

class _SidebarUserButtonState extends State<_SidebarUserButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isHighlighted = _isHovered || widget.isMenuOpen;
    final cardBg = widget.isDarkMode
        ? (isHighlighted
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.04))
        : (isHighlighted ? Colors.white : Colors.white.withValues(alpha: 0.72));
    final cardBorder = widget.isDarkMode
        ? Colors.white.withValues(alpha: isHighlighted ? 0.14 : 0.07)
        : Colors.black.withValues(alpha: isHighlighted ? 0.10 : 0.06);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7.5),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: cardBorder, width: 0.8),
            boxShadow: !widget.isDarkMode && isHighlighted
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accentPetrol,
                      accentPetrol.withValues(alpha: 0.78),
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    widget.userName.isNotEmpty
                        ? widget.userName.substring(0, 1).toUpperCase()
                        : 'U',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.userName,
                      style: TextStyle(
                        color: widget.textPrimary,
                        fontSize: 12.2,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.15,
                        fontFamily: '-apple-system',
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Perfil y plantillas',
                      style: TextStyle(
                        color: widget.textSecondary.withValues(alpha: 0.75),
                        fontSize: 10.2,
                        fontWeight: FontWeight.w500,
                        fontFamily: '-apple-system',
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.unfold_more_rounded,
                size: 16,
                color: widget.textSecondary.withValues(alpha: 0.75),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final VoidCallback onLogout;
  final String userEmail;
  final bool isDarkMode;
  final ValueChanged<bool> onThemeModeChanged;

  const HomeScreen({
    super.key,
    required this.onLogout,
    required this.userEmail,
    required this.isDarkMode,
    required this.onThemeModeChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String get _userName => 'Administrador';
  final GlobalKey _userMenuKey = GlobalKey();
  bool _isPinned = false;
  bool _isHovered = false;
  bool _isUserMenuOpen = false;
  ActivePanel _activePanel = ActivePanel.welcome;
  Timer? _menuCloseTimer;
  late final PrintViewModel printVm = PrintViewModel(AppDatabase());
  late final InventoryViewModel inventoryVm = InventoryViewModel(AppDatabase());

  @override
  void dispose() {
    _menuCloseTimer?.cancel();
    printVm.dispose();
    inventoryVm.dispose();
    super.dispose();
  }

  void _selectPanel(ActivePanel panel) {
    _menuCloseTimer?.cancel();
    setState(() {
      _activePanel = panel;
      _isPinned = false;
      _isHovered = false;
      _isUserMenuOpen = false;
    });
  }

  void _togglePinned() {
    _menuCloseTimer?.cancel();
    setState(() {
      if (_isPinned) {
        _isPinned = false;
        _isHovered = false;
      } else {
        _isPinned = true;
        _isHovered = false;
      }
    });
  }

  void _onHoverMenu(bool hovered) {
    if (_isPinned || _isUserMenuOpen) return;
    _menuCloseTimer?.cancel();
    if (hovered) {
      if (!_isHovered) {
        setState(() {
          _isHovered = true;
        });
      }
    } else {
      // Período de gracia de 350ms para que al mover el cursor hacia arriba,
      // hacia los lados o por el encabezado el menú se mantenga abierto sin cerrarse bruscamente.
      _menuCloseTimer = Timer(const Duration(milliseconds: 350), () {
        if (mounted && !_isPinned && !_isUserMenuOpen && _isHovered) {
          setState(() {
            _isHovered = false;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool showMenu = _isPinned || _isHovered || _isUserMenuOpen;

    return Scaffold(
      backgroundColor: bgBase,
      body: Stack(
        children: [
          // 1. Capa del Panel:
          // Cuando se da clic (_isPinned == true), el spacer empuja el panel a la derecha.
          // En estado normal o hover, el panel está a pantalla completa.
          Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeInOutCubic,
                width: _isPinned ? 320 : 0,
              ),
              Expanded(
                child: _buildCurrentPanel(),
              ),
            ],
          ),

          // 2. Capa del Menú Lateral:
          // Se despliega de izquierda a derecha apareciendo simultáneamente de invisible (0%) a totalmente opaco (100%).
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 320,
            child: IgnorePointer(
              ignoring: !showMenu,
              child: MouseRegion(
                onEnter: (_) => _onHoverMenu(true),
                onExit: (_) => _onHoverMenu(false),
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutCubic,
                  offset: showMenu ? Offset.zero : const Offset(-1.0, 0),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    opacity: showMenu ? 1.0 : 0.0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: surfaceCard,
                        border: Border(
                          right: BorderSide(color: borderSubtle),
                        ),
                        boxShadow: (_isHovered && !_isPinned)
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                  offset: const Offset(4, 0),
                                ),
                              ]
                            : null,
                      ),
                      child: _buildSidebar(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentPanel() {
    switch (_activePanel) {
      case ActivePanel.welcome:
        return _buildWelcomePanel(context);
      case ActivePanel.printHistory:
        return PrintHistoryScreen(
          onToggleMenu: _togglePinned,
          onHoverMenu: () => _onHoverMenu(true),
          isPinned: _isPinned,
          vm: printVm,
          inventoryVm: inventoryVm,
        );
      case ActivePanel.inventory:
        return InventoryScreen(
          onToggleMenu: _togglePinned,
          onHoverMenu: () => _onHoverMenu(true),
          isPinned: _isPinned,
          vm: inventoryVm,
        );
      case ActivePanel.analytics:
        return AnalyticsScreen(
          onToggleMenu: _togglePinned,
          onHoverMenu: () => _onHoverMenu(true),
          isPinned: _isPinned,
          vm: printVm,
          inventoryVm: inventoryVm,
          loadTemporaryDemoOrders: true,
        );
      case ActivePanel.materialOrder:
        return MaterialOrderScreen(
          inventoryVm: inventoryVm,
          onToggleMenu: _togglePinned,
          onHoverMenu: () => _onHoverMenu(true),
          isPinned: _isPinned,
          loadTemporaryDemoOrders: true,
        );
      case ActivePanel.export:
        return ExportScreen(
          onToggleMenu: _togglePinned,
          onHoverMenu: () => _onHoverMenu(true),
          isPinned: _isPinned,
          vm: printVm,
          inventoryVm: inventoryVm,
        );
      case ActivePanel.templates:
        return TemplatesPanel(
          onToggleMenu: _togglePinned,
          onHoverMenu: () => _onHoverMenu(true),
          isPinned: _isPinned,
        );
    }
  }

  Widget _buildSidebarSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 5),
      child: Text(
        label,
        style: TextStyle(
          color: textMuted.withValues(alpha: 0.85),
          fontSize: 9.8,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.75,
          fontFamily: '-apple-system',
        ),
      ),
    );
  }

  Widget _buildSidebar(BuildContext context) {
    final sidebarBg =
        isVoxelDarkMode ? const Color(0xFF17191E) : const Color(0xFFF3F5F8);
    final hairline = isVoxelDarkMode
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.07);

    return Container(
      decoration: BoxDecoration(
        color: sidebarBg,
        border: Border(right: BorderSide(color: hairline, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header macOS minimalista alineado con el AppBar (56px)
          Container(
            height: kToolbarHeight,
            padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: hairline, width: 1)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 38,
                  height: 38,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    hoverColor: isVoxelDarkMode
                        ? Colors.white.withValues(alpha: 0.07)
                        : Colors.black.withValues(alpha: 0.05),
                    highlightColor: Colors.transparent,
                    splashColor: Colors.transparent,
                    focusColor: Colors.transparent,
                    mouseCursor: SystemMouseCursors.click,
                    tooltip: 'Fijar o contraer menú',
                    icon: const SidebarToggleIcon(color: accentPetrol),
                    onPressed: _togglePinned,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SILM',
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          height: 1.05,
                          fontFamily: '-apple-system',
                        ),
                      ),
                      Text(
                        'Laboratorio 3D',
                        style: TextStyle(
                          color: textSecondary.withValues(alpha: 0.8),
                          fontSize: 10.2,
                          fontWeight: FontWeight.w500,
                          height: 1.15,
                          fontFamily: '-apple-system',
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Secciones agrupadas al estilo macOS
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              children: [
                _buildSidebarSectionLabel('OPERACIÓN'),
                _buildSidebarItem(
                  title: 'Registro de Impresiones',
                  icon: Icons.view_in_ar_rounded,
                  selected: _activePanel == ActivePanel.printHistory,
                  onTap: () => _selectPanel(ActivePanel.printHistory),
                ),
                _buildSidebarItem(
                  title: 'Inventario de Materiales',
                  icon: Icons.inventory_2_rounded,
                  selected: _activePanel == ActivePanel.inventory,
                  onTap: () => _selectPanel(ActivePanel.inventory),
                ),
                _buildSidebarSectionLabel('PLANEACIÓN'),
                _buildSidebarItem(
                  title: 'Análisis de Producción',
                  icon: Icons.bar_chart_rounded,
                  selected: _activePanel == ActivePanel.analytics,
                  onTap: () => _selectPanel(ActivePanel.analytics),
                ),
                _buildSidebarItem(
                  title: 'Pedido de Material',
                  icon: Icons.shopping_cart_outlined,
                  selected: _activePanel == ActivePanel.materialOrder,
                  onTap: () => _selectPanel(ActivePanel.materialOrder),
                ),
                _buildSidebarSectionLabel('SALIDA'),
                _buildSidebarItem(
                  title: 'Exportar',
                  icon: Icons.download_rounded,
                  selected: _activePanel == ActivePanel.export,
                  onTap: () => _selectPanel(ActivePanel.export),
                ),
              ],
            ),
          ),

          // Pie del Menú con Cuenta de Usuario estilo macOS
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: hairline, width: 1)),
            ),
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            child: _SidebarUserButton(
              key: _userMenuKey,
              onTap: () => _openUserMenu(context),
              userName: _userName,
              isMenuOpen: _isUserMenuOpen,
              isDarkMode: isVoxelDarkMode,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  void _openUserMenu(BuildContext context) async {
    _menuCloseTimer?.cancel();
    setState(() {
      _isUserMenuOpen = true;
      _isHovered = true;
    });

    final renderBox =
        _userMenuKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) {
      if (mounted) setState(() => _isUserMenuOpen = false);
      return;
    }
    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        offset.dx,
        offset.dy - 190,
        offset.dx + size.width,
        offset.dy,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderSubtle),
      ),
      color: surfaceCard,
      elevation: 8,
      items: [
        PopupMenuItem<String>(
          enabled: false,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _userName,
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFamily: '-apple-system',
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.userEmail,
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFamily: '-apple-system',
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                'Administrador de Laboratorio',
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 11,
                  fontFamily: '-apple-system',
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'config',
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(Icons.tune_rounded, size: 16, color: textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Plantillas y Datos Institucionales',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    fontFamily: '-apple-system',
                  ),
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'theme',
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(
                widget.isDarkMode
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                size: 16,
                color: textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.isDarkMode
                      ? 'Cambiar a Modo Claro'
                      : 'Cambiar a Modo Oscuro',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    fontFamily: '-apple-system',
                  ),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'logout',
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(Icons.logout_rounded, size: 16, color: textSecondary),
              const SizedBox(width: 10),
              Text(
                'Cerrar sesión',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  fontFamily: '-apple-system',
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (!context.mounted) return;
    if (selected == 'config') {
      setState(() {
        _isUserMenuOpen = false;
      });
      _selectPanel(ActivePanel.templates);
    } else if (selected == 'theme') {
      setState(() => _isUserMenuOpen = false);
      widget.onThemeModeChanged(!widget.isDarkMode);
    } else if (selected == 'logout') {
      setState(() => _isUserMenuOpen = false);
      widget.onLogout();
    } else {
      if (mounted) {
        setState(() => _isUserMenuOpen = false);
      }
    }
  }

  Widget _buildSidebarItem({
    required String title,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return _SidebarItemWidget(
      title: title,
      icon: icon,
      selected: selected,
      onTap: onTap,
      primaryColor: primaryColor,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      isDarkMode: isVoxelDarkMode,
    );
  }

  Widget _buildWelcomePanel(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([printVm, inventoryVm]),
      builder: (context, _) {
        final recentRecords = printVm.allRecords.take(3).toList();

        return Scaffold(
          backgroundColor: bgBase,
          appBar: darkAppBar(
            'PANEL PRINCIPAL',
            _togglePinned,
            subtitle: 'Resumen general del laboratorio y actividad reciente',
            leadingWidget: const SidebarToggleIcon(),
            onHoverEnter: () => _onHoverMenu(true),
            onHoverExit: () => _onHoverMenu(false),
            hideLeading: _isPinned,
          ),
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Saludo centrado tipo macOS
                    Text(
                      'Hola, $_userName',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        fontFamily: '-apple-system',
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Tarjeta flotante macOS
                    Container(
                      decoration: BoxDecoration(
                        color: surfaceCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderSubtle),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                                alpha: isVoxelDarkMode ? 0.35 : 0.06),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Barra tipo Raycast (Acción principal)
                          _RaycastCommandBar(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PrintFormScreen(
                                  vm: printVm,
                                  inventoryVm: inventoryVm,
                                ),
                              ),
                            ),
                            isDarkMode: isVoxelDarkMode,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            accentPetrol: accentPetrol,
                            borderSubtle: borderSubtle,
                          ),
                          const SizedBox(height: 18),

                          // Encabezado de sección
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              'TRABAJOS RECIENTES',
                              style: TextStyle(
                                color: textSecondary.withValues(alpha: 0.8),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                fontFamily: '-apple-system',
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Lista de últimos trabajos
                          if (recentRecords.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 16),
                              child: Text(
                                'No hay piezas registradas aún.',
                                style: TextStyle(
                                  color: textSecondary,
                                  fontSize: 12.5,
                                  fontFamily: '-apple-system',
                                ),
                              ),
                            )
                          else
                            ...recentRecords.map(
                              (r) => _RaycastRecentItem(
                                record: r,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => PrintFormScreen(
                                      vm: printVm,
                                      inventoryVm: inventoryVm,
                                      record: r,
                                    ),
                                  ),
                                ),
                                isDarkMode: isVoxelDarkMode,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                                textMuted: textMuted,
                              ),
                            ),

                          const SizedBox(height: 6),
                          Divider(
                              color: borderSubtle.withValues(alpha: 0.6),
                              height: 1),
                          const SizedBox(height: 10),

                          // Enlace al historial completo
                          Center(
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: () =>
                                    _selectPanel(ActivePanel.printHistory),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 4, horizontal: 8),
                                  child: Text(
                                    'Ver todo el historial técnico (${printVm.allRecords.length}) →',
                                    style: const TextStyle(
                                      color: accentPetrol,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      fontFamily: '-apple-system',
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RaycastCommandBar extends StatefulWidget {
  final VoidCallback onTap;
  final bool isDarkMode;
  final Color textPrimary;
  final Color textSecondary;
  final Color accentPetrol;
  final Color borderSubtle;

  const _RaycastCommandBar({
    required this.onTap,
    required this.isDarkMode,
    required this.textPrimary,
    required this.textSecondary,
    required this.accentPetrol,
    required this.borderSubtle,
  });

  @override
  State<_RaycastCommandBar> createState() => _RaycastCommandBarState();
}

class _RaycastCommandBarState extends State<_RaycastCommandBar> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = _isHovered
        ? widget.accentPetrol.withValues(alpha: 0.12)
        : (widget.isDarkMode
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.04));

    final borderColor = _isHovered
        ? widget.accentPetrol.withValues(alpha: 0.5)
        : widget.borderSubtle;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Icon(
                Icons.add_rounded,
                size: 20,
                color: _isHovered ? widget.accentPetrol : widget.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Registrar nueva pieza fabricada...',
                  style: TextStyle(
                    color:
                        _isHovered ? widget.textPrimary : widget.textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.1,
                    fontFamily: '-apple-system',
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: widget.isDarkMode
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Nuevo',
                  style: TextStyle(
                    color: widget.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: '-apple-system',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RaycastRecentItem extends StatefulWidget {
  final PrintRecord record;
  final VoidCallback onTap;
  final bool isDarkMode;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  const _RaycastRecentItem({
    required this.record,
    required this.onTap,
    required this.isDarkMode,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
  });

  @override
  State<_RaycastRecentItem> createState() => _RaycastRecentItemState();
}

class _RaycastRecentItemState extends State<_RaycastRecentItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    final hoverBg = widget.isDarkMode
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.04);

    final title = (r.projectName ?? '').trim().isNotEmpty
        ? r.projectName!.trim()
        : r.pieceType.trim();

    final applicant = (r.requesterName ?? '').trim().isNotEmpty
        ? r.requesterName!.trim()
        : 'Sin solicitante';

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _isHovered ? hoverBg : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.textPrimary,
                          fontSize: 13,
                          fontWeight:
                              _isHovered ? FontWeight.w600 : FontWeight.w500,
                          letterSpacing: -0.1,
                          fontFamily: '-apple-system',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        applicant,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.textSecondary,
                          fontSize: 11.5,
                          fontFamily: '-apple-system',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  dateText(r.date, short: true),
                  style: TextStyle(
                    color: widget.textMuted,
                    fontSize: 11,
                    fontFamily: '-apple-system',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MaterialOrderScreen extends StatefulWidget {
  final InventoryViewModel inventoryVm;
  final VoidCallback onToggleMenu;
  final VoidCallback onHoverMenu;
  final bool isPinned;
  final bool loadTemporaryDemoOrders;

  const MaterialOrderScreen({
    super.key,
    required this.inventoryVm,
    required this.onToggleMenu,
    required this.onHoverMenu,
    required this.isPinned,
    this.loadTemporaryDemoOrders = false,
  });

  @override
  State<MaterialOrderScreen> createState() => _MaterialOrderScreenState();
}

class _MaterialOrderScreenState extends State<MaterialOrderScreen> {
  final GlobalKey<PedidoMaterialesWidgetState> _pedidoKey =
      GlobalKey<PedidoMaterialesWidgetState>();

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.inventoryVm,
        builder: (context, _) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final pedidoState = _pedidoKey.currentState;
          final isExpanded = pedidoState?.isExpanded ?? false;
          final batchCount = pedidoState?.batchCount ?? 0;
          final itemCount = pedidoState?.totalItemCount ?? 0;
          final subtitle = batchCount > 0
              ? 'Laboratorio de Manufactura · $batchCount ${batchCount == 1 ? "pedido" : "pedidos"} · $itemCount ${itemCount == 1 ? "artículo" : "artículos"}'
              : 'Gestión de solicitudes de filamento y consumibles';

          return Scaffold(
            backgroundColor: isDark ? bgBase : const Color(0xFFF7F8FA),
            appBar: darkAppBar(
              'PEDIDO DE MATERIAL',
              widget.onToggleMenu,
              subtitle: subtitle,
              leadingWidget: const SidebarToggleIcon(),
              onHoverEnter: widget.onHoverMenu,
              hideLeading: widget.isPinned,
              actions: [
                if (!isExpanded)
                  Center(
                    child: SizedBox(
                      height: 36,
                      child: FilledButton.icon(
                        key: const ValueKey('header_new_order_button'),
                        onPressed: () {
                          _pedidoKey.currentState?.setExpanded(true);
                          setState(() {});
                        },
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text(
                          'Nuevo pedido',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Inter',
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: isDark
                              ? const Color(0xFF4F75FF)
                              : const Color(0xFF2F5BEA),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
              children: [
                if (widget.inventoryVm.error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: semanticDanger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: semanticDanger.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      widget.inventoryVm.error!,
                      style:
                          const TextStyle(color: semanticDanger, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                PedidoMaterialesWidget(
                  key: _pedidoKey,
                  embedded: true,
                  loadTemporaryDemoOrders: widget.loadTemporaryDemoOrders,
                  onOrdersChanged: () {
                    if (mounted) setState(() {});
                  },
                  onReceiveConsumables: (consumables) async {
                    for (final consumable in consumables) {
                      await widget.inventoryVm.addConsumableToInventory(
                        name: consumable['name'] as String,
                        quantity: (consumable['quantity'] as num).toDouble(),
                        cost: (consumable['cost'] as num).toDouble(),
                        unit: consumable['unit'] as String? ?? 'piezas',
                        link: consumable['link'] as String?,
                        notes: consumable['notes'] as String?,
                      );
                    }
                  },
                ),
                if (isExpanded) const SizedBox(height: 18),
                _pedidoKey.currentState?.buildOrdersList(context) ??
                    const SizedBox.shrink(),
              ],
            ),
          );
        },
      );
}

// ==========================================
// 3. HISTORIAL TÉCNICO DE IMPRESIONES
// ==========================================
class PrintHistoryScreen extends StatefulWidget {
  final VoidCallback? onToggleMenu;
  final VoidCallback? onHoverMenu;
  final bool isPinned;
  final PrintViewModel? vm;
  final InventoryViewModel? inventoryVm;
  const PrintHistoryScreen({
    super.key,
    this.onToggleMenu,
    this.onHoverMenu,
    this.isPinned = false,
    this.vm,
    this.inventoryVm,
  });
  @override
  State<PrintHistoryScreen> createState() => _HistoryState();
}

class _HistoryState extends State<PrintHistoryScreen> {
  late final PrintViewModel vm;
  late final InventoryViewModel inventoryVm;
  bool _ownsVm = false;
  bool _ownsInvVm = false;

  final TextEditingController _searchController = TextEditingController();
  String _periodFilter = 'ACTUAL';
  String _materialFilter = 'TODOS';
  bool _isCardView = false;

  static String formatShortDate(int milliseconds) {
    final d = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    const months = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic'
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  void initState() {
    super.initState();
    if (widget.vm != null) {
      vm = widget.vm!;
    } else {
      vm = PrintViewModel(AppDatabase());
      _ownsVm = true;
    }
    if (widget.inventoryVm != null) {
      inventoryVm = widget.inventoryVm!;
    } else {
      inventoryVm = InventoryViewModel(AppDatabase());
      _ownsInvVm = true;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_ownsVm) vm.dispose();
    if (_ownsInvVm) inventoryVm.dispose();
    super.dispose();
  }

  List<String> _getAvailableMaterials() {
    final set = <String>{};
    for (final r in vm.allRecords) {
      for (final m in r.materials) {
        final t = m.type.trim().toUpperCase();
        if (t.isNotEmpty) set.add(t);
      }
    }
    for (final item in inventoryVm.inventoryItems) {
      final m = item.material.trim().toUpperCase();
      if (m.isNotEmpty) set.add(m);
    }
    if (set.isEmpty) {
      set.addAll(['PLA', 'PETG', 'ABS', 'TPU']);
    }
    final list = set.toList()..sort();
    return ['TODOS', ...list];
  }

  String _getPeriodLabel() {
    final now = DateTime.now();
    switch (_periodFilter) {
      case 'HOY':
        return 'Hoy';
      case '7 DÍAS':
        return 'Últimos 7 días';
      case 'ESTE MES':
        return 'Este mes';
      case 'TODOS':
        return 'Histórico completo';
      case 'ACTUAL':
        final s = AcademicSemesterInfo.getCurrent(now);
        return 'Semestre Actual (${s.shortTerm})';
      case 'ANTERIOR':
        final s = AcademicSemesterInfo.getPrevious(now);
        return 'Semestre Anterior (${s.shortTerm})';
      default:
        if (_periodFilter.startsWith('SEM_')) {
          final s = AcademicSemesterInfo.getActive(_periodFilter, now);
          return s.term;
        }
        return _periodFilter;
    }
  }

  IconData _getPeriodIcon() {
    switch (_periodFilter) {
      case 'ACTUAL':
        return Icons.school_outlined;
      case 'ANTERIOR':
        return Icons.history_edu_outlined;
      case 'ESTE MES':
        return Icons.calendar_view_month;
      case '7 DÍAS':
        return Icons.date_range;
      case 'HOY':
        return Icons.today;
      case 'TODOS':
        return Icons.all_inclusive_rounded;
      default:
        return Icons.calendar_today_rounded;
    }
  }

  List<PrintRecord> _getFilteredRecords() {
    final query = _searchController.text.trim().toLowerCase();
    final now = DateTime.now();

    return vm.allRecords.where((r) {
      // 1. Filtro por Periodo / Semestre (exactamente como en Exportar)
      final d = DateTime.fromMillisecondsSinceEpoch(r.date);
      if (_periodFilter == 'HOY') {
        final startOfDay = DateTime(now.year, now.month, now.day);
        if (!d.isAfter(startOfDay.subtract(const Duration(seconds: 1)))) {
          return false;
        }
      } else if (_periodFilter == '7 DÍAS') {
        final sevenDaysAgo = now.subtract(const Duration(days: 7));
        if (!d.isAfter(sevenDaysAgo)) return false;
      } else if (_periodFilter == 'ESTE MES') {
        final startOfMonth = DateTime(now.year, now.month, 1);
        if (!d.isAfter(startOfMonth.subtract(const Duration(seconds: 1)))) {
          return false;
        }
      } else if (_periodFilter == 'ACTUAL' ||
          _periodFilter == 'ANTERIOR' ||
          _periodFilter.startsWith('SEM_')) {
        final sem = AcademicSemesterInfo.getActive(_periodFilter, now);
        if (r.date < sem.startDate.millisecondsSinceEpoch ||
            r.date > sem.endDate.millisecondsSinceEpoch) {
          return false;
        }
      }
      // 'TODOS' no filtra por fecha

      // 2. Filtro por Tipo de Material
      if (_materialFilter != 'TODOS') {
        final hasMat = r.materials.any((m) =>
            m.type.trim().toUpperCase() ==
            _materialFilter.trim().toUpperCase());
        if (!hasMat) return false;
      }

      // 3. Filtro por búsqueda (archivo, proyecto, solicitante, no. de control, impresora o color)
      if (query.isNotEmpty) {
        final matchPiece = r.pieceType.toLowerCase().contains(query);
        final matchProject =
            (r.projectName ?? '').toLowerCase().contains(query);
        final matchCategory = r.figureCategory.toLowerCase().contains(query);
        final matchNotes = (r.notes ?? '').toLowerCase().contains(query);
        final matchRequester =
            (r.requesterName ?? '').toLowerCase().contains(query);
        final matchReqId = (r.requesterId ?? '').toLowerCase().contains(query);
        final matchReqType =
            (r.requesterType ?? '').toLowerCase().contains(query);
        final matchPrinter =
            (r.printerName ?? '').toLowerCase().contains(query);
        final matchMaterial = r.materials.any((m) {
          final cName = (m.colorName ?? '').toLowerCase();
          final mType = m.type.toLowerCase();
          final colorObj = findVoxelColor(value: m.color, name: m.colorName);
          return cName.contains(query) ||
              mType.contains(query) ||
              colorObj.name.toLowerCase().contains(query);
        });
        if (!matchPiece &&
            !matchProject &&
            !matchCategory &&
            !matchNotes &&
            !matchMaterial &&
            !matchRequester &&
            !matchReqId &&
            !matchReqType &&
            !matchPrinter) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([vm, inventoryVm]),
        builder: (_, __) {
          final filtered = _getFilteredRecords();

          return Scaffold(
            appBar: darkAppBar(
              'HISTORIAL TÉCNICO',
              widget.onToggleMenu ?? () => goBack(context),
              subtitle:
                  'Registro completo de órdenes e impresiones del laboratorio',
              leadingWidget: widget.onToggleMenu != null
                  ? const SidebarToggleIcon()
                  : null,
              leadingIcon: Icons.arrow_back,
              onHoverEnter: widget.onHoverMenu,
              hideLeading: widget.isPinned,
            ),
            backgroundColor: bgBase,
            body: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 860;
                final double totalGrams =
                    filtered.fold(0.0, (acc, r) => acc + r.totalGrams);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: _searchAndFilterRow(filtered.length),
                    ),
                    _statsBar(filtered.length, totalGrams, isNarrow: isNarrow),
                    if (vm.error != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: _databaseError(vm.error!),
                      ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: filtered.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              child: _emptyState(
                                _searchController.text.isNotEmpty ||
                                    _periodFilter != 'TODOS' ||
                                    _materialFilter != 'TODOS',
                              ),
                            )
                          : _isCardView
                              ? ListView(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 4, 16, 16),
                                  children: [
                                    _buildCardsGrid(
                                        filtered, constraints.maxWidth),
                                  ],
                                )
                              : Container(
                                  margin:
                                      const EdgeInsets.fromLTRB(16, 4, 16, 16),
                                  decoration: BoxDecoration(
                                    color: surfaceCard,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: borderSubtle),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                            alpha:
                                                isVoxelDarkMode ? 0.2 : 0.03),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _tableHeader(isNarrow, filtered.length),
                                      Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: borderSubtle,
                                      ),
                                      Expanded(
                                        child: ListView.separated(
                                          itemCount: filtered.length,
                                          separatorBuilder: (_, __) => Divider(
                                            height: 1,
                                            thickness: 1,
                                            color: borderSubtle.withValues(
                                                alpha: isVoxelDarkMode
                                                    ? 0.35
                                                    : 0.5),
                                          ),
                                          itemBuilder: (context, i) =>
                                              _recordRow(
                                            context,
                                            vm,
                                            filtered[i],
                                            isNarrow: isNarrow,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                    ),
                  ],
                );
              },
            ),
          );
        },
      );

  Widget _databaseError(String message) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: semanticDanger.withValues(alpha: 0.12),
          border: Border.all(color: semanticDanger.withValues(alpha: 0.4)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded,
                color: semanticDanger, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: semanticDanger, fontSize: 14),
              ),
            ),
          ],
        ),
      );

  Widget _emptyState(bool hasFilters) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 56),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: surfaceCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderSubtle),
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black.withValues(alpha: isVoxelDarkMode ? 0.2 : 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surfaceElevated,
                shape: BoxShape.circle,
              ),
              child:
                  Icon(Icons.layers_clear_outlined, size: 36, color: textMuted),
            ),
            const SizedBox(height: 16),
            Text(
              hasFilters
                  ? 'No se encontraron registros para el filtro o búsqueda actual'
                  : 'No hay impresiones registradas en el historial',
              style: TextStyle(
                color: textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              hasFilters
                  ? 'Prueba seleccionando "Histórico completo", "Todos los materiales" o modificando tu búsqueda.'
                  : 'Registra una nueva impresión para comenzar a llevar el registro.',
              style: TextStyle(
                color: textSecondary,
                fontSize: 13.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );

  Widget _buildCardsGrid(List<PrintRecord> records, double maxWidth) {
    final double cardWidth = maxWidth > 1400
        ? (maxWidth - 32 - 42) / 4
        : (maxWidth > 1050
            ? (maxWidth - 32 - 28) / 3
            : (maxWidth > 700 ? (maxWidth - 32 - 14) / 2 : maxWidth - 32));

    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final r in records)
          SizedBox(
            width: cardWidth,
            child: _PrintRecordCard(
              key: ValueKey(r.id),
              record: r,
              vm: vm,
              inventoryVm: inventoryVm,
              onDelete: (rec) =>
                  _confirmDeleteRecord(context, vm, inventoryVm, rec),
            ),
          ),
      ],
    );
  }

  Widget _searchAndFilterRow([int totalCount = 0]) {
    return LayoutBuilder(builder: (context, constraints) {
      final isNarrow = constraints.maxWidth < 960;

      // 1. Buscador con estilo macOS (Spotlight / Finder style)
      final searchField = Container(
        height: 36,
        decoration: BoxDecoration(
          color: surfaceCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderSubtle),
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black.withValues(alpha: isVoxelDarkMode ? 0.2 : 0.03),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          style: TextStyle(
            color: textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w400,
            fontFamily: '-apple-system',
          ),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Buscar por pieza, solicitante, material o impresora...',
            hintStyle: TextStyle(
              color: textMuted,
              fontSize: 12.5,
              fontFamily: '-apple-system',
            ),
            prefixIcon: Icon(Icons.search_rounded, size: 18, color: textMuted),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon:
                        Icon(Icons.cancel_rounded, size: 18, color: textMuted),
                    splashRadius: 16,
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  )
                : null,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: accentPetrol, width: 1.2),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          ),
        ),
      );

      // 2. Selector emergente animado de Semestre / Periodo (con estilo y animación de Análisis de Producción)
      final now = DateTime.now();
      final currentSem = AcademicSemesterInfo.getCurrent(now);
      final prevSem = AcademicSemesterInfo.getPrevious(now);
      final availableSemesters =
          AcademicSemesterInfo.getAvailable(vm.allRecords, now);

      final periodSelector = PopupMenuButton<String>(
        tooltip: 'Seleccionar periodo o semestre',
        color: surfaceCard,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: borderSubtle, width: 0.8),
        ),
        offset: const Offset(0, 40),
        onSelected: (val) {
          setState(() => _periodFilter = val);
        },
        itemBuilder: (context) {
          final items = <PopupMenuEntry<String>>[];

          // 1. Semestre Actual
          final isCur = _periodFilter == 'ACTUAL';
          items.add(
            PopupMenuItem<String>(
              value: 'ACTUAL',
              child: Row(
                children: [
                  Icon(
                    Icons.school_outlined,
                    size: 14,
                    color: isCur ? accentPetrol : textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Semestre Actual',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                isCur ? FontWeight.w700 : FontWeight.w500,
                            color: isCur ? accentPetrol : textPrimary,
                            fontFamily: '-apple-system',
                          ),
                        ),
                        Text(
                          '${currentSem.term} · ${currentSem.shortTerm}',
                          style: TextStyle(
                            fontSize: 10,
                            color: textSecondary,
                            fontFamily: '-apple-system',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isCur)
                    const Icon(Icons.check_rounded,
                        size: 14, color: accentPetrol),
                ],
              ),
            ),
          );

          // 2. Semestre Anterior
          final isPrev = _periodFilter == 'ANTERIOR';
          items.add(
            PopupMenuItem<String>(
              value: 'ANTERIOR',
              child: Row(
                children: [
                  Icon(
                    Icons.history_edu_outlined,
                    size: 14,
                    color: isPrev ? accentPetrol : textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Semestre Anterior',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                isPrev ? FontWeight.w700 : FontWeight.w500,
                            color: isPrev ? accentPetrol : textPrimary,
                            fontFamily: '-apple-system',
                          ),
                        ),
                        Text(
                          '${prevSem.term} · ${prevSem.shortTerm}',
                          style: TextStyle(
                            fontSize: 10,
                            color: textSecondary,
                            fontFamily: '-apple-system',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isPrev)
                    const Icon(Icons.check_rounded,
                        size: 14, color: accentPetrol),
                ],
              ),
            ),
          );

          // 3. Semestres históricos registrados
          final pastSemesters = availableSemesters
              .where((sem) =>
                  !(sem.year == currentSem.year &&
                      sem.semNum == currentSem.semNum) &&
                  !(sem.year == prevSem.year && sem.semNum == prevSem.semNum))
              .toList();

          if (pastSemesters.isNotEmpty) {
            items.add(const PopupMenuDivider(height: 8));
            for (final sem in pastSemesters) {
              final isSelected = _periodFilter == sem.key;
              items.add(
                PopupMenuItem<String>(
                  value: sem.key,
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: isSelected ? accentPetrol : textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              sem.term,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected ? accentPetrol : textPrimary,
                                fontFamily: '-apple-system',
                              ),
                            ),
                            Text(
                              '${sem.shortTerm} · ${sem.year}',
                              style: TextStyle(
                                fontSize: 10,
                                color: textSecondary,
                                fontFamily: '-apple-system',
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        const Icon(Icons.check_rounded,
                            size: 14, color: accentPetrol),
                    ],
                  ),
                ),
              );
            }
          }

          items.add(const PopupMenuDivider(height: 8));

          // 4. Rangos rápidos y filtro global
          final quickRanges = [
            ('ESTE MES', 'Este mes', Icons.calendar_view_month),
            ('7 DÍAS', 'Últimos 7 días', Icons.date_range),
            ('HOY', 'Hoy', Icons.today),
            ('TODOS', 'Histórico completo', Icons.all_inclusive_rounded),
          ];

          for (final entry in quickRanges) {
            final code = entry.$1;
            final label = entry.$2;
            final icon = entry.$3;
            final isSelected = _periodFilter == code;
            items.add(
              PopupMenuItem<String>(
                value: code,
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 14,
                      color: isSelected ? accentPetrol : textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? accentPetrol : textPrimary,
                          fontFamily: '-apple-system',
                        ),
                      ),
                    ),
                    if (isSelected)
                      const Icon(Icons.check_rounded,
                          size: 14, color: accentPetrol),
                  ],
                ),
              ),
            );
          }

          return items;
        },
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: surfaceCard,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _periodFilter != 'TODOS'
                  ? accentPetrol.withValues(alpha: 0.45)
                  : borderSubtle,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black
                    .withValues(alpha: isVoxelDarkMode ? 0.2 : 0.03),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _getPeriodIcon(),
                size: 14,
                color: _periodFilter != 'TODOS' ? accentPetrol : textSecondary,
              ),
              const SizedBox(width: 7),
              Text(
                _getPeriodLabel(),
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: '-apple-system',
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                color: textSecondary,
                size: 18,
              ),
            ],
          ),
        ),
      );

      // 3. Dropdown de Tipo de Material (estilo macOS)
      final availableMaterials = _getAvailableMaterials();
      if (!availableMaterials.contains(_materialFilter)) {
        _materialFilter = 'TODOS';
      }

      final materialSelector = SilmPopupDropdown<String>(
        value: _materialFilter,
        defaultValue: 'TODOS',
        highlightWhenNotDefault: true,
        tooltip: 'Filtrar por material',
        height: 36,
        onSelected: (val) => setState(() => _materialFilter = val),
        options: availableMaterials.map((mat) {
          final isAll = mat == 'TODOS';
          return SilmDropdownOption<String>(
            value: mat,
            label: isAll ? 'Todos los materiales' : mat,
            icon: isAll ? Icons.category_outlined : Icons.layers_rounded,
            dividerBefore: !isAll && availableMaterials.indexOf(mat) == 1,
          );
        }).toList(),
      );

      // 4. Segmented Switcher para cambiar entre Lista y Tarjetas (macOS standard)
      final viewModeSwitcher = Container(
        height: 36,
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: 'Vista de lista (macOS)',
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: () {
                    if (_isCardView) setState(() => _isCardView = false);
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: !_isCardView ? surfaceCard : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: !_isCardView
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(
                                    alpha: isVoxelDarkMode ? 0.2 : 0.06),
                                blurRadius: 3,
                                offset: const Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.view_agenda_outlined,
                          size: 15,
                          color: !_isCardView ? accentPetrol : textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Lista',
                          style: TextStyle(
                            color: !_isCardView ? textPrimary : textSecondary,
                            fontSize: 12,
                            fontWeight:
                                !_isCardView ? FontWeight.w600 : FontWeight.w500,
                            fontFamily: '-apple-system',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Tooltip(
              message: 'Vista de tarjetas (macOS)',
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: () {
                    if (!_isCardView) setState(() => _isCardView = true);
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: _isCardView ? surfaceCard : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: _isCardView
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(
                                    alpha: isVoxelDarkMode ? 0.2 : 0.06),
                                blurRadius: 3,
                                offset: const Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.grid_view_rounded,
                          size: 15,
                          color: _isCardView ? accentPetrol : textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Tarjetas',
                          style: TextStyle(
                            color: _isCardView ? textPrimary : textSecondary,
                            fontSize: 12,
                            fontWeight:
                                _isCardView ? FontWeight.w600 : FontWeight.w500,
                            fontFamily: '-apple-system',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

      // 5. Botón Nueva impresión estilo macOS
      final newPrintBtn = ElevatedButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PrintFormScreen(vm: vm, inventoryVm: inventoryVm),
          ),
        ),
        icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
        label: const Text(
          'Nueva impresión',
          style: TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            fontFamily: '-apple-system',
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: accentPetrol,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
          minimumSize: const Size(0, 36),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      );

      if (isNarrow) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: searchField),
                const SizedBox(width: 8),
                newPrintBtn,
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  periodSelector,
                  const SizedBox(width: 8),
                  materialSelector,
                  const SizedBox(width: 8),
                  viewModeSwitcher,
                ],
              ),
            ),
          ],
        );
      } else {
        return Row(
          children: [
            Expanded(child: searchField),
            const SizedBox(width: 10),
            periodSelector,
            const SizedBox(width: 10),
            materialSelector,
            const SizedBox(width: 10),
            viewModeSwitcher,
            const SizedBox(width: 10),
            newPrintBtn,
          ],
        );
      }
    });
  }

  Widget _statsBar(int count, double totalGrams, {bool isNarrow = false}) {
    final gramsStr = totalGrams % 1 == 0
        ? '${totalGrams.toInt()} g'
        : '${totalGrams.toStringAsFixed(1)} g';

    if (isNarrow) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: surfaceCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderSubtle),
        ),
        child: Wrap(
          spacing: 14,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.layers_outlined,
                    size: 14, color: accentPetrol),
                const SizedBox(width: 5),
                Text(
                  '$count ${count == 1 ? 'impresión' : 'impresiones'}',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFamily: '-apple-system',
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.scale_outlined, size: 14, color: accentPetrol),
                const SizedBox(width: 5),
                Text(
                  '$gramsStr consumidos',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFamily: '-apple-system',
                  ),
                ),
              ],
            ),
            if (_materialFilter != 'TODOS')
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: accentPetrol.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                  border:
                      Border.all(color: accentPetrol.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _materialFilter,
                      style: const TextStyle(
                        color: accentPetrol,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 3),
                    InkWell(
                      onTap: () => setState(() => _materialFilter = 'TODOS'),
                      borderRadius: BorderRadius.circular(4),
                      child: const Icon(Icons.close_rounded,
                          size: 12, color: accentPetrol),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7.5),
      decoration: BoxDecoration(
        color: surfaceCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderSubtle),
      ),
      child: Row(
        children: [
          const Icon(Icons.layers_outlined, size: 14, color: accentPetrol),
          const SizedBox(width: 6),
          Text(
            '$count ${count == 1 ? 'impresión registrada' : 'impresiones registradas'}',
            style: TextStyle(
              color: textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: '-apple-system',
            ),
          ),
          const SizedBox(width: 18),
          const Icon(Icons.scale_outlined, size: 14, color: accentPetrol),
          const SizedBox(width: 6),
          Text(
            '$gramsStr consumo total',
            style: TextStyle(
              color: textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: '-apple-system',
            ),
          ),
          if (_materialFilter != 'TODOS') ...[
            const SizedBox(width: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              decoration: BoxDecoration(
                color: accentPetrol.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: accentPetrol.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Filtro: $_materialFilter',
                    style: const TextStyle(
                      color: accentPetrol,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: () => setState(() => _materialFilter = 'TODOS'),
                    borderRadius: BorderRadius.circular(4),
                    child: const Icon(Icons.close_rounded,
                        size: 13, color: accentPetrol),
                  ),
                ],
              ),
            ),
          ],
          const Spacer(),
          if (count > 0)
            Text(
              'Promedio: ${(totalGrams / count).toStringAsFixed(1)} g / impresión',
              style: TextStyle(
                color: textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                fontFamily: '-apple-system',
              ),
            ),
        ],
      ),
    );
  }

  Widget _tableHeader(bool isNarrow, [int count = 0]) {
    if (isNarrow) {
      return Container(
        color: surfaceElevated.withValues(alpha: 0.45),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'PIEZA Y ARCHIVO ($count)',
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  fontFamily: '-apple-system',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'CONSUMO',
              style: TextStyle(
                color: textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                fontFamily: '-apple-system',
              ),
            ),
            const SizedBox(width: 36),
          ],
        ),
      );
    }

    return Container(
      color: surfaceElevated.withValues(alpha: 0.45),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              'PIEZA Y ARCHIVO',
              style: TextStyle(
                color: textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                fontFamily: '-apple-system',
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 3,
            child: Text(
              'SOLICITANTE',
              style: TextStyle(
                color: textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                fontFamily: '-apple-system',
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 3,
            child: Text(
              'MATERIAL E IMPRESORA',
              style: TextStyle(
                color: textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                fontFamily: '-apple-system',
              ),
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 85,
            child: Text(
              'FECHA',
              style: TextStyle(
                color: textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                fontFamily: '-apple-system',
              ),
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 85,
            child: Text(
              'CONSUMO',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                fontFamily: '-apple-system',
              ),
            ),
          ),
          const SizedBox(width: 36),
        ],
      ),
    );
  }

  Widget _recordRow(BuildContext context, PrintViewModel vm, PrintRecord r,
      {bool isNarrow = false}) {
    return _PrintRecordRow(
      key: ValueKey(r.id),
      record: r,
      vm: vm,
      inventoryVm: inventoryVm,
      onDelete: (rec) => _confirmDeleteRecord(context, vm, inventoryVm, rec),
      isNarrow: isNarrow,
    );
  }

  void _confirmDeleteRecord(
    BuildContext context,
    PrintViewModel vm,
    InventoryViewModel inventoryVm,
    PrintRecord r,
  ) {
    bool returnToStock = true;
    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: borderSubtle),
          ),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: semanticDanger, size: 22),
              const SizedBox(width: 8),
              Text(
                'Eliminar Registro',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Eliminar "${r.pieceType}"? Esta acción no se puede deshacer.',
                style: TextStyle(color: textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderSubtle),
                ),
                child: Row(
                  children: [
                    Checkbox(
                      value: returnToStock,
                      activeColor: accentPetrol,
                      checkColor: Colors.white,
                      onChanged: (val) {
                        setDialogState(() {
                          returnToStock = val ?? false;
                        });
                      },
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Devolver filamento al inventario',
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text('Cancelar',
                  style: TextStyle(color: textSecondary, fontSize: 12)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(dialogCtx).pop();
                try {
                  final restoredGrams = await inventoryVm.deletePrintRecord(
                    r,
                    returnToStock: returnToStock,
                  );
                  await vm.refresh();
                  if (context.mounted) {
                    final message = !returnToStock
                        ? 'Registro eliminado'
                        : restoredGrams == 0
                            ? 'Registro eliminado; no había carretes coincidentes para devolver el filamento'
                            : 'Registro eliminado y ${restoredGrams.toStringAsFixed(1)} g devueltos al inventario';
                    toast(context, message);
                  }
                } catch (error, stackTrace) {
                  debugPrint(
                      'Error al eliminar el registro de impresión: $error');
                  debugPrintStack(stackTrace: stackTrace);
                  if (context.mounted) {
                    toast(
                      context,
                      'No se pudo completar la eliminación: $error',
                      isError: true,
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: semanticDanger,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Eliminar',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaterialColorEntry {
  final String type;
  final VoxelColor voxelColor;
  final String fullName;

  _MaterialColorEntry({
    required this.type,
    required this.voxelColor,
    required this.fullName,
  });
}

class _PrintRecordRow extends StatefulWidget {
  final PrintRecord record;
  final PrintViewModel vm;
  final InventoryViewModel inventoryVm;
  final void Function(PrintRecord record) onDelete;
  final bool isNarrow;

  const _PrintRecordRow({
    super.key,
    required this.record,
    required this.vm,
    required this.inventoryVm,
    required this.onDelete,
    this.isNarrow = false,
  });

  @override
  State<_PrintRecordRow> createState() => _PrintRecordRowState();
}

class _PrintRecordRowState extends State<_PrintRecordRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.record;

    // Obtener lista única de materiales y colores
    final List<_MaterialColorEntry> distinctMaterials = [];
    final Set<String> seenKeys = {};

    for (final m in r.materials) {
      final vColor = findVoxelColor(value: m.color, name: m.colorName);
      final colorName = (m.colorName != null && m.colorName!.trim().isNotEmpty)
          ? m.colorName!.trim()
          : vColor.name;
      final fullName = '${m.type} $colorName'.trim();
      final key = '${m.type.trim().toUpperCase()}_${vColor.value}_$colorName';

      if (!seenKeys.contains(key)) {
        seenKeys.add(key);
        distinctMaterials.add(_MaterialColorEntry(
          type: m.type,
          voxelColor: vColor,
          fullName: fullName,
        ));
      }
    }

    if (distinctMaterials.isEmpty) {
      final fallback = findVoxelColor(hex: '#888887');
      distinctMaterials.add(_MaterialColorEntry(
        type: 'Material',
        voxelColor: fallback,
        fullName: 'Material',
      ));
    }

    final primaryColor = distinctMaterials.first.voxelColor;
    final dateStr = dateText(r.date);
    final isMultiQty = r.cantidad > 1;

    final hasProjectName = (r.projectName ?? '').trim().isNotEmpty;
    final mainTitle = hasProjectName ? r.projectName!.trim() : r.pieceType;
    final subtitleFileName =
        (hasProjectName && r.pieceType.trim() != r.projectName!.trim())
            ? r.pieceType
            : null;

    final totalGramsStr = r.totalGrams % 1 == 0
        ? '${r.totalGrams.toInt()} g'
        : '${r.totalGrams.toStringAsFixed(1)} g';

    final unitGramsStr = r.unitGrams % 1 == 0
        ? '${r.unitGrams.toInt()} g c/u'
        : '${r.unitGrams.toStringAsFixed(1)} g c/u';

    final optionsMenu = SizedBox(
      width: 32,
      height: 32,
      child: PopupMenuButton<String>(
        tooltip: 'Opciones de impresión',
        color: surfaceCard,
        elevation: 8,
        padding: EdgeInsets.zero,
        icon: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: _isHovered
                ? (isVoxelDarkMode
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFE5E7EB))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            Icons.more_horiz_rounded,
            size: 19,
            color: _isHovered ? textPrimary : textMuted,
          ),
        ),
        constraints: const BoxConstraints(minWidth: 140),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: borderSubtle),
        ),
        onSelected: (val) {
          if (val == 'edit') {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PrintFormScreen(
                  vm: widget.vm,
                  inventoryVm: widget.inventoryVm,
                  record: r,
                ),
              ),
            );
          } else if (val == 'delete') {
            widget.onDelete(r);
          }
        },
        itemBuilder: (ctx) => [
          PopupMenuItem(
            value: 'edit',
            height: 38,
            child: Row(
              children: [
                Icon(Icons.edit_outlined, size: 16, color: textPrimary),
                const SizedBox(width: 10),
                Text(
                  'Editar',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(height: 1),
          const PopupMenuItem(
            value: 'delete',
            height: 38,
            child: Row(
              children: [
                Icon(Icons.delete_outline, size: 16, color: semanticDanger),
                SizedBox(width: 10),
                Text(
                  'Eliminar',
                  style: TextStyle(
                    color: semanticDanger,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final baseRowColor = isVoxelDarkMode ? surfaceCard : Colors.white;
    final hoverRowColor =
        isVoxelDarkMode ? const Color(0xFF232834) : const Color(0xFFF3F5F8);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        padding: EdgeInsets.symmetric(
          horizontal: widget.isNarrow ? 16 : 18,
          vertical: widget.isNarrow ? 12 : 11,
        ),
        color: _isHovered ? hoverRowColor : baseRowColor,
        child: widget.isNarrow
            ? _buildNarrowLayout(
                r,
                primaryColor,
                mainTitle,
                subtitleFileName,
                isMultiQty,
                dateStr,
                distinctMaterials,
                totalGramsStr,
                unitGramsStr,
                optionsMenu,
              )
            : _buildWideLayout(
                r,
                primaryColor,
                mainTitle,
                subtitleFileName,
                isMultiQty,
                dateStr,
                distinctMaterials,
                totalGramsStr,
                unitGramsStr,
                optionsMenu,
              ),
      ),
    );
  }

  Widget _buildWideLayout(
    PrintRecord r,
    VoxelColor primaryColor,
    String mainTitle,
    String? subtitleFileName,
    bool isMultiQty,
    String dateStr,
    List<_MaterialColorEntry> distinctMaterials,
    String totalGramsStr,
    String unitGramsStr,
    Widget optionsMenu,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 1. Columna: PIEZA Y PROYECTO
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      mainTitle,
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isMultiQty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: accentPetrol.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: accentPetrol.withValues(alpha: 0.25),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        '× ${r.cantidad}',
                        style: const TextStyle(
                          color: accentPetrol,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  if (subtitleFileName != null &&
                      subtitleFileName.trim().isNotEmpty) ...[
                    Flexible(
                      child: Text(
                        subtitleFileName,
                        style: TextStyle(
                          color: textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      ' • ',
                      style: TextStyle(color: textMuted, fontSize: 12),
                    ),
                  ],
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: borderSubtle),
                    ),
                    child: Text(
                      r.figureCategory.trim().isNotEmpty
                          ? r.figureCategory.trim()
                          : 'Pieza 3D',
                      style: TextStyle(
                        color: textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),

        // 2. Columna: SOLICITANTE
        Expanded(
          flex: 3,
          child: (r.requesterName ?? '').trim().isNotEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      r.requesterName!.trim(),
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                        fontFamily: '-apple-system',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${r.requesterType ?? 'Solicitante'}${r.requesterId != null && r.requesterId!.isNotEmpty ? ' • ${r.requesterId}' : ''}',
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                        fontFamily: '-apple-system',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                )
              : Text(
                  'Sin solicitante',
                  style: TextStyle(
                    color: textMuted,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
        ),
        const SizedBox(width: 14),

        // 3. Columna: MATERIAL E IMPRESORA
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMaterialSubtitle(distinctMaterials),
              const SizedBox(height: 2.5),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      (r.printerName ?? '').trim().isNotEmpty
                          ? r.printerName!
                          : 'Estándar',
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if ((r.printTime ?? '').trim().isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4.5, vertical: 1),
                      decoration: BoxDecoration(
                        color: surfaceElevated,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: borderSubtle),
                      ),
                      child: Text(
                        '⏱ ${r.printTime}',
                        style: TextStyle(
                          color: textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),

        // 4. Columna: FECHA
        SizedBox(
          width: 85,
          child: Text(
            _HistoryState.formatShortDate(r.date),
            style: TextStyle(
              color: textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              fontFamily: '-apple-system',
            ),
          ),
        ),
        const SizedBox(width: 14),

        // 5. Columna: CONSUMO
        SizedBox(
          width: 85,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                totalGramsStr,
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  fontFamily: '-apple-system',
                ),
              ),
              const SizedBox(height: 1),
              Text(
                isMultiQty ? unitGramsStr : 'total',
                style: TextStyle(
                  color: textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),

        // 6. Columna: OPCIONES
        optionsMenu,
      ],
    );
  }

  Widget _buildNarrowLayout(
    PrintRecord r,
    VoxelColor primaryColor,
    String mainTitle,
    String? subtitleFileName,
    bool isMultiQty,
    String dateStr,
    List<_MaterialColorEntry> distinctMaterials,
    String totalGramsStr,
    String unitGramsStr,
    Widget optionsMenu,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      mainTitle,
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isMultiQty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: accentPetrol.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '× ${r.cantidad}',
                        style: const TextStyle(
                          color: accentPetrol,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  totalGramsStr,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  isMultiQty ? unitGramsStr : 'total',
                  style: TextStyle(
                    color: textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 4),
            optionsMenu,
          ],
        ),
        if (subtitleFileName != null && subtitleFileName.trim().isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitleFileName,
            style: TextStyle(
              color: textSecondary,
              fontSize: 12.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: surfaceElevated,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: borderSubtle),
              ),
              child: _buildMaterialSubtitle(distinctMaterials),
            ),
            if ((r.requesterName ?? '').trim().isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: surfaceElevated,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: borderSubtle),
                ),
                child: Text(
                  r.requesterName!.trim(),
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: surfaceElevated,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: borderSubtle),
              ),
              child: Text(
                '${(r.printerName ?? '').trim().isNotEmpty ? r.printerName! : 'Estándar'} • $dateStr${(r.printTime ?? '').trim().isNotEmpty ? ' • ⏱ ${r.printTime}' : ''}',
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 11.5,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMaterialSubtitle(List<_MaterialColorEntry> materials) {
    if (materials.length <= 1) {
      final m = materials.first;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          colorSwatchCircle(
            m.voxelColor.color,
            size: 9,
            isTransparent: m.voxelColor.isTransparent,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              m.fullName,
              style: TextStyle(
                color: textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.1,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }

    // Múltiples materiales: swatches circulares elegantes con tooltip
    final List<Widget> swatches = [];
    final bool hasOverflow = materials.length > 4;
    final int displayCount = hasOverflow ? 3 : materials.length;

    for (int i = 0; i < displayCount; i++) {
      final m = materials[i];
      swatches.add(
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Tooltip(
            message: m.fullName,
            waitDuration: const Duration(milliseconds: 200),
            child: colorSwatchCircle(
              m.voxelColor.color,
              size: 9,
              isTransparent: m.voxelColor.isTransparent,
            ),
          ),
        ),
      );
    }

    if (hasOverflow) {
      final remainingCount = materials.length - 3;
      final remainingNames =
          materials.skip(3).map((m) => m.fullName).join('\n');
      swatches.add(
        Tooltip(
          message: remainingNames,
          waitDuration: const Duration(milliseconds: 200),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: surfaceElevated,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: borderSubtle),
            ),
            child: Text(
              '+$remainingCount',
              style: TextStyle(
                color: textSecondary,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ...swatches,
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '${materials.length} materiales',
            style: TextStyle(
              color: textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _PrintRecordCard extends StatefulWidget {
  final PrintRecord record;
  final PrintViewModel vm;
  final InventoryViewModel inventoryVm;
  final void Function(PrintRecord record) onDelete;

  const _PrintRecordCard({
    super.key,
    required this.record,
    required this.vm,
    required this.inventoryVm,
    required this.onDelete,
  });

  @override
  State<_PrintRecordCard> createState() => _PrintRecordCardState();
}

class _PrintRecordCardState extends State<_PrintRecordCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    final List<_MaterialColorEntry> distinctMaterials = [];
    final Set<String> seenKeys = {};

    for (final m in r.materials) {
      final vColor = findVoxelColor(value: m.color, name: m.colorName);
      final colorName = (m.colorName != null && m.colorName!.trim().isNotEmpty)
          ? m.colorName!.trim()
          : vColor.name;
      final fullName = '${m.type} $colorName'.trim();
      final key = '${m.type.trim().toUpperCase()}_${vColor.value}_$colorName';

      if (!seenKeys.contains(key)) {
        seenKeys.add(key);
        distinctMaterials.add(_MaterialColorEntry(
          type: m.type,
          voxelColor: vColor,
          fullName: fullName,
        ));
      }
    }

    if (distinctMaterials.isEmpty) {
      final fallback = findVoxelColor(hex: '#888887');
      distinctMaterials.add(_MaterialColorEntry(
        type: 'Material',
        voxelColor: fallback,
        fullName: 'Material',
      ));
    }

    final primaryColor = distinctMaterials.first.voxelColor;
    final isMultiQty = r.cantidad > 1;

    final hasProjectName = (r.projectName ?? '').trim().isNotEmpty;
    final mainTitle = hasProjectName ? r.projectName!.trim() : r.pieceType;
    final subtitleFileName =
        (hasProjectName && r.pieceType.trim() != r.projectName!.trim())
            ? r.pieceType
            : null;

    final totalGramsStr = r.totalGrams % 1 == 0
        ? '${r.totalGrams.toInt()} g'
        : '${r.totalGrams.toStringAsFixed(1)} g';

    final unitGramsStr = r.unitGrams % 1 == 0
        ? '${r.unitGrams.toInt()} g c/u'
        : '${r.unitGrams.toStringAsFixed(1)} g c/u';

    final optionsMenu = SizedBox(
      width: 28,
      height: 28,
      child: PopupMenuButton<String>(
        tooltip: 'Opciones',
        color: surfaceCard,
        elevation: 8,
        padding: EdgeInsets.zero,
        icon: Icon(
          Icons.more_horiz_rounded,
          size: 18,
          color: _isHovered ? textPrimary : textMuted,
        ),
        constraints: const BoxConstraints(minWidth: 130),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: borderSubtle),
        ),
        onSelected: (val) {
          if (val == 'edit') {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PrintFormScreen(
                  vm: widget.vm,
                  inventoryVm: widget.inventoryVm,
                  record: r,
                ),
              ),
            );
          } else if (val == 'delete') {
            widget.onDelete(r);
          }
        },
        itemBuilder: (ctx) => [
          PopupMenuItem(
            value: 'edit',
            height: 36,
            child: Row(
              children: [
                Icon(Icons.edit_outlined, size: 15, color: textPrimary),
                const SizedBox(width: 8),
                Text('Editar',
                    style: TextStyle(
                        color: textPrimary,
                        fontSize: 12.5,
                        fontFamily: '-apple-system')),
              ],
            ),
          ),
          const PopupMenuDivider(height: 1),
          const PopupMenuItem(
            value: 'delete',
            height: 36,
            child: Row(
              children: [
                Icon(Icons.delete_outline, size: 15, color: semanticDanger),
                SizedBox(width: 8),
                Text('Eliminar',
                    style: TextStyle(
                        color: semanticDanger,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        fontFamily: '-apple-system')),
              ],
            ),
          ),
        ],
      ),
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PrintFormScreen(
                vm: widget.vm,
                inventoryVm: widget.inventoryVm,
                record: r,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _isHovered
                  ? accentPetrol.withValues(alpha: 0.35)
                  : borderSubtle,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                    alpha: isVoxelDarkMode
                        ? (_isHovered ? 0.35 : 0.2)
                        : (_isHovered ? 0.08 : 0.03)),
                blurRadius: _isHovered ? 12 : 6,
                offset: Offset(0, _isHovered ? 4 : 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header de tarjeta
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: surfaceElevated,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: borderSubtle),
                    ),
                    child: Text(
                      r.figureCategory.trim().isNotEmpty
                          ? r.figureCategory.trim()
                          : 'Pieza 3D',
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        fontFamily: '-apple-system',
                      ),
                    ),
                  ),
                  if (isMultiQty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: accentPetrol.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '× ${r.cantidad}',
                        style: const TextStyle(
                          color: accentPetrol,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  optionsMenu,
                ],
              ),
              const SizedBox(height: 10),

              // Título de la pieza
              Text(
                mainTitle,
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  fontFamily: '-apple-system',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitleFileName != null &&
                  subtitleFileName.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitleFileName,
                  style: TextStyle(
                    color: textSecondary,
                    fontSize: 11.5,
                    fontFamily: '-apple-system',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 10),

              Divider(
                  height: 1,
                  thickness: 1,
                  color: borderSubtle.withValues(alpha: 0.6)),
              const SizedBox(height: 10),

              // Solicitante
              if ((r.requesterName ?? '').trim().isNotEmpty) ...[
                Text(
                  r.requesterName!.trim(),
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    fontFamily: '-apple-system',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
              ],

              // Material & Impresora
              Row(
                children: [
                  colorSwatchCircle(
                    primaryColor.color,
                    size: 8,
                    isTransparent: primaryColor.isTransparent,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      distinctMaterials.first.fullName,
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        fontFamily: '-apple-system',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('•', style: TextStyle(color: textMuted, fontSize: 11)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      (r.printerName ?? '').trim().isNotEmpty
                          ? r.printerName!
                          : 'Estándar',
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 11.5,
                        fontFamily: '-apple-system',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Footer: Fecha y Gramos
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        _HistoryState.formatShortDate(r.date),
                        style: TextStyle(
                          color: textMuted,
                          fontSize: 11.5,
                          fontFamily: '-apple-system',
                        ),
                      ),
                      if ((r.printTime ?? '').trim().isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4.5, vertical: 1),
                          decoration: BoxDecoration(
                            color: surfaceElevated,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '⏱ ${r.printTime}',
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        totalGramsStr,
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          fontFamily: '-apple-system',
                        ),
                      ),
                      if (isMultiQty)
                        Text(
                          unitGramsStr,
                          style: TextStyle(
                            color: textMuted,
                            fontSize: 10,
                            fontFamily: '-apple-system',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 4. REGISTRO / EDICIÓN DE IMPRESIÓN
// ==========================================
class PrintFormScreen extends StatefulWidget {
  final PrintViewModel vm;
  final InventoryViewModel? inventoryVm;
  final PrintRecord? record;
  const PrintFormScreen(
      {super.key, required this.vm, this.inventoryVm, this.record});
  @override
  State<PrintFormScreen> createState() => _FormState();
}

class PredefinedPrinter {
  final String key;
  final String displayName;
  final String printerName;
  final int maxCount;
  final bool isUnique;

  const PredefinedPrinter({
    required this.key,
    required this.displayName,
    required this.printerName,
    this.maxCount = 1,
    this.isUnique = false,
  });
}

const List<PredefinedPrinter> predefinedPrinters = [
  PredefinedPrinter(
    key: 'flashforge_creator_3_pro',
    displayName: 'FLASHFORGE CREATOR 3 PRO',
    printerName: 'Flashforge Creator 3 Pro',
    maxCount: 1,
    isUnique: true,
  ),
  PredefinedPrinter(
    key: 'creality_ender_v3_se',
    displayName: 'CREALITY ENDER V3 SE',
    printerName: 'Creality Ender V3 SE',
    maxCount: 1,
    isUnique: true,
  ),
  PredefinedPrinter(
    key: 'bambulab_a1_mini_combo',
    displayName: 'BAMBULAB A1 MINI COMBO',
    printerName: 'Bambulab A1 Mini Combo',
    maxCount: 6,
    isUnique: false,
  ),
  PredefinedPrinter(
    key: 'bambu_lab_h2c',
    displayName: 'BAMBU LAB H2C',
    printerName: 'Bambu Lab H2C',
    maxCount: 2,
    isUnique: false,
  ),
];

class _PrinterFormEntry {
  String? selectedKey;
  Set<int> selectedUnits;
  final TextEditingController customNameController;
  final TextEditingController customCountController;

  _PrinterFormEntry({
    this.selectedKey,
    Set<int>? selectedUnits,
    String customName = '',
    String customCount = '1',
  })  : selectedUnits = selectedUnits ?? {1},
        customNameController = TextEditingController(text: customName),
        customCountController = TextEditingController(text: customCount);

  void dispose() {
    customNameController.dispose();
    customCountController.dispose();
  }

  bool get isConfigured {
    if (selectedKey == null) return false;
    if (selectedKey == 'custom') {
      return customNameController.text.trim().isNotEmpty;
    }
    return true;
  }
}

const List<String> kMaterialBrands = [
  'eSun',
  'Sunlu',
  'Polymaker',
  'Creality',
  'Bambu Lab',
  'Overture',
  'Prusament',
  'Anycubic',
  'Flashforge',
  'Printalot',
  'GST3D',
  'Hatchbox',
  'Kingroon',
  'Genérica',
  '+ Otra marca',
];

const List<String> kMaterialFinishes = [
  'Estándar',
  'Silk (Seda)',
  'Mate',
  'Glitter / Brillante',
  'Fibra de Carbono',
  'Transparente',
  'Madera / Wood',
  'Mármol / Marble',
  'Glow in Dark',
  'Otro',
];

class _FormState extends State<PrintFormScreen> {
  late final InventoryViewModel inventoryVm;
  bool _ownsInvVm = false;
  late TextEditingController name, notes, customCategory;
  late TextEditingController qtyController;
  late List<_PrinterFormEntry> printerEntries;
  int cantidad = 1;
  bool _hasMaterialCombination = false;
  String? category;
  DateTime selectedDate = DateTime.now();
  final categories = [
    'Pieza Funcional',
    'Arte / Decorativo',
    'Prototipo',
    'Repuesto',
    'Miniatura',
    'Otro'
  ];
  final types = [
    'PLA',
    'PETG',
    'ABS',
    'TPU',
    'ASA',
    'Nylon',
    'Carbon Fiber',
    'Resina',
    'Otro'
  ];
  late List<_MaterialForm> materials;
  bool _saving = false;
  bool _isDraggingBambu = false;
  BambuParsedPrint? _bambuParsed;
  String? _bambuError;

  Set<int> _parseUnitsFromName(String name, int count, int maxCount) {
    final regExp = RegExp(r'#(\d+)');
    final matches = regExp.allMatches(name);
    final units = <int>{};
    for (final m in matches) {
      final u = int.tryParse(m.group(1) ?? '');
      if (u != null && u >= 1 && u <= maxCount) {
        units.add(u);
      }
    }
    if (units.isNotEmpty) return units;
    final safeCount = count.clamp(1, maxCount);
    return List.generate(safeCount, (i) => i + 1).toSet();
  }

  List<_PrinterFormEntry> _parsePrintersFromRecord(
      String? recordPrinterName, int recordPrinterCount) {
    if (recordPrinterName == null || recordPrinterName.trim().isEmpty) {
      return [_PrinterFormEntry()];
    }
    final parts = recordPrinterName.split(' + ');
    final entries = <_PrinterFormEntry>[];
    for (final part in parts) {
      final cleanPart = part.trim();
      if (cleanPart.isEmpty) continue;
      final lower = cleanPart.toLowerCase();
      final match = predefinedPrinters.firstWhere(
        (p) =>
            p.key != 'custom' &&
            (p.printerName.toLowerCase() == lower ||
                cleanPart.toLowerCase().contains(p.printerName.toLowerCase()) ||
                p.displayName.toLowerCase().contains(lower)),
        orElse: () => const PredefinedPrinter(
          key: 'custom',
          displayName: '+ Nueva impresora / Otra',
          printerName: '',
          maxCount: 100,
        ),
      );
      if (match.key != 'custom') {
        final units = _parseUnitsFromName(cleanPart, 1, match.maxCount);
        entries.add(_PrinterFormEntry(
          selectedKey: match.key,
          selectedUnits: units,
        ));
      } else {
        entries.add(_PrinterFormEntry(
          selectedKey: 'custom',
          customName: cleanPart,
          customCount: '1',
        ));
      }
    }
    return entries.isNotEmpty ? entries : [_PrinterFormEntry()];
  }

  String requesterType = 'Estudiante';
  late TextEditingController requesterNameController;
  late TextEditingController requesterIdController;
  late TextEditingController customRequesterTypeController;
  late TextEditingController printHoursController;
  late TextEditingController printMinutesController;
  late TextEditingController projectNameController;

  List<String> getSelectedPrinterList() {
    final list = <String>[];
    for (final entry in printerEntries) {
      if (entry.selectedKey == null) continue;
      if (entry.selectedKey == 'custom') {
        final customName = entry.customNameController.text.trim();
        if (customName.isEmpty) continue;
        final count = int.tryParse(entry.customCountController.text) ?? 1;
        final safeCount = count.clamp(1, 100);
        if (safeCount == 1) {
          list.add(customName);
        } else {
          for (int i = 1; i <= safeCount; i++) {
            list.add('$customName (#$i)');
          }
        }
      } else {
        final p = predefinedPrinters.firstWhere(
          (x) => x.key == entry.selectedKey,
          orElse: () => const PredefinedPrinter(
            key: '',
            displayName: '',
            printerName: '',
          ),
        );
        if (p.printerName.isEmpty) continue;
        if (p.isUnique) {
          list.add(p.printerName);
        } else {
          final sortedUnits = entry.selectedUnits.toList()..sort();
          if (sortedUnits.isEmpty) {
            list.add(p.printerName);
          } else {
            for (final u in sortedUnits) {
              list.add('${p.printerName} (Impresora #$u)');
            }
          }
        }
      }
    }
    return list;
  }

  @override
  void initState() {
    super.initState();
    if (widget.inventoryVm != null) {
      inventoryVm = widget.inventoryVm!;
    } else {
      inventoryVm = InventoryViewModel(AppDatabase());
      _ownsInvVm = true;
    }

    final r = widget.record;
    _hasMaterialCombination = r?.hasMaterialCombination ?? false;
    name = TextEditingController(text: r?.pieceType ?? '');
    projectNameController = TextEditingController(text: r?.projectName ?? '');
    notes = TextEditingController(text: r?.notes ?? '');
    printerEntries =
        _parsePrintersFromRecord(r?.printerName, r?.printerCount ?? 1);

    cantidad = r?.cantidad ?? 1;
    if (cantidad < 1) cantidad = 1;
    qtyController = TextEditingController(text: '$cantidad');

    final savedReqType = r?.requesterType;
    if (savedReqType == 'Docente' ||
        savedReqType == 'Otro' ||
        savedReqType == 'Estudiante') {
      requesterType = savedReqType!;
    } else if (savedReqType != null && savedReqType.isNotEmpty) {
      requesterType = 'Otro';
    } else {
      requesterType = 'Estudiante';
    }
    requesterNameController =
        TextEditingController(text: r?.requesterName ?? '');
    requesterIdController = TextEditingController(text: r?.requesterId ?? '');
    customRequesterTypeController = TextEditingController(
      text: r?.customRequesterType ??
          (savedReqType != null &&
                  !['Estudiante', 'Docente'].contains(savedReqType)
              ? savedReqType
              : ''),
    );

    int initH = 0;
    int initM = 0;
    if (r?.printTime != null && r!.printTime!.isNotEmpty) {
      final hMatch =
          RegExp(r'(\d+)\s*h', caseSensitive: false).firstMatch(r.printTime!);
      final mMatch =
          RegExp(r'(\d+)\s*m', caseSensitive: false).firstMatch(r.printTime!);
      if (hMatch != null) initH = int.tryParse(hMatch.group(1) ?? '0') ?? 0;
      if (mMatch != null) initM = int.tryParse(mMatch.group(1) ?? '0') ?? 0;
      if (hMatch == null && mMatch == null) {
        initM = int.tryParse(r.printTime!.replaceAll(RegExp(r'\D'), '')) ?? 0;
      }
    }
    printHoursController =
        TextEditingController(text: initH > 0 ? '$initH' : '');
    printMinutesController =
        TextEditingController(text: initM > 0 ? '$initM' : '');

    if (r != null) {
      final savedCategory = r.figureCategory;
      if (categories.contains(savedCategory)) {
        category = savedCategory;
      } else {
        category = 'Otro';
      }
      customCategory =
          TextEditingController(text: category == 'Otro' ? savedCategory : '');
    } else {
      category = null;
      customCategory = TextEditingController();
    }

    selectedDate = r == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(r.date);
    materials = r?.materials
            .map((m) => _MaterialForm(
                types.contains(m.type) ? m.type : 'Otro',
                m.grams == 0 ? '' : '${m.grams}',
                m.color,
                m.colorName ?? '',
                m.combine,
                customType: types.contains(m.type) ? '' : m.type,
                brandText: m.brand ?? '',
                finishText: m.finish ?? '',
                selectedSpoolId: m.spoolId))
            .toList() ??
        [
          _MaterialForm('PLA', '', null, '', true),
        ];
  }

  @override
  void dispose() {
    name.dispose();
    projectNameController.dispose();
    notes.dispose();
    customCategory.dispose();
    qtyController.dispose();
    requesterNameController.dispose();
    requesterIdController.dispose();
    customRequesterTypeController.dispose();
    printHoursController.dispose();
    printMinutesController.dispose();
    for (final entry in printerEntries) {
      entry.dispose();
    }
    for (final material in materials) {
      material.dispose();
    }
    if (_ownsInvVm) inventoryVm.dispose();
    super.dispose();
  }

  VoxelColor _closestVoxelColor(int colorValue) {
    final r1 = (colorValue >> 16) & 0xFF;
    final g1 = (colorValue >> 8) & 0xFF;
    final b1 = colorValue & 0xFF;
    VoxelColor best = voxelColorPalette.first;
    int bestDist = 1 << 30;
    for (final vc in voxelColorPalette) {
      final r2 = (vc.value >> 16) & 0xFF;
      final g2 = (vc.value >> 8) & 0xFF;
      final b2 = vc.value & 0xFF;
      final dist =
          (r1 - r2) * (r1 - r2) + (g1 - g2) * (g1 - g2) + (b1 - b2) * (b1 - b2);
      if (dist < bestDist) {
        bestDist = dist;
        best = vc;
      }
    }
    return best;
  }

  int? _parseColorHexInt(String? hex) {
    if (hex == null || hex.trim().isEmpty) return null;
    var clean = hex.trim().replaceAll('#', '');
    if (clean.length == 6) clean = 'FF$clean';
    if (clean.length != 8) return null;
    return int.tryParse(clean, radix: 16);
  }

  InventoryItem? _findMatchingSpool(
      String materialType, int? targetColorValue) {
    final candidates = inventoryVm.inventoryItems
        .where((i) =>
            !i.isConsumable &&
            i.stockActual > 0 &&
            i.material.trim().toLowerCase() ==
                materialType.trim().toLowerCase())
        .toList();
    if (candidates.isEmpty) return null;
    if (targetColorValue == null) {
      candidates.sort((a, b) => b.stockActual.compareTo(a.stockActual));
      return candidates.first;
    }
    final r1 = (targetColorValue >> 16) & 0xFF;
    final g1 = (targetColorValue >> 8) & 0xFF;
    final b1 = targetColorValue & 0xFF;
    InventoryItem best = candidates.first;
    int bestDist = 1 << 30;
    for (final item in candidates) {
      final c = _parseColorHexInt(item.colorHex);
      if (c == null) continue;
      final r2 = (c >> 16) & 0xFF;
      final g2 = (c >> 8) & 0xFF;
      final b2 = c & 0xFF;
      final dist =
          (r1 - r2) * (r1 - r2) + (g1 - g2) * (g1 - g2) + (b1 - b2) * (b1 - b2);
      if (dist < bestDist) {
        bestDist = dist;
        best = item;
      }
    }
    return best;
  }

  void _applyBambuParsedPrint(BambuParsedPrint parsed) {
    name.text = parsed.pieceName;
    cantidad = math.max(1, parsed.pieceCount);
    qtyController.text = '$cantidad';

    if (parsed.hours > 0 || parsed.minutes > 0) {
      printHoursController.text = parsed.hours > 0 ? '${parsed.hours}' : '';
      printMinutesController.text =
          parsed.minutes > 0 ? '${parsed.minutes}' : '';
    }

    // Impresora detectada
    final model = parsed.printerModel?.trim() ?? '';
    if (model.isNotEmpty) {
      final lower = model.toLowerCase();
      String matchedKey = 'custom';
      if (lower.contains('a1 mini')) {
        matchedKey = 'bambulab_a1_mini_combo';
      } else if (lower.contains('h2c')) {
        matchedKey = 'bambu_lab_h2c';
      } else if (lower.contains('ender') && lower.contains('v3')) {
        matchedKey = 'creality_ender_v3_se';
      } else if (lower.contains('flashforge') || lower.contains('creator 3')) {
        matchedKey = 'flashforge_creator_3_pro';
      }
      for (final e in printerEntries) {
        e.dispose();
      }
      printerEntries = [
        _PrinterFormEntry(
          selectedKey: matchedKey,
          selectedUnits: {1},
          customName: matchedKey == 'custom' ? model : '',
        ),
      ];
    }

    // Filamentos detectados
    if (parsed.filaments.isNotEmpty) {
      for (final m in materials) {
        m.dispose();
      }
      final mapped = <_MaterialForm>[];
      for (final f in parsed.filaments) {
        final safeType = types.contains(f.type) ? f.type : 'Otro';
        final customT = types.contains(f.type) ? '' : f.type;
        final spool = _findMatchingSpool(f.type, f.colorValue);
        final closest =
            f.colorValue != null ? _closestVoxelColor(f.colorValue!) : null;
        final gramsPerPiece = cantidad > 1 ? (f.grams / cantidad) : f.grams;
        final spoolColorInt =
            spool != null ? _parseColorHexInt(spool.colorHex) : null;
        final fallbackBrand = parsed.sourceFormat.startsWith('Flashforge')
            ? 'Flashforge'
            : (parsed.sourceFormat.startsWith('Bambu')
                ? 'Bambu Lab'
                : 'Genérica');
        mapped.add(
          _MaterialForm(
            safeType,
            gramsPerPiece > 0 ? gramsPerPiece.toStringAsFixed(1) : '',
            spoolColorInt ?? closest?.value ?? f.colorValue,
            spool?.color ?? closest?.name ?? '',
            true,
            customType: customT,
            brandText: spool?.brand ?? fallbackBrand,
            finishText: spool?.finish ?? 'Estándar',
            selectedSpoolId: spool?.id,
          ),
        );
      }
      materials = mapped;
      _hasMaterialCombination = materials.length > 1;
    }

    // Especificaciones técnicas en notas (si el campo está vacío)
    if (notes.text.trim().isEmpty) {
      final specs = <String>[];
      if (parsed.layerHeight != null) {
        specs.add('Capa: ${parsed.layerHeight} mm');
      }
      if (parsed.nozzleDiameter != null) {
        specs.add('Boquilla: ${parsed.nozzleDiameter} mm');
      }
      if (parsed.infillDensity != null && parsed.infillDensity!.isNotEmpty) {
        specs.add('Relleno: ${parsed.infillDensity}');
      }
      if (specs.isNotEmpty) {
        notes.text =
            'Importado de ${parsed.sourceFormat} (${specs.join(' · ')})';
      }
    }

    _bambuParsed = parsed;
    _bambuError = null;
  }

  Future<void> _handleBambuBytes(String fileName, Uint8List bytes) async {
    try {
      final parsed = BambuFileParser.parseBytes(fileName, bytes);
      if (!mounted) return;
      setState(() => _applyBambuParsedPrint(parsed));
      toast(
        context,
        parsed.isSliced
            ? 'Archivo (${parsed.sourceFormat}) cargado: datos autorrellenados'
            : 'Archivo sin laminar cargado (agrega tiempo y gramos)',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _bambuError = e.toString());
      toast(context, 'No se pudo leer el archivo: $e', isError: true);
    }
  }

  Future<void> _pickBambuFile() async {
    try {
      const typeGroup = XTypeGroup(
        label: 'Archivos 3D (Bambu Studio, Flashforge 5, Cura)',
        extensions: BambuFileParser.supportedExtensions,
      );
      final file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file == null) return;
      if (!BambuFileParser.isSupportedFileName(file.name)) {
        if (!mounted) return;
        setState(() {
          _bambuError =
              'Formato no compatible (${file.name}). Usa .3mf, .gcode.3mf, .gcode, .gx o .ufp.';
        });
        return;
      }
      final bytes = await file.readAsBytes();
      await _handleBambuBytes(file.name, bytes);
    } catch (e) {
      if (!mounted) return;
      setState(() => _bambuError = 'Error al abrir el archivo: $e');
    }
  }

  Widget _buildBambuDropCard() {
    final parsed = _bambuParsed;
    return DropTarget(
      onDragEntered: (_) => setState(() => _isDraggingBambu = true),
      onDragExited: (_) => setState(() => _isDraggingBambu = false),
      onDragDone: (details) async {
        setState(() => _isDraggingBambu = false);
        if (details.files.isEmpty) return;
        final dropped = details.files.first;
        if (!BambuFileParser.isSupportedFileName(dropped.name)) {
          setState(() {
            _bambuError =
                'Archivo "${dropped.name}" no compatible. Usa .3mf, .gcode.3mf, .gcode, .gx o .ufp.';
          });
          return;
        }
        final bytes = await dropped.readAsBytes();
        await _handleBambuBytes(dropped.name, bytes);
      },
      child: InkWell(
        onTap: _pickBambuFile,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: 24,
            vertical: parsed == null ? 34 : 18,
          ),
          decoration: BoxDecoration(
            color: _isDraggingBambu
                ? accentPetrol.withValues(alpha: 0.08)
                : surfaceElevated.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _isDraggingBambu
                  ? accentPetrol
                  : (parsed != null
                      ? accentPetrol.withValues(alpha: 0.55)
                      : borderSubtle),
              width: _isDraggingBambu ? 1.6 : 1.0,
            ),
          ),
          child: parsed == null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.description_outlined,
                      size: 30,
                      color: _isDraggingBambu ? accentPetrol : textSecondary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _isDraggingBambu
                          ? 'Suelta el archivo para cargar los datos'
                          : 'Arrastra aquí tu archivo 3D para autocompletar',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'O ',
                          style: TextStyle(color: textSecondary, fontSize: 13),
                        ),
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: _pickBambuFile,
                            child: const Text(
                              'selecciona tu archivo',
                              style: TextStyle(
                                color: accentPetrol,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          ' (.3mf, .gcode, .gx, .ufp · Bambu Studio, Flashforge 5, Cura)',
                          style: TextStyle(color: textMuted, fontSize: 12.5),
                        ),
                      ],
                    ),
                    if (_bambuError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _bambuError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: semanticDanger,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (parsed.thumbnailBytes != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          parsed.thumbnailBytes!,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 56,
                            height: 56,
                            color: surfaceElevated,
                            child: const Icon(Icons.view_in_ar_rounded,
                                color: accentPetrol),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                    ] else ...[
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: accentPetrol.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.check_circle_outline_rounded,
                            color: accentPetrol, size: 22),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  parsed.fileName,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (parsed.isSliced
                                          ? semanticSuccess
                                          : semanticWarning)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  parsed.isSliced
                                      ? parsed.sourceFormat
                                      : 'Sin laminar',
                                  style: TextStyle(
                                    color: parsed.isSliced
                                        ? semanticSuccess
                                        : semanticWarning,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (parsed.totalGrams > 0)
                                '${parsed.totalGrams.toStringAsFixed(1)} g',
                              if (parsed.hours > 0 || parsed.minutes > 0)
                                '${parsed.hours}h ${parsed.minutes}m',
                              if (parsed.printerModel != null)
                                parsed.printerModel!,
                              '${parsed.pieceCount} pza(s)',
                              if (parsed.filaments.isNotEmpty)
                                parsed.filaments
                                    .map((f) => '${f.type} (${f.grams}g)')
                                    .join(' + '),
                            ].join(' · '),
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          if (!parsed.isSliced) ...[
                            const SizedBox(height: 3),
                            const Text(
                              'Este .3mf no incluye datos de laminado; revisa y completa tiempo y gramos abajo.',
                              style: TextStyle(
                                color: semanticWarning,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _pickBambuFile,
                      child: const Text('Cambiar'),
                    ),
                    IconButton(
                      tooltip: 'Quitar archivo',
                      icon: Icon(Icons.close_rounded,
                          size: 18, color: textSecondary),
                      onPressed: () => setState(() {
                        _bambuParsed = null;
                        _bambuError = null;
                      }),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildRequesterPanel() => formCard(
        title: 'Datos del Solicitante',
        subtitle:
            'Identificación institucional de quien solicita el servicio de impresión',
        icon: Icons.person_outline_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿Quién solicitó la impresión? *',
              style: TextStyle(
                color: textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _buildRequesterTypeChip('Estudiante', Icons.school_outlined),
                _buildRequesterTypeChip('Docente', Icons.badge_outlined),
                _buildRequesterTypeChip('Otro', Icons.person_outline),
              ],
            ),
            if (requesterType == 'Otro') ...[
              const SizedBox(height: 12),
              SizedBox(
                width: 340,
                child: TextField(
                  controller: customRequesterTypeController,
                  style: TextStyle(color: textPrimary, fontSize: 13),
                  decoration: fieldDecoration(
                    'Especificar tipo de solicitante *',
                    hint: 'Ej: Investigador / Administrativo / Externo',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 560;
                final fieldWidth = isWide
                    ? (constraints.maxWidth - 16) / 2
                    : constraints.maxWidth;
                final nameFieldWidth =
                    isWide ? (fieldWidth * 0.5) : constraints.maxWidth;
                final idFieldWidth = isWide
                    ? (fieldWidth * 0.25).clamp(120.0, fieldWidth)
                    : constraints.maxWidth;
                final idLabel = requesterType == 'Estudiante'
                    ? 'No. de Control *'
                    : (requesterType == 'Docente'
                        ? 'No. de Empleado *'
                        : 'No. de Identificación / Rol *');
                final idHint = requesterType == 'Estudiante'
                    ? 'Ej: 21120456'
                    : (requesterType == 'Docente'
                        ? 'Ej: DOC-4091'
                        : 'Ej: EXT-012');
                final idIcon = requesterType == 'Estudiante'
                    ? Icons.pin_outlined
                    : (requesterType == 'Docente'
                        ? Icons.badge_outlined
                        : Icons.credit_card_outlined);

                return Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: nameFieldWidth,
                      child: TextField(
                        controller: requesterNameController,
                        style: TextStyle(color: textPrimary, fontSize: 13),
                        decoration: fieldDecoration(
                          'Nombre del solicitante *',
                          hint: 'Ej: Juan Pérez Morales',
                          prefix: const Icon(Icons.person_outline,
                              size: 18, color: accentPetrol),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: idFieldWidth,
                      child: TextField(
                        controller: requesterIdController,
                        style: TextStyle(color: textPrimary, fontSize: 13),
                        decoration: fieldDecoration(
                          idLabel,
                          hint: idHint,
                          prefix: Icon(idIcon, size: 18, color: accentPetrol),
                        ).copyWith(
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      );

  Widget _buildRequesterTypeChip(String type, IconData icon) {
    final isSelected = requesterType == type;
    return InkWell(
      onTap: () => setState(() => requesterType = type),
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? accentPetrol.withValues(alpha: 0.15)
              : surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? accentPetrol : borderSubtle,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? accentPetrol : textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              type,
              style: TextStyle(
                color: isSelected ? textPrimary : textSecondary,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              const Icon(Icons.check, size: 14, color: accentPetrol),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPrintTimeInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tiempo total de impresión',
          style: TextStyle(
            color: textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: surfaceElevated,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(Icons.schedule, size: 16, color: accentPetrol),
              const SizedBox(width: 8),
              SizedBox(
                width: 36,
                child: TextField(
                  controller: printHoursController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    hintText: '0',
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                ),
              ),
              Text(' h  ',
                  style: TextStyle(
                      color: textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
              Container(width: 1, height: 18, color: borderSubtle),
              const SizedBox(width: 8),
              SizedBox(
                width: 36,
                child: TextField(
                  key: const ValueKey('print_minutes_field'),
                  controller: printMinutesController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                    TextInputFormatter.withFunction((oldValue, newValue) {
                      if (newValue.text.isEmpty) return newValue;
                      final m = int.tryParse(newValue.text);
                      if (m != null && m > 60) {
                        return const TextEditingValue(
                          text: '60',
                          selection: TextSelection.collapsed(offset: 2),
                        );
                      }
                      return newValue;
                    }),
                  ],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    hintText: '0',
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                  onChanged: (val) {
                    final m = int.tryParse(val);
                    if (m != null && m > 60) {
                      printMinutesController.text = '60';
                      printMinutesController.selection =
                          const TextSelection.collapsed(offset: 2);
                    }
                    setState(() {});
                  },
                ),
              ),
              Text(' min',
                  style: TextStyle(
                      color: textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPrinterInfoPanel() => formCard(
        title: 'DATOS DE LA IMPRESORA',
        subtitle: 'Identifica la impresora o impresoras utilizadas',
        icon: Icons.print_outlined,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final fitsInRow = constraints.maxWidth >= 520;
            final dropdownWidth = fitsInRow
                ? (constraints.maxWidth * 0.58).clamp(240.0, 380.0)
                : constraints.maxWidth;
            final countWidth = fitsInRow ? 204.0 : constraints.maxWidth;

            final allConfigured = printerEntries.isNotEmpty &&
                printerEntries.every((e) => e.isConfigured);

            return Column(
              key: const ValueKey('printer_info_panel'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...List.generate(printerEntries.length, (entryIndex) {
                  final entry = printerEntries[entryIndex];
                  final selectedPrinter = predefinedPrinters.firstWhere(
                    (p) => p.key == entry.selectedKey,
                    orElse: () => const PredefinedPrinter(
                      key: '',
                      displayName: '',
                      printerName: '',
                      maxCount: 1,
                    ),
                  );

                  return Padding(
                    padding: EdgeInsets.only(
                      bottom:
                          entryIndex < printerEntries.length - 1 ? 16.0 : 0.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: dropdownWidth,
                              child: DropdownButtonFormField<String>(
                                key: entryIndex == 0
                                    ? const ValueKey('printer_select_dropdown')
                                    : ValueKey(
                                        'printer_select_dropdown_$entryIndex'),
                                initialValue: entry.selectedKey,
                                isExpanded: true,
                                dropdownColor: surfaceElevated,
                                style:
                                    TextStyle(color: textPrimary, fontSize: 13),
                                iconEnabledColor: textSecondary,
                                hint: Text(
                                  printerEntries.length > 1
                                      ? 'Selecciona otra impresora *'
                                      : 'Selecciona una impresora *',
                                  style:
                                      TextStyle(color: textMuted, fontSize: 13),
                                ),
                                decoration: fieldDecoration(
                                  printerEntries.length > 1
                                      ? 'Impresora ${entryIndex + 1} *'
                                      : 'Impresora *',
                                ),
                                items: predefinedPrinters
                                    .map((p) => DropdownMenuItem(
                                          value: p.key,
                                          child: Text(
                                            p.displayName,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (val) {
                                  setState(() {
                                    entry.selectedKey = val;
                                    entry.selectedUnits = {1};
                                  });
                                },
                              ),
                            ),
                            if (printerEntries.length > 1) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                key: ValueKey('remove_printer_$entryIndex'),
                                tooltip: 'Eliminar impresora',
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                  color: semanticDanger.withValues(alpha: 0.85),
                                ),
                                onPressed: () {
                                  setState(() {
                                    final removed =
                                        printerEntries.removeAt(entryIndex);
                                    removed.dispose();
                                  });
                                },
                              ),
                            ],
                          ],
                        ),
                        if (entry.selectedKey != null &&
                            entry.selectedKey != 'custom' &&
                            !selectedPrinter.isUnique) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: List.generate(
                              selectedPrinter.maxCount,
                              (index) {
                                final unitNumber = index + 1;
                                final isSelected =
                                    entry.selectedUnits.contains(unitNumber);
                                return InkWell(
                                  key: ValueKey(
                                      'printer_unit_chip_${entryIndex}_$unitNumber'),
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    setState(() {
                                      if (isSelected) {
                                        if (entry.selectedUnits.length > 1) {
                                          entry.selectedUnits
                                              .remove(unitNumber);
                                        }
                                      } else {
                                        entry.selectedUnits.add(unitNumber);
                                      }
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 150),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? accentPetrol
                                          : surfaceElevated,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected
                                            ? accentPetrol
                                            : borderSubtle,
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isSelected
                                              ? Icons.check_box
                                              : Icons.check_box_outline_blank,
                                          size: 15,
                                          color: isSelected
                                              ? Colors.white
                                              : textSecondary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Impresora $unitNumber',
                                          style: TextStyle(
                                            color: isSelected
                                                ? Colors.white
                                                : textPrimary,
                                            fontSize: 12,
                                            fontWeight: isSelected
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        if (entry.selectedKey == 'custom') ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: dropdownWidth,
                                child: TextField(
                                  key: ValueKey(
                                      'printer_name_field_$entryIndex'),
                                  controller: entry.customNameController,
                                  textCapitalization: TextCapitalization.words,
                                  style: TextStyle(
                                      color: textPrimary, fontSize: 13),
                                  decoration: fieldDecoration(
                                    'Nombre de la nueva impresora *',
                                    hint: 'Ej: Prusa MK4',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              SizedBox(
                                width: countWidth,
                                child: TextField(
                                  key: ValueKey(
                                      'printer_count_field_$entryIndex'),
                                  controller: entry.customCountController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    TextInputFormatter.withFunction(
                                        (oldValue, newValue) {
                                      if (newValue.text.isEmpty) {
                                        return newValue;
                                      }
                                      final count = int.tryParse(newValue.text);
                                      return count != null &&
                                              count >= 1 &&
                                              count <= 100
                                          ? newValue
                                          : oldValue;
                                    }),
                                  ],
                                  style: TextStyle(
                                      color: textPrimary, fontSize: 13),
                                  decoration: fieldDecoration(
                                    'Número de impresoras *',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                }),
                if (allConfigured) ...[
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    key: const ValueKey('add_printer_button'),
                    onPressed: () {
                      setState(() {
                        printerEntries.add(_PrinterFormEntry());
                      });
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text(
                      'AGREGAR OTRA IMPRESORA',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accentPetrol,
                      side: const BorderSide(color: accentPetrol),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: inventoryVm,
        builder: (context, _) => Scaffold(
          appBar: darkAppBar(
            widget.record == null
                ? 'REGISTRO DE IMPRESIÓN'
                : 'EDITAR IMPRESIÓN',
            () => goBack(context),
          ),
          backgroundColor: AnalyticsPalette.background,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 32),
            children: [
              _buildRequesterPanel(),
                    const SizedBox(height: 16),
                    _buildPrinterInfoPanel(),
                    const SizedBox(height: 16),
                    formCard(
                      title: 'INFORMACIÓN DE LA PIEZA',
                      subtitle:
                          'Datos del proyecto, archivo 3D y tiempo de impresión',
                      icon: Icons.view_in_ar_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Nombre del proyecto
                        LayoutBuilder(
                          builder: (context, constraints) => SizedBox(
                            width: constraints.maxWidth > 500
                                ? constraints.maxWidth * 0.65
                                : double.infinity,
                            child: TextField(
                              key: const ValueKey('print_project_name_field'),
                              controller: projectNameController,
                              style:
                                  TextStyle(color: textPrimary, fontSize: 13),
                              decoration: fieldDecoration(
                                'Nombre del proyecto *',
                                hint:
                                    'Ej: Brazo robótico SILM / Tesis Manufactura 2026',
                                prefix: const Icon(Icons.folder_open_outlined,
                                    size: 18, color: accentPetrol),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Nombre del archivo 3D
                        LayoutBuilder(
                          builder: (context, constraints) => SizedBox(
                            width: constraints.maxWidth > 500
                                ? constraints.maxWidth * 0.65
                                : double.infinity,
                            child: TextField(
                              key: const ValueKey('print_piece_name_field'),
                              controller: name,
                              style:
                                  TextStyle(color: textPrimary, fontSize: 13),
                              decoration: fieldDecoration(
                                'Nombre del archivo *',
                                hint:
                                    'Ej: soporte_engrane_v2.stl / pinza_robotica.gcode',
                                prefix: const Icon(
                                    Icons.insert_drive_file_outlined,
                                    size: 18,
                                    color: accentPetrol),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Categoría a la medida de la opción más larga ("Arte / Decorativo")
                        SizedBox(
                          width: 230,
                          child: DropdownButtonFormField<String>(
                            initialValue: category,
                            isExpanded: true,
                            dropdownColor: surfaceElevated,
                            style: TextStyle(color: textPrimary, fontSize: 13),
                            iconEnabledColor: textSecondary,
                            hint: Text('Selecciona una categoría *',
                                style:
                                    TextStyle(color: textMuted, fontSize: 13)),
                            decoration: fieldDecoration('Categoría *'),
                            items: categories
                                .map((x) =>
                                    DropdownMenuItem(value: x, child: Text(x)))
                                .toList(),
                            onChanged: (x) => setState(() => category = x),
                          ),
                        ),
                        if (category == 'Otro') ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: 230,
                            child: TextField(
                              controller: customCategory,
                              style:
                                  TextStyle(color: textPrimary, fontSize: 13),
                              decoration:
                                  fieldDecoration('Categoría personalizada *'),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        // Fecha de fabricación a medida
                        SizedBox(
                          width: 230,
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2100),
                                initialDate: selectedDate,
                                builder: (context, child) => Theme(
                                  data: Theme.of(context).copyWith(
                                    colorScheme: ColorScheme.dark(
                                      primary: accentPetrol,
                                      onPrimary: textPrimary,
                                      surface: surfaceCard,
                                      onSurface: textPrimary,
                                    ),
                                  ),
                                  child: child!,
                                ),
                              );
                              if (!mounted || picked == null) return;
                              setState(() => selectedDate = picked);
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: surfaceElevated,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: borderSubtle),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today_outlined,
                                      size: 16, color: accentPetrol),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Fecha de fabricación',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: textSecondary,
                                            fontSize: 10,
                                          ),
                                        ),
                                        Text(
                                          dateText(selectedDate
                                              .millisecondsSinceEpoch),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(Icons.edit_calendar_outlined,
                                      size: 16, color: textSecondary),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Tiempo total de impresión (sin campo de cantidad de piezas)
                        _buildPrintTimeInput(),
                        const SizedBox(height: 12),

                        // Resumen en vivo contenido a medida
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 500),
                          child: _buildLiveConsumptionSummary(),
                        ),
                        const SizedBox(height: 18),
                        _buildBambuDropCard(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  formCard(
                    title: 'MATERIALES UTILIZADOS',
                    subtitle:
                        'Gramos consumidos POR UNIDAD de pieza individual',
                    icon: Icons.palette_outlined,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Combinación de material',
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Checkbox(
                          key: const ValueKey('material_combination_toggle'),
                          value: _hasMaterialCombination,
                          shape: const CircleBorder(),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          activeColor: AnalyticsPalette.accent,
                          onChanged: (value) => setState(
                            () => _hasMaterialCombination = value ?? false,
                          ),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...materials.asMap().entries.map(
                              (entry) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _materialCard(entry.key, entry.value),
                              ),
                            ),
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: () => setState(() => materials.add(
                                  _MaterialForm('PLA', '', null, '', true),
                                )),
                            icon: Icon(Icons.add_rounded,
                                size: 17, color: AnalyticsPalette.accentDark),
                            label: Text(
                              'AGREGAR OTRO MATERIAL',
                              style: TextStyle(
                                color: AnalyticsPalette.accentDark,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.4,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              side: BorderSide(color: AnalyticsPalette.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              backgroundColor: AnalyticsPalette.accentLight
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_hasMaterialCombination) ...[
                    _buildMaterialCombinationCard(),
                    const SizedBox(height: 16),
                  ],
                  formCard(
                    title: 'Comentarios y Observaciones',
                    subtitle:
                        'Notas adicionales sobre la impresión o incidencias',
                    icon: Icons.notes_rounded,
                    child: TextField(
                      controller: notes,
                      minLines: 2,
                      maxLines: 4,
                      style: TextStyle(color: textPrimary, fontSize: 13),
                      decoration: fieldDecoration('Comentarios / Observaciones',
                          hint:
                              'Notas sobre el acabado, tolerancias, propósito o incidencias'),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 240,
                      child: techButton(
                        'GUARDAR REGISTRO',
                        _save,
                        icon: Icons.save_outlined,
                        color: AnalyticsPalette.accent,
                        height: 44,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

  Widget _buildLiveConsumptionSummary() {
    final printerList = getSelectedPrinterList();
    final printerCount = printerList.isEmpty ? 1 : printerList.length;
    final unitGrams = materials.fold(
        0.0, (s, m) => s + (double.tryParse(m.grams.text) ?? 0.0));
    final totalGrams = unitGrams * printerCount;

    if (unitGrams <= 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderSubtle),
        ),
        child: Row(
          children: [
            Icon(Icons.scale_outlined, size: 16, color: textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Ingresa los gramos de material para calcular el consumo total',
                style: TextStyle(color: textMuted, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    final String originText;
    if (printerCount > 1) {
      if (materials.length > 1) {
        originText =
            'Origen: ${unitGrams.toStringAsFixed(1)} g por impresión (${materials.length} materiales) × $printerCount impresoras';
      } else {
        originText =
            'Origen: ${unitGrams.toStringAsFixed(1)} g por impresión × $printerCount impresoras';
      }
    } else {
      if (materials.length > 1) {
        originText =
            'Origen: ${unitGrams.toStringAsFixed(1)} g sumando ${materials.length} materiales para 1 impresión';
      } else {
        originText = 'Origen: peso unitario de 1 impresión';
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accentPetrol.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: accentPetrol.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child:
                const Icon(Icons.scale_outlined, size: 16, color: accentPetrol),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      printerCount > 1
                          ? 'Consumo total ($printerCount impresoras): '
                          : 'Consumo total: ',
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      '${totalGrams.toStringAsFixed(1)} g',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  originText,
                  style: TextStyle(
                    color: textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMaterialCombinationCard() {
    final printerList = getSelectedPrinterList();
    final printerCount = printerList.isEmpty ? 1 : printerList.length;
    final unitGrams = materials.fold(
      0.0,
      (sum, material) => sum + (double.tryParse(material.grams.text) ?? 0.0),
    );
    final totalBatchGrams = unitGrams * printerCount;
    final rows = materials.map((material) {
      final materialName =
          material.type == 'Otro' ? material.customType.trim() : material.type;
      final grams = double.tryParse(material.grams.text) ?? 0.0;
      return TableRow(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Text(
              materialName.isEmpty ? 'Sin especificar' : materialName,
              style: TextStyle(color: textPrimary, fontSize: 12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Row(
              children: [
                if (material.color != null)
                  colorSwatchCircle(Color(material.color!), size: 12)
                else
                  Icon(Icons.circle_outlined, size: 12, color: textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    material.colorName.isEmpty
                        ? 'Sin seleccionar'
                        : material.colorName,
                    style: TextStyle(
                      color:
                          material.colorName.isEmpty ? textMuted : textPrimary,
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Text(
              '${grams.toStringAsFixed(1)} g',
              textAlign: TextAlign.right,
              style: TextStyle(color: textPrimary, fontSize: 12),
            ),
          ),
        ],
      );
    }).toList();

    return KeyedSubtree(
      key: const ValueKey('material_combination_card'),
      child: formCard(
        title: 'Combinación de material y colores',
        subtitle: 'Materiales, colores y gramos consumidos',
        icon: Icons.merge_type_rounded,
        child: Table(
          columnWidths: const {
            0: FlexColumnWidth(1),
            1: FlexColumnWidth(1.5),
            2: FlexColumnWidth(0.9),
          },
          border: TableBorder(
            horizontalInside: BorderSide(color: borderSubtle),
            bottom: BorderSide(color: borderSubtle),
          ),
          children: [
            TableRow(
              decoration: BoxDecoration(color: surfaceElevated),
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  child: Text(
                    'MATERIAL',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  child: Text(
                    'COLOR',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  child: Text(
                    'GRAMOS',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            ...rows,
            TableRow(
              decoration: BoxDecoration(
                color: accentPetrol.withValues(alpha: 0.08),
              ),
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Text(
                    'TOTAL USADO',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Text(
                    printerCount == 1
                        ? '1 impresión'
                        : '$printerCount impresoras',
                    style: TextStyle(color: textSecondary, fontSize: 11),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${unitGrams.toStringAsFixed(1)} g / pieza',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: accentPetrol,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (printerCount > 1)
                        Text(
                          'Total: ${totalBatchGrams.toStringAsFixed(1)} g',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _materialCard(int index, _MaterialForm m) {
    final effectiveType = m.type == 'Otro' ? m.customType : m.type;
    final enteredUnitGrams = double.tryParse(m.grams.text) ?? 0.0;
    final printerList = getSelectedPrinterList();
    final printerCount = printerList.isEmpty ? 1 : printerList.length;
    final totalBatchGrams = enteredUnitGrams * printerCount;
    final currentStock = inventoryVm.getAvailableStock(
      effectiveType,
      colorName: m.colorName.isEmpty ? null : m.colorName,
      colorValue: m.color,
      preferredItemId: m.selectedSpoolId,
    );
    final isOverStock = totalBatchGrams > currentStock && currentStock > 0;
    final isStandardColor =
        m.color != null && voxelColorPalette.any((c) => c.value == m.color);

    int? dropdownColorValue;
    if (m.color == null && m.colorName.isEmpty) {
      dropdownColorValue = null;
    } else if (isStandardColor) {
      dropdownColorValue = m.color;
    } else {
      dropdownColorValue = -1;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'MATERIAL ${index + 1}',
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              if (index > 0)
                InkWell(
                  onTap: () => setState(() => materials.removeAt(index)),
                  borderRadius: BorderRadius.circular(4),
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(Icons.close, size: 16, color: semanticDanger),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Builder(builder: (context) {
            final filamentSpools = inventoryVm.inventoryItems
                .where((item) => !item.isConsumable)
                .toList();
            final selectedSpoolValue =
                filamentSpools.any((i) => i.id == m.selectedSpoolId)
                    ? m.selectedSpoolId
                    : null;
            if (filamentSpools.isEmpty) return const SizedBox.shrink();
            return Column(
              children: [
                DropdownButtonFormField<String?>(
                  key: ValueKey('spool_picker_${index}_$selectedSpoolValue'),
                  initialValue: selectedSpoolValue,
                  isExpanded: true,
                  dropdownColor: surfaceCard,
                  style: TextStyle(color: textPrimary, fontSize: 12),
                  iconEnabledColor: textSecondary,
                  decoration: fieldDecoration(
                    'Carrete del inventario (opcional)',
                    hint: 'Seleccionar carrete existente...',
                    prefix: const Icon(Icons.tune_outlined,
                        size: 15, color: accentPetrol),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('- Selección manual libre o elegir carrete -',
                          style: TextStyle(fontSize: 12, color: textMuted)),
                    ),
                    ...filamentSpools.map((item) {
                      final statusText = item.isEnUso ? 'En uso' : 'Sellado';
                      final locText = item.effectiveLocation;
                      final externalText =
                          item.isExternal ? ' • EXTERNO' : '';
                      return DropdownMenuItem<String?>(
                        value: item.id,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            colorSwatchCircle(parseHex(item.colorHex), size: 9),
                            const SizedBox(width: 8),
                            Text(
                              '${item.material} ${item.color} (${item.brand}) • ${item.stockActual.toInt()}g • $locText • $statusText$externalText',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                  onChanged: (spoolId) {
                    setState(() {
                      m.selectedSpoolId = spoolId;
                      if (spoolId != null) {
                        final item = filamentSpools
                            .where((i) => i.id == spoolId)
                            .firstOrNull;
                        if (item != null) {
                          if (types.contains(item.material)) {
                            m.type = item.material;
                            m.customType = '';
                          } else {
                            m.type = 'Otro';
                            m.customType = item.material;
                          }
                          m.colorName = item.color;
                          final matchVc = voxelColorPalette
                              .where(
                                (vc) =>
                                    vc.name.toLowerCase() ==
                                        item.color.toLowerCase() ||
                                    (vc.color.toARGB32() & 0xFFFFFF)
                                            .toRadixString(16)
                                            .toUpperCase() ==
                                        item.colorHex
                                            .replaceAll('#', '')
                                            .toUpperCase(),
                              )
                              .firstOrNull;
                          if (matchVc != null) {
                            m.color = matchVc.value;
                          } else {
                            final hexVal = item.colorHex.replaceAll('#', '');
                            m.color = int.tryParse('FF$hexVal', radix: 16) ??
                                0xFF888888;
                          }
                          if (kMaterialBrands.contains(item.brand)) {
                            m.selectedBrand = item.brand;
                          } else {
                            m.selectedBrand = '+ Otra marca';
                            m.customBrand.text = item.brand;
                          }
                          if (kMaterialFinishes.contains(item.finish)) {
                            m.selectedFinish = item.finish;
                          } else {
                            m.selectedFinish = 'Otro';
                            m.customFinish.text = item.finish;
                          }
                        }
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
              ],
            );
          }),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.start,
            children: [
              // Tipo de material a la medida de la opción más larga ("Carbon Fiber")
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<String>(
                  key: ValueKey('type_${index}_${m.type}'),
                  initialValue: types.contains(m.type) ? m.type : 'Otro',
                  isExpanded: true,
                  dropdownColor: surfaceElevated,
                  style: TextStyle(color: textPrimary, fontSize: 13),
                  iconEnabledColor: textSecondary,
                  decoration: fieldDecoration('Tipo *'),
                  items: types
                      .map((x) => DropdownMenuItem(value: x, child: Text(x)))
                      .toList(),
                  onChanged: (x) => setState(() => m.type = x!),
                ),
              ),
              // Color a la medida de la opción más larga ("Personalizado...", "Transparente"), vacío por default
              SizedBox(
                width: 205,
                child: DropdownButtonFormField<int?>(
                  key: ValueKey('color_${index}_${m.color}_${m.colorName}'),
                  initialValue: dropdownColorValue,
                  isExpanded: true,
                  dropdownColor: surfaceElevated,
                  style: TextStyle(color: textPrimary, fontSize: 13),
                  iconEnabledColor: textSecondary,
                  hint: Text(
                    'Seleccionar...',
                    style: TextStyle(color: textMuted, fontSize: 13),
                  ),
                  decoration: fieldDecoration('Color *'),
                  items: [
                    ...voxelColorPalette.map((vc) => DropdownMenuItem<int?>(
                          value: vc.value,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              colorSwatchCircle(vc.color,
                                  size: 10, isTransparent: vc.isTransparent),
                              const SizedBox(width: 8),
                              Text(vc.name,
                                  style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        )),
                    DropdownMenuItem<int?>(
                      value: -1,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.palette_outlined,
                              size: 14, color: accentPetrol),
                          const SizedBox(width: 8),
                          Text(
                            !isStandardColor && m.colorName.isNotEmpty
                                ? m.colorName
                                : 'Personalizado...',
                            style: const TextStyle(
                              fontSize: 12,
                              color: accentPetrol,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  onChanged: (val) async {
                    if (val == -1) {
                      final picked = await showCustomColorDialog(
                        context,
                        initialColor: m.color != null
                            ? Color(m.color!)
                            : const Color(0xFF2563EB),
                        initialName: m.colorName,
                      );
                      if (mounted) {
                        if (picked != null) {
                          setState(() {
                            m.color = ((picked.color.a * 255).round() << 24) |
                                ((picked.color.r * 255).round() << 16) |
                                ((picked.color.g * 255).round() << 8) |
                                ((picked.color.b * 255).round());
                            m.colorName = picked.name;
                          });
                        } else {
                          setState(() {});
                        }
                      }
                    } else if (val != null) {
                      final selected =
                          voxelColorPalette.firstWhere((c) => c.value == val);
                      setState(() {
                        m.color = val;
                        m.colorName = selected.name;
                      });
                    }
                  },
                ),
              ),
              // Gramos c/u del tamaño para 4 caracteres
              SizedBox(
                width: 80,
                child: TextField(
                  key: ValueKey('material_grams_$index'),
                  controller: m.grams,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(4),
                  ],
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textPrimary, fontSize: 13),
                  decoration: fieldDecoration('Gramos *', hint: '0').copyWith(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 12)),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              // Marca del material (opciones con selector)
              SizedBox(
                width: 155,
                child: DropdownButtonFormField<String?>(
                  key: ValueKey('brand_${index}_${m.selectedBrand}'),
                  initialValue: m.selectedBrand,
                  isExpanded: true,
                  dropdownColor: surfaceElevated,
                  style: TextStyle(color: textPrimary, fontSize: 13),
                  iconEnabledColor: textSecondary,
                  hint: Text(
                    'Seleccionar...',
                    style: TextStyle(color: textMuted, fontSize: 13),
                  ),
                  decoration: fieldDecoration('Marca'),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(
                        'Sin especificar',
                        style: TextStyle(color: textMuted, fontSize: 12),
                      ),
                    ),
                    ...kMaterialBrands.map((b) => DropdownMenuItem<String?>(
                          value: b,
                          child: Text(
                            b,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: b == '+ Otra marca'
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              color: b == '+ Otra marca'
                                  ? accentPetrol
                                  : textPrimary,
                            ),
                          ),
                        )),
                  ],
                  onChanged: (val) => setState(() => m.selectedBrand = val),
                ),
              ),
              // Acabado del material (opciones con selector)
              SizedBox(
                width: 175,
                child: DropdownButtonFormField<String?>(
                  key: ValueKey('finish_${index}_${m.selectedFinish}'),
                  initialValue: m.selectedFinish,
                  isExpanded: true,
                  dropdownColor: surfaceElevated,
                  style: TextStyle(color: textPrimary, fontSize: 13),
                  iconEnabledColor: textSecondary,
                  hint: Text(
                    'Seleccionar...',
                    style: TextStyle(color: textMuted, fontSize: 13),
                  ),
                  decoration: fieldDecoration('Acabado'),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(
                        'Sin especificar',
                        style: TextStyle(color: textMuted, fontSize: 12),
                      ),
                    ),
                    ...kMaterialFinishes.map((f) => DropdownMenuItem<String?>(
                          value: f,
                          child: Text(f, style: const TextStyle(fontSize: 12)),
                        )),
                  ],
                  onChanged: (val) => setState(() => m.selectedFinish = val),
                ),
              ),
            ],
          ),
          if (m.selectedBrand == '+ Otra marca' ||
              m.selectedFinish == 'Otro') ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                if (m.selectedBrand == '+ Otra marca')
                  SizedBox(
                    width: 220,
                    child: TextField(
                      controller: m.customBrand,
                      style: TextStyle(color: textPrimary, fontSize: 13),
                      decoration: fieldDecoration('Marca personalizada *'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                if (m.selectedFinish == 'Otro')
                  SizedBox(
                    width: 220,
                    child: TextField(
                      controller: m.customFinish,
                      style: TextStyle(color: textPrimary, fontSize: 13),
                      decoration: fieldDecoration('Acabado personalizado *'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
              ],
            ),
          ],
          if (m.type == 'Otro') ...[
            const SizedBox(height: 10),
            SizedBox(
              width: 250,
              child: TextField(
                decoration:
                    fieldDecoration('Nombre del material personalizado *'),
                style: TextStyle(color: textPrimary, fontSize: 13),
                onChanged: (x) => setState(() => m.customType = x),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bgBase.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isOverStock
                    ? semanticWarning.withValues(alpha: 0.6)
                    : borderSubtle.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  currentStock > 0
                      ? Icons.inventory_2_outlined
                      : Icons.info_outline,
                  size: 13,
                  color: currentStock > 0
                      ? (currentStock <= 200 ? semanticWarning : textSecondary)
                      : textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    m.color == null && m.colorName.isEmpty
                        ? 'Selecciona un color para consultar el stock disponible'
                        : (printerCount > 1 && enteredUnitGrams > 0
                            ? 'Stock: ${currentStock.toStringAsFixed(1)} g · Total ($printerCount imp): ${totalBatchGrams.toStringAsFixed(1)} g (${enteredUnitGrams.toStringAsFixed(1)}g × $printerCount)'
                            : 'Stock disponible: ${currentStock.toStringAsFixed(1)} g'),
                    style: TextStyle(
                      color: currentStock > 0
                          ? (currentStock <= 200
                              ? semanticWarning
                              : textSecondary)
                          : textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isOverStock) ...[
                  const SizedBox(width: 6),
                  Text(
                    '¡Supera en ${(totalBatchGrams - currentStock).toStringAsFixed(1)}g!',
                    style: const TextStyle(
                      color: semanticWarning,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final reqName = requesterNameController.text.trim();
    if (reqName.isEmpty) {
      toast(context, 'Falta el nombre de quien solicitó la impresión',
          isError: true);
      return;
    }
    if (requesterType == 'Otro' &&
        customRequesterTypeController.text.trim().isEmpty) {
      toast(context, 'Especifica el tipo de solicitante', isError: true);
      return;
    }
    final reqId = requesterIdController.text.trim();
    if (reqId.isEmpty) {
      if (requesterType == 'Estudiante') {
        toast(context, 'Falta el No. de Control del estudiante', isError: true);
      } else if (requesterType == 'Docente') {
        toast(context, 'Falta el No. de Empleado del docente', isError: true);
      } else {
        toast(context, 'Falta el número de identificación del solicitante',
            isError: true);
      }
      return;
    }
    final projName = projectNameController.text.trim();
    if (projName.isEmpty) {
      toast(context, 'Falta el nombre del proyecto', isError: true);
      return;
    }
    final fileName = name.text.trim();
    if (fileName.isEmpty) {
      toast(context, 'Falta el nombre del archivo', isError: true);
      return;
    }
    final h = int.tryParse(printHoursController.text.trim()) ?? 0;
    final m = int.tryParse(printMinutesController.text.trim()) ?? 0;
    if (m > 60) {
      toast(context, 'Los minutos no pueden ser mayores a 60', isError: true);
      return;
    }
    String? formattedPrintTime;
    if (h > 0 || m > 0) {
      if (h > 0 && m > 0) {
        formattedPrintTime = '${h}h ${m}m';
      } else if (h > 0) {
        formattedPrintTime = '${h}h';
      } else {
        formattedPrintTime = '${m}m';
      }
    }

    for (int i = 0; i < printerEntries.length; i++) {
      final entry = printerEntries[i];
      if (entry.selectedKey == null) {
        toast(
          context,
          printerEntries.length > 1
              ? 'Selecciona la impresora #${i + 1}'
              : 'Selecciona una impresora',
          isError: true,
        );
        return;
      }
      if (entry.selectedKey == 'custom') {
        final customName = entry.customNameController.text.trim();
        if (customName.isEmpty) {
          toast(context, 'Falta el nombre de la nueva impresora',
              isError: true);
          return;
        }
      }
    }

    final printerList = getSelectedPrinterList();
    if (printerList.isEmpty) {
      toast(context, 'Selecciona al menos una impresora', isError: true);
      return;
    }

    if (category == null || category!.isEmpty) {
      toast(context, 'Selecciona una categoría para la pieza', isError: true);
      return;
    }
    final finalCategory =
        category == 'Otro' ? customCategory.text.trim() : category!;
    if (finalCategory.isEmpty) {
      toast(context, 'Especifica la categoría personalizada', isError: true);
      return;
    }

    final totalPrinters = printerList.length;
    final result = <MaterialData>[];
    bool hasOverStock = false;
    final overStockDetails = <String>[];

    for (final m in materials) {
      final type = m.type == 'Otro' ? m.customType : m.type;
      if (type.trim().isEmpty) {
        toast(context, 'Falta especificar el tipo de material', isError: true);
        return;
      }
      if (m.color == null && m.colorName.isEmpty) {
        toast(context, 'Falta seleccionar el color para el material $type',
            isError: true);
        return;
      }
      final g = double.tryParse(m.grams.text) ?? 0;
      if (g <= 0) {
        toast(
          context,
          'Ingresa los gramos consumidos por impresión para $type (debe ser mayor a 0)',
          isError: true,
        );
        return;
      }
      final avail = inventoryVm.getAvailableStock(
        type,
        colorName: m.colorName.isEmpty ? null : m.colorName,
        colorValue: m.color,
      );
      final totalBatch = g * (widget.record != null ? 1 : totalPrinters);
      if (totalBatch > avail && avail > 0) {
        hasOverStock = true;
        overStockDetails.add(
            '$type (${m.colorName.isNotEmpty ? m.colorName : 'Color'}): requiere ${totalBatch.toStringAsFixed(1)}g ($g g × $totalPrinters ${totalPrinters == 1 ? 'impresora' : 'impresoras'}) pero solo hay ${avail.toStringAsFixed(1)}g en inventario');
      }

      final brandVal = m.finalBrand;
      final finishVal = m.finalFinish;
      result.add(MaterialData(
        type: type,
        grams: g,
        color: m.color ?? 0xFF808080,
        colorName: m.colorName.isEmpty ? null : m.colorName,
        combine: m.combine,
        brand: brandVal.isNotEmpty ? brandVal : null,
        finish: finishVal.isNotEmpty ? finishVal : null,
        spoolId: m.selectedSpoolId,
      ));
    }

    if (hasOverStock) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          backgroundColor: surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: borderSubtle),
          ),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: semanticWarning, size: 22),
              const SizedBox(width: 8),
              Text(
                'Stock insuficiente',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Los gramos requeridos superan el stock en inventario:',
                style: TextStyle(color: textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 8),
              ...overStockDetails.map((det) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text('• $det',
                        style: const TextStyle(
                            color: semanticWarning,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  )),
              const SizedBox(height: 12),
              Text('¿Deseas guardar de todos modos?',
                  style: TextStyle(color: textPrimary, fontSize: 13)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              child: Text('Cancelar', style: TextStyle(color: textSecondary)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dlgCtx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: accentPetrol,
                foregroundColor: textPrimary,
              ),
              child: const Text('Continuar y Guardar'),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }

    setState(() => _saving = true);
    try {
      if (widget.record != null) {
        // En modo edición: restituir primero el consumo anterior
        final oldQty = widget.record!.cantidad;
        for (final oldM in widget.record!.materials) {
          await inventoryVm.restoreGrams(
            oldM.type,
            oldM.grams * oldQty,
            colorName: oldM.colorName,
            colorValue: oldM.color,
          );
        }

        // Descontar nuevo consumo (1 registro en edición)
        bool hasLowStockAlert = false;
        for (final newM in result) {
          final isLow = await inventoryVm.deductGrams(
            newM.type,
            newM.grams,
            colorName: newM.colorName,
            colorValue: newM.color,
            preferredItemId: newM.spoolId,
          );
          if (isLow) hasLowStockAlert = true;
        }

        await widget.vm.saveRecord(PrintRecord(
          id: widget.record!.id,
          pieceType: fileName,
          projectName: projName,
          figureCategory: finalCategory,
          date: selectedDate.millisecondsSinceEpoch,
          materials: result,
          notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
          printerName: printerList.first,
          printerCount: 1,
          hasMaterialCombination: _hasMaterialCombination,
          cantidad: 1,
          requesterType: requesterType,
          requesterName: reqName,
          requesterId: reqId,
          customRequesterType: requesterType == 'Otro'
              ? customRequesterTypeController.text.trim()
              : null,
          printTime: formattedPrintTime,
        ));

        if (!mounted) return;
        if (hasLowStockAlert) {
          toast(
            context,
            'Registro actualizado. ¡Alerta: filamento con stock bajo (≤ 20%)!',
            isError: true,
          );
        } else {
          toast(context, 'Registro de impresión actualizado correctamente');
        }
        Navigator.pop(context);
      } else {
        // Modo nuevo registro: si hay varias impresoras, se crean varios registros independientes
        bool hasLowStockAlert = false;
        for (final newM in result) {
          final isLow = await inventoryVm.deductGrams(
            newM.type,
            newM.grams * totalPrinters,
            colorName: newM.colorName,
            colorValue: newM.color,
            preferredItemId: newM.spoolId,
          );
          if (isLow) hasLowStockAlert = true;
        }

        for (final singlePrinter in printerList) {
          await widget.vm.saveRecord(PrintRecord(
            id: 0,
            pieceType: fileName,
            projectName: projName,
            figureCategory: finalCategory,
            date: selectedDate.millisecondsSinceEpoch,
            materials: result,
            notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
            printerName: singlePrinter,
            printerCount: 1,
            hasMaterialCombination: _hasMaterialCombination,
            cantidad: 1,
            requesterType: requesterType,
            requesterName: reqName,
            requesterId: reqId,
            customRequesterType: requesterType == 'Otro'
                ? customRequesterTypeController.text.trim()
                : null,
            printTime: formattedPrintTime,
          ));
        }

        if (!mounted) return;
        if (totalPrinters == 1) {
          if (hasLowStockAlert) {
            toast(
              context,
              'Registro guardado. ¡Alerta: filamento con stock bajo (≤ 20%)!',
              isError: true,
            );
          } else {
            toast(context, 'Registro de impresión guardado exitosamente');
          }
        } else {
          if (hasLowStockAlert) {
            toast(
              context,
              'Se generaron $totalPrinters registros de impresión (1 por impresora). ¡Alerta: filamento con stock bajo (≤ 20%)!',
              isError: true,
            );
          } else {
            toast(context,
                'Se generaron $totalPrinters registros de impresión independientes exitosamente');
          }
        }
        Navigator.pop(context);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _MaterialForm {
  String type, customType, colorName;
  final TextEditingController grams;
  String? selectedBrand;
  final TextEditingController customBrand;
  String? selectedFinish;
  final TextEditingController customFinish;
  int? color;
  bool combine;
  String? selectedSpoolId;

  _MaterialForm(
    this.type,
    String gramsText,
    this.color,
    this.colorName,
    this.combine, {
    this.customType = '',
    String brandText = '',
    String finishText = '',
    this.selectedSpoolId,
  })  : grams = TextEditingController(text: gramsText),
        customBrand = TextEditingController(),
        customFinish = TextEditingController() {
    // Inicializar Marca
    if (brandText.trim().isNotEmpty) {
      final b = brandText.trim();
      if (kMaterialBrands.contains(b)) {
        selectedBrand = b;
      } else {
        selectedBrand = '+ Otra marca';
        customBrand.text = b;
      }
    }
    // Inicializar Acabado
    if (finishText.trim().isNotEmpty) {
      final f = finishText.trim();
      if (kMaterialFinishes.contains(f)) {
        selectedFinish = f;
      } else {
        selectedFinish = 'Otro';
        customFinish.text = f;
      }
    }
  }

  String get finalBrand {
    if (selectedBrand == '+ Otra marca') {
      return customBrand.text.trim();
    }
    return selectedBrand?.trim() ?? '';
  }

  String get finalFinish {
    if (selectedFinish == 'Otro') {
      return customFinish.text.trim();
    }
    return selectedFinish?.trim() ?? '';
  }

  void dispose() {
    grams.dispose();
    customBrand.dispose();
    customFinish.dispose();
  }
}

// ==========================================
// 5. ANÁLISIS DE DATOS Y PRODUCCIÓN
// ==========================================
class AnalyticsScreen extends StatefulWidget {
  final VoidCallback? onToggleMenu;
  final VoidCallback? onHoverMenu;
  final bool isPinned;
  final PrintViewModel? vm;
  final InventoryViewModel? inventoryVm;
  final bool loadTemporaryDemoOrders;
  const AnalyticsScreen({
    super.key,
    this.onToggleMenu,
    this.onHoverMenu,
    this.isPinned = false,
    this.vm,
    this.inventoryVm,
    this.loadTemporaryDemoOrders = false,
  });
  @override
  State<AnalyticsScreen> createState() => _AnalyticsState();
}

class AcademicSemesterInfo {
  final String key;
  final String label;
  final String term;
  final String shortTerm;
  final int year;
  final int semNum;
  final DateTime startDate;
  final DateTime endDate;
  final bool isAll;

  AcademicSemesterInfo({
    required this.key,
    required this.label,
    required this.term,
    required this.shortTerm,
    required this.year,
    required this.semNum,
    required this.startDate,
    required this.endDate,
    this.isAll = false,
  });

  static AcademicSemesterInfo getCurrent([DateTime? date]) {
    final now = date ?? DateTime.now();
    final year = now.year;
    final semNum = now.month >= 8 ? 2 : 1;
    final term =
        semNum == 2 ? 'AGOSTO - DICIEMBRE $year' : 'ENERO - MAYO $year';
    final shortTerm = semNum == 2 ? 'AGO-DIC $year' : 'ENE-MAY $year';
    final start = semNum == 2 ? DateTime(year, 8, 1) : DateTime(year, 1, 1);
    final end = semNum == 2
        ? DateTime(year, 12, 31, 23, 59, 59)
        : DateTime(year, 7, 31, 23, 59, 59);

    return AcademicSemesterInfo(
      key: 'ACTUAL',
      label: 'Semestre Actual',
      term: term,
      shortTerm: shortTerm,
      year: year,
      semNum: semNum,
      startDate: start,
      endDate: end,
    );
  }

  static AcademicSemesterInfo getPrevious([DateTime? date]) {
    final now = date ?? DateTime.now();
    final curSem = now.month >= 8 ? 2 : 1;
    final year = curSem == 1 ? now.year - 1 : now.year;
    final semNum = curSem == 1 ? 2 : 1;
    final term =
        semNum == 2 ? 'AGOSTO - DICIEMBRE $year' : 'ENERO - MAYO $year';
    final shortTerm = semNum == 2 ? 'AGO-DIC $year' : 'ENE-MAY $year';
    final start = semNum == 2 ? DateTime(year, 8, 1) : DateTime(year, 1, 1);
    final end = semNum == 2
        ? DateTime(year, 12, 31, 23, 59, 59)
        : DateTime(year, 7, 31, 23, 59, 59);

    return AcademicSemesterInfo(
      key: 'ANTERIOR',
      label: 'Semestre Anterior',
      term: term,
      shortTerm: shortTerm,
      year: year,
      semNum: semNum,
      startDate: start,
      endDate: end,
    );
  }

  static AcademicSemesterInfo getAll() {
    return AcademicSemesterInfo(
      key: 'TODOS',
      label: 'Historial Semestral',
      term: 'HISTORIAL DE TODOS LOS SEMESTRES',
      shortTerm: 'HISTORIAL',
      year: 0,
      semNum: 0,
      startDate: DateTime(2020, 1, 1),
      endDate: DateTime(2100, 12, 31),
      isAll: true,
    );
  }

  static AcademicSemesterInfo getSpecific(int year, int semNum) {
    final term =
        semNum == 2 ? 'AGOSTO - DICIEMBRE $year' : 'ENERO - MAYO $year';
    final shortTerm = semNum == 2 ? 'AGO-DIC $year' : 'ENE-MAY $year';
    final start = semNum == 2 ? DateTime(year, 8, 1) : DateTime(year, 1, 1);
    final end = semNum == 2
        ? DateTime(year, 12, 31, 23, 59, 59)
        : DateTime(year, 7, 31, 23, 59, 59);

    return AcademicSemesterInfo(
      key: 'SEM_${year}_$semNum',
      label: term,
      term: term,
      shortTerm: shortTerm,
      year: year,
      semNum: semNum,
      startDate: start,
      endDate: end,
    );
  }

  static AcademicSemesterInfo getActive(String selectedPeriod,
      [DateTime? date]) {
    final now = date ?? DateTime.now();
    if (selectedPeriod == 'ACTUAL' || selectedPeriod == '6M') {
      return getCurrent(now);
    } else if (selectedPeriod == 'ANTERIOR') {
      return getPrevious(now);
    } else if (selectedPeriod == 'TODOS' ||
        selectedPeriod == 'TODO' ||
        selectedPeriod == 'AÑO' ||
        selectedPeriod == '3M') {
      return getAll();
    } else if (selectedPeriod.startsWith('SEM_')) {
      final parts = selectedPeriod.split('_');
      if (parts.length == 3) {
        final y = int.tryParse(parts[1]) ?? now.year;
        final s = int.tryParse(parts[2]) ?? 1;
        return getSpecific(y, s);
      }
    }
    return getCurrent(now);
  }

  static List<AcademicSemesterInfo> getAvailable(Iterable<PrintRecord> records,
      [DateTime? date]) {
    final now = date ?? DateTime.now();
    final current = getCurrent(now);
    final previous = getPrevious(now);

    final map = <String, AcademicSemesterInfo>{};
    map['${current.year}_${current.semNum}'] =
        getSpecific(current.year, current.semNum);
    map['${previous.year}_${previous.semNum}'] =
        getSpecific(previous.year, previous.semNum);

    // Escanear registros para identificar todos los semestres con actividad
    for (final r in records) {
      final d = DateTime.fromMillisecondsSinceEpoch(r.date);
      final semNum = d.month >= 8 ? 2 : 1;
      final key = '${d.year}_$semNum';
      map.putIfAbsent(key, () => getSpecific(d.year, semNum));
    }

    // Incluir al menos 3 años hacia atrás para navegación completa
    for (int y = now.year - 3; y <= now.year; y++) {
      map.putIfAbsent('${y}_1', () => getSpecific(y, 1));
      map.putIfAbsent('${y}_2', () => getSpecific(y, 2));
    }

    final list = map.values.toList();
    list.sort((a, b) {
      if (a.year != b.year) return b.year.compareTo(a.year);
      return b.semNum.compareTo(a.semNum);
    });
    return list;
  }
}

class _AnalyticsState extends State<AnalyticsScreen> {
  late final PrintViewModel vm;
  bool _ownsVm = false;
  List<MaterialOrderInvestment> _orderInvestments = [];

  // Filtro semestral: 'ACTUAL', 'ANTERIOR', 'TODOS' (Historial completo), o 'SEM_YYYY_S'
  String _selectedPeriod = 'ACTUAL';
  String? _selectedMonthKey;
  int _metricIndex = 0; // 0 = Gramos, 1 = Piezas, 2 = Costo estimado
  int _summaryChartMode = 0; // 0 = Inversión, 1 = Consumo, 2 = Piezas
  int _investmentTypeIndex = 2; // 2 = Total (Filamento + Consumibles), 0 = Filamento, 1 = Consumibles
  int _distributionTabIndex = 0; // 0 = Materiales, 1 = Categorías, 2 = Colores
  bool _showAllPrinters = false;
  bool _showAllProjects = false;

  AnalyticsSection _selectedSection = AnalyticsSection.resumen;
  bool _showAllSpools = false;
  bool _compactViewingDetail = false;

  // Inspector lateral deslizante (detalle de pieza)
  _TopPieceStat? _inspectedPiece;

  // Paleta de comandos tipo Spotlight
  bool _showSpotlight = false;
  final TextEditingController _spotlightCtrl = TextEditingController();
  final FocusNode _keyboardFocusNode = FocusNode();
  final FocusNode _spotlightFocusNode = FocusNode();

  bool get _isDarkMode => isVoxelDarkMode;

  // Tokens de estilo SILM
  Color get accentColor =>
      _isDarkMode ? const Color(0xFF409CFF) : const Color(0xFF0071E3);
  Color get cardBg => surfaceCard;
  Color get cardBorderColor => borderSubtle;
  Color get textPrimary =>
      isVoxelDarkMode ? const Color(0xFFF1F3F6) : const Color(0xFF1D1D1F);
  Color get textSecondary =>
      isVoxelDarkMode ? const Color(0xFFA7AFBD) : const Color(0xFF7A7A7A);
  Color get surfaceWindow => bgBase;
  Color get dividerColor => borderSubtle;
  Color get segmentedBg =>
      _isDarkMode ? const Color(0xFF242832) : const Color(0xFFEBEBF0);
  Color get segmentedActiveBg =>
      _isDarkMode ? const Color(0xFF1B1E25) : const Color(0xFFFFFFFF);

  @override
  void initState() {
    super.initState();
    materialOrdersRevision.addListener(_refreshOrderInvestments);
    unawaited(_refreshOrderInvestments());
    if (widget.vm != null) {
      vm = widget.vm!;
    } else {
      vm = PrintViewModel(AppDatabase());
      _ownsVm = true;
    }
  }

  @override
  void dispose() {
    materialOrdersRevision.removeListener(_refreshOrderInvestments);
    if (_ownsVm) vm.dispose();
    _spotlightCtrl.dispose();
    _keyboardFocusNode.dispose();
    _spotlightFocusNode.dispose();
    super.dispose();
  }

  Future<void> _refreshOrderInvestments() async {
    try {
      final investments = await loadMaterialOrderInvestments(
        includeTemporaryDemoOrders: widget.loadTemporaryDemoOrders,
      );
      if (!mounted) return;
      setState(() => _orderInvestments = investments);
    } catch (error, stackTrace) {
      debugPrint('No se pudieron cargar los costos de pedidos: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        toast(
          context,
          'No se pudieron cargar los costos de pedidos: $error',
          isError: true,
        );
      }
    }
  }

  AcademicSemesterInfo _getActiveSemesterInfo() =>
      AcademicSemesterInfo.getActive(_selectedPeriod);

  List<AcademicSemesterInfo> _getAvailableSemesters() =>
      AcademicSemesterInfo.getAvailable(vm.allRecords);

  List<MaterialOrderInvestment> _getOrderInvestmentsForSemester(
    AcademicSemesterInfo semester,
  ) {
    if (semester.isAll) return _orderInvestments;
    final startMs = semester.startDate.millisecondsSinceEpoch;
    final endMs = semester.endDate.millisecondsSinceEpoch;
    return _orderInvestments.where((order) {
      final timestamp = order.createdAt.millisecondsSinceEpoch;
      return timestamp >= startMs && timestamp <= endMs;
    }).toList();
  }

  double _computeAvgCostPerGram(List<InventoryItem> items) {
    if (items.isNotEmpty) {
      double totalCost = 0;
      double totalGrams = 0;
      for (final it in items) {
        if (it.stockInicial > 0 && it.price > 0) {
          totalCost += it.price;
          totalGrams += it.stockInicial;
        }
      }
      if (totalGrams > 0) return totalCost / totalGrams;
    }
    return 0.45; // Costo estándar: $0.45 MXN/g (~$450 MXN bobina 1kg PLA)
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      final isShortcutF = event.logicalKey == LogicalKeyboardKey.keyF &&
          (HardwareKeyboard.instance.isControlPressed ||
              HardwareKeyboard.instance.isMetaPressed);
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        if (_showSpotlight) {
          setState(() {
            _showSpotlight = false;
            _spotlightCtrl.clear();
          });
        } else if (_inspectedPiece != null) {
          setState(() => _inspectedPiece = null);
        }
      } else if (event.logicalKey == LogicalKeyboardKey.slash || isShortcutF) {
        if (!_showSpotlight) {
          setState(() => _showSpotlight = true);
          Future.microtask(() => _spotlightFocusNode.requestFocus());
        }
      }
    }
  }

  List<PrintRecord> _getFilteredRecords() {
    final all = vm.allRecords;
    if (all.isEmpty) return [];

    final activeSem = _getActiveSemesterInfo();
    if (activeSem.isAll) {
      return all;
    }

    final startMs = activeSem.startDate.millisecondsSinceEpoch;
    final endMs = activeSem.endDate.millisecondsSinceEpoch;

    return all.where((r) => r.date >= startMs && r.date <= endMs).toList();
  }

  List<_MonthlyDataPoint> _getMonthlyPoints(
    List<PrintRecord> records,
    AcademicSemesterInfo activeSem, {
    List<MaterialOrderInvestment> orderInvestments = const [],
  }) {
    DateTime start;
    DateTime end;

    if (activeSem.isAll) {
      final datedOrders =
          orderInvestments.map((order) => order.createdAt).toList();
      if (records.isEmpty && datedOrders.isEmpty) {
        final now = DateTime.now();
        start = DateTime(now.year, now.month - 5, 1);
        end = DateTime(now.year, now.month, 1);
      } else {
        final sortedDates = [
          ...records.map((r) => DateTime.fromMillisecondsSinceEpoch(r.date)),
          ...datedOrders,
        ]..sort();
        start = DateTime(sortedDates.first.year, sortedDates.first.month, 1);
        end = DateTime(sortedDates.last.year, sortedDates.last.month, 1);
        final monthDiff =
            (end.year - start.year) * 12 + end.month - start.month;
        if (monthDiff < 4) {
          start = DateTime(end.year, end.month - 4, 1);
        }
      }
    } else {
      if (activeSem.semNum == 2) {
        // AGOSTO - DICIEMBRE
        start = DateTime(activeSem.year, 8, 1);
        end = DateTime(activeSem.year, 12, 1);
      } else {
        // ENERO - MAYO (se incluye JUN si existen registros o pedidos)
        start = DateTime(activeSem.year, 1, 1);
        final hasJune = records.any((r) {
              final m = DateTime.fromMillisecondsSinceEpoch(r.date).month;
              return m >= 6;
            }) ||
            orderInvestments.any((o) => o.createdAt.month >= 6);
        end = DateTime(activeSem.year, hasJune ? 6 : 5, 1);
      }
    }

    final grouped = <String, List<PrintRecord>>{};
    for (final record in records) {
      final date = DateTime.fromMillisecondsSinceEpoch(record.date);
      final key = '${date.year}-${date.month}';
      grouped.putIfAbsent(key, () => []).add(record);
    }
    final groupedOrders = <String, List<MaterialOrderInvestment>>{};
    for (final order in orderInvestments) {
      final date = order.createdAt;
      final key = '${date.year}-${date.month}';
      groupedOrders.putIfAbsent(key, () => []).add(order);
    }

    final points = <_MonthlyDataPoint>[];
    var cur = DateTime(start.year, start.month, 1);
    while (!cur.isAfter(end)) {
      final key = '${cur.year}-${cur.month}';
      final inMonth = grouped[key] ?? [];
      final ordersInMonth = groupedOrders[key] ?? [];
      final grams = inMonth.fold(0.0, (s, r) => s + r.totalGrams);
      final pieces = inMonth.fold(0, (s, r) => s + r.cantidad);
      final filamentInvestment = ordersInMonth.fold(
        0.0,
        (total, order) => total + order.filamentCost,
      );
      final consumablesInvestment = ordersInMonth.fold(
        0.0,
        (total, order) => total + order.consumablesCost,
      );
      final orderCount =
          ordersInMonth.map((order) => order.batchId).toSet().length;
      final orderItemCount =
          ordersInMonth.fold(0, (total, order) => total + order.itemCount);
      points.add(_MonthlyDataPoint(
        label: _monthShort(cur.month),
        year: cur.year,
        grams: grams,
        pieces: pieces,
        filamentInvestment: filamentInvestment,
        consumablesInvestment: consumablesInvestment,
        orderCount: orderCount,
        orderItemCount: orderItemCount,
      ));
      cur = DateTime(cur.year, cur.month + 1, 1);
    }
    return points;
  }

  static String _monthShort(int month) => const [
        'ENE',
        'FEB',
        'MAR',
        'ABR',
        'MAY',
        'JUN',
        'JUL',
        'AGO',
        'SEP',
        'OCT',
        'NOV',
        'DIC'
      ][month - 1];

  @override
  Widget build(BuildContext context) {
    final listenables = <Listenable>[vm];
    if (widget.inventoryVm != null) {
      listenables.add(widget.inventoryVm!);
    }

    return AnimatedBuilder(
      animation: Listenable.merge(listenables),
      builder: (_, __) {
        final records = _getFilteredRecords();
        final activeSem = _getActiveSemesterInfo();
        final inventoryItems = widget.inventoryVm?.inventoryItems ?? [];
        final avgCostPerGram = _computeAvgCostPerGram(inventoryItems);
        final periodOrderInvestments =
            _getOrderInvestmentsForSemester(activeSem);

        // Puntos mensuales dentro del semestre activo
        final monthlyPoints = _getMonthlyPoints(
          records,
          activeSem,
          orderInvestments: periodOrderInvestments,
        );

        List<_MonthlyDataPoint>? comparativePoints;
        List<_MonthlyDataPoint>? comparativeOrderPoints;

        // Si hay un mes seleccionado, filtramos los datos de detalle
        final displayedRecords = _selectedMonthKey != null
            ? records.where((r) {
                final d = DateTime.fromMillisecondsSinceEpoch(r.date);
                return '${d.year}-${_monthShort(d.month)}' == _selectedMonthKey;
              }).toList()
            : records;
        final displayedOrderInvestments = _selectedMonthKey != null
            ? periodOrderInvestments.where((order) {
                final date = order.createdAt;
                return '${date.year}-${_monthShort(date.month)}' ==
                    _selectedMonthKey;
              }).toList()
            : periodOrderInvestments;
        final displayedOrderCount = displayedOrderInvestments
            .map((order) => order.batchId)
            .toSet()
            .length;
        final displayedOrderItemCount = displayedOrderInvestments.fold(
          0,
          (total, order) => total + order.itemCount,
        );

        // Cálculos para KPIs y secciones
        final displayedGrams =
            displayedRecords.fold(0.0, (s, r) => s + r.totalGrams);
        final displayedPieces =
            displayedRecords.fold(0, (s, r) => s + r.cantidad);

        // Los costos de inversión provienen solo de los pedidos registrados.
        final filamentInvestment = displayedOrderInvestments.fold(
          0.0,
          (total, order) => total + order.filamentCost,
        );
        final consumablesInvestment = displayedOrderInvestments.fold(
          0.0,
          (total, order) => total + order.consumablesCost,
        );
        final selectedInvestment = _investmentTypeIndex == 0
            ? filamentInvestment
            : _investmentTypeIndex == 1
                ? consumablesInvestment
                : filamentInvestment + consumablesInvestment;
        const investmentSublabel = 'Suma de pedidos del periodo';

        // 2. Alumnos y solicitantes únicos atendidos
        final uniqueStudents = <String>{};
        final uniqueFaculty = <String>{};
        final uniqueOthers = <String>{};

        // 3. Utilización de impresoras
        final printerUsageMap =
            <String, ({int count, int pieces, double grams})>{};

        final materialMap = <String, double>{};
        final colorMap = <String, double>{};
        final compositionColors = <String, Color>{};
        final categoryMap = <String, double>{};
        final pieceMap = <String, _TopPieceStat>{};

        for (final r in displayedRecords) {
          final reqType = (r.requesterType ?? '').trim().toLowerCase();
          final identifier = (r.requesterId ?? '').trim().isNotEmpty
              ? r.requesterId!.trim()
              : (r.requesterName ?? '').trim();

          if (identifier.isNotEmpty) {
            if (reqType.contains('estudiante') || reqType.contains('alumno')) {
              uniqueStudents.add(identifier);
            } else if (reqType.contains('docente') ||
                reqType.contains('profesor')) {
              uniqueFaculty.add(identifier);
            } else {
              uniqueOthers.add(identifier);
            }
          }

          final pName = (r.printerName ?? '').trim().isEmpty
              ? 'Impresora Principal'
              : r.printerName!.trim();
          final prev =
              printerUsageMap[pName] ?? (count: 0, pieces: 0, grams: 0.0);
          printerUsageMap[pName] = (
            count: prev.count + 1,
            pieces: prev.pieces + r.cantidad,
            grams: prev.grams + r.totalGrams,
          );

          final cat = r.figureCategory.trim().isEmpty
              ? 'General'
              : r.figureCategory.trim();
          categoryMap[cat] = (categoryMap[cat] ?? 0.0) + r.totalGrams;

          final pieceKey =
              r.pieceType.trim().isEmpty ? 'Sin Nombre' : r.pieceType.trim();
          final existing = pieceMap[pieceKey];
          if (existing == null) {
            pieceMap[pieceKey] = _TopPieceStat(
              name: pieceKey,
              totalGrams: r.totalGrams,
              totalUnits: r.cantidad,
              printCount: 1,
            );
          } else {
            pieceMap[pieceKey] = _TopPieceStat(
              name: pieceKey,
              totalGrams: existing.totalGrams + r.totalGrams,
              totalUnits: existing.totalUnits + r.cantidad,
              printCount: existing.printCount + 1,
            );
          }

          for (final m in r.materials) {
            final matKey = m.type.trim().toUpperCase();
            materialMap[matKey] =
                (materialMap[matKey] ?? 0.0) + (m.grams * r.cantidad);

            final colObj = findVoxelColor(value: m.color, name: m.colorName);
            colorMap[colObj.name] =
                (colorMap[colObj.name] ?? 0.0) + (m.grams * r.cantidad);
            compositionColors.putIfAbsent(
              colObj.name,
              () => colObj.color,
            );
          }
        }

        final uniqueTotalRequesters =
            uniqueStudents.length + uniqueFaculty.length + uniqueOthers.length;

        // 4. Estado de inventario y stock disponible
        double inventoryStockGrams = 0.0;
        int activeSpoolsCount = 0;
        final lowStockItems = <InventoryItem>[];

        for (final item in inventoryItems) {
          if (item.stockActual > 0.001) {
            activeSpoolsCount++;
            inventoryStockGrams += item.stockActual;
            if (item.isLowStock) {
              lowStockItems.add(item);
            }
          }
        }

        final topPieces = pieceMap.values.toList()
          ..sort((a, b) => b.totalGrams.compareTo(a.totalGrams));

        // Cálculos avanzados para métricas y vistas previas
        int peakIndex = 0;
        double peakGrams = 0.0;
        int peakPieces = 0;
        int peakPiecesIndex = 0;
        double maxVal = 0.0;
        double maxGramsVal = 0.0;
        double maxPiecesVal = 0.0;
        for (int i = 0; i < monthlyPoints.length; i++) {
          final pt = monthlyPoints[i];
          final v = _metricIndex == 0 ? pt.grams : pt.pieces.toDouble();
          if (v > maxVal) maxVal = v;
          if (pt.grams > maxGramsVal) maxGramsVal = pt.grams;
          if (pt.pieces > maxPiecesVal) maxPiecesVal = pt.pieces.toDouble();
          if (pt.grams > peakGrams) {
            peakGrams = pt.grams;
            peakIndex = i;
          }
          if (pt.pieces > peakPieces) {
            peakPieces = pt.pieces;
            peakPiecesIndex = i;
          }
        }
        final peakName =
            monthlyPoints.isNotEmpty ? monthlyPoints[peakIndex].label : '';
        final peakPiecesName =
            monthlyPoints.isNotEmpty ? monthlyPoints[peakPiecesIndex].label : '';
        int investmentPeakIndex = 0;
        double investmentPeakValue = 0.0;
        double maxInvestmentValue = 0.0;
        for (var i = 0; i < monthlyPoints.length; i++) {
          final point = monthlyPoints[i];
          final value = _investmentTypeIndex == 0
              ? point.filamentInvestment
              : _investmentTypeIndex == 1
                  ? point.consumablesInvestment
                  : point.filamentInvestment + point.consumablesInvestment;
          if (value > maxInvestmentValue) maxInvestmentValue = value;
          if (value > investmentPeakValue) {
            investmentPeakValue = value;
            investmentPeakIndex = i;
          }
        }
        final investmentPeakName = monthlyPoints.isNotEmpty
            ? monthlyPoints[investmentPeakIndex].label
            : '';

        String dominantMat = 'PLA';
        double dominantGrams = 0.0;
        for (final entry in materialMap.entries) {
          if (entry.value > dominantGrams) {
            dominantGrams = entry.value;
            dominantMat = entry.key;
          }
        }
        final dominantPct =
            displayedGrams > 0 ? (dominantGrams / displayedGrams) : 0.0;

        final topProjPct = (topPieces.isNotEmpty && displayedGrams > 0)
            ? (topPieces.first.totalGrams / displayedGrams)
            : 0.0;

        final weeklyRate = displayedGrams > 0 ? (displayedGrams / 16.0) : 0.0;
        final weeksLeft = weeklyRate > 0
            ? (inventoryStockGrams / weeklyRate).round().clamp(1, 60)
            : 20;

        final almacenStatus = lowStockItems.isNotEmpty
            ? 'Atención requerida'
            : (activeSpoolsCount == 0 ? 'Stock crítico' : 'Stock óptimo');
        final almacenVariant =
            lowStockItems.isNotEmpty ? 1 : (activeSpoolsCount == 0 ? 2 : 0);

        final sortedPrinters = printerUsageMap.keys.toList()
          ..sort((a, b) =>
              printerUsageMap[b]!.grams.compareTo(printerUsageMap[a]!.grams));

        // Vista previa dinámica para los items del menú izquierdo
        final previewResumen =
            '\$${selectedInvestment.toStringAsFixed(2)} · ${(displayedGrams / 1000).toStringAsFixed(2)} kg';
        final previewEvolucion =
            peakGrams > 0 ? 'Pico en $peakName' : 'Sin actividad';
        final previewComposicion = displayedGrams > 0
            ? '${(dominantPct * 100).toInt()}% $dominantMat'
            : 'Sin datos';
        final previewProyectos = topPieces.isNotEmpty
            ? '${topPieces.first.name} ${(topProjPct * 100).toInt()}%'
            : 'Sin proyectos';
        final previewImpresoras =
            '${sortedPrinters.length} ${sortedPrinters.length == 1 ? 'activa' : 'activas'}';
        final previewAlmacen = almacenStatus;
        final previewComunidad =
            '$uniqueTotalRequesters ${uniqueTotalRequesters == 1 ? 'usuario' : 'usuarios'}';

        // Listas resumidas reutilizadas en Resumen, Composición e Impresoras
        final sortedMaterials = materialMap.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final summaryTopMaterials = <({
          String label,
          double grams,
          Color color,
          double percentage,
        })>[
          for (var i = 0; i < sortedMaterials.length; i++)
            (
              label: sortedMaterials[i].key,
              grams: sortedMaterials[i].value,
              color: AnalyticsPalette.distributionColors[
                  i % AnalyticsPalette.distributionColors.length],
              percentage: displayedGrams > 0
                  ? (sortedMaterials[i].value / displayedGrams)
                  : 0.0,
            ),
        ];

        final summaryPrinters = sortedPrinters.map((name) {
          final s = printerUsageMap[name]!;
          final pct = displayedGrams > 0 ? (s.grams / displayedGrams) : 0.0;
          return (
            name: name,
            grams: s.grams,
            tandas: s.count,
            pieces: s.pieces,
            percentage: pct,
          );
        }).toList();

        // Comparativa porcentual con el ciclo anterior
        String? comparisonInversionDelta;
        bool isComparisonInversionPositive = true;

        // Panel de Análisis de Producción Rediseñado (Lista tipo ajustes)
        return Focus(
          focusNode: _keyboardFocusNode,
          autofocus: true,
          onKeyEvent: (node, event) {
            _handleKeyEvent(event);
            return KeyEventResult.ignored;
          },
          child: Scaffold(
            backgroundColor: AnalyticsPalette.background,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isDesktop = constraints.maxWidth >= 1000;

                  Widget? leading;
                  if (widget.onToggleMenu != null && !widget.isPinned) {
                    leading = IconButton(
                      icon: const SidebarToggleIcon(),
                      tooltip: 'Menú lateral',
                      onPressed: widget.onToggleMenu,
                    );
                  } else if (Navigator.canPop(context)) {
                    leading = IconButton(
                      icon: Icon(Icons.arrow_back_rounded,
                          color: AnalyticsPalette.textPrimary),
                      tooltip: 'Regresar',
                      onPressed: () => goBack(context),
                    );
                  }

                  // 1. Encabezado con selector de ciclo y búsqueda
                  final headerWidget = AnalisisHeader(
                    leading: leading,
                    periodLabel: activeSem.term,
                    totalOrders: periodOrderInvestments
                        .map((order) => order.batchId)
                        .toSet()
                        .length,
                    cicloSelector: CicloSelector(
                      activeSemesterLabel: activeSem.term,
                      isCurrent: _selectedPeriod == 'ACTUAL',
                      isPrevious: _selectedPeriod == 'ANTERIOR',
                      isHistory: _selectedPeriod == 'TODOS' ||
                          _selectedPeriod.startsWith('SEM_'),
                      onSelectCurrent: () => setState(() {
                        _selectedPeriod = 'ACTUAL';
                        _selectedMonthKey = null;
                      }),
                      onSelectPrevious: () => setState(() {
                        _selectedPeriod = 'ANTERIOR';
                        _selectedMonthKey = null;
                      }),
                      onSelectHistory: (val) => setState(() {
                        _selectedPeriod = val;
                        _selectedMonthKey = null;
                      }),
                      historyOptions: _getAvailableSemesters()
                          .map((s) => (key: s.key, label: s.term))
                          .toList(),
                    ),
                    onSearch: () {
                      setState(() {
                        _showSpotlight = true;
                        Future.microtask(
                            () => _spotlightFocusNode.requestFocus());
                      });
                    },
                    isCompact: !isDesktop,
                  );

                  // 2. Panel izquierdo: Lista de navegación por secciones
                  final navListaWidget = NavSeccionesLista(
                    selectedSection: _selectedSection,
                    onSelectSection: (s) => setState(() {
                      _selectedSection = s;
                      if (!isDesktop) _compactViewingDetail = true;
                    }),
                    previewResumen: previewResumen,
                    previewEvolucion: previewEvolucion,
                    previewComposicion: previewComposicion,
                    previewProyectos: previewProyectos,
                    previewImpresoras: previewImpresoras,
                    previewAlmacen: previewAlmacen,
                    previewComunidad: previewComunidad,
                  );

                  // 3. Panel derecho: Detalle de la sección activa
                  Widget detailWidget;
                  switch (_selectedSection) {
                    case AnalyticsSection.resumen:
                      final int summaryPeakIndex;
                      final double summaryMaxVal;
                      final int? summaryInvTypeIdx;
                      final int summaryMetricIdx;
                      if (_summaryChartMode == 1) {
                        summaryPeakIndex = peakIndex;
                        summaryMaxVal = maxGramsVal;
                        summaryInvTypeIdx = null;
                        summaryMetricIdx = 0;
                      } else if (_summaryChartMode == 2) {
                        summaryPeakIndex = peakPiecesIndex;
                        summaryMaxVal = maxPiecesVal;
                        summaryInvTypeIdx = null;
                        summaryMetricIdx = 1;
                      } else {
                        summaryPeakIndex = investmentPeakIndex;
                        summaryMaxVal = maxInvestmentValue;
                        summaryInvTypeIdx = _investmentTypeIndex;
                        summaryMetricIdx = 0;
                      }

                      detailWidget = DetalleResumen(
                        key: const ValueKey('detalle_resumen'),
                        periodDescription:
                            'Lo esencial de ${activeSem.term.toLowerCase()}',
                        totalInversion: selectedInvestment,
                        totalKg: displayedGrams / 1000.0,
                        totalTandas: displayedRecords.length,
                        totalPiezas: displayedPieces,
                        totalPedidos: displayedOrderCount,
                        totalPedidoItems: displayedOrderItemCount,
                        avgPiezasPorTanda: displayedRecords.isNotEmpty
                            ? displayedPieces / displayedRecords.length
                            : 0.0,
                        peakMonth: investmentPeakName,
                        peakInvestment: investmentPeakValue,
                        summaryChartMode: _summaryChartMode,
                        onSummaryChartModeChanged: (mode) =>
                            setState(() => _summaryChartMode = mode),
                        peakConsumptionGrams: peakGrams,
                        peakConsumptionMonth: peakName,
                        peakPiecesCount: peakPieces,
                        peakPiecesMonth: peakPiecesName,
                        topMaterials: summaryTopMaterials,
                        topPrinters: summaryPrinters,
                        onNavigateSection: (section) => setState(() {
                          _selectedSection = section;
                          if (!isDesktop) _compactViewingDetail = true;
                        }),
                        chartWidget: _buildChartCanvas(
                          points: monthlyPoints,
                          compPoints: comparativeOrderPoints ?? [],
                          peakIndex: summaryPeakIndex,
                          maxVal: summaryMaxVal,
                          isAllHistory: activeSem.isAll,
                          investmentTypeIndex: summaryInvTypeIdx,
                          metricIndexOverride: summaryMetricIdx,
                          height: 150,
                        ),
                        filterBanner: _selectedMonthKey != null
                            ? _buildMonthFilterBanner(activeSem)
                            : null,
                        comparisonInversionDelta: comparisonInversionDelta,
                        isComparisonInversionPositive:
                            isComparisonInversionPositive,
                        investmentTypeIndex: _investmentTypeIndex,
                        onInvestmentTypeChanged: (index) => setState(
                          () => _investmentTypeIndex = index,
                        ),
                        investmentSublabel: investmentSublabel,
                      );
                      break;

                    case AnalyticsSection.evolucion:
                      detailWidget = DetalleEvolucion(
                        key: const ValueKey('detalle_evolucion'),
                        peakMonth: peakName,
                        peakVal: _metricIndex == 0
                            ? peakGrams
                            : peakPieces.toDouble(),
                        metricIndex: _metricIndex,
                        onMetricChanged: (idx) =>
                            setState(() => _metricIndex = idx),
                        chartWidget: _buildChartCanvas(
                          points: monthlyPoints,
                          compPoints: comparativePoints ?? [],
                          peakIndex: peakIndex,
                          maxVal: maxVal,
                          isAllHistory: activeSem.isAll,
                        ),
                        filterBanner: _selectedMonthKey != null
                            ? _buildMonthFilterBanner(activeSem)
                            : null,
                      );
                      break;

                    case AnalyticsSection.composicion:
                      final slices = <({
                        String label,
                        double grams,
                        Color color,
                        double percentage
                      })>[];
                      if (_distributionTabIndex == 0) {
                        final sorted = materialMap.entries.toList()
                          ..sort((a, b) => b.value.compareTo(a.value));
                        for (var index = 0; index < sorted.length; index++) {
                          final e = sorted[index];
                          final pct = displayedGrams > 0
                              ? (e.value / displayedGrams)
                              : 0.0;
                          slices.add((
                            label: e.key,
                            grams: e.value,
                            color: AnalyticsPalette.distributionColors[index %
                                AnalyticsPalette.distributionColors.length],
                            percentage: pct
                          ));
                        }
                      } else if (_distributionTabIndex == 1) {
                        final sorted = categoryMap.entries.toList()
                          ..sort((a, b) => b.value.compareTo(a.value));
                        for (var index = 0; index < sorted.length; index++) {
                          final e = sorted[index];
                          final pct = displayedGrams > 0
                              ? (e.value / displayedGrams)
                              : 0.0;
                          slices.add((
                            label: e.key,
                            grams: e.value,
                            color: AnalyticsPalette.distributionColors[index %
                                AnalyticsPalette.distributionColors.length],
                            percentage: pct
                          ));
                        }
                      } else {
                        final sorted = colorMap.entries.toList()
                          ..sort((a, b) => b.value.compareTo(a.value));
                        for (final e in sorted) {
                          final pct = displayedGrams > 0
                              ? (e.value / displayedGrams)
                              : 0.0;
                          slices.add((
                            label: e.key,
                            grams: e.value,
                            color: compositionColors[e.key] ??
                                findVoxelColor(name: e.key).color,
                            percentage: pct
                          ));
                        }
                      }

                      detailWidget = DetalleComposicion(
                        key: const ValueKey('detalle_composicion'),
                        tabIndex: _distributionTabIndex,
                        onTabChanged: (idx) =>
                            setState(() => _distributionTabIndex = idx),
                        slices: slices,
                        totalGrams: displayedGrams,
                        dominantLabel:
                            slices.isNotEmpty ? slices.first.label : '—',
                        dominantPercentage:
                            slices.isNotEmpty ? slices.first.percentage : 0.0,
                      );
                      break;

                    case AnalyticsSection.proyectos:
                      final projs = topPieces.map((p) {
                        final pct = displayedGrams > 0
                            ? (p.totalGrams / displayedGrams)
                            : 0.0;
                        return (
                          name: p.name,
                          pieces: p.totalUnits,
                          tandas: p.printCount,
                          grams: p.totalGrams,
                          percentage: pct,
                        );
                      }).toList();

                      detailWidget = DetalleProyectos(
                        key: const ValueKey('detalle_proyectos'),
                        projects: projs,
                        showAll: _showAllProjects,
                        onToggleShowAll: () => setState(
                            () => _showAllProjects = !_showAllProjects),
                        onSelectProject: (name) {
                          final p = pieceMap[name];
                          if (p != null) {
                            setState(() => _inspectedPiece = p);
                          }
                        },
                      );
                      break;

                    case AnalyticsSection.impresoras:
                      final pList = sortedPrinters.map((name) {
                        final s = printerUsageMap[name]!;
                        final pct = displayedGrams > 0
                            ? (s.grams / displayedGrams)
                            : 0.0;
                        return (
                          name: name,
                          grams: s.grams,
                          tandas: s.count,
                          pieces: s.pieces,
                          percentage: pct,
                        );
                      }).toList();

                      detailWidget = DetalleImpresoras(
                        key: const ValueKey('detalle_impresoras'),
                        activePrintersCount: sortedPrinters.length,
                        printers: pList,
                        showAll: _showAllPrinters,
                        onToggleShowAll: () => setState(
                            () => _showAllPrinters = !_showAllPrinters),
                      );
                      break;

                    case AnalyticsSection.almacen:
                      final spoolsList = inventoryItems
                          .where((it) => it.stockActual > 0.001)
                          .map((it) {
                        final pct = it.stockInicial > 0
                            ? (it.stockActual / it.stockInicial)
                            : 1.0;
                        final col =
                            findVoxelColor(hex: it.colorHex, name: it.color)
                                .color;
                        final name = '${it.material} ${it.color}'.trim();
                        return (
                          name: name,
                          color: col,
                          isConsumable: it.isConsumable,
                          remainingGrams: it.stockActual,
                          percentage: pct,
                        );
                      }).toList();

                      detailWidget = DetalleAlmacen(
                        key: const ValueKey('detalle_almacen'),
                        statusText: almacenStatus,
                        statusVariant: almacenVariant,
                        estimatedAutonomyWeeks: weeksLeft.toDouble(),
                        availableKg: inventoryStockGrams / 1000.0,
                        activeSpoolsCount: activeSpoolsCount,
                        spools: spoolsList,
                        showAll: _showAllSpools,
                        onToggleShowAll: () =>
                            setState(() => _showAllSpools = !_showAllSpools),
                      );
                      break;

                    case AnalyticsSection.comunidad:
                      detailWidget = DetalleComunidad(
                        key: const ValueKey('detalle_comunidad'),
                        totalUsers: uniqueTotalRequesters,
                        studentsCount: uniqueStudents.length,
                        facultyCount: uniqueFaculty.length,
                        othersCount: uniqueOthers.length,
                      );
                      break;
                  }

                  Widget bodyContent;
                  if (isDesktop) {
                    bodyContent = Column(
                      children: [
                        headerWidget,
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 380,
                                  child: SingleChildScrollView(
                                    child: navListaWidget,
                                  ),
                                ),
                                const SizedBox(width: 22),
                                Expanded(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: AnalyticsPalette.cardBg,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                          color: AnalyticsPalette.border,
                                          width: 1),
                                      boxShadow: AnalyticsPalette.cardShadow,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 30, vertical: 26),
                                    child: SingleChildScrollView(
                                      child: AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        child: detailWidget,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  } else {
                    // Vista compacta (< 1000px)
                    if (_compactViewingDetail) {
                      bodyContent = Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            color: AnalyticsPalette.background,
                            child: Row(
                              children: [
                                IconButton(
                                  icon: Icon(Icons.arrow_back_rounded,
                                      color: AnalyticsPalette.textPrimary),
                                  tooltip: 'Volver a secciones',
                                  onPressed: () => setState(
                                      () => _compactViewingDetail = false),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _selectedSection.name.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: AnalyticsPalette.textPrimary,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AnalyticsPalette.cardBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: AnalyticsPalette.border, width: 1),
                                  boxShadow: AnalyticsPalette.cardShadow,
                                ),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 20),
                                child: detailWidget,
                              ),
                            ),
                          ),
                        ],
                      );
                    } else {
                      bodyContent = Column(
                        children: [
                          headerWidget,
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: navListaWidget,
                            ),
                          ),
                        ],
                      );
                    }
                  }

                  return Stack(
                    children: [
                      bodyContent,
                      _buildSlidingInspector(records, avgCostPerGram),
                      if (_showSpotlight)
                        _buildSpotlightModal(
                          isDesktop: isDesktop,
                          records: displayedRecords,
                          topPieces: topPieces,
                          materialMap: materialMap,
                          categoryMap: categoryMap,
                          colorMap: colorMap,
                          printerUsageMap: printerUsageMap,
                          inventoryItems: inventoryItems,
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  // --- BANNER DE MES FILTRADO ---
  Widget _buildMonthFilterBanner(AcademicSemesterInfo activeSem) {
    if (_selectedMonthKey == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accentColor.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        children: [
          Icon(Icons.filter_alt_rounded, size: 15, color: accentColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Filtrado por mes: $_selectedMonthKey. Toda la información refleja solo este periodo.',
              style: TextStyle(
                color: textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                fontFamily: '-apple-system',
              ),
            ),
          ),
          InkWell(
            onTap: () => setState(() => _selectedMonthKey = null),
            borderRadius: BorderRadius.circular(4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: cardBorderColor, width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.close_rounded, size: 12, color: textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    'Restablecer',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartCanvas({
    required List<_MonthlyDataPoint> points,
    required List<_MonthlyDataPoint> compPoints,
    required int peakIndex,
    required double maxVal,
    required bool isAllHistory,
    double height = 160,
    int? investmentTypeIndex,
    int? metricIndexOverride,
  }) {
    if (points.isEmpty) {
      return Container(
        height: height,
        alignment: Alignment.center,
        child: Text(
          'Sin datos',
          style: TextStyle(color: textSecondary, fontSize: 12),
        ),
      );
    }

    // Si es historial completo con muchos meses, usamos scroll horizontal para no comprimir barras
    final minWidth = isAllHistory ? math.max(500.0, points.length * 68.0) : 0.0;

    Widget chartWidget = SizedBox(
      height: height,
      width: isAllHistory ? minWidth : double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final count = points.length;
              if (count == 0) return;
              final tapX = details.localPosition.dx;
              int closest = 0;
              double minD = double.infinity;
              for (int i = 0; i < count; i++) {
                final x = count <= 1 ? w / 2 : (i * (w / (count - 1)));
                final d = (tapX - x).abs();
                if (d < minD) {
                  minD = d;
                  closest = i;
                }
              }
              final key = '${points[closest].year}-${points[closest].label}';
              setState(() {
                if (_selectedMonthKey == key) {
                  _selectedMonthKey = null;
                } else {
                  _selectedMonthKey = key;
                }
              });
            },
            child: CustomPaint(
              painter: _MacProductionChartPainter(
                points: points,
                compPoints: compPoints,
                metricIndex: metricIndexOverride ?? _metricIndex,
                peakIndex: peakIndex,
                maxVal: maxVal,
                isDark: _isDarkMode,
                accentColor: AnalyticsPalette.accent,
                selectedMonthKey: _selectedMonthKey,
                investmentTypeIndex: investmentTypeIndex,
              ),
            ),
          );
        },
      ),
    );

    if (isAllHistory && points.length > 6) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: chartWidget,
      );
    }

    return chartWidget;
  }

  Widget _buildSlidingInspector(
    List<PrintRecord> allRecords,
    double avgCostPerGram,
  ) {
    final isVisible = _inspectedPiece != null;
    final piece = _inspectedPiece;

    return Stack(
      children: [
        // Backdrop clickeable para cerrar
        if (isVisible)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _inspectedPiece = null),
              child: Container(
                color: Colors.black.withValues(alpha: 0.25),
              ),
            ),
          ),

        // Panel deslizante desde la derecha
        IgnorePointer(
          ignoring: !isVisible,
          child: Align(
            alignment: Alignment.centerRight,
            child: AnimatedSlide(
              offset: isVisible ? Offset.zero : const Offset(1, 0),
              duration: const Duration(milliseconds: 280),
              curve: const Cubic(0.32, 0.72, 0, 1),
              child: Container(
                width: 360,
                height: double.infinity,
                decoration: BoxDecoration(
                  color: surfaceWindow,
                  border: Border(left: BorderSide(color: dividerColor, width: 1)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 30,
                      offset: const Offset(-8, 0),
                    ),
                  ],
                ),
                child: piece == null
                    ? const SizedBox.shrink()
                    : _buildInspectorContent(piece, allRecords, avgCostPerGram),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInspectorContent(
    _TopPieceStat piece,
    List<PrintRecord> allRecords,
    double avgCostPerGram,
  ) {
    // Buscar registros asociados a esta pieza
    final matchedRecords = allRecords
        .where((r) =>
            (r.pieceType.trim().isEmpty ? 'Sin Nombre' : r.pieceType.trim()) ==
            piece.name)
        .toList();

    // Desglose de materiales y colores usados en esta pieza
    final Map<String, double> matBreakdown = {};
    final Map<String, int> colorValues = {};
    for (final r in matchedRecords) {
      for (final m in r.materials) {
        final key = '${m.type} · ${m.colorName}';
        matBreakdown[key] = (matBreakdown[key] ?? 0) + (m.grams * r.cantidad);
        colorValues[key] = m.color;
      }
    }

    final estimatedCost = piece.totalGrams * avgCostPerGram;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Barra superior del inspector con botón "✕"
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: dividerColor, width: 1)),
          ),
          child: Row(
            children: [
              Text(
                'DETALLE DE PIEZA',
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  fontFamily: '-apple-system',
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Cerrar inspector (Esc)',
                icon: const Icon(Icons.close_rounded, size: 16),
                color: textSecondary,
                onPressed: () => setState(() => _inspectedPiece = null),
              ),
            ],
          ),
        ),

        // Cuerpo del inspector con scroll
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Nombre de la pieza
              Text(
                piece.name,
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFamily: '-apple-system',
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF34C759).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'Fabricada con éxito',
                      style: TextStyle(
                        color: Color(0xFF34C759),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        fontFamily: '-apple-system',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${piece.printCount} tandas de impresión',
                    style: TextStyle(color: textSecondary, fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Métricas de la pieza
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: cardBorderColor, width: 0.8),
                ),
                child: Row(
                  children: [
                    _inspectorStatCol('CANTIDAD', '${piece.totalUnits} uds'),
                    _inspectorStatCol(
                        'CONSUMO', '${piece.totalGrams.toStringAsFixed(1)} g'),
                    _inspectorStatCol(
                        'COSTO EST.', '\$${estimatedCost.toStringAsFixed(2)}'),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Desglose de materiales y colores
              Text(
                'DESGLOSE DE MATERIALES Y COLORES',
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  fontFamily: '-apple-system',
                ),
              ),
              const SizedBox(height: 8),

              if (matBreakdown.isEmpty)
                Text('Sin desglose disponible',
                    style: TextStyle(color: textSecondary, fontSize: 11))
              else
                for (final entry in matBreakdown.entries) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: cardBorderColor, width: 0.8),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Color(colorValues[entry.key] ?? 0xFF888888),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.2),
                              width: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry.key,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              fontFamily: '-apple-system',
                            ),
                          ),
                        ),
                        Text(
                          '${entry.value.toStringAsFixed(1)} g',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            fontFamily: '-apple-system',
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

              const SizedBox(height: 20),

              // Historial reciente de órdenes para esta pieza
              Text(
                'ÓRDENES RECIENTES',
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  fontFamily: '-apple-system',
                ),
              ),
              const SizedBox(height: 8),

              for (final r in matchedRecords.take(4)) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: segmentedBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.print_rounded, size: 13, color: textSecondary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          (r.printerName?.isNotEmpty ?? false)
                              ? r.printerName!
                              : 'Impresora estándar',
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 11,
                            fontFamily: '-apple-system',
                          ),
                        ),
                      ),
                      Text(
                        'x${r.cantidad}',
                        style: TextStyle(
                          color: textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _inspectorStatCol(String label, String val) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: textSecondary,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              fontFamily: '-apple-system',
            ),
          ),
          const SizedBox(height: 3),
          Text(
            val,
            style: TextStyle(
              color: textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFamily: '-apple-system',
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  // --- PALETA DE COMANDOS TIPO SPOTLIGHT ---
  Widget _buildSpotlightModal({
    required bool isDesktop,
    required List<PrintRecord> records,
    required List<_TopPieceStat> topPieces,
    required Map<String, double> materialMap,
    required Map<String, double> categoryMap,
    required Map<String, double> colorMap,
    required Map<String, ({int count, int pieces, double grams})>
        printerUsageMap,
    required List<InventoryItem> inventoryItems,
  }) {
    final query = _spotlightCtrl.text.trim().toLowerCase();

    void goToSection(AnalyticsSection section, {int? distributionTab}) {
      setState(() {
        _showSpotlight = false;
        _selectedSection = section;
        if (distributionTab != null) {
          _distributionTabIndex = distributionTab;
        }
        if (!isDesktop) _compactViewingDetail = true;
      });
    }

    // Filtrar coincidencias reales en todas las entidades del panel
    final matchingPieces = <_TopPieceStat>[];
    final matchingMaterials = <String>[];
    final matchingCategories = <String>[];
    final matchingColors = <String>[];
    final matchingPrinters = <String>[];
    final matchingRequesters = <String>{};
    final matchingSpools = <String>[];

    if (query.isNotEmpty) {
      for (final p in topPieces) {
        final hasProjectMatch = records.any((r) =>
            (r.pieceType.trim().isEmpty ? 'Sin Nombre' : r.pieceType.trim()) ==
                p.name &&
            (r.projectName ?? '').toLowerCase().contains(query));
        if (p.name.toLowerCase().contains(query) || hasProjectMatch) {
          matchingPieces.add(p);
        }
      }
      for (final mat in materialMap.keys) {
        if (mat.toLowerCase().contains(query)) matchingMaterials.add(mat);
      }
      for (final cat in categoryMap.keys) {
        if (cat.toLowerCase().contains(query)) matchingCategories.add(cat);
      }
      for (final col in colorMap.keys) {
        if (col.toLowerCase().contains(query)) matchingColors.add(col);
      }
      for (final printer in printerUsageMap.keys) {
        if (printer.toLowerCase().contains(query)) {
          matchingPrinters.add(printer);
        }
      }
      for (final r in records) {
        final reqName = (r.requesterName ?? '').trim();
        final reqId = (r.requesterId ?? '').trim();
        final reqType = (r.requesterType ?? '').trim();
        if (reqName.isNotEmpty &&
            (reqName.toLowerCase().contains(query) ||
                reqId.toLowerCase().contains(query) ||
                reqType.toLowerCase().contains(query))) {
          matchingRequesters.add(
              reqId.isNotEmpty ? '$reqName ($reqId)' : reqName);
        }
      }
      for (final item in inventoryItems) {
        if (item.stockActual <= 0.001) continue;
        final label = '${item.material} ${item.color}'.trim();
        if (label.toLowerCase().contains(query) ||
            item.brand.toLowerCase().contains(query) ||
            item.effectiveLocation.toLowerCase().contains(query)) {
          matchingSpools.add(label);
        }
      }
    }

    final hasResults = matchingPieces.isNotEmpty ||
        matchingMaterials.isNotEmpty ||
        matchingCategories.isNotEmpty ||
        matchingColors.isNotEmpty ||
        matchingPrinters.isNotEmpty ||
        matchingRequesters.isNotEmpty ||
        matchingSpools.isNotEmpty;

    return Stack(
      children: [
        // Backdrop
        Positioned.fill(
          child: GestureDetector(
            onTap: () => setState(() => _showSpotlight = false),
            child: Container(
              color: Colors.black.withValues(alpha: 0.4),
            ),
          ),
        ),

        // Ventana flotante de Spotlight centrada
        Center(
          child: Container(
            width: 560,
            constraints: const BoxConstraints(maxHeight: 480),
            decoration: BoxDecoration(
              color: surfaceWindow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cardBorderColor, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 40,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Campo de búsqueda principal
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, size: 20, color: accentColor),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _spotlightCtrl,
                          focusNode: _spotlightFocusNode,
                          autofocus: true,
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 14,
                            fontFamily: 'Inter',
                          ),
                          decoration: InputDecoration(
                            hintText:
                                'Buscar piezas, impresoras, solicitantes, materiales, colores...',
                            hintStyle: TextStyle(
                              color: textSecondary,
                              fontSize: 13,
                              fontFamily: 'Inter',
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) {
                            if (matchingPieces.isNotEmpty) {
                              setState(() {
                                _showSpotlight = false;
                                _selectedSection = AnalyticsSection.proyectos;
                                _inspectedPiece = matchingPieces.first;
                                if (!isDesktop) _compactViewingDetail = true;
                              });
                            } else if (matchingPrinters.isNotEmpty) {
                              goToSection(AnalyticsSection.impresoras);
                            } else if (matchingMaterials.isNotEmpty) {
                              goToSection(AnalyticsSection.composicion,
                                  distributionTab: 0);
                            } else if (matchingCategories.isNotEmpty) {
                              goToSection(AnalyticsSection.composicion,
                                  distributionTab: 1);
                            } else if (matchingColors.isNotEmpty) {
                              goToSection(AnalyticsSection.composicion,
                                  distributionTab: 2);
                            } else if (matchingRequesters.isNotEmpty) {
                              goToSection(AnalyticsSection.comunidad);
                            } else if (matchingSpools.isNotEmpty) {
                              goToSection(AnalyticsSection.almacen);
                            } else {
                              setState(() => _showSpotlight = false);
                            }
                          },
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: segmentedBg,
                          borderRadius: BorderRadius.circular(4),
                          border:
                              Border.all(color: cardBorderColor, width: 0.6),
                        ),
                        child: Text(
                          'ESC',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: dividerColor),

                // Lista de resultados y comandos rápidos
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      if (query.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 4),
                          child: Text(
                            'RESULTADOS DE LA BÚSQUEDA',
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              fontFamily: 'Inter',
                            ),
                          ),
                        ),
                        if (!hasResults)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            child: Text(
                              'Sin coincidencias en el periodo actual.',
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 12,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ),
                        for (final p in matchingPieces.take(4))
                          _spotlightResultTile(
                            icon: Icons.view_in_ar_rounded,
                            title: p.name,
                            tag: 'Pieza · ${p.totalUnits} uds',
                            onTap: () {
                              setState(() {
                                _showSpotlight = false;
                                _selectedSection = AnalyticsSection.proyectos;
                                _inspectedPiece = p;
                                if (!isDesktop) _compactViewingDetail = true;
                              });
                            },
                          ),
                        for (final pr in matchingPrinters.take(3))
                          _spotlightResultTile(
                            icon: Icons.print_outlined,
                            title: pr,
                            tag: 'Impresora',
                            onTap: () =>
                                goToSection(AnalyticsSection.impresoras),
                          ),
                        for (final m in matchingMaterials.take(3))
                          _spotlightResultTile(
                            icon: Icons.layers_outlined,
                            title: m,
                            tag: 'Material',
                            onTap: () => goToSection(
                              AnalyticsSection.composicion,
                              distributionTab: 0,
                            ),
                          ),
                        for (final c in matchingCategories.take(3))
                          _spotlightResultTile(
                            icon: Icons.folder_open_rounded,
                            title: c,
                            tag: 'Categoría',
                            onTap: () => goToSection(
                              AnalyticsSection.composicion,
                              distributionTab: 1,
                            ),
                          ),
                        for (final col in matchingColors.take(3))
                          _spotlightResultTile(
                            icon: Icons.circle,
                            title: col,
                            tag: 'Color',
                            onTap: () => goToSection(
                              AnalyticsSection.composicion,
                              distributionTab: 2,
                            ),
                          ),
                        for (final req in matchingRequesters.take(3))
                          _spotlightResultTile(
                            icon: Icons.person_outline_rounded,
                            title: req,
                            tag: 'Solicitante',
                            onTap: () =>
                                goToSection(AnalyticsSection.comunidad),
                          ),
                        for (final sp in matchingSpools.take(3))
                          _spotlightResultTile(
                            icon: Icons.inventory_2_outlined,
                            title: sp,
                            tag: 'Almacén',
                            onTap: () => goToSection(AnalyticsSection.almacen),
                          ),
                        const SizedBox(height: 8),
                      ],

                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 4),
                        child: Text(
                          'ACCIONES RÁPIDAS',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                      _spotlightActionTile(
                        icon: Icons.pie_chart_outline_rounded,
                        title: 'Consultar por material',
                        subtitle: 'Desglose de gramos y porcentaje por polímero',
                        onTap: () => goToSection(
                          AnalyticsSection.composicion,
                          distributionTab: 0,
                        ),
                      ),
                      _spotlightActionTile(
                        icon: Icons.category_rounded,
                        title: 'Consultar por categoría',
                        subtitle: 'Organiza el análisis según tipo de pieza',
                        onTap: () => goToSection(
                          AnalyticsSection.composicion,
                          distributionTab: 1,
                        ),
                      ),
                      _spotlightActionTile(
                        icon: Icons.palette_rounded,
                        title: 'Consultar por color',
                        subtitle:
                            'Muestra estadísticas desglosadas por filamento',
                        onTap: () => goToSection(
                          AnalyticsSection.composicion,
                          distributionTab: 2,
                        ),
                      ),
                      _spotlightActionTile(
                        icon: Icons.print_outlined,
                        title: 'Consultar carga de impresoras',
                        subtitle: 'Tandas, piezas y gramos por equipo',
                        onTap: () => goToSection(AnalyticsSection.impresoras),
                      ),
                      _spotlightActionTile(
                        icon: Icons.inventory_2_outlined,
                        title: 'Consultar estado del almacén',
                        subtitle: 'Autonomía estimada y carretes disponibles',
                        onTap: () => goToSection(AnalyticsSection.almacen),
                      ),
                      _spotlightActionTile(
                        icon: Icons.group_outlined,
                        title: 'Consultar comunidad atendida',
                        subtitle: 'Estudiantes, docentes y otros solicitantes',
                        onTap: () => goToSection(AnalyticsSection.comunidad),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _spotlightActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: segmentedBg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, size: 15, color: accentColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFamily: '-apple-system',
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10.5,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                size: 11, color: textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _spotlightResultTile({
    required IconData icon,
    required String title,
    required String tag,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 14, color: textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 12,
                  fontFamily: '-apple-system',
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: segmentedBg,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                tag,
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: '-apple-system',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// PINTORES PERSONALIZADOS PARA EL DASHBOARD MACOS
// ==========================================

class _MacProductionChartPainter extends CustomPainter {
  final List<_MonthlyDataPoint> points;
  final List<_MonthlyDataPoint> compPoints;
  final int metricIndex; // 0 = gramos, 1 = piezas
  final int? investmentTypeIndex;
  final int peakIndex;
  final double maxVal;
  final bool isDark;
  final Color accentColor;
  final String? selectedMonthKey;

  _MacProductionChartPainter({
    required this.points,
    required this.compPoints,
    required this.metricIndex,
    this.investmentTypeIndex,
    required this.peakIndex,
    required this.maxVal,
    required this.isDark,
    required this.accentColor,
    required this.selectedMonthKey,
  });

  double _valueFor(_MonthlyDataPoint point) {
    if (investmentTypeIndex == null) {
      return metricIndex == 0 ? point.grams : point.pieces.toDouble();
    }
    if (investmentTypeIndex == 0) return point.filamentInvestment;
    if (investmentTypeIndex == 1) return point.consumablesInvestment;
    return point.filamentInvestment + point.consumablesInvestment;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final count = points.length;
    final w = size.width;
    final h = size.height;
    const bottomPadding = 24.0;
    final chartH = h - bottomPadding;

    // 1. Líneas guía horizontales al 25%, 50%, 75%
    final gridPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    for (final f in [0.25, 0.5, 0.75]) {
      final y = chartH * f;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    // 2. Calcular posiciones X e Y de la serie principal
    final coords = <Offset>[];
    for (int i = 0; i < count; i++) {
      final x = count <= 1 ? w / 2 : (i * (w / (count - 1)));
      final val = _valueFor(points[i]);
      final ratio = maxVal > 0 ? (val / maxVal).clamp(0.04, 0.90) : 0.04;
      final y = chartH - (ratio * (chartH - 12));
      coords.add(Offset(x, y));
    }

    // 3. Si hay datos comparativos del periodo anterior, dibujarlos con curva fantasma
    if (compPoints.isNotEmpty && compPoints.length == points.length) {
      final compCoords = <Offset>[];
      for (int i = 0; i < compPoints.length; i++) {
        final x = count <= 1 ? w / 2 : (i * (w / (count - 1)));
        final val = _valueFor(compPoints[i]);
        final ratio = maxVal > 0 ? (val / maxVal).clamp(0.04, 0.90) : 0.04;
        final y = chartH - (ratio * (chartH - 12));
        compCoords.add(Offset(x, y));
      }

      if (compCoords.length >= 2) {
        final compPath = Path();
        compPath.moveTo(compCoords[0].dx, compCoords[0].dy);
        for (int i = 0; i < compCoords.length - 1; i++) {
          final p0 = compCoords[i];
          final p1 = compCoords[i + 1];
          final cx = (p0.dx + p1.dx) / 2;
          compPath.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
        }

        final ghostPaint = Paint()
          ..color = Colors.amber.withValues(alpha: isDark ? 0.45 : 0.4)
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke;
        canvas.drawPath(compPath, ghostPaint);
      }
    }

    if (coords.length < 2) return;

    // 4. Guía vertical discontinua en el mes pico
    if (peakIndex >= 0 && peakIndex < coords.length && maxVal > 0) {
      final peakPoint = coords[peakIndex];
      final guidePaint = Paint()
        ..color = accentColor.withValues(alpha: 0.3)
        ..strokeWidth = 1.0;
      _drawDashedLine(
        canvas,
        Offset(peakPoint.dx, peakPoint.dy),
        Offset(peakPoint.dx, chartH),
        guidePaint,
        3,
        3,
      );
    }

    // 5. Curva Bézier cúbica suave
    final path = Path();
    path.moveTo(coords[0].dx, coords[0].dy);

    for (int i = 0; i < coords.length - 1; i++) {
      final p0 = coords[i];
      final p1 = coords[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      path.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    // 6. Relleno con degradado área bajo la curva (vibrancy glow)
    final fillPath = Path.from(path);
    fillPath.lineTo(coords.last.dx, chartH);
    fillPath.lineTo(coords.first.dx, chartH);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          accentColor.withValues(alpha: isDark ? 0.3 : 0.2),
          accentColor.withValues(alpha: 0.0),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, w, chartH));
    canvas.drawPath(fillPath, fillPaint);

    // 7. Resplandor suave del trazo
    final glowPaint = Paint()
      ..color = accentColor.withValues(alpha: isDark ? 0.35 : 0.2)
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawPath(path, glowPaint);

    // 8. Trazo principal de la curva
    final strokePaint = Paint()
      ..color = accentColor
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);

    // 9. Nodos y etiquetas en el eje X
    for (int i = 0; i < count; i++) {
      final p = coords[i];
      final isPeak = i == peakIndex && maxVal > 0;
      final val = _valueFor(points[i]);
      final monthKey = '${points[i].year}-${points[i].label}';
      final isSelectedMonth = selectedMonthKey == monthKey;

      // Dibujar nodo
      if (val > 0 ||
          (investmentTypeIndex != null && points[i].orderCount > 0)) {
        if (isPeak || isSelectedMonth) {
          canvas.drawCircle(
            p,
            7.5,
            Paint()..color = accentColor.withValues(alpha: 0.18),
          );
        }
        canvas.drawCircle(
          p,
          4.0,
          Paint()..color = isDark ? const Color(0xFF141416) : Colors.white,
        );
        canvas.drawCircle(
          p,
          4.0,
          Paint()
            ..color = accentColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );

        // Píldora con el valor del mes
        final valText = investmentTypeIndex != null
            ? '\$${val.toStringAsFixed(2)}\n${points[i].orderCount} ${points[i].orderCount == 1 ? 'pedido' : 'pedidos'}'
            : metricIndex == 0
                ? (val >= 1000
                    ? '${(val / 1000).toStringAsFixed(2)} kg'
                    : '${val.toInt()} g')
                : '${val.toInt()} uds';

        final pillSpan = TextSpan(
          text: valText,
          style: TextStyle(
            color: accentColor,
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            fontFamily: 'Inter',
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
        final pillTp = TextPainter(
          text: pillSpan,
          textDirection: TextDirection.ltr,
        )..layout();

        final pillW = pillTp.width + 12;
        final pillH = pillTp.height + 6;
        final pillLeft = (p.dx - pillW / 2).clamp(2.0, w - pillW - 2.0);
        final pillTop = (p.dy - pillH - 7).clamp(2.0, chartH - pillH);

        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(pillLeft, pillTop, pillW, pillH),
          const Radius.circular(8),
        );

        // Fondo y borde de la píldora
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = isDark
                ? (isSelectedMonth
                    ? const Color(0xFF1E2540)
                    : const Color(0xFF1A1C23))
                : (isSelectedMonth ? const Color(0xFFEEF2FF) : Colors.white),
        );
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = accentColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );

        // Conector vertical nodo-píldora
        canvas.drawLine(
          Offset(p.dx, pillTop + pillH),
          Offset(p.dx, p.dy - 4),
          Paint()
            ..color = accentColor
            ..strokeWidth = 1.0,
        );

        pillTp.paint(canvas, Offset(pillLeft + 6, pillTop + 3));
      } else {
        canvas.drawCircle(
          p,
          2.0,
          Paint()..color = accentColor.withValues(alpha: 0.35),
        );
      }

      // Etiqueta del mes en eje X
      final textSpan = TextSpan(
        text: points[i].label,
        style: isPeak || isSelectedMonth
            ? TextStyle(
                color:
                    isDark ? const Color(0xFFF4F4F5) : const Color(0xFF111827),
                fontWeight: FontWeight.w700,
                fontSize: 10,
                fontFamily: 'Inter',
              )
            : TextStyle(
                color:
                    isDark ? const Color(0xFFA1A1AA) : const Color(0xFF5B6472),
                fontWeight: FontWeight.w500,
                fontSize: 10,
                fontFamily: 'Inter',
              ),
      );
      final tp = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();

      tp.paint(
        canvas,
        Offset(
          (p.dx - tp.width / 2).clamp(0.0, w - tp.width),
          chartH + 6,
        ),
      );
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint,
      double dashW, double dashSpace) {
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist <= 0) return;
    final ux = dx / dist;
    final uy = dy / dist;
    double cur = 0;
    while (cur < dist) {
      final len = math.min(dashW, dist - cur);
      canvas.drawLine(
        Offset(p1.dx + ux * cur, p1.dy + uy * cur),
        Offset(p1.dx + ux * (cur + len), p1.dy + uy * (cur + len)),
        paint,
      );
      cur += dashW + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _MacProductionChartPainter oldDelegate) => true;
}

class _MonthlyDataPoint {
  final String label;
  final int year;
  final double grams;
  final int pieces;
  final double filamentInvestment;
  final double consumablesInvestment;
  final int orderCount;
  final int orderItemCount;

  _MonthlyDataPoint({
    required this.label,
    required this.year,
    required this.grams,
    required this.pieces,
    this.filamentInvestment = 0,
    this.consumablesInvestment = 0,
    this.orderCount = 0,
    this.orderItemCount = 0,
  });
}

class _TopPieceStat {
  final String name;
  final double totalGrams;
  final int totalUnits;
  final int printCount;

  _TopPieceStat({
    required this.name,
    required this.totalGrams,
    required this.totalUnits,
    required this.printCount,
  });
}

// ==========================================
// 6. EXPORTAR DATOS (PDF / EXCEL)
// ==========================================
class _ExportSummaryRow {
  final String label;
  final int count;
  final double grams;

  const _ExportSummaryRow({
    required this.label,
    required this.count,
    required this.grams,
  });
}

List<excel_pkg.CellValue?> _toExcelRow(List<dynamic> values) =>
    values.map((value) {
      if (value is int) return excel_pkg.IntCellValue(value);
      if (value is double) return excel_pkg.DoubleCellValue(value);
      return excel_pkg.TextCellValue(value.toString());
    }).toList();

Future<void> saveBytesToFile(
    List<int> bytes, String fileName, String mimeType, String extension) async {
  final isDesktop = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS);

  if (isDesktop) {
    final location = await getSaveLocation(
      suggestedName: fileName,
      acceptedTypeGroups: [
        XTypeGroup(label: extension.toUpperCase(), extensions: [extension]),
      ],
    );
    if (location == null) return;
    await XFile.fromData(Uint8List.fromList(bytes),
            name: fileName, mimeType: mimeType)
        .saveTo(location.path);
    return;
  }

  await share_plus.SharePlus.instance.share(
    share_plus.ShareParams(
      files: [
        share_plus.XFile.fromData(Uint8List.fromList(bytes),
            mimeType: mimeType),
      ],
      fileNameOverrides: [fileName],
      downloadFallbackEnabled: true,
    ),
  );
}

class ExportScreen extends StatefulWidget {
  final VoidCallback? onToggleMenu;
  final VoidCallback? onHoverMenu;
  final bool isPinned;
  final PrintViewModel vm;
  final InventoryViewModel? inventoryVm;
  const ExportScreen({
    super.key,
    this.onToggleMenu,
    this.onHoverMenu,
    this.isPinned = false,
    required this.vm,
    this.inventoryVm,
  });
  @override
  State<ExportScreen> createState() => _ExportState();
}

class _ExportState extends State<ExportScreen> {
  int tab = 0; // 0 = Impresiones, 1 = Inventario
  final selectedPrint = <int>{};
  final selectedInventory = <String>{};
  late final InventoryViewModel inventory;
  bool _ownsInventory = false;
  String period = 'ACTUAL';
  final Set<String> selectedPrinters = <String>{};
  static const String _unassignedPrinterLabel = 'Sin impresora asignada';
  String inventoryMaterialFilter = 'TODOS';
  String inventoryStockFilter = 'TODOS'; // 'TODOS', 'BAJO', 'AGOTADO', 'OPTIMO'
  String searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  Future<void> _saveBytes(List<int> bytes, String fileName, String mimeType,
          String extension) =>
      saveBytesToFile(bytes, fileName, mimeType, extension);

  @override
  void initState() {
    super.initState();
    if (widget.inventoryVm != null) {
      inventory = widget.inventoryVm!;
    } else {
      inventory = InventoryViewModel(AppDatabase());
      _ownsInventory = true;
    }
    inventory.addListener(_refresh);
    selectedPrint.addAll(_filteredPrints.map((r) => r.id));
    selectedInventory.addAll(_filteredInventory.map((i) => i.id));
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    inventory.removeListener(_refresh);
    if (_ownsInventory) inventory.dispose();
    super.dispose();
  }

  List<String> get _availableMaterials {
    final set = <String>{};
    for (final item in inventory.inventoryItems) {
      final m = item.material.trim();
      if (m.isNotEmpty) {
        set.add(m.toUpperCase());
      }
    }
    final list = set.toList()..sort();
    return ['TODOS', ...list];
  }

  String _getPeriodLabel() {
    final now = DateTime.now();
    switch (period) {
      case 'HOY':
        return 'Hoy';
      case '7 DÍAS':
        return 'Últimos 7 días';
      case 'ESTE MES':
        return 'Este mes';
      case 'TODOS':
        return 'Histórico completo';
      case 'ACTUAL':
        final s = AcademicSemesterInfo.getCurrent(now);
        return 'Semestre Actual (${s.term})';
      case 'ANTERIOR':
        final s = AcademicSemesterInfo.getPrevious(now);
        return 'Semestre Anterior (${s.term})';
      default:
        if (period.startsWith('SEM_')) {
          final s = AcademicSemesterInfo.getActive(period, now);
          return s.term;
        }
        return period;
    }
  }

  /// Canonical list of all 10 physical printers in the laboratory.
  List<String> get _availablePrinters {
    final list = <String>[];
    for (final p in predefinedPrinters) {
      if (p.isUnique) {
        list.add(p.printerName);
      } else {
        for (var u = 1; u <= p.maxCount; u++) {
          list.add('${p.printerName} (Impresora #$u)');
        }
      }
    }
    return list;
  }

  /// Extracts individual physical printer labels from [r.printerName]
  /// (supports multi-printer comma-separated records like "A1 Mini (Impresora #1), A1 Mini (Impresora #2)").
  List<String> _recordPrinters(PrintRecord r) {
    final raw = (r.printerName ?? '').trim();
    if (raw.isEmpty) return const [_unassignedPrinterLabel];
    final parts = raw
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return const [_unassignedPrinterLabel];
    final canonical = _availablePrinters;
    final resolved = <String>[];
    for (final part in parts) {
      final match = canonical.cast<String?>().firstWhere(
            (c) => c!.toLowerCase() == part.toLowerCase(),
            orElse: () => null,
          );
      resolved.add(match ?? part);
    }
    return resolved;
  }

  String _printerLabelOf(PrintRecord r) => _recordPrinters(r).join(', ');

  bool _recordMatchesPrinter(PrintRecord r, String physicalPrinter) {
    final units = _recordPrinters(r);
    final targetLower = physicalPrinter.toLowerCase();
    for (final u in units) {
      final uLower = u.toLowerCase();
      if (uLower == targetLower) return true;
      // Legacy fallback: if a record only stored the model name without unit #,
      // match any unit of that model.
      if (!uLower.contains('(impresora #') &&
          targetLower.startsWith('$uLower (')) {
        return true;
      }
    }
    return false;
  }

  bool _matchesPrintSearchAndPeriod(PrintRecord r, DateTime now) {
    if (searchQuery.trim().isNotEmpty) {
      final q = searchQuery.toLowerCase().trim();
      final name = (r.projectName ?? r.pieceType).toLowerCase();
      final cat = r.figureCategory.toLowerCase();
      final req = (r.requesterName ?? '').toLowerCase();
      final printer = _printerLabelOf(r).toLowerCase();
      final mat = r.materials
          .map((m) => '${m.type} ${m.colorName ?? ''}')
          .join(' ')
          .toLowerCase();
      if (!name.contains(q) &&
          !cat.contains(q) &&
          !mat.contains(q) &&
          !req.contains(q) &&
          !printer.contains(q)) {
        return false;
      }
    }

    final d = DateTime.fromMillisecondsSinceEpoch(r.date);
    if (period == 'HOY') {
      final startOfDay = DateTime(now.year, now.month, now.day);
      return d.isAfter(startOfDay.subtract(const Duration(seconds: 1)));
    } else if (period == '7 DÍAS') {
      final sevenDaysAgo = now.subtract(const Duration(days: 7));
      return d.isAfter(sevenDaysAgo);
    } else if (period == 'ESTE MES') {
      final startOfMonth = DateTime(now.year, now.month, 1);
      return d.isAfter(startOfMonth.subtract(const Duration(seconds: 1)));
    } else if (period == 'ACTUAL' ||
        period == 'ANTERIOR' ||
        period.startsWith('SEM_')) {
      final sem = AcademicSemesterInfo.getActive(period, now);
      return r.date >= sem.startDate.millisecondsSinceEpoch &&
          r.date <= sem.endDate.millisecondsSinceEpoch;
    }
    return true;
  }

  Map<String, int> get _printerCountsInScope {
    final now = DateTime.now();
    final counts = <String, int>{
      for (final p in _availablePrinters) p: 0,
    };
    for (final r in widget.vm.allRecords) {
      if (!_matchesPrintSearchAndPeriod(r, now)) continue;
      for (final printer in _availablePrinters) {
        if (_recordMatchesPrinter(r, printer)) {
          counts[printer] = (counts[printer] ?? 0) + 1;
        }
      }
    }
    return counts;
  }

  void _togglePrinterFilter(String? printer) {
    setState(() {
      if (printer == null) {
        selectedPrinters.clear();
      } else if (selectedPrinters.contains(printer)) {
        selectedPrinters.remove(printer);
      } else {
        selectedPrinters.add(printer);
        final available = _availablePrinters;
        if (available.isNotEmpty &&
            available.every(selectedPrinters.contains)) {
          selectedPrinters.clear();
        }
      }
      selectedPrint
        ..clear()
        ..addAll(_filteredPrints.map((r) => r.id));
    });
  }

  void _togglePrinterModelGroup(PredefinedPrinter model) {
    final units = [
      for (var u = 1; u <= model.maxCount; u++)
        '${model.printerName} (Impresora #$u)',
    ];
    setState(() {
      final allUnitsSelected = units.every(selectedPrinters.contains);
      if (allUnitsSelected) {
        selectedPrinters.removeAll(units);
      } else {
        selectedPrinters.addAll(units);
        final available = _availablePrinters;
        if (available.isNotEmpty &&
            available.every(selectedPrinters.contains)) {
          selectedPrinters.clear();
        }
      }
      selectedPrint
        ..clear()
        ..addAll(_filteredPrints.map((r) => r.id));
    });
  }

  List<PrintRecord> get _filteredPrints {
    final now = DateTime.now();
    return widget.vm.allRecords.where((r) {
      if (!_matchesPrintSearchAndPeriod(r, now)) return false;
      if (selectedPrinters.isNotEmpty &&
          !selectedPrinters.any((p) => _recordMatchesPrinter(r, p))) {
        return false;
      }
      return true;
    }).toList();
  }

  DateTime? _getInventoryItemDate(InventoryItem item) {
    final numVal = int.tryParse(item.id);
    if (numVal != null) {
      if (numVal > 100000000000000) {
        return DateTime.fromMicrosecondsSinceEpoch(numVal);
      } else if (numVal > 1000000000) {
        return DateTime.fromMillisecondsSinceEpoch(numVal);
      }
    }
    return null;
  }

  List<InventoryItem> get _filteredInventory {
    final now = DateTime.now();
    return inventory.inventoryItems.where((item) {
      if (searchQuery.trim().isNotEmpty) {
        final q = searchQuery.toLowerCase().trim();
        final matches = item.material.toLowerCase().contains(q) ||
            item.color.toLowerCase().contains(q) ||
            item.brand.toLowerCase().contains(q) ||
            (item.location ?? '').toLowerCase().contains(q);
        if (!matches) return false;
      }

      if (inventoryMaterialFilter != 'TODOS') {
        if (item.material.trim().toUpperCase() !=
            inventoryMaterialFilter.trim().toUpperCase()) {
          return false;
        }
      }

      if (inventoryStockFilter == 'BAJO') {
        if (!item.isLowStock) return false;
      } else if (inventoryStockFilter == 'AGOTADO') {
        if (!item.isDepleted && item.stockActual > 0.001) return false;
      } else if (inventoryStockFilter == 'OPTIMO') {
        if (item.isLowStock) return false;
      }

      // Filtro de Periodo / Semestre en inventario
      final itemDate = _getInventoryItemDate(item);
      if (itemDate != null && period != 'TODOS') {
        if (period == 'HOY') {
          final startOfDay = DateTime(now.year, now.month, now.day);
          if (!itemDate
              .isAfter(startOfDay.subtract(const Duration(seconds: 1)))) {
            return false;
          }
        } else if (period == '7 DÍAS') {
          final sevenDaysAgo = now.subtract(const Duration(days: 7));
          if (!itemDate.isAfter(sevenDaysAgo)) return false;
        } else if (period == 'ESTE MES') {
          final startOfMonth = DateTime(now.year, now.month, 1);
          if (!itemDate
              .isAfter(startOfMonth.subtract(const Duration(seconds: 1)))) {
            return false;
          }
        } else if (period == 'ACTUAL' ||
            period == 'ANTERIOR' ||
            period.startsWith('SEM_')) {
          final sem = AcademicSemesterInfo.getActive(period, now);
          final ms = itemDate.millisecondsSinceEpoch;
          if (ms < sem.startDate.millisecondsSinceEpoch ||
              ms > sem.endDate.millisecondsSinceEpoch) {
            return false;
          }
        }
      }

      return true;
    }).toList();
  }

  List<PrintRecord> get _availablePrints {
    final filtered = _filteredPrints;
    return filtered
        .where((record) => selectedPrint.contains(record.id))
        .toList();
  }

  List<InventoryItem> get _availableInventory {
    final filtered = _filteredInventory;
    return filtered
        .where((item) => selectedInventory.contains(item.id))
        .toList();
  }

  bool get _areAllVisibleSelected {
    if (tab == 0) {
      final list = _filteredPrints;
      if (list.isEmpty) return false;
      return list.every((r) => selectedPrint.contains(r.id));
    } else {
      final list = _filteredInventory;
      if (list.isEmpty) return false;
      return list.every((item) => selectedInventory.contains(item.id));
    }
  }

  void _toggleSelectAll() {
    setState(() {
      if (tab == 0) {
        final list = _filteredPrints;
        if (_areAllVisibleSelected) {
          for (final r in list) {
            selectedPrint.remove(r.id);
          }
        } else {
          for (final r in list) {
            selectedPrint.add(r.id);
          }
        }
      } else {
        final list = _filteredInventory;
        if (_areAllVisibleSelected) {
          for (final item in list) {
            selectedInventory.remove(item.id);
          }
        } else {
          for (final item in list) {
            selectedInventory.add(item.id);
          }
        }
      }
    });
  }

  String _monthName(int month) => const [
        'ENE',
        'FEB',
        'MAR',
        'ABR',
        'MAY',
        'JUN',
        'JUL',
        'AGO',
        'SEP',
        'OCT',
        'NOV',
        'DIC'
      ][month - 1];

  List<_ExportSummaryRow> _buildSummaryRows(List<PrintRecord> records) {
    final grouped = <DateTime, double>{};
    final counts = <DateTime, int>{};

    for (final record in records) {
      final date = DateTime.fromMillisecondsSinceEpoch(record.date);
      final bucket = switch (period) {
        'HOY' => DateTime(date.year, date.month, date.day),
        '7 DÍAS' => date.subtract(Duration(days: date.weekday - 1)),
        _ => DateTime(date.year, date.month, 1),
      };

      grouped[bucket] = (grouped[bucket] ?? 0) + record.totalGrams;
      counts[bucket] = (counts[bucket] ?? 0) + record.cantidad;
    }

    final ordered = grouped.keys.toList()..sort();
    return ordered.map((date) {
      final end = period == '7 DÍAS' ? date.add(const Duration(days: 6)) : date;
      final label = switch (period) {
        'HOY' =>
          '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
        '7 DÍAS' =>
          '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} - ${end.day.toString().padLeft(2, '0')}/${end.month.toString().padLeft(2, '0')}/${end.year}',
        _ => '${_monthName(date.month)} ${date.year}',
      };

      return _ExportSummaryRow(
        label: label,
        count: counts[date] ?? 0,
        grams: grouped[date] ?? 0,
      );
    }).toList();
  }

  Future<void> _savePdf(
    List<_ExportSummaryRow> summaryRows,
    List<PrintRecord> prints,
    String title,
  ) async {
    final printerScopeLabel = selectedPrinters.isEmpty
        ? 'Todas las impresoras'
        : (selectedPrinters.toList()..sort()).join(', ');
    final printerTotals = <String, ({int prints, int pieces, double grams})>{};
    for (final r in prints) {
      final pName = _printerLabelOf(r);
      final cur = printerTotals[pName] ?? (prints: 0, pieces: 0, grams: 0.0);
      printerTotals[pName] = (
        prints: cur.prints + 1,
        pieces: cur.pieces + r.cantidad,
        grams: cur.grams + r.totalGrams,
      );
    }
    final printerSummaryRows = printerTotals.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) => [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Generado el ${DateTime.now().day.toString().padLeft(2, '0')}/${DateTime.now().month.toString().padLeft(2, '0')}/${DateTime.now().year} · Impresoras: $printerScopeLabel · Registros: ${prints.length}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 14),
          pw.Text('RESUMEN POR IMPRESORA',
              style:
                  pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['IMPRESORA', 'IMPRESIONES', 'PIEZAS', 'CONSUMO TOTAL'],
            data: printerSummaryRows
                .map((e) => [
                      e.key,
                      e.value.prints.toString(),
                      e.value.pieces.toString(),
                      '${e.value.grams.toStringAsFixed(1)} g',
                    ])
                .toList(),
            border: null,
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.centerLeft,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          ),
          pw.SizedBox(height: 14),
          pw.Text('RESUMEN POR PERIODO',
              style:
                  pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['PERIODO', 'PIEZAS TOTALES', 'CONSUMO TOTAL'],
            data: summaryRows
                .map((row) => [
                      row.label,
                      row.count.toString(),
                      '${row.grams.toStringAsFixed(1)} g'
                    ])
                .toList(),
            border: null,
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.centerLeft,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          ),
          pw.SizedBox(height: 16),
          pw.Text('DETALLE DE PIEZAS FABRICADAS',
              style:
                  pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: [
              'FECHA',
              'IMPRESORA',
              'PIEZA',
              'MATERIAL / COLOR',
              'CANT.',
              'TOTAL (g)'
            ],
            data: prints.map((r) {
              final matStr = r.materials.map((m) {
                final cName =
                    (m.colorName != null && m.colorName!.trim().isNotEmpty)
                        ? m.colorName!
                        : findVoxelColor(value: m.color).name;
                return '${m.type} ($cName)';
              }).join(', ');
              final date = DateTime.fromMillisecondsSinceEpoch(r.date);
              final dateStr =
                  '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
              return [
                dateStr,
                _printerLabelOf(r),
                r.pieceType,
                matStr,
                '${r.cantidad}',
                '${r.totalGrams.toStringAsFixed(1)} g',
              ];
            }).toList(),
            border: null,
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellAlignment: pw.Alignment.centerLeft,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    final cleanPeriod = period.toLowerCase().replaceAll(' ', '_');
    final fileName =
        'silm_${cleanPeriod}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    await _saveBytes(bytes, fileName, 'application/pdf', 'pdf');
  }

  Future<void> _saveExcel(
    List<_ExportSummaryRow> summaryRows,
    List<PrintRecord> prints,
    String title,
  ) async {
    excel_pkg.Excel excel;
    final now = DateTime.now();
    String sheetName = 'Agosto - Diciembre 2026';
    if (period == 'ACTUAL' ||
        period == 'ANTERIOR' ||
        period.startsWith('SEM_')) {
      sheetName = AcademicSemesterInfo.getActive(period, now).term;
    }

    try {
      await InstitutionalSettings.instance.load();
      final templateBytes =
          await InstitutionalSettings.instance.getExcelTemplateBytes();
      excel = excel_pkg.Excel.decodeBytes(templateBytes);
      if (excel.tables.isNotEmpty) {
        final origSheet = excel.tables.keys.first;
        if (origSheet != sheetName) {
          excel.rename(origSheet, sheetName);
        }
      }
    } catch (_) {
      excel = excel_pkg.Excel.createExcel();
      final defSheet = excel.getDefaultSheet();
      if (defSheet != null && defSheet != sheetName) {
        excel.rename(defSheet, sheetName);
      }
    }

    final sheet = excel[sheetName];

    // Column widths matching the CMI template
    final colWidths = [
      10.88, // A
      10.88, // B - Folio
      10.88, // C - Fecha
      10.88, // D - Solicitante
      28.38, // E - Nombre
      11.13, // F - No. Control - No. Empleado
      37.00, // G - Proyecto
      21.13, // H - Archivo
      10.88, // I - Impresora Utilizada
      12.88, // J - Tiempo de Impresión
      17.38, // K - Consumo de Material (gr)
      31.38, // L - Comentarios
    ];
    for (int i = 0; i < colWidths.length; i++) {
      sheet.setColumnWidth(i, colWidths[i]);
    }

    // Encabezados institucionales B5 y B6 (en negrita)
    final cellB5 = sheet.cell(excel_pkg.CellIndex.indexByString('B5'));
    cellB5.value = excel_pkg.TextCellValue(
        InstitutionalSettings.instance.department.isNotEmpty
            ? InstitutionalSettings.instance.department
            : 'Departamento de Ingeniería Industrial');
    cellB5.cellStyle = (cellB5.cellStyle ?? excel_pkg.CellStyle()).copyWith(
      boldVal: true,
      fontSizeVal: 12,
      fontFamilyVal: 'Aptos Narrow',
      verticalAlignVal: excel_pkg.VerticalAlign.Center,
      horizontalAlignVal: excel_pkg.HorizontalAlign.Left,
    );

    final cellB6 = sheet.cell(excel_pkg.CellIndex.indexByString('B6'));
    cellB6.value = excel_pkg.TextCellValue(
        InstitutionalSettings.instance.excelLabName.isNotEmpty
            ? InstitutionalSettings.instance.excelLabName
            : 'Centro de Manufactura Integral (Laboratorio 3D)');
    cellB6.cellStyle = (cellB6.cellStyle ?? excel_pkg.CellStyle()).copyWith(
      boldVal: true,
      fontSizeVal: 12,
      fontFamilyVal: 'Aptos Narrow',
      verticalAlignVal: excel_pkg.VerticalAlign.Center,
      horizontalAlignVal: excel_pkg.HorizontalAlign.Left,
    );

    // Color Azul, Énfasis 4, más oscuro 25% (#0B769F) y bordes negros
    final headerColor = excel_pkg.ExcelColor.fromHexString('#0B769F');
    final blackColor = excel_pkg.ExcelColor.fromHexString('#000000');

    // Encabezados de tabla en fila 8 (índice 7)
    final headerTitles = [
      'Folio',
      'Fecha',
      'Solicitante',
      'Nombre',
      'No. Control - No. Empleado',
      'Proyecto',
      'Archivo',
      'Impresora Utilizada',
      'Tiempo de Impresión',
      'Consumo de Material (gr)',
      'Comentarios',
    ];

    for (int i = 0; i < headerTitles.length; i++) {
      final cell = sheet.cell(excel_pkg.CellIndex.indexByColumnRow(
          columnIndex: i + 1, rowIndex: 7));
      cell.value = excel_pkg.TextCellValue(headerTitles[i]);
      cell.cellStyle = excel_pkg.CellStyle(
        bold: true,
        fontSize: 11,
        fontFamily: 'Aptos Narrow',
        fontColorHex: excel_pkg.ExcelColor.fromHexString('#FFFFFF'),
        backgroundColorHex: headerColor,
        horizontalAlign: excel_pkg.HorizontalAlign.Center,
        verticalAlign: excel_pkg.VerticalAlign.Center,
        textWrapping: excel_pkg.TextWrapping.WrapText,
        topBorder: excel_pkg.Border(
          borderStyle: excel_pkg.BorderStyle.Thin,
          borderColorHex: blackColor,
        ),
        leftBorder: excel_pkg.Border(
          borderStyle: excel_pkg.BorderStyle.Thin,
          borderColorHex: blackColor,
        ),
        rightBorder: excel_pkg.Border(
          borderStyle: excel_pkg.BorderStyle.Thin,
          borderColorHex: blackColor,
        ),
        bottomBorder: excel_pkg.Border(
          borderStyle: excel_pkg.BorderStyle.Thin,
          borderColorHex: blackColor,
        ),
      );
    }

    // Limpiar filas previas existentes en la plantilla a partir de la fila 9 (índice 8)
    for (int r = 8; r < sheet.maxRows; r++) {
      for (int c = 1; c <= 11; c++) {
        sheet
            .cell(excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: c, rowIndex: r))
            .value = null;
      }
    }

    // Poblar las filas seleccionadas con todos los bordes en color negro
    for (int i = 0; i < prints.length; i++) {
      final r = prints[i];
      final rowIndex = 8 + i;
      final folio = 'CMI-${(i + 1).toString().padLeft(3, '0')}';

      final dt = DateTime.fromMillisecondsSinceEpoch(r.date);
      final fechaStr =
          '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

      final solicitante = r.requesterType ?? '';
      final nombre = r.requesterName ?? '';
      final noControl = r.requesterId ?? '';
      final proyecto =
          (r.projectName != null && r.projectName!.trim().isNotEmpty)
              ? r.projectName!.trim()
              : r.figureCategory;
      final archivo = r.pieceType;
      final impresora = r.printerName ?? '';
      final tiempo = r.printTime ?? '';

      final matSummary = r.materials.map((m) {
        final totalGrams = m.grams * r.cantidad;
        final grStr = (totalGrams == totalGrams.roundToDouble())
            ? totalGrams.toStringAsFixed(0)
            : totalGrams.toStringAsFixed(2);
        final cName = (m.colorName != null && m.colorName!.trim().isNotEmpty)
            ? m.colorName!.trim()
            : '';
        final mType = m.type.trim();
        final finishStr = (m.finish != null && m.finish!.trim().isNotEmpty)
            ? m.finish!.trim()
            : '';
        final brandStr = (m.brand != null && m.brand!.trim().isNotEmpty)
            ? m.brand!.trim()
            : '';
        final descParts = [
          mType,
          if (finishStr.isNotEmpty) finishStr,
          if (cName.isNotEmpty) cName,
          if (brandStr.isNotEmpty) brandStr,
        ];
        final detail = descParts.join(' ');
        return '${grStr}g de $detail';
      }).join(', ');

      final comentarios = r.notes ?? '';

      final rowValues = [
        folio,
        fechaStr,
        solicitante,
        nombre,
        noControl,
        proyecto,
        archivo,
        impresora,
        tiempo,
        matSummary,
        comentarios,
      ];

      for (int c = 0; c < rowValues.length; c++) {
        final colIndex = c + 1;
        final cell = sheet.cell(excel_pkg.CellIndex.indexByColumnRow(
            columnIndex: colIndex, rowIndex: rowIndex));
        cell.value = excel_pkg.TextCellValue(rowValues[c]);
        cell.cellStyle = excel_pkg.CellStyle(
          fontSize: 12,
          fontFamily: 'Aptos Narrow',
          textWrapping: excel_pkg.TextWrapping.WrapText,
          verticalAlign: excel_pkg.VerticalAlign.Center,
          horizontalAlign: (colIndex == 1)
              ? excel_pkg.HorizontalAlign.Center
              : excel_pkg.HorizontalAlign.Left,
          leftBorder: excel_pkg.Border(
            borderStyle: excel_pkg.BorderStyle.Thin,
            borderColorHex: blackColor,
          ),
          rightBorder: excel_pkg.Border(
            borderStyle: excel_pkg.BorderStyle.Thin,
            borderColorHex: blackColor,
          ),
          topBorder: excel_pkg.Border(
            borderStyle: excel_pkg.BorderStyle.Thin,
            borderColorHex: blackColor,
          ),
          bottomBorder: excel_pkg.Border(
            borderStyle: excel_pkg.BorderStyle.Thin,
            borderColorHex: blackColor,
          ),
        );
      }
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('No se pudo serializar el archivo Excel');
    }

    final cleanPeriod = period.toLowerCase().replaceAll(' ', '_');
    final fileName =
        'CMI_${cleanPeriod}_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    await _saveBytes(
        bytes,
        fileName,
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'xlsx');
  }

  Future<void> _saveInventoryPdf(List<List<String>> rows) async {
    final pdf = pw.Document();
    final filtersUsed = <String>[];
    if (inventoryMaterialFilter != 'TODOS') {
      filtersUsed.add('Material: $inventoryMaterialFilter');
    }
    if (inventoryStockFilter == 'BAJO') {
      filtersUsed.add('Filtro: Bajo Stock (≤ 20%)');
    } else if (inventoryStockFilter == 'AGOTADO') {
      filtersUsed.add('Filtro: Agotados (0 g)');
    } else if (inventoryStockFilter == 'OPTIMO') {
      filtersUsed.add('Filtro: Stock Disponible (> 20%)');
    }
    final filterText =
        filtersUsed.isNotEmpty ? ' · ${filtersUsed.join(' · ')}' : '';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) => [
          pw.Text(
            'SILM - INVENTARIO DE MATERIALES',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Generado el ${DateTime.now().day.toString().padLeft(2, '0')}/${DateTime.now().month.toString().padLeft(2, '0')}/${DateTime.now().year} · Total registros: ${rows.length}$filterText',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: [
              'MATERIAL / COLOR',
              'MARCA',
              'STOCK ACTUAL',
              'STOCK INICIAL',
              'ESTADO'
            ],
            data: rows,
            border: null,
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.centerLeft,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    final fileName =
        'silm_inventario_${DateTime.now().millisecondsSinceEpoch}.pdf';
    await _saveBytes(bytes, fileName, 'application/pdf', 'pdf');
  }

  Future<void> _saveInventoryExcel(List<List<String>> rows) async {
    final excel = excel_pkg.Excel.createExcel();
    final sheet = excel['Inventario'];
    sheet.appendRow(_toExcelRow([
      'PRODUCTO / COLOR',
      'MARCA',
      'STOCK ACTUAL',
      'STOCK INICIAL',
      'ESTADO'
    ]));
    for (final row in rows) {
      sheet.appendRow(_toExcelRow(row));
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('No se pudo serializar el archivo Excel');
    }

    final fileName =
        'silm_inventario_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    await _saveBytes(
        bytes,
        fileName,
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'xlsx');
  }

  Future<void> _showWordExportDialog(BuildContext context) async {
    final count = _availableInventory.length;
    if (count == 0) {
      toast(context,
          'Selecciona al menos un carrete para exportar el reporte Word',
          isError: true);
      return;
    }

    final year = DateTime.now().year;
    final oficioController =
        TextEditingController(text: 'OFICIO No.: P. XXXX/$year');
    DateTime selectedDate = DateTime.now();

    final result = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (context, setDlgState) {
          final formattedDate =
              '${selectedDate.day}/${WordInventoryExporter.spanishMonths[selectedDate.month - 1]}/${selectedDate.year}';
          return AlertDialog(
            backgroundColor: surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: borderSubtle),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E40AF).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.description_outlined,
                      color: Color(0xFF3B82F6), size: 20),
                ),
                const SizedBox(width: 10),
                Text(
                  'Reporte Word de Inventario',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: surfaceElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderSubtle),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline,
                            size: 16, color: accentPetrol),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Se generará el archivo Word institucional exacto basado en el formato oficial del ITCM / TecNM, estructurado en dos tablas: "Material sellado" y "Material en uso" con sus ubicaciones y firmas.',
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Número de Oficio:',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: oficioController,
                    style: TextStyle(color: textPrimary, fontSize: 13),
                    decoration: fieldDecoration('Número de Oficio',
                        hint: 'Ej: OFICIO No.: P. 0142/$year'),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Fecha del documento:',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setDlgState(() => selectedDate = picked);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today_outlined,
                              size: 16, color: textSecondary),
                          const SizedBox(width: 10),
                          Text(
                            formattedDate,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          const Text(
                            'Cambiar',
                            style: TextStyle(
                              color: accentPetrol,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dlgCtx, false),
                child: Text('Cancelar', style: TextStyle(color: textSecondary)),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(dlgCtx, true),
                icon: const Icon(Icons.download_rounded, size: 16),
                label: const Text('GENERAR WORD (.DOCX)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E40AF),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (result != true) return;

    try {
      await InstitutionalSettings.instance.load();
      final inst = InstitutionalSettings.instance;
      final config = WordInventoryReportConfig(
        date: selectedDate,
        oficioNo: oficioController.text.trim(),
        directorName: inst.directorName,
        directorRole: inst.directorRole,
        encargadoName: inst.encargadoName,
        encargadoRole: inst.encargadoRole,
        remitenteName: inst.remitenteName,
        remitenteRole: inst.remitenteRole,
        department: inst.department,
        lema: inst.lema,
        ccp1: inst.ccp1,
        ccp2: inst.ccp2,
      );
      final bytes = await WordInventoryExporter.generateDocx(
        items: _availableInventory,
        config: config,
      );
      final fileName =
          'INVENTARIO_LABORATORIO_3D_${selectedDate.day}_${selectedDate.month}_${selectedDate.year}.docx';
      await _saveBytes(
        bytes,
        fileName,
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'docx',
      );
      if (!context.mounted) return;
      toast(context,
          'Reporte de inventario en Word (.docx) exportado correctamente');
    } catch (e, st) {
      debugPrint('Error exportando Word: $e\n$st');
      if (!context.mounted) return;
      toast(context, 'Error al generar Word: $e', isError: true);
    }
  }

  Future<void> _export(BuildContext context, String format) async {
    if (format == 'Word') {
      await _showWordExportDialog(context);
      return;
    }

    final count =
        tab == 0 ? _availablePrints.length : _availableInventory.length;
    if (count == 0) {
      toast(context, 'Selecciona al menos un registro para exportar',
          isError: true);
      return;
    }

    try {
      if (tab == 0) {
        final rows = _buildSummaryRows(_availablePrints);
        final pLabel = _getPeriodLabel();
        if (format == 'PDF') {
          await _savePdf(
              rows, _availablePrints, 'SILM - REPORTE DE PRODUCCIÓN ($pLabel)');
        } else {
          await _saveExcel(
              rows, _availablePrints, 'SILM - REPORTE DE PRODUCCIÓN ($pLabel)');
        }
      } else {
        final rows = _availableInventory.map((item) {
          final status = item.isDepleted
              ? 'Agotado (0 g)'
              : (item.isLowStock ? 'Bajo Stock (≤ 20%)' : 'Disponible');
          return [
            '${item.material} (${item.color})',
            item.brand.isNotEmpty ? item.brand : 'Genérica',
            '${item.stockActual.toStringAsFixed(1)} g',
            '${item.stockInicial.toStringAsFixed(1)} g',
            status,
          ];
        }).toList();
        if (format == 'PDF') {
          await _saveInventoryPdf(rows);
        } else {
          await _saveInventoryExcel(rows);
        }
      }
      if (!context.mounted) return;
      toast(context, 'Archivo $format exportado correctamente');
    } catch (e, st) {
      debugPrint('Export error ($format): $e\n$st');
      if (!context.mounted) return;
      toast(context, 'Error al generar el archivo $format: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prints = _filteredPrints;
    final inventoryList = _filteredInventory;
    final selectedCount =
        tab == 0 ? _availablePrints.length : _availableInventory.length;
    final visibleCount = tab == 0 ? prints.length : inventoryList.length;

    final totalPieces =
        tab == 0 ? _availablePrints.fold<int>(0, (s, r) => s + r.cantidad) : 0;
    final totalGrams = tab == 0
        ? _availablePrints.fold<double>(0.0, (s, r) => s + r.totalGrams)
        : 0.0;
    final totalStock = tab == 1
        ? _availableInventory.fold<double>(0.0, (s, i) => s + i.stockActual)
        : 0.0;

    final now = DateTime.now();
    final currentSem = AcademicSemesterInfo.getCurrent(now);
    final prevSem = AcademicSemesterInfo.getPrevious(now);
    final availableSemesters =
        AcademicSemesterInfo.getAvailable(widget.vm.allRecords, now);

    final periodOptions = <SilmDropdownOption<String>>[
      SilmDropdownOption(
        value: 'ACTUAL',
        label: 'Semestre Actual (${currentSem.shortTerm})',
        subtitle: '${currentSem.term} · ${currentSem.shortTerm}',
        icon: Icons.school_outlined,
      ),
      SilmDropdownOption(
        value: 'ANTERIOR',
        label: 'Semestre Anterior (${prevSem.shortTerm})',
        subtitle: '${prevSem.term} · ${prevSem.shortTerm}',
        icon: Icons.history_edu_outlined,
      ),
    ];

    var addedSemDivider = false;
    for (final sem in availableSemesters) {
      if ((sem.year == currentSem.year && sem.semNum == currentSem.semNum) ||
          (sem.year == prevSem.year && sem.semNum == prevSem.semNum)) {
        continue;
      }
      periodOptions.add(
        SilmDropdownOption(
          value: sem.key,
          label: sem.term,
          subtitle: '${sem.shortTerm} · ${sem.year}',
          icon: Icons.calendar_month_outlined,
          dividerBefore: !addedSemDivider,
        ),
      );
      addedSemDivider = true;
    }

    periodOptions.addAll([
      const SilmDropdownOption(
        value: 'ESTE MES',
        label: 'Este mes',
        icon: Icons.calendar_view_month,
        dividerBefore: true,
      ),
      const SilmDropdownOption(
        value: '7 DÍAS',
        label: 'Últimos 7 días',
        icon: Icons.date_range,
      ),
      const SilmDropdownOption(
        value: 'HOY',
        label: 'Hoy',
        icon: Icons.today,
      ),
      const SilmDropdownOption(
        value: 'TODOS',
        label: 'Histórico completo',
        icon: Icons.all_inclusive,
      ),
    ]);

    if (!periodOptions.any((item) => item.value == period)) {
      if (period.startsWith('SEM_')) {
        final s = AcademicSemesterInfo.getActive(period, now);
        periodOptions.add(
          SilmDropdownOption<String>(
            value: period,
            label: s.term,
            subtitle: '${s.shortTerm} · ${s.year}',
            icon: Icons.calendar_today_outlined,
          ),
        );
      } else {
        period = 'ACTUAL';
      }
    }

    return Scaffold(
      appBar: darkAppBar(
        'EXPORTAR DATOS',
        widget.onToggleMenu ?? () => goBack(context),
        subtitle:
            'Centro de reportes · ${tab == 0 ? 'Impresiones' : 'Inventario'} · ${_getPeriodLabel()}',
        leadingWidget:
            widget.onToggleMenu != null ? const SidebarToggleIcon() : null,
        leadingIcon: Icons.arrow_back,
        onHoverEnter: widget.onHoverMenu,
        hideLeading: widget.isPinned,
      ),
      backgroundColor: AnalyticsPalette.background,
      body: LayoutBuilder(
        builder: (context, outerConstraints) {
          final isDesktop = outerConstraints.maxWidth >= 920;

          final periodDropdown = Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AnalyticsPalette.cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AnalyticsPalette.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.calendar_today_outlined,
                    size: 14, color: AnalyticsPalette.textSecondary),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: period,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  icon: Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: AnalyticsPalette.textSecondary),
                  style: TextStyle(
                    color: AnalyticsPalette.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Inter',
                  ),
                  dropdownColor: AnalyticsPalette.cardBg,
                  items: periodOptions
                      .map(
                        (option) => DropdownMenuItem<String>(
                          value: option.value,
                          child: Text(option.label),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      period = v;
                      selectedPrint.clear();
                      selectedPrint.addAll(_filteredPrints.map((r) => r.id));
                      selectedInventory.clear();
                      selectedInventory
                          .addAll(_filteredInventory.map((i) => i.id));
                    });
                  },
                ),
              ],
            ),
          );

          final workspaceCard = _buildExportWorkspace(
            context: context,
            prints: prints,
            inventoryList: inventoryList,
            visibleCount: visibleCount,
            periodDropdown: periodDropdown,
          );

          if (isDesktop) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 288,
                    child: SingleChildScrollView(
                      child: _buildExportSidebar(
                        context: context,
                        selectedCount: selectedCount,
                        visibleCount: visibleCount,
                        totalPieces: totalPieces,
                        totalGrams: totalGrams,
                        totalStock: totalStock,
                        visiblePrintsCount: prints.length,
                        visibleInventoryCount: inventoryList.length,
                      ),
                    ),
                  ),
                  const SizedBox(width: 22),
                  Expanded(child: workspaceCard),
                ],
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCompactExportHeader(
                  context: context,
                  selectedCount: selectedCount,
                  visibleCount: visibleCount,
                  totalPieces: totalPieces,
                  totalGrams: totalGrams,
                  totalStock: totalStock,
                ),
                const SizedBox(height: 14),
                Expanded(child: workspaceCard),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildExportSidebar({
    required BuildContext context,
    required int selectedCount,
    required int visibleCount,
    required int totalPieces,
    required double totalGrams,
    required double totalStock,
    required int visiblePrintsCount,
    required int visibleInventoryCount,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AnalyticsPalette.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AnalyticsPalette.border),
        boxShadow: AnalyticsPalette.cardShadow,
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
            child: Text(
              'TIPO DE REPORTE',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AnalyticsPalette.textSecondary,
                fontFamily: 'Inter',
              ),
            ),
          ),
          _tabButton(
            'IMPRESIONES (${widget.vm.allRecords.length})',
            0,
            Icons.layers_outlined,
            subtitle: '$visiblePrintsCount en filtro',
          ),
          const SizedBox(height: 4),
          _tabButton(
            'INVENTARIO (${inventory.inventoryItems.length})',
            1,
            Icons.inventory_2_outlined,
            subtitle: '$visibleInventoryCount en filtro',
          ),
          const SizedBox(height: 14),
          Divider(height: 1, thickness: 1, color: AnalyticsPalette.border),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RESUMEN DE EXPORTACIÓN',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AnalyticsPalette.textSecondary,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$selectedCount',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w600,
                        color: AnalyticsPalette.textPrimary,
                        letterSpacing: -0.8,
                        fontFamily: 'Inter',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'de $visibleCount',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AnalyticsPalette.textSecondary,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  selectedCount == 0
                      ? 'Ningún registro seleccionado'
                      : '$selectedCount listo${selectedCount > 1 ? 's' : ''} para exportar',
                  style: TextStyle(
                    fontSize: 12,
                    color: AnalyticsPalette.textSecondary,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AnalyticsPalette.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AnalyticsPalette.border),
                  ),
                  child: tab == 0
                      ? Row(
                          children: [
                            Expanded(
                              child: _miniStat(
                                'PIEZAS',
                                '$totalPieces',
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: AnalyticsPalette.border,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _miniStat(
                                'CONSUMO',
                                '${totalGrams.toStringAsFixed(1)} g',
                              ),
                            ),
                          ],
                        )
                      : _miniStat(
                          'STOCK SELECCIONADO',
                          '${totalStock.toStringAsFixed(0)} g',
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Divider(height: 1, thickness: 1, color: AnalyticsPalette.border),
          const SizedBox(height: 16),
          SizedBox(
            height: 40,
            child: FilledButton.icon(
              onPressed: () => _export(context, 'Excel'),
              icon: const Icon(Icons.table_chart_outlined, size: 16),
              label: Text(
                'EXPORTAR EXCEL ($selectedCount)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Inter',
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AnalyticsPalette.accent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          if (tab == 1) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 40,
              child: OutlinedButton.icon(
                onPressed: () => _showWordExportDialog(context),
                icon: Icon(Icons.description_outlined,
                    size: 16, color: AnalyticsPalette.accentDark),
                label: Text(
                  'EXPORTAR WORD ($selectedCount)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AnalyticsPalette.accentDark,
                    fontFamily: 'Inter',
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor:
                      AnalyticsPalette.accentLight.withValues(alpha: 0.45),
                  side: BorderSide(color: AnalyticsPalette.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: AnalyticsPalette.textSecondary,
            fontFamily: 'Inter',
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AnalyticsPalette.textPrimary,
            fontFamily: 'Inter',
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactExportHeader({
    required BuildContext context,
    required int selectedCount,
    required int visibleCount,
    required int totalPieces,
    required double totalGrams,
    required double totalStock,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AnalyticsPalette.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AnalyticsPalette.border),
        boxShadow: AnalyticsPalette.cardShadow,
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _tabButton(
                  'IMPRESIONES (${widget.vm.allRecords.length})',
                  0,
                  Icons.layers_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _tabButton(
                  'INVENTARIO (${inventory.inventoryItems.length})',
                  1,
                  Icons.inventory_2_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _kpiChip(
                    Icons.checklist_rounded,
                    '$selectedCount de $visibleCount seleccionados',
                    color: AnalyticsPalette.accent,
                  ),
                  if (tab == 0) ...[
                    _kpiChip(Icons.layers_outlined, '$totalPieces piezas'),
                    _kpiChip(Icons.scale_outlined,
                        '${totalGrams.toStringAsFixed(1)} g'),
                  ] else
                    _kpiChip(Icons.inventory_2_outlined,
                        '${totalStock.toStringAsFixed(0)} g stock'),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    height: 36,
                    child: FilledButton.icon(
                      onPressed: () => _export(context, 'Excel'),
                      icon: const Icon(Icons.table_chart_outlined, size: 15),
                      label: Text(
                        'EXPORTAR EXCEL ($selectedCount)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Inter',
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AnalyticsPalette.accent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  if (tab == 1)
                    SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        onPressed: () => _showWordExportDialog(context),
                        icon: Icon(Icons.description_outlined,
                            size: 15, color: AnalyticsPalette.accentDark),
                        label: Text(
                          'EXPORTAR WORD ($selectedCount)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AnalyticsPalette.accentDark,
                            fontFamily: 'Inter',
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: AnalyticsPalette.accentLight
                              .withValues(alpha: 0.45),
                          side: BorderSide(color: AnalyticsPalette.border),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExportWorkspace({
    required BuildContext context,
    required List<PrintRecord> prints,
    required List<InventoryItem> inventoryList,
    required int visibleCount,
    required Widget periodDropdown,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AnalyticsPalette.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AnalyticsPalette.border),
        boxShadow: AnalyticsPalette.cardShadow,
      ),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Encabezado del panel derecho
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tab == 0
                        ? 'Registros de Impresión'
                        : 'Materiales en Inventario',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AnalyticsPalette.textPrimary,
                      fontFamily: 'Inter',
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_getPeriodLabel()} · Haz clic en una fila para incluir o excluir del archivo',
                    style: TextStyle(
                      fontSize: 12,
                      color: AnalyticsPalette.textSecondary,
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: _toggleSelectAll,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _areAllVisibleSelected
                        ? AnalyticsPalette.accentLight
                        : AnalyticsPalette.cardBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _areAllVisibleSelected
                          ? AnalyticsPalette.accent.withValues(alpha: 0.45)
                          : AnalyticsPalette.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _areAllVisibleSelected
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        size: 16,
                        color: _areAllVisibleSelected
                            ? AnalyticsPalette.accent
                            : AnalyticsPalette.textSecondary,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        _areAllVisibleSelected
                            ? 'Deseleccionar'
                            : 'Todos ($visibleCount)',
                        style: TextStyle(
                          color: _areAllVisibleSelected
                              ? AnalyticsPalette.accentDark
                              : AnalyticsPalette.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Barra de búsqueda y filtros
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 220, maxWidth: 340),
                child: Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: AnalyticsPalette.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AnalyticsPalette.border),
                  ),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => searchQuery = v),
                    style: TextStyle(
                      color: AnalyticsPalette.textPrimary,
                      fontSize: 12.5,
                      fontFamily: 'Inter',
                    ),
                    decoration: InputDecoration(
                      hintText: tab == 0
                          ? 'Buscar pieza, material o categoría...'
                          : 'Buscar material, color o marca...',
                      hintStyle: TextStyle(
                        color: AnalyticsPalette.textSecondary,
                        fontSize: 12,
                        fontFamily: 'Inter',
                      ),
                      prefixIcon: Icon(Icons.search_rounded,
                          size: 16, color: AnalyticsPalette.textSecondary),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.close_rounded,
                                  size: 15,
                                  color: AnalyticsPalette.textSecondary),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => searchQuery = '');
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
              ),
              periodDropdown,
              if (tab == 0) _buildPrinterPopoverButton(context),
              if (tab == 1) ...[
                SilmPopupDropdown<String>(
                  value: _availableMaterials.contains(inventoryMaterialFilter)
                      ? inventoryMaterialFilter
                      : 'TODOS',
                  height: 36,
                  leadingIcon: Icons.layers_outlined,
                  highlightWhenNotDefault: true,
                  defaultValue: 'TODOS',
                  tooltip: 'Filtrar por material',
                  options: _availableMaterials.map((mat) {
                    final isAll = mat == 'TODOS';
                    return SilmDropdownOption<String>(
                      value: mat,
                      label: isAll ? 'Todos los materiales' : mat,
                      icon: isAll ? Icons.category_outlined : Icons.layers,
                    );
                  }).toList(),
                  onSelected: (v) {
                    setState(() {
                      inventoryMaterialFilter = v;
                      selectedInventory.clear();
                      selectedInventory
                          .addAll(_filteredInventory.map((i) => i.id));
                    });
                  },
                ),
                SilmPopupDropdown<String>(
                  value: inventoryStockFilter,
                  height: 36,
                  leadingIcon: inventoryStockFilter == 'BAJO'
                      ? Icons.warning_amber_rounded
                      : (inventoryStockFilter == 'AGOTADO'
                          ? Icons.remove_circle_outline
                          : (inventoryStockFilter == 'OPTIMO'
                              ? Icons.check_circle_outline
                              : Icons.inventory_2_outlined)),
                  highlightWhenNotDefault: true,
                  defaultValue: 'TODOS',
                  activeColor: inventoryStockFilter == 'BAJO'
                      ? AnalyticsPalette.amberText
                      : (inventoryStockFilter == 'AGOTADO'
                          ? AnalyticsPalette.redText
                          : (inventoryStockFilter == 'OPTIMO'
                              ? AnalyticsPalette.greenText
                              : AnalyticsPalette.accent)),
                  tooltip: 'Filtrar por nivel de stock',
                  options: const [
                    SilmDropdownOption<String>(
                      value: 'TODOS',
                      label: 'Todo el stock',
                      icon: Icons.inventory_2_outlined,
                    ),
                    SilmDropdownOption<String>(
                      value: 'BAJO',
                      label: 'Bajo stock (≤ 20%)',
                      icon: Icons.warning_amber_rounded,
                      dividerBefore: true,
                    ),
                    SilmDropdownOption<String>(
                      value: 'AGOTADO',
                      label: 'Agotados (0 g)',
                      icon: Icons.remove_circle_outline,
                    ),
                    SilmDropdownOption<String>(
                      value: 'OPTIMO',
                      label: 'Stock óptimo (> 20%)',
                      icon: Icons.check_circle_outline,
                    ),
                  ],
                  onSelected: (v) {
                    setState(() {
                      inventoryStockFilter = v;
                      selectedInventory.clear();
                      selectedInventory
                          .addAll(_filteredInventory.map((i) => i.id));
                    });
                  },
                ),
              ],
            ],
          ),

          const SizedBox(height: 16),
          Divider(height: 1, thickness: 1, color: AnalyticsPalette.border),

          // Lista / Tabla limpia
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 680;
                if (tab == 0) {
                  if (prints.isEmpty) {
                    return _emptyState(
                        'No hay impresiones en este periodo o filtro');
                  }
                  return Column(
                    children: [
                      if (isWide) _printsTableHeader(),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.only(top: 4),
                          itemCount: prints.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 1,
                            color:
                                AnalyticsPalette.border.withValues(alpha: 0.7),
                          ),
                          itemBuilder: (_, index) {
                            final r = prints[index];
                            final checked = selectedPrint.contains(r.id);
                            return _printTableRow(r, checked, isWide);
                          },
                        ),
                      ),
                    ],
                  );
                } else {
                  if (inventoryList.isEmpty) {
                    return _emptyState('No hay materiales en este filtro');
                  }
                  return Column(
                    children: [
                      if (isWide) _inventoryTableHeader(),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.only(top: 4),
                          itemCount: inventoryList.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 1,
                            color:
                                AnalyticsPalette.border.withValues(alpha: 0.7),
                          ),
                          itemBuilder: (_, index) {
                            final item = inventoryList[index];
                            final checked = selectedInventory.contains(item.id);
                            return _inventoryTableRow(item, checked, isWide);
                          },
                        ),
                      ),
                    ],
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _exportCheckbox(bool checked) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: checked ? AnalyticsPalette.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: checked
              ? AnalyticsPalette.accent
              : AnalyticsPalette.textSecondary.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: checked
          ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
          : null,
    );
  }

  Widget _kpiChip(IconData icon, String text, {Color? color}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color ?? AnalyticsPalette.textSecondary),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(
            color: color ?? AnalyticsPalette.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }

  Widget _emptyState(String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AnalyticsPalette.accentLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.inbox_outlined,
                size: 22, color: AnalyticsPalette.accent),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: TextStyle(
              color: AnalyticsPalette.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              fontFamily: 'Inter',
            ),
          ),
        ],
      ),
    );
  }

  String _shortPrinterChipLabel(String fullPrinter) {
    final m = RegExp(r'^(.+?) \(Impresora #(\d+)\)$').firstMatch(fullPrinter);
    if (m == null) return fullPrinter;
    final model = m.group(1)!;
    final num = m.group(2)!;
    if (model.toLowerCase().contains('a1 mini')) return 'A1 Mini #$num';
    if (model.toLowerCase().contains('h2c')) return 'H2C #$num';
    return '$model #$num';
  }

  final GlobalKey _printerButtonKey = GlobalKey();

  String _printerButtonLabel() {
    if (selectedPrinters.isEmpty) return 'Impresoras: Todas';
    if (selectedPrinters.length == 1) {
      return _shortPrinterChipLabel(selectedPrinters.first);
    }
    return 'Impresoras (${selectedPrinters.length})';
  }

  Widget _buildPrinterPopoverButton(BuildContext context) {
    final hasFilter = selectedPrinters.isNotEmpty;
    return InkWell(
      key: const ValueKey('export_printer_filter_button'),
      onTap: () => _openPrinterSelectorPopover(context),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        key: _printerButtonKey,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: hasFilter
              ? AnalyticsPalette.accentLight
              : AnalyticsPalette.cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: hasFilter
                ? AnalyticsPalette.accent.withValues(alpha: 0.45)
                : AnalyticsPalette.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.print_outlined,
              size: 14.5,
              color: hasFilter
                  ? AnalyticsPalette.accent
                  : AnalyticsPalette.textSecondary,
            ),
            const SizedBox(width: 7),
            Text(
              _printerButtonLabel(),
              style: TextStyle(
                color: hasFilter
                    ? AnalyticsPalette.accentDark
                    : AnalyticsPalette.textPrimary,
                fontSize: 12,
                fontWeight: hasFilter ? FontWeight.w600 : FontWeight.w500,
                fontFamily: 'Inter',
              ),
            ),
            if (hasFilter) ...[
              const SizedBox(width: 6),
              InkWell(
                key: const ValueKey('export_printer_clear_btn'),
                onTap: () => _togglePrinterFilter(null),
                borderRadius: BorderRadius.circular(999),
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: AnalyticsPalette.accentDark,
                ),
              ),
            ] else ...[
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 17,
                color: AnalyticsPalette.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openPrinterSelectorPopover(BuildContext context) async {
    final counts = _printerCountsInScope;
    final box =
        _printerButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final screenSize = MediaQuery.sizeOf(context);
    final position = box != null
        ? box.localToGlobal(Offset(0, box.size.height + 6))
        : const Offset(420, 180);

    final double left = position.dx.clamp(12.0, (screenSize.width - 332).clamp(12.0, screenSize.width));
    final double top = position.dy.clamp(12.0, (screenSize.height - 420).clamp(12.0, screenSize.height));

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar filtro de impresoras',
      barrierColor: Colors.black.withValues(alpha: 0.12),
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (dlgContext, _, __) {
        return StatefulBuilder(
          builder: (ctx, setPopoverState) {
            void toggleUnit(String unit) {
              _togglePrinterFilter(unit);
              setPopoverState(() {});
            }

            void toggleAll() {
              _togglePrinterFilter(null);
              setPopoverState(() {});
            }

            void toggleGroup(PredefinedPrinter model) {
              _togglePrinterModelGroup(model);
              setPopoverState(() {});
            }

            Widget printerRow(String fullPrinter, {String? display}) {
              final checked = selectedPrinters.contains(fullPrinter);
              final count = counts[fullPrinter] ?? 0;
              return InkWell(
                key: ValueKey('export_printer_chip_$fullPrinter'),
                onTap: () => toggleUnit(fullPrinter),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    children: [
                      _exportCheckbox(checked),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          display ?? fullPrinter,
                          style: TextStyle(
                            color: AnalyticsPalette.textPrimary,
                            fontSize: 12.5,
                            fontWeight:
                                checked ? FontWeight.w600 : FontWeight.w500,
                            fontFamily: 'Inter',
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: AnalyticsPalette.track,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$count',
                          style: TextStyle(
                            color: AnalyticsPalette.textSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return Stack(
              children: [
                Positioned(
                  left: left,
                  top: top,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      key: const ValueKey('export_printer_popover'),
                      width: 344,
                      constraints: BoxConstraints(
                        maxHeight: (screenSize.height - top - 16).clamp(260.0, 480.0),
                      ),
                      decoration: BoxDecoration(
                        color: AnalyticsPalette.cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AnalyticsPalette.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 11, 10, 8),
                            child: Row(
                              children: [
                                Icon(Icons.print_outlined,
                                    size: 15,
                                    color: AnalyticsPalette.textSecondary),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    'Filtrar por impresora',
                                    style: TextStyle(
                                      color: AnalyticsPalette.textPrimary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                                InkWell(
                                  key: const ValueKey('export_printer_chip_all'),
                                  onTap: toggleAll,
                                  borderRadius: BorderRadius.circular(6),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    child: Text(
                                      'Todas',
                                      style: TextStyle(
                                        color: AnalyticsPalette.accent,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        fontFamily: 'Inter',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(
                              height: 1,
                              thickness: 1,
                              color: AnalyticsPalette.border),
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final model in predefinedPrinters)
                                    if (model.isUnique)
                                      printerRow(model.printerName)
                                    else ...[
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            8, 8, 6, 2),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                model.printerName.toUpperCase(),
                                                style: TextStyle(
                                                  color: AnalyticsPalette
                                                      .textSecondary,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  letterSpacing: 0.6,
                                                  fontFamily: 'Inter',
                                                ),
                                              ),
                                            ),
                                            InkWell(
                                              onTap: () => toggleGroup(model),
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 5,
                                                        vertical: 2),
                                                child: Text(
                                                  'Todas (${model.maxCount})',
                                                  style: TextStyle(
                                                    color:
                                                        AnalyticsPalette.accent,
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    fontFamily: 'Inter',
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      for (var u = 1;
                                          u <= model.maxCount;
                                          u += 2)
                                        Row(
                                          children: [
                                            Expanded(
                                              child: printerRow(
                                                '${model.printerName} (Impresora #$u)',
                                                display: 'Impresora #$u',
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: u + 1 <= model.maxCount
                                                  ? printerRow(
                                                      '${model.printerName} (Impresora #${u + 1})',
                                                      display:
                                                          'Impresora #${u + 1}',
                                                    )
                                                  : const SizedBox.shrink(),
                                            ),
                                          ],
                                        ),
                                    ],
                                ],
                              ),
                            ),
                          ),
                          Divider(
                              height: 1,
                              thickness: 1,
                              color: AnalyticsPalette.border),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  selectedPrinters.isEmpty
                                      ? 'Mostrando todas'
                                      : '${selectedPrinters.length} seleccionada${selectedPrinters.length == 1 ? '' : 's'}',
                                  style: TextStyle(
                                    color: AnalyticsPalette.textSecondary,
                                    fontSize: 11,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.of(dlgContext).pop(),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AnalyticsPalette.accent,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 6),
                                    minimumSize: const Size(0, 30),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text(
                                    'Listo',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _printsTableHeader() {
    final headerStyle = TextStyle(
      color: AnalyticsPalette.textSecondary,
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.7,
      fontFamily: 'Inter',
    );
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AnalyticsPalette.border)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 30),
          SizedBox(width: 82, child: Text('FECHA', style: headerStyle)),
          Expanded(
              flex: 3, child: Text('PIEZA / PROYECTO', style: headerStyle)),
          SizedBox(width: 112, child: Text('CATEGORÍA', style: headerStyle)),
          Expanded(
              flex: 3, child: Text('MATERIAL Y COLOR', style: headerStyle)),
          SizedBox(
            width: 52,
            child: Text('CANT.', textAlign: TextAlign.center, style: headerStyle),
          ),
          SizedBox(
            width: 88,
            child: Text('TOTAL (g)', textAlign: TextAlign.right, style: headerStyle),
          ),
        ],
      ),
    );
  }

  Widget _printTableRow(PrintRecord r, bool checked, bool isWide) {
    final title =
        (r.projectName ?? '').trim().isNotEmpty ? r.projectName! : r.pieceType;

    return InkWell(
      onTap: () => setState(() {
        if (checked) {
          selectedPrint.remove(r.id);
        } else {
          selectedPrint.add(r.id);
        }
      }),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: checked
              ? AnalyticsPalette.accentLight.withValues(alpha: 0.45)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: isWide
            ? Row(
                children: [
                  _exportCheckbox(checked),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 82,
                    child: Text(
                      dateText(r.date, short: true),
                      style: TextStyle(
                        color: AnalyticsPalette.textSecondary,
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: AnalyticsPalette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Inter',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.print_outlined,
                              size: 11.5,
                              color: AnalyticsPalette.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _printerLabelOf(r),
                                style: TextStyle(
                                  color: AnalyticsPalette.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  fontFamily: 'Inter',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 112,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: AnalyticsPalette.track,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          r.figureCategory.toUpperCase(),
                          style: TextStyle(
                            color: AnalyticsPalette.textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Inter',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      children: r.materials.map((m) {
                        final colorObj = findVoxelColor(value: m.color);
                        final colName = (m.colorName != null &&
                                m.colorName!.trim().isNotEmpty)
                            ? m.colorName!
                            : colorObj.name;
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            colorSwatchCircle(colorObj.color,
                                size: 9, isTransparent: colorObj.isTransparent),
                            const SizedBox(width: 5),
                            Text(
                              '${m.type} $colName',
                              style: TextStyle(
                                color: AnalyticsPalette.textSecondary,
                                fontSize: 12,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                  SizedBox(
                    width: 52,
                    child: Text(
                      '×${r.cantidad}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: r.cantidad > 1
                            ? AnalyticsPalette.accentDark
                            : AnalyticsPalette.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Inter',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 88,
                    child: Text(
                      '${r.totalGrams.toStringAsFixed(1)} g',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: AnalyticsPalette.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Inter',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  _exportCheckbox(checked),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: AnalyticsPalette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Inter',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${dateText(r.date, short: true)} · ${r.materials.map((m) => m.type).join(', ')}',
                          style: TextStyle(
                            color: AnalyticsPalette.textSecondary,
                            fontSize: 11.5,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '×${r.cantidad} · ${r.totalGrams.toStringAsFixed(1)} g',
                    style: TextStyle(
                      color: AnalyticsPalette.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Inter',
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _inventoryTableHeader() {
    final headerStyle = TextStyle(
      color: AnalyticsPalette.textSecondary,
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.7,
      fontFamily: 'Inter',
    );
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AnalyticsPalette.border)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 30),
          Expanded(
              flex: 3, child: Text('MATERIAL Y COLOR', style: headerStyle)),
          Expanded(flex: 2, child: Text('MARCA / TIPO', style: headerStyle)),
          SizedBox(
              width: 150, child: Text('STOCK ACTUAL', style: headerStyle)),
          SizedBox(
            width: 86,
            child: Text('INICIAL', textAlign: TextAlign.right, style: headerStyle),
          ),
          SizedBox(
            width: 84,
            child: Text('ESTADO', textAlign: TextAlign.right, style: headerStyle),
          ),
        ],
      ),
    );
  }

  Widget _inventoryTableRow(InventoryItem item, bool checked, bool isWide) {
    final ratio = item.stockInicial > 0
        ? (item.stockActual / item.stockInicial).clamp(0.0, 1.0)
        : 0.0;
    final isLow = item.stockInicial <= 0 || ratio <= 0.2;

    return InkWell(
      onTap: () => setState(() {
        if (checked) {
          selectedInventory.remove(item.id);
        } else {
          selectedInventory.add(item.id);
        }
      }),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: checked
              ? AnalyticsPalette.accentLight.withValues(alpha: 0.45)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: isWide
            ? Row(
                children: [
                  _exportCheckbox(checked),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        colorSwatchCircle(parseHex(item.colorHex), size: 10),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${item.material} - ${item.color}',
                            style: TextStyle(
                              color: AnalyticsPalette.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Inter',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      item.brand.isNotEmpty ? item.brand : 'Genérica',
                      style: TextStyle(
                        color: AnalyticsPalette.textSecondary,
                        fontSize: 12,
                        fontFamily: 'Inter',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  SizedBox(
                    width: 150,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${item.stockActual.toInt()} ${item.stockUnit}',
                              style: TextStyle(
                                color: isLow
                                    ? AnalyticsPalette.redText
                                    : AnalyticsPalette.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Inter',
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                            Text(
                              '${(ratio * 100).toInt()}%',
                              style: TextStyle(
                                color: AnalyticsPalette.textSecondary,
                                fontSize: 11,
                                fontFamily: 'Inter',
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: item.isConsumable
                              ? LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 4,
                                  backgroundColor: AnalyticsPalette.track,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    isLow
                                        ? AnalyticsPalette.redText
                                        : AnalyticsPalette.accent,
                                  ),
                                )
                              : _InventoryFilamentProgressBar(
                                  ratio: ratio,
                                  fillColor: parseHex(item.colorHex),
                                  backgroundColor: AnalyticsPalette.track,
                                  height: 4,
                                  itemId: item.id,
                                ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 86,
                    child: Text(
                      '${item.stockInicial.toInt()} ${item.stockUnit}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: AnalyticsPalette.textSecondary,
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 84,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isLow
                              ? AnalyticsPalette.redBg
                              : AnalyticsPalette.greenBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isLow ? 'BAJO' : 'OK',
                          style: TextStyle(
                            color: isLow
                                ? AnalyticsPalette.redText
                                : AnalyticsPalette.greenText,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  _exportCheckbox(checked),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            colorSwatchCircle(parseHex(item.colorHex), size: 9),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${item.material} - ${item.color}',
                                style: TextStyle(
                                  color: AnalyticsPalette.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Inter',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.brand} · ${item.stockActual.toInt()} ${item.stockUnit} de ${item.stockInicial.toInt()} ${item.stockUnit}',
                          style: TextStyle(
                            color: AnalyticsPalette.textSecondary,
                            fontSize: 11.5,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _tabButton(String title, int targetTab, IconData icon,
      {String? subtitle}) {
    final active = tab == targetTab;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() {
          tab = targetTab;
          searchQuery = '';
          _searchCtrl.clear();
        }),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color:
                active ? AnalyticsPalette.accentLight : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color:
                      active ? AnalyticsPalette.accent : AnalyticsPalette.track,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: active ? Colors.white : AnalyticsPalette.textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AnalyticsPalette.textPrimary,
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        fontFamily: 'Inter',
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: active
                              ? AnalyticsPalette.accentDark
                              : AnalyticsPalette.textSecondary,
                          fontSize: 11,
                          fontFamily: 'Inter',
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: active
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

// ==========================================
// 7. INVENTARIO DE CARRETES (ESTÉTICA MACOS)
// ==========================================

Widget _buildInventoryStatusPill({
  required bool isEnUso,
  required bool isSellado,
  required bool isLow,
  required bool isDepleted,
  required bool isDarkMode,
}) {
  Color bg;
  Color border;
  Color text;
  String label;

  if (isDepleted) {
    label = 'Agotado';
    bg = isDarkMode
        ? const Color(0xFFEF4444).withValues(alpha: 0.16)
        : const Color(0xFFFEE2E2);
    border = isDarkMode
        ? const Color(0xFFEF4444).withValues(alpha: 0.32)
        : const Color(0xFFFECACA);
    text = isDarkMode ? const Color(0xFFF87171) : const Color(0xFFDC2626);
  } else if (isLow) {
    label = 'Bajo stock';
    bg = isDarkMode
        ? const Color(0xFFF97316).withValues(alpha: 0.16)
        : const Color(0xFFFFEDD5);
    border = isDarkMode
        ? const Color(0xFFF97316).withValues(alpha: 0.32)
        : const Color(0xFFFED7AA);
    text = isDarkMode ? const Color(0xFFFB923C) : const Color(0xFFEA580C);
  } else if (isEnUso) {
    label = 'En uso';
    bg = isDarkMode
        ? const Color(0xFFF59E0B).withValues(alpha: 0.16)
        : const Color(0xFFFEF3C7);
    border = isDarkMode
        ? const Color(0xFFF59E0B).withValues(alpha: 0.32)
        : const Color(0xFFFDE68A);
    text = isDarkMode ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
  } else {
    label = 'Sellado';
    bg = isDarkMode
        ? const Color(0xFF10B981).withValues(alpha: 0.16)
        : const Color(0xFFD1FAE5);
    border = isDarkMode
        ? const Color(0xFF10B981).withValues(alpha: 0.32)
        : const Color(0xFFA7F3D0);
    text = isDarkMode ? const Color(0xFF34D399) : const Color(0xFF059669);
  }

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(100),
      border: Border.all(color: border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5.5,
          height: 5.5,
          decoration: BoxDecoration(
            color: text,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: text,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            fontFamily: '-apple-system',
          ),
        ),
      ],
    ),
  );
}

class _SpoolVectorIconPainter extends CustomPainter {
  final Color filamentColor;
  final bool isDepleted;
  final bool isDarkMode;

  _SpoolVectorIconPainter({
    required this.filamentColor,
    required this.isDepleted,
    required this.isDarkMode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final effectiveColor = isDepleted ? Colors.grey : filamentColor;
    final isLightFilament = effectiveColor.computeLuminance() > 0.75;
    final needsLightOutline =
        isDarkMode && effectiveColor.computeLuminance() < 0.25;

    // Escala normalizada diseñada en base a 26x26
    final scale = size.width / 26.0;
    canvas.save();
    canvas.scale(scale);

    // 1. Pestaña posterior (Back Flange)
    final backFlangeRect = Rect.fromCenter(
      center: const Offset(17.2, 13.0),
      width: 5.6,
      height: 18.4,
    );
    final backFlangePaint = Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFFCBD5E1)
      ..style = PaintingStyle.fill;
    canvas.drawOval(backFlangeRect, backFlangePaint);

    final backFlangeStroke = Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawOval(backFlangeRect, backFlangeStroke);

    // 2. Bobina cilíndrica de filamento (Filament Core)
    final filamentPath = Path();
    filamentPath.moveTo(8.5, 5.8);
    filamentPath.lineTo(17.2, 5.8);
    filamentPath.arcTo(
      Rect.fromCenter(
          center: const Offset(17.2, 13.0), width: 4.8, height: 14.4),
      -1.5707963, // -pi/2
      3.14159265, // pi
      false,
    );
    filamentPath.lineTo(8.5, 20.2);
    filamentPath.arcTo(
      Rect.fromCenter(
          center: const Offset(8.5, 13.0), width: 4.8, height: 14.4),
      1.5707963, // pi/2
      3.14159265, // pi
      false,
    );
    filamentPath.close();

    final filPaint = Paint()
      ..isAntiAlias = true
      ..color = effectiveColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(filamentPath, filPaint);

    // Contorno fino para filamentos muy claros
    if (isLightFilament || needsLightOutline) {
      final filOutline = Paint()
        ..isAntiAlias = true
        ..color = (isLightFilament ? Colors.black : Colors.white)
            .withValues(alpha: isLightFilament ? 0.15 : 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = needsLightOutline ? 1.0 : 0.8;
      canvas.drawPath(filamentPath, filOutline);
    }

    // Textura sutil de vueltas de filamento
    final coilLinePaint = Paint()
      ..isAntiAlias = true
      ..color = (isLightFilament ? Colors.black : Colors.white)
          .withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawLine(
        const Offset(11.4, 6.2), const Offset(11.4, 19.8), coilLinePaint);
    canvas.drawLine(
        const Offset(14.3, 6.2), const Offset(14.3, 19.8), coilLinePaint);

    // 3. Pestaña frontal (Front Flange)
    final frontFlangeRect = Rect.fromCenter(
      center: const Offset(8.5, 13.0),
      width: 5.6,
      height: 18.4,
    );
    final frontFlangePaint = Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.92)
      ..style = PaintingStyle.fill;
    canvas.drawOval(frontFlangeRect, frontFlangePaint);

    final frontFlangeStroke = Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawOval(frontFlangeRect, frontFlangeStroke);

    // 4. Orificio central para el eje (Spindle Hole)
    final holeRect = Rect.fromCenter(
      center: const Offset(8.5, 13.0),
      width: 2.4,
      height: 7.2,
    );
    final holePaint = Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.fill;
    canvas.drawOval(holeRect, holePaint);

    // 5. Hebra suelta de filamento saliendo hacia arriba
    final strandPath = Path();
    strandPath.moveTo(14.5, 5.8);
    strandPath.quadraticBezierTo(19.0, 2.5, 24.5, 3.8);

    final strandPaint = Paint()
      ..isAntiAlias = true
      ..color = effectiveColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4;
    if (needsLightOutline) {
      final strandOutlinePaint = Paint()
        ..isAntiAlias = true
        ..color = Colors.white.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.8;
      canvas.drawPath(strandPath, strandOutlinePaint);
    }
    canvas.drawPath(strandPath, strandPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SpoolVectorIconPainter oldDelegate) {
    return oldDelegate.filamentColor != filamentColor ||
        oldDelegate.isDepleted != isDepleted ||
        oldDelegate.isDarkMode != isDarkMode;
  }
}

class _SpoolIconWidget extends StatelessWidget {
  final String spoolId;
  final Color spoolColor;
  final bool isDepleted;
  final bool isDarkMode;
  final double size;

  const _SpoolIconWidget({
    required this.spoolId,
    required this.spoolColor,
    required this.isDepleted,
    required this.isDarkMode,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final ringColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.9)
        : Colors.black.withValues(alpha: 0.45);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF18181B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF26262B) : const Color(0xFFE2E8F0),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: isDarkMode ? 0.20 : 0.04,
            ),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            key: ValueKey('inventory_spool_color_ring_$spoolId'),
            width: size * 0.78,
            height: size * 0.78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ringColor, width: 1.5),
            ),
          ),
          CustomPaint(
            size: Size(size * 0.65, size * 0.65),
            painter: _SpoolVectorIconPainter(
              filamentColor: spoolColor,
              isDepleted: isDepleted,
              isDarkMode: isDarkMode,
            ),
          ),
        ],
      ),
    );
  }
}

class _InventoryFilamentProgressBar extends StatelessWidget {
  final double ratio;
  final Color fillColor;
  final Color backgroundColor;
  final double height;
  final String itemId;

  const _InventoryFilamentProgressBar({
    required this.ratio,
    required this.fillColor,
    required this.backgroundColor,
    required this.height,
    required this.itemId,
  });

  @override
  Widget build(BuildContext context) {
    final outlineColor = fillColor.computeLuminance() > 0.55
        ? Colors.black.withValues(alpha: 0.6)
        : Colors.white.withValues(alpha: 0.9);
    final radius = BorderRadius.circular(height / 2);

    return ClipRRect(
      key: ValueKey('inventory_filament_progress_$itemId'),
      borderRadius: radius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(color: backgroundColor),
              ),
            ),
            FractionallySizedBox(
              widthFactor: ratio.clamp(0.0, 1.0),
              child: Container(
                height: height,
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: radius,
                  border: Border.all(color: outlineColor, width: 1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InventoryGridCardWidget extends StatefulWidget {
  final InventoryItem item;
  final VoidCallback onTap;
  final Function(String) onAction;
  final bool isDarkMode;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color surfaceCard;
  final Color surfaceElevated;
  final Color borderSubtle;
  final Color accentPetrol;
  final Color semanticDanger;

  const _InventoryGridCardWidget({
    required this.item,
    required this.onTap,
    required this.onAction,
    required this.isDarkMode,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.surfaceCard,
    required this.surfaceElevated,
    required this.borderSubtle,
    required this.accentPetrol,
    required this.semanticDanger,
  });

  @override
  State<_InventoryGridCardWidget> createState() =>
      _InventoryGridCardWidgetState();
}

class _InventoryGridCardWidgetState extends State<_InventoryGridCardWidget> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final ratio = item.remainingRatio;
    final low = item.isLowStock;
    final depleted = item.isDepleted;
    final spoolColor = parseHex(item.colorHex);
    final hasRealBrand =
        item.brand.trim().isNotEmpty && item.brand.trim() != 'Genérica';

    final List<String> specParts = [];
    if (hasRealBrand) specParts.add(item.brand.trim());
    specParts.add('${item.diameter.toStringAsFixed(2)} mm');
    if (item.tempNozzle != null) specParts.add('${item.tempNozzle}°C');
    final specSubtitle = specParts.join(' · ');

    final borderColor = depleted
        ? widget.borderSubtle
        : (_isHovered
            ? widget.accentPetrol.withValues(alpha: 0.5)
            : (widget.isDarkMode
                ? const Color(0xFF26262B)
                : const Color(0xFFE5E7EB)));

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _isHovered ? -2.0 : 0, 0),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: widget.surfaceCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: _isHovered ? 1.3 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: widget.isDarkMode
                      ? (_isHovered ? 0.38 : 0.16)
                      : (_isHovered ? 0.08 : 0.03),
                ),
                blurRadius: _isHovered ? 14 : 7,
                offset: Offset(0, _isHovered ? 4 : 2),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icono Carrete de Filamento (Left Column)
              item.isConsumable
                  ? _ConsumableIconWidget(
                      itemId: item.id,
                      isDarkMode: widget.isDarkMode,
                      size: 40,
                    )
                  : _SpoolIconWidget(
                      spoolId: item.id,
                      spoolColor: spoolColor,
                      isDepleted: depleted,
                      isDarkMode: widget.isDarkMode,
                      size: 40,
                    ),
              const SizedBox(width: 14),

              // Contenido Bento (Right Column)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Fila 1 & 2: Cabecera con Material · Color y Marca · Spec
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: RichText(
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                text: TextSpan(
                                  children: [
                                    TextSpan(
                                      text: item.material.toUpperCase(),
                                      style: TextStyle(
                                        color: widget.textPrimary,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    TextSpan(
                                      text: ' · ',
                                      style: TextStyle(
                                        color: widget.textMuted,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    TextSpan(
                                      text: item.color,
                                      style: TextStyle(
                                        color: widget.textPrimary,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 32,
                              height: 32,
                              child: Material(
                                color: Colors.transparent,
                                child: PopupMenuButton<String>(
                                  key: ValueKey('inventory_item_menu_${item.id}'),
                                  tooltip: item.isConsumable
                                      ? 'Opciones de consumible'
                                      : 'Opciones de carrete',
                                  icon: Container(
                                    width: 32,
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _isHovered
                                          ? widget.surfaceElevated
                                          : Colors.transparent,
                                    ),
                                    child: Icon(Icons.more_horiz_rounded,
                                        size: 16, color: widget.textSecondary),
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  color: widget.surfaceElevated,
                                onSelected: widget.onAction,
                                itemBuilder: (_) => [
                                  if (!item.isConsumable)
                                    const PopupMenuItem(
                                      value: 'weigh',
                                      child: Row(
                                        children: [
                                          Icon(Icons.scale_outlined, size: 15),
                                          SizedBox(width: 8),
                                          Text('Ajustar peso / Báscula',
                                              style: TextStyle(fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                  PopupMenuItem(
                                    value: 'toggle_en_uso',
                                    child: Row(
                                      children: [
                                        Icon(
                                          item.isEnUso
                                              ? Icons.lock_outline
                                              : Icons.lock_open_outlined,
                                          size: 15,
                                          color: widget.textSecondary,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          item.isEnUso
                                              ? 'Marcar como Sellado'
                                              : 'Marcar como En Uso',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_outlined,
                                            size: 15,
                                            color: widget.textSecondary),
                                        const SizedBox(width: 8),
                                        Text(
                                            item.isConsumable
                                                ? 'Editar consumible'
                                                : 'Editar carrete',
                                            style:
                                                const TextStyle(fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'copy',
                                    child: Row(
                                      children: [
                                        Icon(Icons.copy_outlined,
                                            size: 15,
                                            color: widget.textSecondary),
                                        const SizedBox(width: 8),
                                        Text(
                                            item.isConsumable
                                                ? 'Duplicar consumible'
                                                : 'Duplicar carrete',
                                            style:
                                                const TextStyle(fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                  if (item.isExternal)
                                    const PopupMenuItem(
                                      value: 'retire_external',
                                      child: Row(
                                        children: [
                                          Icon(Icons.outbox_outlined,
                                              size: 15, color: semanticWarning),
                                          SizedBox(width: 8),
                                          Text('Retirar del inventario',
                                              style: TextStyle(fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        const Icon(Icons.delete_outline,
                                            size: 15, color: Colors.redAccent),
                                        const SizedBox(width: 8),
                                        Text(
                                            item.isConsumable
                                                ? 'Eliminar consumible'
                                                : 'Eliminar carrete',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.redAccent)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1.5),
                        Text(
                          specSubtitle,
                          style: TextStyle(
                            color: widget.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),

                    // Fila 3 & 4: Peso y Barra de progreso de precisión
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Text(
                                '${item.stockActual.toInt()} ${item.stockUnit} de ${item.stockInicial.toInt()} ${item.stockUnit}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: low
                                      ? widget.semanticDanger
                                      : widget.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${(ratio * 100).toInt()}%',
                              style: TextStyle(
                                color: low
                                    ? widget.semanticDanger
                                    : (depleted
                                        ? widget.textMuted
                                        : widget.textSecondary),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: item.isConsumable
                              ? Stack(
                                  children: [
                                    Container(
                                      height: 5,
                                      width: double.infinity,
                                      color: widget.isDarkMode
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : Colors.black
                                              .withValues(alpha: 0.06),
                                    ),
                                    FractionallySizedBox(
                                      widthFactor: ratio.clamp(0.0, 1.0),
                                      child: Container(
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: depleted
                                              ? widget.textMuted
                                              : (low
                                                  ? widget.semanticDanger
                                                  : (spoolColor.computeLuminance() >
                                                              0.82 &&
                                                          !widget.isDarkMode
                                                      ? widget.accentPetrol
                                                      : spoolColor)),
                                          borderRadius:
                                              BorderRadius.circular(3),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : _InventoryFilamentProgressBar(
                                  ratio: ratio,
                                  fillColor: spoolColor,
                                  backgroundColor: widget.isDarkMode
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.black.withValues(alpha: 0.06),
                                  height: 5,
                                  itemId: item.id,
                                ),
                        ),
                      ],
                    ),

                    // Fila 5: Badges (Estado Sonoma + Ubicación con Pin)
                    Row(
                      children: [
                        _buildInventoryStatusPill(
                          isEnUso: item.isEnUso,
                          isSellado: item.isSellado,
                          isLow: low,
                          isDepleted: depleted,
                          isDarkMode: widget.isDarkMode,
                        ),
                        if (item.isExternal) ...[
                          const SizedBox(width: 5),
                          Flexible(
                            fit: FlexFit.loose,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: semanticWarning.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(100),
                                border: Border.all(
                                  color: semanticWarning.withValues(alpha: 0.4),
                                ),
                              ),
                              child: const Text(
                                'EXTERNO',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: semanticWarning,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (item.effectiveLocation.trim().isNotEmpty) ...[
                          const SizedBox(width: 5),
                          Flexible(
                            fit: FlexFit.loose,
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: Container(
                                constraints:
                                    const BoxConstraints(maxWidth: 150),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: widget.surfaceElevated,
                                  borderRadius: BorderRadius.circular(100),
                                  border:
                                      Border.all(color: widget.borderSubtle),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.location_on_rounded,
                                      size: 11,
                                      color: Color(0xFFEF4444),
                                    ),
                                    const SizedBox(width: 3),
                                    Flexible(
                                      child: Text(
                                        item.effectiveLocation.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: widget.textSecondary,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ] else if (item.tempNozzle != null) ...[
                          const SizedBox(width: 5),
                          Flexible(
                            fit: FlexFit.loose,
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: widget.surfaceElevated,
                                  borderRadius: BorderRadius.circular(100),
                                  border:
                                      Border.all(color: widget.borderSubtle),
                                ),
                                child: Text(
                                  '♨ ${item.tempNozzle}°C',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: widget.textSecondary,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InventoryTableRowWidget extends StatefulWidget {
  final InventoryItem item;
  final Color spoolColor;
  final double ratio;
  final bool low;
  final bool depleted;
  final bool isDarkMode;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color surfaceElevated;
  final Color accentPetrol;
  final Color semanticDanger;
  final VoidCallback onTap;
  final Function(String) onAction;

  const _InventoryTableRowWidget({
    required this.item,
    required this.spoolColor,
    required this.ratio,
    required this.low,
    required this.depleted,
    required this.isDarkMode,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.surfaceElevated,
    required this.accentPetrol,
    required this.semanticDanger,
    required this.onTap,
    required this.onAction,
  });

  @override
  State<_InventoryTableRowWidget> createState() =>
      _InventoryTableRowWidgetState();
}

class _ConsumableIconWidget extends StatelessWidget {
  final String itemId;
  final bool isDarkMode;
  final double size;

  const _ConsumableIconWidget({
    required this.itemId,
    required this.isDarkMode,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      'assets/consumable_nozzle_logo.png',
      width: size * 0.9,
      height: size * 0.9,
      fit: BoxFit.contain,
    );

    return Container(
      key: ValueKey('inventory_consumable_logo_$itemId'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF18181B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF26262B) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDarkMode ? 0.20 : 0.04),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: Center(
        child: isDarkMode
            ? ColorFiltered(
                colorFilter: const ColorFilter.matrix([
                  -1,
                  0,
                  0,
                  0,
                  255,
                  0,
                  -1,
                  0,
                  0,
                  255,
                  0,
                  0,
                  -1,
                  0,
                  255,
                  0,
                  0,
                  0,
                  1,
                  0,
                ]),
                child: logo,
              )
            : logo,
      ),
    );
  }
}

class _InventoryTableRowWidgetState extends State<_InventoryTableRowWidget> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          color: _isHovered
              ? widget.surfaceElevated.withValues(alpha: 0.6)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(
            children: [
              // 1. CARRETE / MATERIAL (con swatch de filamento glow y cápsula de polímero)
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    item.isConsumable
                        ? _ConsumableIconWidget(
                            itemId: item.id,
                            isDarkMode: widget.isDarkMode,
                            size: 24,
                          )
                        : Container(
                            width: 15,
                            height: 15,
                            decoration: BoxDecoration(
                              color: widget.spoolColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color:
                                    widget.spoolColor.computeLuminance() > 0.8
                                        ? Colors.black26
                                        : Colors.transparent,
                                width: 0.8,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      widget.spoolColor.withValues(alpha: 0.35),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5.5, vertical: 2),
                      decoration: BoxDecoration(
                        color: widget.accentPetrol.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        item.material.toUpperCase(),
                        style: TextStyle(
                          color: widget.accentPetrol,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          fontFamily: '-apple-system',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.color,
                              style: TextStyle(
                                color: widget.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                fontFamily: '-apple-system',
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (item.isExternal) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 2),
                              decoration: BoxDecoration(
                                color:
                                    widget.accentPetrol.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'EXT',
                                style: TextStyle(
                                  color: widget.accentPetrol,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  fontFamily: '-apple-system',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 2. MARCA
              Expanded(
                flex: 2,
                child: Text(
                  item.brand.trim().isNotEmpty &&
                          item.brand.trim() != 'Genérica'
                      ? item.brand
                      : 'Genérica',
                  style: TextStyle(
                    color: item.brand.trim().isNotEmpty &&
                            item.brand.trim() != 'Genérica'
                        ? widget.textPrimary
                        : widget.textMuted,
                    fontSize: 12,
                    fontFamily: '-apple-system',
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              // 3. UBICACIÓN
              Expanded(
                flex: 2,
                child: Text(
                  item.effectiveLocation.trim().isNotEmpty
                      ? item.effectiveLocation.trim()
                      : '—',
                  style: TextStyle(
                    color: widget.textSecondary,
                    fontSize: 12,
                    fontFamily: '-apple-system',
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              // 4. STOCK ACTUAL
              Expanded(
                flex: 2,
                child: Text(
                  '${item.stockActual.toInt()} ${item.stockUnit} / ${item.stockInicial.toInt()} ${item.stockUnit}',
                  style: TextStyle(
                    color:
                        widget.low ? widget.semanticDanger : widget.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: '-apple-system',
                  ),
                ),
              ),

              // 5. NIVEL (barra cápsula + %)
              Expanded(
                flex: 2,
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: item.isConsumable
                            ? LinearProgressIndicator(
                                value: widget.ratio.clamp(0.0, 1.0),
                                minHeight: 5,
                                backgroundColor: widget.surfaceElevated,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  widget.depleted
                                      ? widget.textMuted
                                      : (widget.low
                                          ? widget.semanticDanger
                                          : widget.accentPetrol),
                                ),
                              )
                            : _InventoryFilamentProgressBar(
                                ratio: widget.ratio,
                                fillColor: widget.spoolColor,
                                backgroundColor: widget.surfaceElevated,
                                height: 5,
                                itemId: item.id,
                              ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 36,
                      child: Text(
                        '${(widget.ratio * 100).toInt()}%',
                        style: TextStyle(
                          color: widget.low
                              ? widget.semanticDanger
                              : widget.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFamily: '-apple-system',
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 6. ESTADO (Pill Badge de Apple)
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _buildInventoryStatusPill(
                    isEnUso: item.isEnUso,
                    isSellado: item.isSellado,
                    isLow: widget.low,
                    isDepleted: widget.depleted,
                    isDarkMode: widget.isDarkMode,
                  ),
                ),
              ),

              // 7. ACCIONES
              SizedBox(
                width: 40,
                height: 32,
                child: Material(
                  color: Colors.transparent,
                  child: PopupMenuButton<String>(
                    key: ValueKey('inventory_item_menu_${item.id}'),
                    tooltip: 'Opciones',
                    icon: Icon(Icons.more_horiz_rounded,
                        size: 18, color: widget.textSecondary),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 32,
                    ),
                    color: widget.surfaceElevated,
                  onSelected: widget.onAction,
                  itemBuilder: (_) => [
                    if (!item.isConsumable)
                      const PopupMenuItem(
                        value: 'weigh',
                        child: Row(
                          children: [
                            Icon(Icons.scale_outlined, size: 15),
                            SizedBox(width: 8),
                            Text('Ajustar peso / Báscula',
                                style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'toggle_en_uso',
                      child: Row(
                        children: [
                          Icon(
                            item.isEnUso
                                ? Icons.lock_outline
                                : Icons.lock_open_outlined,
                            size: 15,
                            color: widget.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            item.isEnUso
                                ? 'Marcar como Sellado'
                                : 'Marcar como En Uso',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined,
                              size: 15, color: widget.textSecondary),
                          const SizedBox(width: 8),
                          Text(
                              item.isConsumable
                                  ? 'Editar consumible'
                                  : 'Editar carrete',
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'copy',
                      child: Row(
                        children: [
                          Icon(Icons.copy_outlined,
                              size: 15, color: widget.textSecondary),
                          const SizedBox(width: 8),
                          Text(
                              item.isConsumable
                                  ? 'Duplicar consumible'
                                  : 'Duplicar carrete',
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                    if (item.isExternal)
                      const PopupMenuItem(
                        value: 'retire_external',
                        child: Row(
                          children: [
                            Icon(Icons.outbox_outlined,
                                size: 15, color: semanticWarning),
                            SizedBox(width: 8),
                            Text('Retirar del inventario',
                                style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          const Icon(Icons.delete_outline,
                              size: 15, color: Colors.redAccent),
                          const SizedBox(width: 8),
                          Text(
                              item.isConsumable
                                  ? 'Eliminar consumible'
                                  : 'Eliminar carrete',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.redAccent)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class InventoryScreen extends StatefulWidget {
  final VoidCallback? onToggleMenu;
  final VoidCallback? onHoverMenu;
  final bool isPinned;
  final InventoryViewModel? vm;
  const InventoryScreen({
    super.key,
    this.onToggleMenu,
    this.onHoverMenu,
    this.isPinned = false,
    this.vm,
  });
  @override
  State<InventoryScreen> createState() => _InventoryState();
}

class _InventoryState extends State<InventoryScreen> {
  late final InventoryViewModel vm;
  bool _ownsVm = false;
  String search = '';
  final TextEditingController _searchCtrl = TextEditingController();
  String statusFilter = 'Todos'; // 'Todos', 'Activos', 'Bajo', 'Agotados'
  String materialFilter = 'Todos';
  int inventoryView = 0;

  @override
  void initState() {
    super.initState();
    if (widget.vm != null) {
      vm = widget.vm!;
    } else {
      vm = InventoryViewModel(AppDatabase());
      _ownsVm = true;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_ownsVm) vm.dispose();
    super.dispose();
  }

  Future<void> _showInventoryWordDialog(BuildContext context) async {
    final items = vm.inventoryItems;
    if (items.isEmpty) {
      toast(context, 'No hay carretes en el inventario para generar el reporte',
          isError: true);
      return;
    }

    final year = DateTime.now().year;
    final oficioController =
        TextEditingController(text: 'OFICIO No.: P. XXXX/$year');
    DateTime selectedDate = DateTime.now();

    final result = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (context, setDlgState) {
          final formattedDate =
              '${selectedDate.day}/${WordInventoryExporter.spanishMonths[selectedDate.month - 1]}/${selectedDate.year}';
          return AlertDialog(
            backgroundColor: surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: borderSubtle),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E40AF).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.description_outlined,
                      color: Color(0xFF3B82F6), size: 20),
                ),
                const SizedBox(width: 10),
                Text(
                  'Reporte Word de Inventario',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: surfaceElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderSubtle),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline,
                            size: 16, color: accentPetrol),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Se generará el archivo Word institucional exacto basado en el formato oficial del ITCM / TecNM, estructurado en dos tablas: "Material sellado" y "Material en uso" con sus ubicaciones y firmas.',
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Número de Oficio:',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: oficioController,
                    style: TextStyle(color: textPrimary, fontSize: 13),
                    decoration: fieldDecoration('Número de Oficio',
                        hint: 'Ej: OFICIO No.: P. 0142/$year'),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Fecha del documento:',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setDlgState(() => selectedDate = picked);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today_outlined,
                              size: 16, color: textSecondary),
                          const SizedBox(width: 10),
                          Text(
                            formattedDate,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          const Text(
                            'Cambiar',
                            style: TextStyle(
                              color: accentPetrol,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dlgCtx, false),
                child: Text('Cancelar', style: TextStyle(color: textSecondary)),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(dlgCtx, true),
                icon: const Icon(Icons.download_rounded, size: 16),
                label: const Text('GENERAR WORD (.DOCX)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E40AF),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (result != true) return;

    try {
      await InstitutionalSettings.instance.load();
      final inst = InstitutionalSettings.instance;
      final config = WordInventoryReportConfig(
        date: selectedDate,
        oficioNo: oficioController.text.trim(),
        directorName: inst.directorName,
        directorRole: inst.directorRole,
        encargadoName: inst.encargadoName,
        encargadoRole: inst.encargadoRole,
        remitenteName: inst.remitenteName,
        remitenteRole: inst.remitenteRole,
        department: inst.department,
        lema: inst.lema,
        ccp1: inst.ccp1,
        ccp2: inst.ccp2,
      );
      final bytes = await WordInventoryExporter.generateDocx(
        items: items,
        config: config,
      );
      final fileName =
          'INVENTARIO_LABORATORIO_3D_${selectedDate.day}_${selectedDate.month}_${selectedDate.year}.docx';
      await saveBytesToFile(
        bytes,
        fileName,
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'docx',
      );
      if (!context.mounted) return;
      toast(context,
          'Reporte de inventario en Word (.docx) generado correctamente');
    } catch (e, st) {
      debugPrint('Error exportando Word: $e\n$st');
      if (!context.mounted) return;
      toast(context, 'Error al generar Word: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: vm,
        builder: (_, __) {
          final filamentMaterials = vm.inventoryItems
              .where((x) => !x.isConsumable)
              .map((x) => x.material)
              .toSet()
              .toList();
          final availableMaterials = <String>[
            'Todos',
            'Carretes',
            'Consumibles',
            ...filamentMaterials,
          ];
          final effectiveMaterialFilter =
              availableMaterials.contains(materialFilter)
                  ? materialFilter
                  : 'Todos';
          final isConsumablesView = effectiveMaterialFilter == 'Consumibles';

          final items = vm.inventoryItems.where((i) {
            // Filtro de búsqueda
            if (search.trim().isNotEmpty) {
              final q = search.trim().toLowerCase();
              final match = i.material.toLowerCase().contains(q) ||
                  i.color.toLowerCase().contains(q) ||
                  i.brand.toLowerCase().contains(q) ||
                  i.finish.toLowerCase().contains(q) ||
                  (i.location?.toLowerCase().contains(q) ?? false) ||
                  (i.notes?.toLowerCase().contains(q) ?? false);
              if (!match) return false;
            }

            // Filtro por Estado
            if (statusFilter == 'En uso' && !i.isEnUso) return false;
            if (statusFilter == 'Sellado' && !i.isSellado) return false;
            if (statusFilter == 'Bajo stock' && !i.isLowStock) return false;
            if (statusFilter == 'Agotados' && !i.isDepleted) return false;

            // Filtro por Material (Todos, Carretes, Consumibles o filamento específico)
            if (effectiveMaterialFilter == 'Carretes') {
              if (i.isConsumable) return false;
            } else if (effectiveMaterialFilter == 'Consumibles') {
              if (!i.isConsumable) return false;
            } else if (effectiveMaterialFilter != 'Todos') {
              if (i.isConsumable || i.material != effectiveMaterialFilter) {
                return false;
              }
            }

            return true;
          }).toList();

          return Scaffold(
            appBar: darkAppBar(
              'INVENTARIO DE MATERIALES',
              widget.onToggleMenu ?? () => goBack(context),
              subtitle: 'Control de bobinas, existencias y ubicaciones',
              leadingWidget: widget.onToggleMenu != null
                  ? const SidebarToggleIcon()
                  : null,
              leadingIcon: Icons.arrow_back,
              onHoverEnter: widget.onHoverMenu,
              hideLeading: widget.isPinned,
              actions: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: OutlinedButton.icon(
                    onPressed: () => _showInventoryWordDialog(context),
                    icon: const Icon(Icons.description_outlined,
                        size: 16, color: accentPetrol),
                    label: const Text(
                      'Reporte Word',
                      style: TextStyle(
                        color: accentPetrol,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 0),
                      side: const BorderSide(color: accentPetrol),
                      foregroundColor: accentPetrol,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: PopupMenuButton<String>(
                    key: const ValueKey('new_material_button'),
                    tooltip: 'Agregar nuevo material',
                    color: surfaceCard,
                    elevation: 12,
                    constraints:
                        const BoxConstraints(minWidth: 260, maxWidth: 320),
                    offset: const Offset(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: borderSubtle, width: 0.8),
                    ),
                    onSelected: (choice) {
                      if (choice == 'spool') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AddProductScreen(vm: vm),
                          ),
                        );
                      } else if (choice == 'consumable') {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => ConsumableTemplateScreen(vm: vm),
                          ),
                        );
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem<String>(
                        key: const ValueKey('new_spool_option'),
                        value: 'spool',
                        child: Row(
                          children: [
                            const Icon(Icons.donut_large_rounded,
                                size: 16, color: accentPetrol),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Nuevo Carrete',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Bobina de filamento (PLA, PETG, ABS...)',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(height: 1),
                      PopupMenuItem<String>(
                        key: const ValueKey('new_consumable_option'),
                        value: 'consumable',
                        child: Row(
                          children: [
                            const Icon(Icons.build_circle_outlined,
                                size: 16, color: accentPetrol),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Nuevo Consumible',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Boquillas, adhesivos y refacciones',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: accentPetrol,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_rounded,
                              size: 18, color: Colors.white),
                          SizedBox(width: 6),
                          Text(
                            'Nuevo Material',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.keyboard_arrow_down_rounded,
                              size: 16, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ),
            backgroundColor: bgBase,
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (vm.error != null) ...[
                    _databaseError(vm.error!),
                    const SizedBox(height: 10),
                  ],

                  // Barra de Búsqueda y Filtros Unificada (1 sola fila limpia de 38px)
                  Row(
                    children: [
                      // Buscador estilo macOS (mitad del espacio disponible)
                      Expanded(
                        flex: 1,
                        child: SizedBox(
                          key: const ValueKey('inventory_search_box'),
                          height: 38,
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (x) => setState(() => search = x),
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13,
                              fontFamily: '-apple-system',
                            ),
                            decoration: InputDecoration(
                              hintText: isConsumablesView
                                  ? 'Buscar consumible, marca o ubicación...'
                                  : 'Buscar por material, color, marca o ubicación...',
                              hintStyle: TextStyle(
                                color: textMuted,
                                fontSize: 12.5,
                                fontFamily: '-apple-system',
                              ),
                              prefixIcon: Icon(Icons.search,
                                  color: textSecondary, size: 16),
                              suffixIcon: search.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(Icons.clear,
                                          size: 14, color: textSecondary),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => search = '');
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: surfaceCard,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 0),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: borderSubtle),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: borderSubtle),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                    color: accentPetrol, width: 1.2),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const Spacer(flex: 1),
                      const SizedBox(width: 10),

                      // Filtro Material Dropdown
                      _buildToolbarDropdown(
                        key: const ValueKey('inventory_material_filter'),
                        prefixLabel: 'Material:',
                        value: effectiveMaterialFilter,
                        items: availableMaterials,
                        dividersBefore: {
                          'Carretes',
                          if (filamentMaterials.isNotEmpty)
                            filamentMaterials.first,
                        },
                        onChanged: (val) {
                          if (val != null) setState(() => materialFilter = val);
                        },
                      ),
                      const SizedBox(width: 8),

                      // Filtro de Estados (solo iconos con etiqueta tooltip)
                      Container(
                        key: const ValueKey('inventory_status_filter'),
                        height: 38,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: surfaceElevated,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: borderSubtle),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildViewSegmentButton(
                              key: const ValueKey('inventory_status_todos'),
                              icon: Icons.apps_rounded,
                              tooltip: 'Todos',
                              isSelected: statusFilter == 'Todos',
                              onTap: () =>
                                  setState(() => statusFilter = 'Todos'),
                            ),
                            const SizedBox(width: 2),
                            _buildViewSegmentButton(
                              key: const ValueKey('inventory_status_en_uso'),
                              icon: Icons.play_circle_outline_rounded,
                              tooltip: 'En uso',
                              isSelected: statusFilter == 'En uso',
                              onTap: () =>
                                  setState(() => statusFilter = 'En uso'),
                            ),
                            const SizedBox(width: 2),
                            _buildViewSegmentButton(
                              key: const ValueKey('inventory_status_sellado'),
                              icon: Icons.verified_outlined,
                              tooltip: 'Sellado',
                              isSelected: statusFilter == 'Sellado',
                              activeColor: const Color(0xFF10B981),
                              onTap: () =>
                                  setState(() => statusFilter = 'Sellado'),
                            ),
                            const SizedBox(width: 2),
                            _buildViewSegmentButton(
                              key:
                                  const ValueKey('inventory_status_bajo_stock'),
                              icon: Icons.warning_amber_rounded,
                              tooltip: 'Bajo stock',
                              isSelected: statusFilter == 'Bajo stock',
                              activeColor: const Color(0xFFF59E0B),
                              onTap: () =>
                                  setState(() => statusFilter = 'Bajo stock'),
                            ),
                            const SizedBox(width: 2),
                            _buildViewSegmentButton(
                              key: const ValueKey('inventory_status_agotados'),
                              icon: Icons.block_rounded,
                              tooltip: 'Agotados',
                              isSelected: statusFilter == 'Agotados',
                              activeColor: const Color(0xFFEF4444),
                              onTap: () =>
                                  setState(() => statusFilter = 'Agotados'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Selector de Vista estilo Segmented Control de macOS
                      Container(
                        height: 38,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: surfaceElevated,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: borderSubtle),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildViewSegmentButton(
                              icon: Icons.grid_view_rounded,
                              tooltip: 'Cuadrícula (Estante)',
                              isSelected: inventoryView == 0,
                              onTap: () => setState(() => inventoryView = 0),
                            ),
                            const SizedBox(width: 2),
                            _buildViewSegmentButton(
                              icon: Icons.view_headline_rounded,
                              tooltip: 'Tabla Técnica',
                              isSelected: inventoryView == 1,
                              onTap: () => setState(() => inventoryView = 1),
                            ),
                            const SizedBox(width: 2),
                            _buildViewSegmentButton(
                              icon: Icons.description_outlined,
                              tooltip: 'Formato institucional',
                              isSelected: inventoryView == 2,
                              onTap: () => setState(() => inventoryView = 2),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Catálogo de Carretes (Grid o Tabla)
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 40,
                                  color: textSecondary.withValues(alpha: 0.35),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  search.isNotEmpty ||
                                          statusFilter != 'Todos' ||
                                          effectiveMaterialFilter != 'Todos'
                                      ? isConsumablesView
                                          ? 'No se encontraron consumibles con estos filtros'
                                          : 'No se encontraron carretes con estos filtros'
                                      : isConsumablesView
                                          ? 'No hay consumibles registrados'
                                          : 'No hay carretes registrados',
                                  style: TextStyle(
                                    color: textSecondary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    fontFamily: '-apple-system',
                                  ),
                                ),
                              ],
                            ),
                          )
                        : inventoryView == 0
                            ? GridView.builder(
                                padding: const EdgeInsets.only(bottom: 16),
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 380,
                                  mainAxisExtent: 160,
                                  crossAxisSpacing: 14,
                                  mainAxisSpacing: 14,
                                ),
                                itemCount: items.length,
                                itemBuilder: (_, index) {
                                  final item = items[index];
                                  return _InventoryGridCardWidget(
                                    item: item,
                                    onTap: () => _showWeighAndTareDialog(item),
                                    onAction: (val) =>
                                        _handleInventoryAction(item, val),
                                    isDarkMode: isVoxelDarkMode,
                                    textPrimary: textPrimary,
                                    textSecondary: textSecondary,
                                    textMuted: textMuted,
                                    surfaceCard: surfaceCard,
                                    surfaceElevated: surfaceElevated,
                                    borderSubtle: borderSubtle,
                                    accentPetrol: accentPetrol,
                                    semanticDanger: semanticDanger,
                                  );
                                },
                              )
                            : inventoryView == 1
                                ? _inventoryTable(items)
                                : _institutionalInventoryView(items),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _institutionalInventoryView(List<InventoryItem> items) {
    final activeItemCount =
        items.where((item) => item.stockActual > 0.001).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final previewWidth = math.max(
          1.0,
          math.min(1008.0, constraints.maxWidth - 24),
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: previewWidth,
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFD4D7DC)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x18000000),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const SizedBox(
                    height: 520,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.description_outlined, size: 48),
                          SizedBox(height: 12),
                          Text(
                            'Formato institucional',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          SizedBox(height: 8),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              'La vista previa del documento se genera con los datos actuales al exportar.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Formato de referencia. El boton Reporte Word genera el documento con $activeItemCount materiales actuales y conserva su paginacion.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _databaseError(String message) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: semanticDanger.withValues(alpha: 0.12),
          border: Border.all(color: semanticDanger.withValues(alpha: 0.4)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(message,
            style: const TextStyle(color: semanticDanger, fontSize: 12)),
      );

  Widget _buildToolbarDropdown({
    Key? key,
    required String prefixLabel,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    Set<String>? dividersBefore,
  }) {
    final safeValue = items.contains(value) ? value : items.first;

    IconData iconFor(String opt) {
      if (opt == 'Todos') return Icons.category_outlined;
      if (opt == 'Carretes') return Icons.donut_large_rounded;
      if (opt == 'Consumibles') return Icons.build_circle_outlined;
      return Icons.layers_rounded;
    }

    return SilmPopupDropdown<String>(
      key: key,
      value: safeValue,
      defaultValue: items.first,
      highlightWhenNotDefault: true,
      prefixLabel: prefixLabel,
      height: 38,
      onSelected: (val) => onChanged(val),
      options: items.map((opt) {
        return SilmDropdownOption<String>(
          value: opt,
          label: opt,
          icon: iconFor(opt),
          dividerBefore: dividersBefore != null
              ? dividersBefore.contains(opt)
              : (opt != items.first && items.indexOf(opt) == 1),
        );
      }).toList(),
    );
  }

  Widget _buildViewSegmentButton({
    Key? key,
    required IconData icon,
    required String tooltip,
    required bool isSelected,
    required VoidCallback onTap,
    Color? activeColor,
  }) {
    final effectiveActive = activeColor ?? accentPetrol;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 180),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? surfaceCard : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isVoxelDarkMode ? 0.30 : 0.06,
                        ),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              icon,
              size: 16,
              color: isSelected ? effectiveActive : textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  void _handleInventoryAction(InventoryItem item, String val) async {
    if (val == 'weigh') {
      _showWeighAndTareDialog(item);
    } else if (val == 'toggle_en_uso') {
      await vm.toggleEnUso(item, !item.isEnUso);
      if (!mounted) return;
      toast(
        context,
        !item.isEnUso
            ? 'Carrete marcado como En Uso'
            : 'Carrete marcado como Sellado',
      );
    } else if (val == 'edit') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => item.isConsumable
              ? ConsumableTemplateScreen(vm: vm, itemToEdit: item)
              : AddProductScreen(vm: vm, itemToEdit: item),
        ),
      );
    } else if (val == 'copy') {
      await vm.duplicateItem(item);
      if (!mounted) return;
      toast(context, 'Carrete duplicado con éxito');
    } else if (val == 'delete') {
      _confirmDeleteItem(item);
    } else if (val == 'retire_external') {
      await _confirmRetireExternalItem(item);
    }
  }

  Widget _inventoryTable(List<InventoryItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Header de la tabla técnica
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: surfaceElevated.withValues(alpha: 0.65),
              border: Border(bottom: BorderSide(color: borderSubtle)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'CARRETE / MATERIAL',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'MARCA',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'UBICACIÓN',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'STOCK ACTUAL',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'NIVEL',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'ESTADO',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontFamily: '-apple-system',
                    ),
                  ),
                ),
                const SizedBox(
                  width: 40,
                  child: Center(
                    child: Text(
                      '···',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Filas de la tabla
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: items.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                thickness: 1,
                color: borderSubtle.withValues(alpha: 0.7),
              ),
              itemBuilder: (_, index) {
                final item = items[index];
                return _InventoryTableRowWidget(
                  item: item,
                  spoolColor: parseHex(item.colorHex),
                  ratio: item.remainingRatio,
                  low: item.isLowStock,
                  depleted: item.isDepleted,
                  isDarkMode: isVoxelDarkMode,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  textMuted: textMuted,
                  surfaceElevated: surfaceElevated,
                  accentPetrol: accentPetrol,
                  semanticDanger: semanticDanger,
                  onTap: () => _showWeighAndTareDialog(item),
                  onAction: (val) => _handleInventoryAction(item, val),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showWeighAndTareDialog(InventoryItem item) {
    var mode = 0; // 0 = Directo, 1 = Báscula con Tara
    final directCtrl = TextEditingController(
      text: item.stockActual.toStringAsFixed(item.stockActual % 1 == 0 ? 0 : 1),
    );
    final grossCtrl = TextEditingController();
    final tareCtrl = TextEditingController(
      text: item.tareWeight > 0 ? item.tareWeight.toStringAsFixed(0) : '200',
    );

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          double? calculatedNet;
          final gross = double.tryParse(grossCtrl.text);
          final tare = double.tryParse(tareCtrl.text) ?? 200.0;
          if (gross != null && gross >= tare) {
            calculatedNet = gross - tare;
          }

          return AlertDialog(
            backgroundColor: surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: borderSubtle),
            ),
            title: Row(
              children: [
                colorSwatchCircle(parseHex(item.colorHex), size: 14),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ajustar Stock: [${item.brand}] ${item.material}',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.isConsumable ? 'Consumible' : 'Color: ${item.color}'} · Cantidad inicial: ${item.stockInicial.toInt()} ${item.stockUnit}',
                    style: TextStyle(color: textSecondary, fontSize: 12),
                  ),
                  if (item.notes?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Comentarios: ${item.notes!.trim()}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: textSecondary, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (!item.isConsumable)
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => mode = 0),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                alignment: Alignment.center,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                decoration: BoxDecoration(
                                  color: mode == 0
                                      ? surfaceCard
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                  boxShadow: mode == 0
                                      ? const [
                                          BoxShadow(
                                              color: Color(0x14000000),
                                              blurRadius: 4)
                                        ]
                                      : null,
                                ),
                                child: Text(
                                  'Entrada directa',
                                  style: TextStyle(
                                    color:
                                        mode == 0 ? textPrimary : textSecondary,
                                    fontSize: 12,
                                    fontWeight: mode == 0
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => mode = 1),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                alignment: Alignment.center,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                decoration: BoxDecoration(
                                  color: mode == 1
                                      ? surfaceCard
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                  boxShadow: mode == 1
                                      ? const [
                                          BoxShadow(
                                              color: Color(0x14000000),
                                              blurRadius: 4)
                                        ]
                                      : null,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.scale_outlined,
                                        size: 13,
                                        color: mode == 1
                                            ? accentPetrol
                                            : textSecondary),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Báscula + Tara',
                                      style: TextStyle(
                                        color: mode == 1
                                            ? textPrimary
                                            : textSecondary,
                                        fontSize: 12,
                                        fontWeight: mode == 1
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  if (mode == 0) ...[
                    TextField(
                      controller: directCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      autofocus: true,
                      style: TextStyle(color: textPrimary, fontSize: 14),
                      decoration: fieldDecoration(
                        item.isConsumable
                            ? 'Cantidad disponible'
                            : 'Gramos netos disponibles',
                        hint: item.isConsumable ? 'Ej: 12' : 'Ej: 750.0',
                        suffix: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 12),
                          child: Text(item.stockUnit,
                              style: TextStyle(
                                  color: textSecondary, fontSize: 12)),
                        ),
                      ),
                    ),
                  ] else ...[
                    TextField(
                      controller: grossCtrl,
                      onChanged: (_) => setModalState(() {}),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      autofocus: true,
                      style: TextStyle(color: textPrimary, fontSize: 14),
                      decoration: fieldDecoration(
                        'Peso total en báscula',
                        hint: 'Ej: 950 (rollo con plástico)',
                        suffix: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 12),
                          child: Text('gramos',
                              style: TextStyle(
                                  color: textSecondary, fontSize: 12)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: tareCtrl,
                      onChanged: (_) => setModalState(() {}),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(color: textPrimary, fontSize: 13),
                      decoration: fieldDecoration(
                        'Tara (peso del carrete plástico vacío)',
                        hint: 'Ej: 200',
                        suffix: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 12),
                          child: Text('gramos',
                              style: TextStyle(
                                  color: textSecondary, fontSize: 12)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: accentPetrol.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: accentPetrol.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Filamento neto restante:',
                            style:
                                TextStyle(color: textSecondary, fontSize: 12),
                          ),
                          Text(
                            calculatedNet != null
                                ? '${calculatedNet.toStringAsFixed(1)} g'
                                : '--',
                            style: const TextStyle(
                              color: accentPetrol,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text('Cancelar', style: TextStyle(color: textSecondary)),
              ),
              ElevatedButton(
                onPressed: () {
                  double? finalStock;
                  if (mode == 0) {
                    finalStock = double.tryParse(directCtrl.text);
                  } else {
                    final g = double.tryParse(grossCtrl.text);
                    final t = double.tryParse(tareCtrl.text) ?? 0.0;
                    if (g != null) finalStock = g - t;
                  }

                  if (finalStock == null || finalStock < 0) {
                    toast(context, 'Ingresa una cantidad válida',
                        isError: true);
                    return;
                  }
                  Navigator.pop(dialogCtx);
                  vm.setExactStock(item, finalStock);
                  toast(
                    context,
                    'Stock actualizado a ${finalStock.toStringAsFixed(1)} ${item.stockUnit}',
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentPetrol,
                  foregroundColor: textPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteItem(InventoryItem item) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderSubtle),
        ),
        title: Text(
          'Eliminar Carrete',
          style: TextStyle(
            color: textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          '¿Deseas eliminar el carrete "${item.brand} - ${item.material} (${item.color})" del inventario?',
          style: TextStyle(color: textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text('Cancelar', style: TextStyle(color: textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              vm.deleteItem(item);
              toast(context, 'Carrete eliminado del inventario');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: semanticDanger,
              foregroundColor: textPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRetireExternalItem(InventoryItem item) async {
    final shouldRetire = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: surfaceCard,
        title: Text(
          'Retirar material externo',
          style: TextStyle(color: textPrimary),
        ),
        content: Text(
          'Se ocultará "${item.brand} - ${item.material} (${item.color})" del inventario activo. Sus comentarios e historial se conservarán.',
          style: TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text('Cancelar', style: TextStyle(color: textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: semanticWarning,
              foregroundColor: Colors.white,
            ),
            child: const Text('Retirar'),
          ),
        ],
      ),
    );
    if (shouldRetire != true || !mounted) return;

    try {
      await vm.retireExternalItem(item);
      if (!mounted) return;
      toast(context, 'Material externo retirado; se conservó su registro.');
    } catch (error) {
      if (!mounted) return;
      toast(context, 'No se pudo retirar el material externo: $error',
          isError: true);
    }
  }
}

// ==========================================
// 8. AGREGAR / EDITAR CARRETE O MATERIAL
// ==========================================
class ConsumableTemplateScreen extends StatefulWidget {
  final InventoryViewModel vm;
  final InventoryItem? itemToEdit;

  const ConsumableTemplateScreen({
    super.key,
    required this.vm,
    this.itemToEdit,
  });

  @override
  State<ConsumableTemplateScreen> createState() =>
      _ConsumableTemplateScreenState();
}

class _ConsumableTemplateScreenState extends State<ConsumableTemplateScreen> {
  final _nameController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  String _unit = 'piezas';
  bool _saving = false;

  static const _units = [
    'piezas',
    'unidades',
    'paquetes',
    'frascos',
    'litros',
    'mililitros',
    'metros',
    'rollos',
  ];

  @override
  void initState() {
    super.initState();
    final item = widget.itemToEdit;
    if (item != null) {
      _nameController.text = item.color;
      _quantityController.text = item.stockActual.toStringAsFixed(
        item.stockActual == item.stockActual.roundToDouble() ? 0 : 1,
      );
      _unit = item.stockUnit;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameController.text.trim();
    final quantity = double.tryParse(
      _quantityController.text.trim().replaceAll(',', '.'),
    );
    if (name.isEmpty) {
      toast(context, 'Escribe el nombre del consumible', isError: true);
      return;
    }
    if (quantity == null || quantity <= 0) {
      toast(context, 'Ingresa una cantidad válida mayor a cero', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final itemToEdit = widget.itemToEdit;
      if (itemToEdit == null) {
        await widget.vm.addConsumableToInventory(
          name: name,
          quantity: quantity,
          cost: 0,
          unit: _unit,
        );
      } else {
        await widget.vm.updateItem(
          itemToEdit.copyWith(
            color: name,
            stockActual: quantity,
            stockUnit: _unit,
          ),
        );
      }
      if (!mounted) return;
      toast(
        context,
        itemToEdit == null
            ? 'Consumible agregado al inventario'
            : 'Consumible actualizado',
      );
      Navigator.pop(context);
    } catch (error, stackTrace) {
      debugPrint('Error al registrar un consumible: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      toast(context, 'No se pudo registrar el consumible: $error',
          isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: darkAppBar(
          widget.itemToEdit == null ? 'NUEVO CONSUMIBLE' : 'EDITAR CONSUMIBLE',
          () => goBack(context),
        ),
        backgroundColor: AnalyticsPalette.background,
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: formCard(
                title: widget.itemToEdit == null
                    ? 'Plantilla de consumible'
                    : 'Editar consumible',
                subtitle: widget.itemToEdit == null
                    ? 'Registra existencias y unidad del insumo.'
                    : 'Actualiza el nombre, las existencias y la unidad.',
                icon: Icons.build_circle_outlined,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final nameField = TextField(
                      key: const ValueKey('consumable_template_name'),
                      controller: _nameController,
                      decoration: fieldDecoration(
                        'Nombre del consumible *',
                        hint: 'Ej. Boquilla de acero 0.4 mm',
                      ),
                    );
                    final quantityField = TextField(
                      key: const ValueKey('consumable_template_quantity'),
                      controller: _quantityController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: fieldDecoration(
                        'Cantidad *',
                        hint: 'Ej. 10',
                      ),
                    );
                    final unitField = DropdownButtonFormField<String>(
                      key: const ValueKey('consumable_template_unit'),
                      initialValue: _unit,
                      isExpanded: true,
                      items: [
                        ..._units,
                        if (!_units.contains(_unit)) _unit,
                      ]
                          .map((unit) => DropdownMenuItem(
                                value: unit,
                                child: Text(unit),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _unit = value);
                      },
                      decoration: fieldDecoration('Unidad de inventario *'),
                    );

                    return Column(
                      children: [
                        if (constraints.maxWidth >= 700)
                          Row(
                            children: [
                              Expanded(flex: 5, child: nameField),
                              const SizedBox(width: 16),
                              Expanded(flex: 2, child: quantityField),
                              const SizedBox(width: 16),
                              Expanded(flex: 3, child: unitField),
                            ],
                          )
                        else ...[
                          nameField,
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(child: quantityField),
                              const SizedBox(width: 14),
                              Expanded(child: unitField),
                            ],
                          ),
                        ],
                        const SizedBox(height: 22),
                        Divider(
                            height: 1,
                            thickness: 1,
                            color: AnalyticsPalette.border),
                        const SizedBox(height: 18),
                        Align(
                          alignment: Alignment.centerRight,
                          child: SizedBox(
                            height: 42,
                            child: FilledButton.icon(
                              key: const ValueKey('save_consumable_template'),
                              onPressed: _saving ? null : _save,
                              icon: _saving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined, size: 17),
                              label: Text(
                                _saving
                                    ? 'Guardando...'
                                    : widget.itemToEdit == null
                                        ? 'Guardar consumible'
                                        : 'Guardar cambios',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: AnalyticsPalette.accent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
}

class AddProductScreen extends StatefulWidget {
  final InventoryViewModel vm;
  final InventoryItem? itemToEdit;
  const AddProductScreen({
    super.key,
    required this.vm,
    this.itemToEdit,
  });

  @override
  State<AddProductScreen> createState() => _AddProductState();
}

class _AddProductState extends State<AddProductScreen> {
  // Marca
  String brand = 'Genérica';
  bool customBrand = false;
  final brandText = TextEditingController();

  // Material
  String material = 'PLA';
  bool customMaterial = false;
  final materialText = TextEditingController();

  // Acabado / Variante
  String finish = 'Estándar';

  // Color
  String color = '';
  String colorHex = '#FFFFFF';
  bool customColor = false;
  final colorText = TextEditingController();

  // Peso y Tara
  final initialWeightText = TextEditingController(text: '1000');
  final currentWeightText = TextEditingController(text: '1000');
  final tareText = TextEditingController(text: '200');

  // Costo
  final priceText = TextEditingController(text: '0.00');

  // Parámetros técnicos y ubicación
  double diameter = 1.75;
  final nozzleTempText = TextEditingController();
  final bedTempText = TextEditingController();
  final locationText = TextEditingController(text: 'CMI');
  final notesText = TextEditingController();
  final externalOwnerText = TextEditingController();
  bool enUso = false;
  bool isExternal = false;

  bool _saving = false;

  static const List<Map<String, String>> _recommendedColors = [
    {'name': 'Blanco', 'hex': '#FFFFFF'},
    {'name': 'Negro', 'hex': '#111111'},
    {'name': 'Gris', 'hex': '#808080'},
    {'name': 'Silver', 'hex': '#C0C0C0'},
    {'name': 'Rojo', 'hex': '#E53935'},
    {'name': 'Naranja', 'hex': '#FB8C00'},
    {'name': 'Amarillo', 'hex': '#FDD835'},
    {'name': 'Verde', 'hex': '#43A047'},
    {'name': 'Verde militar', 'hex': '#556B2F'},
    {'name': 'Azul', 'hex': '#1E88E5'},
    {'name': 'Azul marino', 'hex': '#1A237E'},
    {'name': 'Celeste', 'hex': '#4FC3F7'},
    {'name': 'Petrol', 'hex': '#2E8B98'},
    {'name': 'Morado', 'hex': '#8E24AA'},
    {'name': 'Rosa', 'hex': '#EC407A'},
    {'name': 'Café / Cobre', 'hex': '#6D4C41'},
    {'name': 'Oro', 'hex': '#D4AF37'},
    {'name': 'Beige / Piel', 'hex': '#D7C4A3'},
  ];

  @override
  void initState() {
    super.initState();
    final edit = widget.itemToEdit;
    if (edit != null) {
      enUso = edit.isEnUso;
      isExternal = edit.isExternal;
      externalOwnerText.text = edit.externalOwner;
      brand = edit.brand;
      if (!widget.vm.allBrands.contains(brand)) {
        customBrand = true;
        brandText.text = brand;
      }

      material = edit.material;
      if (!widget.vm.materialCatalog.any((m) => m.nombre == material)) {
        customMaterial = true;
        materialText.text = material;
      }

      finish = InventoryViewModel.defaultFinishes.contains(edit.finish)
          ? edit.finish
          : 'Estándar';
      color = edit.color;
      colorHex = edit.colorHex;
      colorText.text = edit.color;

      initialWeightText.text = edit.stockInicial.toInt().toString();
      currentWeightText.text = edit.stockActual % 1 == 0
          ? edit.stockActual.toInt().toString()
          : edit.stockActual.toStringAsFixed(1);
      tareText.text =
          edit.tareWeight > 0 ? edit.tareWeight.toStringAsFixed(0) : '200';

      priceText.text = edit.price > 0 ? edit.price.toStringAsFixed(2) : '0.00';
      diameter = edit.diameter;

      if (edit.tempNozzle != null) {
        nozzleTempText.text = edit.tempNozzle.toString();
      }
      if (edit.tempBed != null) {
        bedTempText.text = edit.tempBed.toString();
      }
      locationText.text = edit.effectiveLocation;
      if (edit.notes != null) {
        notesText.text = edit.notes!;
      }
    } else {
      locationText.text = 'CMI';
      enUso = false;
      if (widget.vm.colorCatalog.isNotEmpty) {
        color = widget.vm.colorCatalog.first.nombre;
        colorHex = widget.vm.colorCatalog.first.hex;
      } else {
        color = 'Negro';
        colorHex = '#111111';
      }
    }
  }

  @override
  void dispose() {
    brandText.dispose();
    materialText.dispose();
    colorText.dispose();
    initialWeightText.dispose();
    currentWeightText.dispose();
    tareText.dispose();
    priceText.dispose();
    nozzleTempText.dispose();
    bedTempText.dispose();
    locationText.dispose();
    notesText.dispose();
    externalOwnerText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.itemToEdit != null;

    return Scaffold(
      appBar: darkAppBar(
        isEditing ? 'EDITAR CARRETE' : 'AGREGAR CARRETE / MATERIAL',
        () => goBack(context),
      ),
      backgroundColor: AnalyticsPalette.background,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 32),
        children: [
          // 1. IDENTIFICACIÓN DEL MATERIAL
                formCard(
                  title: '1. Identificación del Material',
                  subtitle: 'Marca, polímero y acabado del carrete',
                  icon: Icons.label_outlined,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final fieldWidth =
                    (constraints.maxWidth * 0.25).clamp(180.0, 320.0);
                return Wrap(
                  spacing: 16,
                  runSpacing: 14,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  children: [
                    // Selector de Marca (cuarta parte)
                    SizedBox(
                      width: fieldWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: customBrand ? '__custom' : brand,
                            dropdownColor: surfaceElevated,
                            style: TextStyle(color: textPrimary, fontSize: 13),
                            iconEnabledColor: textSecondary,
                            items: [
                              ...widget.vm.allBrands.map((b) =>
                                  DropdownMenuItem(
                                      value: b,
                                      child: Text(b,
                                          overflow: TextOverflow.ellipsis))),
                              const DropdownMenuItem(
                                  value: '__custom',
                                  child: Text('+ Otra marca',
                                      overflow: TextOverflow.ellipsis)),
                            ],
                            onChanged: (val) {
                              setState(() {
                                customBrand = val == '__custom';
                                if (val != '__custom') {
                                  brand = val!;
                                }
                              });
                            },
                            decoration: fieldDecoration('Marca del fabricante',
                                prefix: Icon(Icons.branding_watermark_outlined,
                                    size: 16, color: textSecondary)),
                          ),
                          if (customBrand) ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: brandText,
                              style:
                                  TextStyle(color: textPrimary, fontSize: 13),
                              decoration: fieldDecoration(
                                'Nombre de la marca',
                                hint: 'Ej: Polymaker, eSun...',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Selector de Material / Polímero (cuarta parte)
                    SizedBox(
                      width: fieldWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Builder(
                            builder: (context) {
                              final hasCurrentMaterial = widget
                                  .vm.materialCatalog
                                  .any((item) => item.nombre == material);
                              final materialValue = customMaterial
                                  ? '__custom'
                                  : hasCurrentMaterial
                                      ? material
                                      : null;
                              return DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: materialValue,
                                dropdownColor: surfaceElevated,
                                style:
                                    TextStyle(color: textPrimary, fontSize: 13),
                                iconEnabledColor: textSecondary,
                                items: [
                                  if (!hasCurrentMaterial && !customMaterial)
                                    DropdownMenuItem(
                                      value: material,
                                      child: Text(
                                        material,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ...widget.vm.materialCatalog.map((m) =>
                                      DropdownMenuItem(
                                          value: m.nombre,
                                          child: Text(m.nombre,
                                              overflow:
                                                  TextOverflow.ellipsis))),
                                  const DropdownMenuItem(
                                      value: '__custom',
                                      child: Text('+ Otro polímero',
                                          overflow: TextOverflow.ellipsis)),
                                ],
                                onChanged: (val) {
                                  setState(() {
                                    customMaterial = val == '__custom';
                                    if (val != '__custom') {
                                      material = val!;
                                    }
                                  });
                                },
                                decoration: fieldDecoration('Tipo de polímero',
                                    prefix: Icon(Icons.category_outlined,
                                        size: 16, color: textSecondary)),
                              );
                            },
                          ),
                          if (customMaterial) ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: materialText,
                              style:
                                  TextStyle(color: textPrimary, fontSize: 13),
                              decoration: fieldDecoration(
                                'Nombre del material',
                                hint: 'Ej: PETG-CF, ASA...',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Acabado / Variante (cuarta parte)
                    SizedBox(
                      width: fieldWidth,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: finish,
                        dropdownColor: surfaceElevated,
                        style: TextStyle(color: textPrimary, fontSize: 13),
                        iconEnabledColor: textSecondary,
                        items: InventoryViewModel.defaultFinishes
                            .map((f) => DropdownMenuItem(
                                value: f,
                                child:
                                    Text(f, overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => finish = val);
                        },
                        decoration: fieldDecoration('Acabado o variante visual',
                            prefix: Icon(Icons.auto_awesome_outlined,
                                size: 16, color: textSecondary)),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          // 2. COLOR Y ASPECTO VISUAL
          formCard(
            title: '2. Color del Filamento',
            subtitle: 'Selecciona el tono de la paleta y nombra el color',
            icon: Icons.palette_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Malla de colores rápidos
                Text(
                  'Tono visual del carrete:',
                  style: TextStyle(
                      color: textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _recommendedColors.map((c) {
                    final hex = c['hex']!;
                    final isSelected =
                        colorHex.toUpperCase() == hex.toUpperCase();
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          colorHex = hex;
                          color = c['name']!;
                          colorText.text = c['name']!;
                        });
                      },
                      child: Tooltip(
                        message: c['name']!,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: parseHex(hex),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? accentPetrol : borderStrong,
                              width: isSelected ? 2.5 : 1.0,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color:
                                          accentPetrol.withValues(alpha: 0.4),
                                      blurRadius: 6,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // Nombre del color (reducido a una tercera parte)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final fieldWidth =
                        (constraints.maxWidth * 0.333).clamp(220.0, 420.0);
                    return SizedBox(
                      width: fieldWidth,
                      child: TextField(
                        controller: colorText,
                        onChanged: (x) {
                          final entered = x.trim();
                          final matchingPreset = _recommendedColors.firstWhere(
                            (preset) =>
                                preset['name']!.toLowerCase() ==
                                entered.toLowerCase(),
                            orElse: () => const <String, String>{},
                          );
                          final enteredHex = entered.startsWith('#')
                              ? entered.substring(1)
                              : entered;
                          final isHex = (enteredHex.length == 6 ||
                                  enteredHex.length == 8) &&
                              int.tryParse(enteredHex, radix: 16) != null;
                          setState(() {
                            color = x;
                            if (matchingPreset.isNotEmpty) {
                              colorHex = matchingPreset['hex']!;
                            } else if (isHex) {
                              colorHex = '#${enteredHex.toUpperCase()}';
                            }
                          });
                        },
                        style: TextStyle(color: textPrimary, fontSize: 13),
                        decoration: fieldDecoration(
                          'Nombre comercial del color',
                          hint: 'Ej: Rojo Carmesí, Gris Galáctico...',
                          prefix: Padding(
                            padding: const EdgeInsets.all(10),
                            child: KeyedSubtree(
                              key: const ValueKey('product_color_preview'),
                              child: colorSwatchCircle(
                                parseHex(colorHex),
                                size: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. CAPACIDAD Y PESAJE
          formCard(
            title: '3. Capacidad y Pesaje',
            subtitle: 'Gramos netos del carrete y tara para báscula de taller',
            icon: Icons.scale_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Botones rápidos para peso inicial
                Text(
                  'Capacidad inicial estándar:',
                  style: TextStyle(
                      color: textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: ['250', '500', '750', '1000', '2500'].map((g) {
                    return ActionChip(
                      label: Text('$g g'),
                      labelStyle: TextStyle(
                          color: textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
                      backgroundColor: surfaceElevated,
                      side: BorderSide(color: borderSubtle),
                      onPressed: () {
                        setState(() {
                          initialWeightText.text = g;
                          if (!isEditing) {
                            currentWeightText.text = g;
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // Campos visibles para 5 caracteres
                Wrap(
                  spacing: 24,
                  runSpacing: 14,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Peso inicial (g)',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: 95,
                          child: TextField(
                            controller: initialWeightText,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            onChanged: (_) => setState(() {}),
                            style: TextStyle(
                                color: textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700),
                            decoration: InputDecoration(
                              hintText: '1000',
                              hintStyle:
                                  TextStyle(color: textMuted, fontSize: 13),
                              filled: true,
                              fillColor: surfaceElevated,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: borderSubtle),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: borderSubtle),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Peso actual disponible (g)',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: 95,
                          child: TextField(
                            controller: currentWeightText,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700),
                            decoration: InputDecoration(
                              hintText: '1000',
                              hintStyle:
                                  TextStyle(color: textMuted, fontSize: 13),
                              filled: true,
                              fillColor: surfaceElevated,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: borderSubtle),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: borderSubtle),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tara carrete plástico vacío (g)',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: 95,
                          child: TextField(
                            controller: tareText,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700),
                            decoration: InputDecoration(
                              hintText: '200',
                              hintStyle:
                                  TextStyle(color: textMuted, fontSize: 13),
                              filled: true,
                              fillColor: surfaceElevated,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: borderSubtle),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: borderSubtle),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Ubicación y Estado en Taller
          formCard(
            title: 'Ubicación y Estado en Taller',
            subtitle:
                'Ubicación física en laboratorio y si el carrete está sellado o en uso',
            icon: Icons.place_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Material externo',
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (isExternal) ...[
                            const SizedBox(height: 5),
                            TextField(
                              key: const ValueKey(
                                  'inventory_external_owner_field'),
                              controller: externalOwnerText,
                              textCapitalization: TextCapitalization.words,
                              style:
                                  TextStyle(color: textPrimary, fontSize: 13),
                              decoration: fieldDecoration(
                                'Propietario del filamento',
                                hint: 'Nombre de la persona o equipo',
                                prefix: const Icon(
                                  Icons.person_outline_rounded,
                                  size: 16,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      key: const ValueKey('inventory_external_switch'),
                      value: isExternal,
                      activeTrackColor: accentPetrol,
                      onChanged: (value) => setState(() => isExternal = value),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Estado del carrete:',
                  style: TextStyle(
                    color: textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.inventory_2_outlined,
                              size: 14,
                              color: !enUso ? Colors.white : textSecondary),
                          const SizedBox(width: 6),
                          const Text('Sellado / Nuevo (Cerrado)'),
                        ],
                      ),
                      selected: !enUso,
                      selectedColor: accentPetrol,
                      backgroundColor: surfaceElevated,
                      labelStyle: TextStyle(
                        color: !enUso ? Colors.white : textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => enUso = false);
                      },
                    ),
                    const SizedBox(width: 12),
                    ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.build_circle_outlined,
                              size: 14,
                              color: enUso ? Colors.white : textSecondary),
                          const SizedBox(width: 6),
                          const Text('En uso (Abierto / En máquina)'),
                        ],
                      ),
                      selected: enUso,
                      selectedColor: const Color(0xFFD97706),
                      backgroundColor: surfaceElevated,
                      labelStyle: TextStyle(
                        color: enUso ? Colors.white : textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => enUso = true);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Ubicación física en laboratorio / taller:',
                  style: TextStyle(
                    color: textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    'CMI',
                    'Lab 3D',
                    'Mesa Impresión',
                    'Armario A',
                    'Almacén'
                  ].map((loc) {
                    return ActionChip(
                      label: Text(loc),
                      labelStyle: TextStyle(
                        color: textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                      backgroundColor: surfaceElevated,
                      side: BorderSide(color: borderSubtle),
                      onPressed: () {
                        setState(() => locationText.text = loc);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 320,
                  child: TextField(
                    controller: locationText,
                    style: TextStyle(color: textPrimary, fontSize: 13),
                    decoration: fieldDecoration(
                      'Ubicación (ej: CMI)',
                      hint: 'Ej: CMI, Estante 2...',
                      prefix: Icon(Icons.place_outlined,
                          size: 16, color: textSecondary),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          formCard(
            title: 'Comentarios y observaciones',
            subtitle: 'Notas adicionales sobre la procedencia o condición',
            icon: Icons.notes_rounded,
            child: TextField(
              key: const ValueKey('inventory_comments_field'),
              controller: notesText,
              minLines: 3,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(color: textPrimary, fontSize: 13),
              decoration: fieldDecoration(
                '',
                hint: 'Observaciones sobre proveedor, humedad, estado...',
              ),
            ),
          ),
          const SizedBox(height: 22),

          // Botón de Guardar
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 280,
              child: techButton(
                isEditing
                    ? 'ACTUALIZAR FICHA DE CARRETE'
                    : 'GUARDAR CARRETE EN INVENTARIO',
                _save,
                icon: Icons.save_outlined,
                color: AnalyticsPalette.accent,
                height: 46,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;

    final finalBrand = customBrand ? brandText.text.trim() : brand.trim();
    final finalMaterial =
        customMaterial ? materialText.text.trim() : material.trim();
    final finalColor = customColor || colorText.text.trim().isNotEmpty
        ? colorText.text.trim()
        : color.trim();

    final initialGrams = double.tryParse(initialWeightText.text) ?? 0;
    final currentGrams =
        double.tryParse(currentWeightText.text) ?? initialGrams;
    final tare = double.tryParse(tareText.text) ?? 0;
    final price = double.tryParse(priceText.text) ?? 0;
    final nozzle = int.tryParse(nozzleTempText.text);
    final bed = int.tryParse(bedTempText.text);
    final location =
        locationText.text.trim().isEmpty ? null : locationText.text.trim();
    final notes = notesText.text.trim().isEmpty ? null : notesText.text.trim();
    final externalOwner = isExternal ? externalOwnerText.text.trim() : '';

    if (finalBrand.isEmpty) {
      toast(context, 'La marca es obligatoria', isError: true);
      return;
    }
    if (finalMaterial.isEmpty) {
      toast(context, 'El nombre del material es obligatorio', isError: true);
      return;
    }
    if (finalColor.isEmpty) {
      toast(context, 'El color es obligatorio', isError: true);
      return;
    }
    if (initialGrams <= 0) {
      toast(context, 'Ingresa un peso inicial válido en gramos', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      if (widget.itemToEdit != null) {
        final updated = widget.itemToEdit!.copyWith(
          brand: finalBrand,
          material: finalMaterial,
          finish: finish,
          color: finalColor,
          colorHex: colorHex,
          stockInicial: initialGrams,
          stockActual: currentGrams,
          tareWeight: tare,
          price: price,
          diameter: diameter,
          tempNozzle: nozzle,
          tempBed: bed,
          location: location ?? 'CMI',
          notes: notes,
          externalOwner: externalOwner,
          enUso: enUso,
          isExternal: isExternal,
        );
        await widget.vm.updateItem(updated);
        if (!mounted) return;
        toast(context, 'Ficha de carrete actualizada');
      } else {
        final newItem = InventoryItem(
          brand: finalBrand,
          material: finalMaterial,
          finish: finish,
          color: finalColor,
          colorHex: colorHex,
          stockInicial: initialGrams,
          stockActual: currentGrams,
          tareWeight: tare,
          price: price,
          diameter: diameter,
          tempNozzle: nozzle,
          tempBed: bed,
          location: location ?? 'CMI',
          notes: notes,
          externalOwner: externalOwner,
          enUso: enUso,
          isExternal: isExternal,
        );
        await widget.vm.addItem(newItem);
        if (!mounted) return;
        toast(context, 'Carrete agregado al inventario');
      }
      Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
