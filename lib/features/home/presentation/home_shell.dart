import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/features/fichas/providers/levantamiento_sync.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/debug_origin_banner.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/devices/providers/devices_provider.dart';
import 'package:nereus_app/features/home/presentation/shell_bars.dart';
import 'package:nereus_app/features/feedback/presentation/feedback_center.dart';
import 'package:nereus_app/features/home/presentation/shell_sidebar.dart';

class ShellDest {
  const ShellDest({
    required this.path,
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.section,
    this.leadOnly = false,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final String? section;
  final bool leadOnly;
}

const shellDestinations = [
  ShellDest(
    path: '/home',
    label: 'Inicio',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    section: 'Monitoreo',
  ),
  ShellDest(
    path: '/catalog',
    label: 'Catálogo',
    icon: Icons.inventory_2_outlined,
    selectedIcon: Icons.inventory_2_rounded,
    section: 'Activos',
  ),
  ShellDest(
    path: '/inventory',
    label: 'Inventario',
    icon: Icons.warehouse_outlined,
    selectedIcon: Icons.warehouse_rounded,
    section: 'Activos',
  ),
  ShellDest(
    path: '/kilde/pendientes',
    label: 'Mis pendientes',
    icon: Icons.assignment_late_outlined,
    selectedIcon: Icons.assignment_late,
    section: 'Hoy',
  ),
  ShellDest(
    path: '/prospectos',
    label: 'Prospectos',
    icon: Icons.person_add_alt_1_outlined,
    selectedIcon: Icons.person_add_alt_1,
    section: 'Venta',
  ),
  ShellDest(
    path: '/pipeline',
    label: 'Pipeline',
    icon: Icons.view_kanban_outlined,
    selectedIcon: Icons.view_kanban,
    section: 'Venta',
  ),
  ShellDest(
    path: '/ventas/equipo',
    label: 'Equipo de ventas',
    icon: Icons.groups_2_outlined,
    selectedIcon: Icons.groups_2,
    section: 'Venta',
    leadOnly: true,
  ),
  ShellDest(
    path: '/levantamientos',
    label: 'Levantamientos',
    icon: Icons.fact_check_outlined,
    selectedIcon: Icons.assignment_turned_in,
    section: 'Venta',
  ),
  ShellDest(
    path: '/kilde/cotizaciones',
    label: 'Cotizaciones',
    icon: Icons.request_quote_outlined,
    selectedIcon: Icons.request_quote,
    section: 'Venta',
  ),
  ShellDest(
    path: '/clients',
    label: 'Cliente',
    icon: Icons.apartment_outlined,
    selectedIcon: Icons.apartment_rounded,
    section: 'Postventa',
  ),
  ShellDest(
    path: '/kilde/renovaciones',
    label: 'Renovaciones',
    icon: Icons.event_repeat_outlined,
    selectedIcon: Icons.event_repeat,
    section: 'Postventa',
  ),
  ShellDest(
    path: '/kilde/consultas',
    label: 'Consulta',
    icon: Icons.forum_outlined,
    selectedIcon: Icons.forum,
    section: 'Postventa',
  ),
  ShellDest(
    path: '/kilde/resumen-semanal',
    label: 'Resumen semanal',
    icon: Icons.summarize_outlined,
    selectedIcon: Icons.summarize,
    section: 'Seguimiento',
  ),
  ShellDest(
    path: '/kilde/indicadores',
    label: 'Indicadores',
    icon: Icons.insights_outlined,
    selectedIcon: Icons.insights,
    section: 'Seguimiento',
  ),
  ShellDest(
    path: '/equipo',
    label: 'Equipo',
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups,
    section: 'Configuración',
  ),
  ShellDest(
    path: '/fichas',
    label: 'Fichas',
    icon: Icons.assignment_outlined,
    selectedIcon: Icons.assignment,
    section: 'Configuración',
  ),
  ShellDest(
    path: '/kilde/motivos',
    label: 'Catálogos',
    icon: Icons.playlist_remove_outlined,
    selectedIcon: Icons.playlist_remove,
    section: 'Configuración',
    leadOnly: true,
  ),
  ShellDest(
    path: '/points',
    label: 'Puntos',
    icon: Icons.place_outlined,
    selectedIcon: Icons.place_rounded,
    section: 'Red',
  ),
  ShellDest(
    path: '/equipment',
    label: 'Equipos',
    icon: Icons.precision_manufacturing_outlined,
    selectedIcon: Icons.precision_manufacturing,
    section: 'Activos',
  ),
  ShellDest(
    path: '/devices',
    label: 'Operación',
    icon: Icons.water_drop_outlined,
    selectedIcon: Icons.water_drop,
    section: 'Monitoreo',
  ),
  ShellDest(
    path: '/tickets',
    label: 'Tickets',
    icon: Icons.support_agent_outlined,
    selectedIcon: Icons.support_agent,
    section: 'Monitoreo',
  ),
  ShellDest(
    path: '/strom/dev',
    label: 'Dev',
    icon: Icons.account_tree_outlined,
    selectedIcon: Icons.account_tree,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom',
    label: 'Proyectos',
    icon: Icons.assignment_outlined,
    selectedIcon: Icons.assignment,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/instalaciones',
    label: 'Instalaciones',
    icon: Icons.water_outlined,
    selectedIcon: Icons.water,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/ordenes',
    label: 'Órdenes',
    icon: Icons.engineering_outlined,
    selectedIcon: Icons.engineering,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/visitas',
    label: 'Visitas',
    icon: Icons.event_outlined,
    selectedIcon: Icons.event,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/actividades',
    label: 'Actividades',
    icon: Icons.checklist_outlined,
    selectedIcon: Icons.checklist,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/terreno',
    label: 'Check de terreno',
    icon: Icons.landscape_outlined,
    selectedIcon: Icons.landscape,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/tecnico',
    label: 'Check técnico',
    icon: Icons.fact_check_outlined,
    selectedIcon: Icons.fact_check,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/rts',
    label: 'RTS',
    icon: Icons.inventory_outlined,
    selectedIcon: Icons.inventory,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/informes',
    label: 'Informes',
    icon: Icons.description_outlined,
    selectedIcon: Icons.description,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/aclaraciones',
    label: 'Aclaraciones',
    icon: Icons.forum_outlined,
    selectedIcon: Icons.forum,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/costos',
    label: 'Costos',
    icon: Icons.payments_outlined,
    selectedIcon: Icons.payments,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/auditoria',
    label: 'Auditoría',
    icon: Icons.history_outlined,
    selectedIcon: Icons.history,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/indicadores',
    label: 'Indicadores',
    icon: Icons.insights_outlined,
    selectedIcon: Icons.insights,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/strom/configuracion',
    label: 'Configuración',
    icon: Icons.tune_outlined,
    selectedIcon: Icons.tune,
    section: 'Strøm — Operaciones',
  ),
  ShellDest(
    path: '/profile',
    label: 'Ajustes',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    section: 'Sistema',
  ),
];

int _indexOf(String path) =>
    shellDestinations.indexWhere((d) => d.path == path);

/// Kilde primero en la barra inferior; el resto queda en "Más".
final mobileDestinations = [
  for (final p in const [
    '/kilde/pendientes',
    '/prospectos',
    '/pipeline',
    '/kilde/cotizaciones',
  ])
    _indexOf(p),
];

/// Destinations shown in the tablet rail when it is collapsed.
final railDestinations = [
  for (final p in const [
    '/home',
    '/devices',
    '/prospectos',
    '/clients',
    '/pipeline',
    '/fichas',
    '/tickets',
  ])
    _indexOf(p),
];

/// Índice del destino de una ruta: gana el prefijo más largo.
int destinationIndexFor(String path) {
  if (path.startsWith('/alerts')) return _indexOf('/devices');
  if (path.startsWith('/settings')) return _indexOf('/profile');
  var best = 0;
  var bestLength = 0;
  for (var i = 0; i < shellDestinations.length; i++) {
    final prefix = shellDestinations[i].path;
    if (path.startsWith(prefix) && prefix.length > bestLength) {
      best = i;
      bestLength = prefix.length;
    }
  }
  return best;
}

List<String> breadcrumbsFor(String path) {
  if (path.startsWith('/devices/')) return ['Operación', 'Equipo'];
  if (path.startsWith('/tickets/')) return ['Tickets', 'Detalle'];
  if (path.startsWith('/kilde/')) {
    return ['Kilde', shellDestinations[destinationIndexFor(path)].label];
  }
  if (path.startsWith('/strom')) {
    return [
      'Strøm — Operaciones',
      shellDestinations[destinationIndexFor(path)].label,
    ];
  }
  if (path.startsWith('/clients/') && path != '/clients') {
    return ['Cliente', 'Ficha 360'];
  }
  if (path.startsWith('/fichas/admin')) return ['Fichas', 'Administrar'];
  if (path.startsWith('/levantamientos/fill')) {
    return ['Levantamientos', 'Terreno'];
  }
  if (path.startsWith('/pipeline/')) return ['Pipeline', 'Oportunidad'];
  if (path == '/tour') return ['Inicio', 'Recorrido'];
  if (path == '/alerts') return ['Operación', 'Alertas'];
  if (path == '/profile/settings') return ['Ajustes', 'Preferencias'];
  if (path == '/profile/org') return ['Ajustes', 'Sucursal'];
  final index = destinationIndexFor(path);
  return [shellDestinations[index].label];
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  final _feedbackPage = GlobalKey();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _go(int index) {
    if (index < 0 || index >= shellDestinations.length) {
      context.go('/tour');
      return;
    }
    context.go(shellDestinations[index].path);
  }

  void _submitSearch(String raw) {
    final query = raw.trim();
    ref.read(deviceQueryControllerProvider.notifier).setSearch(query);
    context.go('/devices');
  }

  void _logout() => ref.read(sessionProvider.notifier).logout();

  void _focusSearchIfNotEditing() {
    final primary = FocusManager.instance.primaryFocus;
    final ctx = primary?.context;
    if (ctx != null && ctx.widget is EditableText) {
      return;
    }
    _searchFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final breakpoint = context.breakpoint;
    final offline = ref.watch(isOfflineProvider).value ?? false;
    final sync = ref.watch(levantamientoSyncProvider);
    final session = ref.watch(sessionProvider).value;
    final path = GoRouterState.of(context).uri.path;
    final selected = destinationIndexFor(path);
    final crumbs = breadcrumbsFor(path);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.slash):
            _focusSearchIfNotEditing,
      },
      child: Focus(
        autofocus: true,
        child: AnimatedWaterBackdrop(
          ambient: true,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Column(
              children: [
                const DebugOriginBanner(),
                OfflineBanner(offline: offline),
                PendingSyncBanner(
                  pending: sync.pending,
                  failed: sync.failed,
                  syncing: sync.syncing,
                  onSync: () =>
                      ref.read(levantamientoSyncProvider.notifier).sync(),
                ),
                Expanded(
                  child: _ShellLayout(
                    feedbackPage: _feedbackPage,
                    breakpoint: breakpoint,
                    selected: selected,
                    session: session,
                    crumbs: crumbs,
                    searchController: _search,
                    searchFocus: _searchFocus,
                    onSearch: _submitSearch,
                    onDestinationSelect: _go,
                    onLogout: _logout,
                    navigationShell: widget.navigationShell,
                  ),
                ),
              ],
            ),
            bottomNavigationBar: _phoneShell(breakpoint)
                ? ShellMobileBottomNav(selected: selected, onSelect: _go)
                : null,
            drawer: _phoneShell(breakpoint)
                ? ShellMobileDrawer(
                    selected: selected,
                    roleCode: session?.currentBranch?.roleCode,
                    onSelect: (index) {
                      Navigator.of(context).pop();
                      _go(index);
                    },
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

bool _phoneShell(NereusBreakpoint breakpoint) {
  return breakpoint == NereusBreakpoint.compact ||
      breakpoint == NereusBreakpoint.medium;
}

class _BranchFade extends StatefulWidget {
  const _BranchFade({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_BranchFade> createState() => _BranchFadeState();
}

class _BranchFadeState extends State<_BranchFade> {
  var _visible = true;

  @override
  void didUpdateWidget(_BranchFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    setState(() => _visible = false);
    Future<void>.delayed(const Duration(milliseconds: 90), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0.35,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      child: widget.child,
    );
  }
}

class _ShellLayout extends StatelessWidget {
  final GlobalKey feedbackPage;
  const _ShellLayout({
    required this.feedbackPage,
    required this.breakpoint,
    required this.selected,
    required this.session,
    required this.crumbs,
    required this.searchController,
    required this.searchFocus,
    required this.onSearch,
    required this.onDestinationSelect,
    required this.onLogout,
    required this.navigationShell,
  });

  final NereusBreakpoint breakpoint;
  final int selected;
  final AuthSession? session;
  final List<String> crumbs;
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final ValueChanged<String> onSearch;
  final ValueChanged<int> onDestinationSelect;
  final VoidCallback onLogout;
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final feedback = FeedbackButton(
      page: feedbackPage,
      screen: crumbs.join(' / '),
    );
    final page = RepaintBoundary(
      key: feedbackPage,
      child: _BranchFade(
        index: navigationShell.currentIndex,
        child: navigationShell,
      ),
    );
    switch (breakpoint) {
      case NereusBreakpoint.compact:
      case NereusBreakpoint.medium:
        return SafeArea(
          bottom: false,
          child: Column(
            children: [
              ShellMobileHeader(
                feedback: feedback,
                crumbs: crumbs,
                onSearch: onSearch,
              ),
              Expanded(child: page),
            ],
          ),
        );
      case NereusBreakpoint.expanded:
      case NereusBreakpoint.large:
      case NereusBreakpoint.extraLarge:
        return Row(
          children: [
            ShellDesktopSidebar(
              selected: selected,
              onSelect: onDestinationSelect,
              session: session,
              onLogout: onLogout,
            ),
            Expanded(
              child: Column(
                children: [
                  ShellTopBar(
                    feedback: feedback,
                    crumbs: crumbs,
                    searchController: searchController,
                    searchFocus: searchFocus,
                    onSearch: onSearch,
                    session: session,
                    onLogout: onLogout,
                  ),
                  Expanded(child: page),
                ],
              ),
            ),
          ],
        );
    }
  }
}
