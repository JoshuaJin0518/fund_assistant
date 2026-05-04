part of '../../main.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.controller, this.autoHydrate = false});

  final AppController controller;
  final bool autoHydrate;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  var _hydrationStarted = false;
  late AppThemePreset _lastThemePreset;

  @override
  void initState() {
    super.initState();
    _lastThemePreset = widget.controller.appThemePreset;
    WidgetsBinding.instance.addObserver(this);
    widget.controller.appThemePresetListenable.addListener(
      _handleThemePresetChanged,
    );
    _startHydrationIfNeeded();
  }

  @override
  void dispose() {
    widget.controller.appThemePresetListenable.removeListener(
      _handleThemePresetChanged,
    );
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MyApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.appThemePresetListenable.removeListener(
        _handleThemePresetChanged,
      );
      _lastThemePreset = widget.controller.appThemePreset;
      widget.controller.appThemePresetListenable.addListener(
        _handleThemePresetChanged,
      );
    }
    if (oldWidget.controller != widget.controller ||
        oldWidget.autoHydrate != widget.autoHydrate) {
      _hydrationStarted = false;
      _startHydrationIfNeeded();
    }
  }

  void _handleThemePresetChanged() {
    final nextThemePreset = widget.controller.appThemePresetListenable.value;
    if (nextThemePreset == _lastThemePreset || !mounted) {
      return;
    }
    setState(() {
      _lastThemePreset = nextThemePreset;
    });
  }

  void _startHydrationIfNeeded() {
    if (!widget.autoHydrate || _hydrationStarted) {
      return;
    }
    _hydrationStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(
        widget.controller
            .hydrate()
            .then((_) {
              if (!mounted || widget.controller.trackedFunds.isEmpty) {
                return;
              }
              final hasSnapshots = widget.controller.fundSnapshots.isNotEmpty;
              unawaited(
                hasSnapshots
                    ? widget.controller.refreshFundRealtime(silent: true)
                    : widget.controller.refreshTrackedFunds(silent: true),
              );
            })
            .catchError((Object error, StackTrace stackTrace) {
              FlutterError.reportError(
                FlutterErrorDetails(
                  exception: error,
                  stack: stackTrace,
                  library: 'fund_assistant',
                  context: ErrorDescription('while hydrating app controller'),
                ),
              );
            }),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.controller.handleAppVisibilityChanged(
      isForeground: switch (state) {
        AppLifecycleState.resumed => true,
        AppLifecycleState.inactive ||
        AppLifecycleState.hidden ||
        AppLifecycleState.paused ||
        AppLifecycleState.detached => false,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = _paletteForPreset(_lastThemePreset);
    final brightness = palette.isDark ? Brightness.dark : Brightness.light;
    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: palette.accent,
            brightness: brightness,
          ).copyWith(
            primary: palette.accent,
            onPrimary: palette.isDark ? const Color(0xFF06121F) : Colors.white,
            secondary: palette.accentStrong,
            surface: palette.surface,
            onSurface: palette.textPrimary,
            surfaceContainerHighest: palette.surfaceAlt,
            outline: palette.border,
            error: palette.dangerText,
          ),
      extensions: <ThemeExtension<dynamic>>[palette],
    );
    final overlayStyle = _systemOverlayFor(palette);
    SystemChrome.setSystemUIOverlayStyle(overlayStyle);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '基金助手',
      themeAnimationDuration: Duration.zero,
      theme: baseTheme.copyWith(
        scaffoldBackgroundColor: palette.pageBackground,
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: palette.textPrimary,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          elevation: 0,
          systemOverlayStyle: overlayStyle,
        ),
        textTheme: baseTheme.textTheme.apply(
          bodyColor: palette.textPrimary,
          displayColor: palette.textPrimary,
        ),
        cardTheme: CardThemeData(
          color: palette.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shadowColor: palette.shadow,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(24)),
          ),
        ),
        dividerTheme: DividerThemeData(color: palette.divider),
        iconTheme: IconThemeData(color: palette.textSecondary),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: palette.surfaceAlt,
          labelStyle: TextStyle(color: palette.textTertiary),
          floatingLabelStyle: TextStyle(color: palette.accentStrong),
          hintStyle: TextStyle(color: palette.textTertiary),
          prefixIconColor: palette.textTertiary,
          suffixIconColor: palette.textTertiary,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: palette.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: palette.border),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: palette.navBackground,
          indicatorColor: palette.selectedSurface,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            return TextStyle(
              color: states.contains(WidgetState.selected)
                  ? palette.accentStrong
                  : palette.textTertiary,
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
            );
          }),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              return states.contains(WidgetState.selected)
                  ? palette.accentStrong
                  : palette.textSecondary;
            }),
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              return states.contains(WidgetState.selected)
                  ? palette.selectedSurface
                  : palette.surface;
            }),
            side: WidgetStateProperty.all(BorderSide(color: palette.border)),
          ),
        ),
      ),
      home: HomeShell(controller: widget.controller),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  Timer? _fundRefreshTimer;
  var _featurePlatformViewActive = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    _fundRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted ||
          !widget.controller.isAppForeground ||
          _index != 2 ||
          !_isSectorTradingSession(
            widget.controller.sectorConfig,
            DateTime.now(),
          )) {
        return;
      }
      widget.controller.refreshFundRealtime(silent: true);
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _fundRefreshTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
    }
  }

  void _handleControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.controller.sectorConfig;
    final palette = _paletteOf(context);
    final usePlatformViewSafeChrome =
        kIsWeb && _index == 3 && _featurePlatformViewActive;
    final titles = <String>[
      config.briefTitle,
      config.stockPageTitle,
      '基金观察',
      '功能',
      '设置',
    ];
    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        toolbarHeight: 76,
        titleSpacing: 12,
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            _SectorSwitcher(
              activeSector: widget.controller.activeSector,
              onChanged: _switchSector,
              usePlatformViewSafeChrome: usePlatformViewSafeChrome,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    titles[_index],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    config.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          _ControllerTabSlot(
            controller: widget.controller,
            active: _index == 0,
            builder: (context) =>
                BriefPage(controller: widget.controller, onNavigate: _goTo),
          ),
          _ControllerTabSlot(
            controller: widget.controller,
            active: _index == 1,
            builder: (context) => StocksPage(controller: widget.controller),
          ),
          _ControllerTabSlot(
            controller: widget.controller,
            active: _index == 2,
            builder: (context) =>
                FundsPage(controller: widget.controller, onNavigate: _goTo),
          ),
          _ControllerTabSlot(
            controller: widget.controller,
            active: _index == 3,
            builder: (context) => FeaturesPage(
              controller: widget.controller,
              onNavigate: _goTo,
              onPlatformViewActive: _handleFeaturePlatformViewActive,
            ),
          ),
          _ControllerTabSlot(
            controller: widget.controller,
            active: _index == 4,
            builder: (context) => SettingsPage(controller: widget.controller),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigationBar(
        palette,
        usePlatformViewSafeChrome: usePlatformViewSafeChrome,
      ),
    );
  }

  Widget _buildBottomNavigationBar(
    _AppPalette palette, {
    required bool usePlatformViewSafeChrome,
  }) {
    final backgroundColor = palette.navBackground.withValues(alpha: 0.72);
    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: usePlatformViewSafeChrome ? Colors.transparent : backgroundColor,
        border: Border(top: BorderSide(color: palette.border)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.shadow,
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          if (usePlatformViewSafeChrome)
            Positioned.fill(
              child: createGlassBackdropView(
                color: backgroundColor,
                blurSigma: 28,
              ),
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 420) {
                return _CompactBottomNavigationBar(
                  selectedIndex: _index,
                  onDestinationSelected: _goTo,
                );
              }
              return NavigationBar(
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                selectedIndex: _index,
                onDestinationSelected: _goTo,
                destinations: const <NavigationDestination>[
                  NavigationDestination(
                    icon: Icon(Icons.subject_outlined),
                    selectedIcon: Icon(Icons.subject_rounded),
                    label: '简报',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.candlestick_chart_outlined),
                    selectedIcon: Icon(Icons.candlestick_chart),
                    label: '个股',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.account_balance_wallet_outlined),
                    selectedIcon: Icon(Icons.account_balance_wallet),
                    label: '基金',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.dashboard_customize_outlined),
                    selectedIcon: Icon(Icons.dashboard_customize),
                    label: '功能',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.tune_outlined),
                    selectedIcon: Icon(Icons.tune),
                    label: '设置',
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
    final child = usePlatformViewSafeChrome
        ? content
        : BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: content,
          );
    final clippedChild = ClipRect(child: child);
    return usePlatformViewSafeChrome
        ? PointerInterceptor(child: clippedChild)
        : clippedChild;
  }

  void _handleFeaturePlatformViewActive(bool active) {
    if (_featurePlatformViewActive == active || !mounted) {
      return;
    }
    setState(() {
      _featurePlatformViewActive = active;
    });
  }

  void _goTo(int index) {
    setState(() {
      _index = index;
    });
    if (index == 1) {
      widget.controller.refreshStockMarketData(silent: true);
    }
    if (index == 2) {
      final hasSnapshots = widget.controller.fundSnapshots.isNotEmpty;
      if (hasSnapshots) {
        widget.controller.refreshFundRealtime(silent: true);
      } else {
        widget.controller.refreshTrackedFunds(silent: true);
      }
    }
  }

  Future<void> _switchSector(InvestmentSector sector) async {
    await widget.controller.switchSector(sector);
    if (!mounted) {
      return;
    }
    setState(() {});
    if (_index == 1) {
      unawaited(widget.controller.refreshStockMarketData(silent: true));
    }
    if (_index == 2 && widget.controller.trackedFunds.isNotEmpty) {
      final hasSnapshots = widget.controller.fundSnapshots.isNotEmpty;
      unawaited(
        hasSnapshots
            ? widget.controller.refreshFundRealtime(silent: true)
            : widget.controller.refreshTrackedFunds(silent: true),
      );
    }
  }
}

class _CompactBottomNavigationBar extends StatelessWidget {
  const _CompactBottomNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const _items = <_CompactNavItem>[
    _CompactNavItem(
      label: '简报',
      icon: Icons.subject_outlined,
      selectedIcon: Icons.subject_rounded,
    ),
    _CompactNavItem(
      label: '个股',
      icon: Icons.candlestick_chart_outlined,
      selectedIcon: Icons.candlestick_chart,
    ),
    _CompactNavItem(
      label: '基金',
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet,
    ),
    _CompactNavItem(
      label: '功能',
      icon: Icons.dashboard_customize_outlined,
      selectedIcon: Icons.dashboard_customize,
    ),
    _CompactNavItem(
      label: '设置',
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: SizedBox(
        height: 72,
        child: Row(
          children: <Widget>[
            for (var index = 0; index < _items.length; index += 1)
              Expanded(
                child: _CompactBottomNavigationItem(
                  item: _items[index],
                  selected: selectedIndex == index,
                  palette: palette,
                  onTap: () => onDestinationSelected(index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CompactNavItem {
  const _CompactNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _CompactBottomNavigationItem extends StatelessWidget {
  const _CompactBottomNavigationItem({
    required this.item,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final _CompactNavItem item;
  final bool selected;
  final _AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? palette.accentStrong : palette.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 56,
                height: 32,
                decoration: BoxDecoration(
                  color: selected
                      ? palette.selectedSurface.withValues(alpha: 0.9)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Icon(
                  selected ? item.selectedIcon : item.icon,
                  color: color,
                  size: 24,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectorSwitcher extends StatelessWidget {
  const _SectorSwitcher({
    required this.activeSector,
    required this.onChanged,
    required this.usePlatformViewSafeChrome,
  });

  final InvestmentSector activeSector;
  final ValueChanged<InvestmentSector> onChanged;
  final bool usePlatformViewSafeChrome;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return _GlassSelect<InvestmentSector>(
      selectedValue: activeSector,
      menuWidth: _sectorSwitcherMenuWidth,
      menuKey: const ValueKey('sectorSwitcherMenu'),
      usePlatformViewSafeChrome: usePlatformViewSafeChrome,
      items: kSectorConfigs
          .map(
            (config) => _GlassSelectionItem<InvestmentSector>(
              value: config.sector,
              label: config.name,
            ),
          )
          .toList(),
      onSelected: onChanged,
      triggerBuilder: (context, selectedItem, menuOpen, toggleMenu) {
        return Semantics(
          button: true,
          label: '切换板块',
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const ValueKey('sectorSwitcherButton'),
              behavior: HitTestBehavior.opaque,
              onTap: toggleMenu,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.selectedSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.layers_rounded,
                        color: palette.accentStrong,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        selectedItem.label,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: palette.accentStrong,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        menuOpen
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: palette.accentStrong,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

typedef _GlassSelectTriggerBuilder<T> =
    Widget Function(
      BuildContext context,
      _GlassSelectionItem<T> selectedItem,
      bool menuOpen,
      VoidCallback toggleMenu,
    );

class _GlassSelectionItem<T> {
  const _GlassSelectionItem({required this.value, required this.label});

  final T value;
  final String label;
}

class _GlassSelect<T> extends StatefulWidget {
  const _GlassSelect({
    required this.items,
    required this.selectedValue,
    required this.onSelected,
    required this.triggerBuilder,
    required this.menuKey,
    this.menuWidth = 240,
    this.usePlatformViewSafeChrome = false,
  });

  final List<_GlassSelectionItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onSelected;
  final _GlassSelectTriggerBuilder<T> triggerBuilder;
  final Key menuKey;
  final double menuWidth;
  final bool usePlatformViewSafeChrome;

  @override
  State<_GlassSelect<T>> createState() => _GlassSelectState<T>();
}

class _GlassSelectState<T> extends State<_GlassSelect<T>> {
  OverlayEntry? _menuOverlay;
  GlobalKey<_GlassSelectionOverlayState<T>>? _menuOverlayKey;
  var _menuOpen = false;

  @override
  void didUpdateWidget(covariant _GlassSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedValue != widget.selectedValue ||
        oldWidget.items.length != widget.items.length) {
      _hideMenu();
    }
  }

  @override
  void dispose() {
    _menuOverlay?.remove();
    _menuOverlay = null;
    _menuOverlayKey = null;
    _menuOpen = false;
    super.dispose();
  }

  void _toggleMenu() {
    if (_menuOpen) {
      _hideMenu();
    } else {
      _showMenu();
    }
  }

  void _showMenu() {
    if (widget.items.isEmpty) {
      return;
    }
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) {
      return;
    }
    final anchorRect = renderBox.localToGlobal(Offset.zero) & renderBox.size;
    final overlay = Overlay.of(context);
    _menuOverlayKey = GlobalKey<_GlassSelectionOverlayState<T>>();
    _menuOverlay = OverlayEntry(
      builder: (context) => _GlassSelectionOverlay<T>(
        key: _menuOverlayKey,
        anchorRect: anchorRect,
        items: widget.items,
        selectedValue: widget.selectedValue,
        menuWidth: widget.menuWidth,
        menuKey: widget.menuKey,
        usePlatformViewSafeChrome: widget.usePlatformViewSafeChrome,
        onDismiss: _hideMenu,
        onSelected: (value) {
          _hideMenu();
          widget.onSelected(value);
        },
      ),
    );
    overlay.insert(_menuOverlay!);
    setState(() {
      _menuOpen = true;
    });
  }

  void _hideMenu({bool animate = true}) {
    final entry = _menuOverlay;
    if (entry == null) {
      return;
    }
    final overlayState = _menuOverlayKey?.currentState;
    _menuOverlay = null;
    _menuOverlayKey = null;
    if (mounted && _menuOpen) {
      setState(() {
        _menuOpen = false;
      });
    } else {
      _menuOpen = false;
    }
    if (animate && overlayState != null) {
      unawaited(overlayState.close().whenComplete(entry.remove));
    } else {
      entry.remove();
    }
  }

  _GlassSelectionItem<T> get _selectedItem {
    for (final item in widget.items) {
      if (item.value == widget.selectedValue) {
        return item;
      }
    }
    return widget.items.first;
  }

  @override
  Widget build(BuildContext context) {
    return widget.triggerBuilder(
      context,
      _selectedItem,
      _menuOpen,
      _toggleMenu,
    );
  }
}

const double _glassOverlayBlurSigma = 30;
const double _glassOverlayMistAlpha = 0.42;
const double _glassOverlayTintAlpha = 0.025;
const Color _glassOverlayTint = Color(0xFF0F172A);
const double _sectorSwitcherMenuWidth = 158;
const double _apiProfileMenuWidth = 320;
const double _glassMenuScreenMargin = 12;

class _GlassOverlayBackground extends StatelessWidget {
  const _GlassOverlayBackground({
    required this.child,
    this.onTap,
    this.usePlatformViewSafeChrome = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool usePlatformViewSafeChrome;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final mistColor = palette.overlayMist.withValues(
      alpha: usePlatformViewSafeChrome
          ? (palette.isDark ? 0.58 : 0.42)
          : (palette.isDark ? 0.64 : _glassOverlayMistAlpha),
    );
    final layeredContent = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (usePlatformViewSafeChrome)
          Positioned.fill(
            child: createGlassBackdropView(
              color: mistColor,
              blurSigma: _glassOverlayBlurSigma,
            ),
          )
        else
          ColoredBox(color: mistColor),
        ColoredBox(
          color: _glassOverlayTint.withValues(
            alpha: usePlatformViewSafeChrome ? 0.035 : _glassOverlayTintAlpha,
          ),
        ),
        child,
      ],
    );
    final content = usePlatformViewSafeChrome
        ? layeredContent
        : BackdropFilter(
            filter: ui.ImageFilter.blur(
              sigmaX: _glassOverlayBlurSigma,
              sigmaY: _glassOverlayBlurSigma,
            ),
            child: layeredContent,
          );
    final transparentContent = ColoredBox(
      color: Colors.transparent,
      child: content,
    );
    final interceptedContent = usePlatformViewSafeChrome
        ? PointerInterceptor(child: transparentContent)
        : transparentContent;
    if (onTap == null) {
      return interceptedContent;
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onTap,
      child: interceptedContent,
    );
  }
}

class _GlassSelectionOverlay<T> extends StatefulWidget {
  const _GlassSelectionOverlay({
    super.key,
    required this.anchorRect,
    required this.items,
    required this.selectedValue,
    required this.onSelected,
    required this.onDismiss,
    required this.menuKey,
    required this.menuWidth,
    required this.usePlatformViewSafeChrome,
  });

  final Rect anchorRect;
  final List<_GlassSelectionItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onSelected;
  final VoidCallback onDismiss;
  final Key menuKey;
  final double menuWidth;
  final bool usePlatformViewSafeChrome;

  @override
  State<_GlassSelectionOverlay<T>> createState() =>
      _GlassSelectionOverlayState<T>();
}

class _GlassSelectionOverlayState<T> extends State<_GlassSelectionOverlay<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 170),
      reverseDuration: const Duration(milliseconds: 120),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    unawaited(_controller.forward());
  }

  Future<void> close() async {
    if (!_controller.isAnimating &&
        _controller.status == AnimationStatus.dismissed) {
      return;
    }
    await _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final value = _animation.value;
        final mediaQuery = MediaQuery.of(context);
        final safeLeft = mediaQuery.padding.left + _glassMenuScreenMargin;
        final safeRight =
            mediaQuery.size.width -
            mediaQuery.padding.right -
            _glassMenuScreenMargin;
        final availableWidth = math.max(0.0, safeRight - safeLeft);
        final menuWidth = math.min(widget.menuWidth, availableWidth);
        final rawLeft = widget.anchorRect.center.dx - (menuWidth / 2);
        final maxLeft = math.max(safeLeft, safeRight - menuWidth);
        final left = rawLeft.clamp(safeLeft, maxLeft).toDouble();
        final top = widget.anchorRect.bottom + 10;
        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: _GlassOverlayBackground(
                onTap: widget.onDismiss,
                usePlatformViewSafeChrome: widget.usePlatformViewSafeChrome,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              left: left,
              top: top,
              child: Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, -10 * (1 - value)),
                  child: Transform.scale(
                    alignment: Alignment.topCenter,
                    scale: 0.96 + 0.04 * value,
                    child: _GlassSelectionMenu<T>(
                      menuKey: widget.menuKey,
                      width: menuWidth,
                      items: widget.items,
                      selectedValue: widget.selectedValue,
                      usePlatformViewSafeChrome:
                          widget.usePlatformViewSafeChrome,
                      onSelected: widget.onSelected,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GlassSelectionMenu<T> extends StatelessWidget {
  const _GlassSelectionMenu({
    required this.menuKey,
    required this.width,
    required this.items,
    required this.selectedValue,
    required this.onSelected,
    required this.usePlatformViewSafeChrome,
  });

  final Key menuKey;
  final double width;
  final List<_GlassSelectionItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onSelected;
  final bool usePlatformViewSafeChrome;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final menuBorderRadius = BorderRadius.circular(18);
    final backgroundColor = _glassMenuBackgroundColor(
      palette,
      usePlatformViewSafeChrome: usePlatformViewSafeChrome,
    );
    final menu = SizedBox(
      key: menuKey,
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: usePlatformViewSafeChrome
              ? Colors.transparent
              : backgroundColor,
          borderRadius: menuBorderRadius,
          border: Border.all(
            color: usePlatformViewSafeChrome
                ? palette.border.withValues(alpha: 0.78)
                : palette.border,
          ),
          boxShadow: usePlatformViewSafeChrome
              ? <BoxShadow>[
                  BoxShadow(
                    color: palette.shadow.withValues(alpha: 0.16),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: <Widget>[
            if (usePlatformViewSafeChrome)
              Positioned.fill(
                child: createGlassBackdropView(
                  color: backgroundColor,
                  blurSigma: 14,
                  borderRadius: 18,
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (var index = 0; index < items.length; index += 1)
                  _GlassSelectionMenuItem<T>(
                    item: items[index],
                    selected: items[index].value == selectedValue,
                    showDivider: index != items.length - 1,
                    onSelected: onSelected,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    final content = usePlatformViewSafeChrome
        ? menu
        : BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: menu,
          );
    return Material(
      color: Colors.transparent,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      child: ClipRRect(
        borderRadius: menuBorderRadius,
        child: usePlatformViewSafeChrome
            ? PointerInterceptor(child: content)
            : content,
      ),
    );
  }
}

Color _glassMenuBackgroundColor(
  _AppPalette palette, {
  required bool usePlatformViewSafeChrome,
}) {
  return palette.pageBackground.withValues(
    alpha: usePlatformViewSafeChrome
        ? (palette.isDark ? 0.78 : 0.62)
        : (palette.isDark ? 0.72 : 0.82),
  );
}

class _GlassSelectionMenuItem<T> extends StatelessWidget {
  const _GlassSelectionMenuItem({
    required this.item,
    required this.selected,
    required this.showDivider,
    required this.onSelected,
  });

  final _GlassSelectionItem<T> item;
  final bool selected;
  final bool showDivider;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final selectedBackground =
        !palette.isDark && palette.accent == const Color(0xFF007AFF)
        ? const Color(0xFFE9E9EF).withValues(alpha: 0.72)
        : palette.selectedSurface.withValues(
            alpha: palette.isDark ? 0.56 : 0.7,
          );
    final content = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(item.value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          color: selected ? selectedBackground : Colors.transparent,
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.label,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: selected
                            ? palette.accentStrong
                            : palette.textPrimary,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w700,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_rounded, color: palette.accent, size: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!showDivider) {
      return content;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        content,
        Divider(height: 1, thickness: 1, color: palette.divider),
      ],
    );
  }
}

class _ControllerTabSlot extends StatefulWidget {
  const _ControllerTabSlot({
    required this.controller,
    required this.active,
    required this.builder,
  });

  final AppController controller;
  final bool active;
  final WidgetBuilder builder;

  @override
  State<_ControllerTabSlot> createState() => _ControllerTabSlotState();
}

class _ControllerTabSlotState extends State<_ControllerTabSlot> {
  @override
  void initState() {
    super.initState();
    if (widget.active) {
      widget.controller.addListener(_handleControllerChanged);
    }
  }

  @override
  void didUpdateWidget(covariant _ControllerTabSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.active != widget.active) {
      if (oldWidget.active) {
        oldWidget.controller.removeListener(_handleControllerChanged);
      }
      if (widget.active) {
        widget.controller.addListener(_handleControllerChanged);
      }
    }
  }

  @override
  void dispose() {
    if (widget.active) {
      widget.controller.removeListener(_handleControllerChanged);
    }
    super.dispose();
  }

  void _handleControllerChanged() {
    if (mounted && widget.active) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context);
  }
}
