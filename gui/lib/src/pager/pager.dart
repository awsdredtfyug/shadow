import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart' as fluentIcons show FluentIcons;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show MaterialPage;
import 'package:get/get.dart';
import 'package:reboot_common/common.dart';
import 'package:reboot_launcher/src/controller/backend_controller.dart';
import 'package:reboot_launcher/src/controller/dll_controller.dart';
import 'package:reboot_launcher/src/controller/game_controller.dart';
import 'package:reboot_launcher/src/controller/hosting_controller.dart';
import 'package:reboot_launcher/src/controller/server_browser_controller.dart';
import 'package:reboot_launcher/src/controller/settings_controller.dart';
import 'package:reboot_launcher/src/pager/page_suggestion.dart';
import 'package:reboot_launcher/src/pager/page_type.dart';
import 'package:reboot_launcher/src/util/matchmaker.dart';
import 'package:reboot_launcher/src/util/os.dart';
import 'package:reboot_launcher/src/util/translations.dart';
import 'package:reboot_launcher/src/tile/profile_tile.dart';
import 'package:reboot_launcher/src/messenger/dialog.dart';
import 'package:reboot_launcher/src/messenger/info_bar.dart';
import 'package:reboot_launcher/src/messenger/overlay.dart';
import 'package:reboot_launcher/src/pager/abstract_page.dart';
import 'package:reboot_launcher/src/page/pages.dart';
import 'package:reboot_launcher/src/util/updater.dart';
import 'package:reboot_launcher/src/messenger/info_bar_area.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/window_manager.dart';

final GlobalKey<OverlayTargetState> profileOverlayKey = GlobalKey();
const double _kDefaultPadding = 12.0;

class RebootPager extends StatefulWidget {

  const RebootPager({Key? key}) : super(key: key);

  @override
  State<RebootPager> createState() => _RebootPagerState();
}

class _RebootPagerState extends State<RebootPager> with WindowListener, AutomaticKeepAliveClientMixin {
  final BackendController _backendController = Get.find<BackendController>();
  final GameController _gameController = Get.find<GameController>();
  final HostingController _hostingController = Get.find<HostingController>();
  final ServerBrowserController _serverBrowserController = Get.find<ServerBrowserController>();
  final SettingsController _settingsController = Get.find<SettingsController>();
  final DllController _dllController = Get.find<DllController>();
  final GlobalKey _searchKey = GlobalKey();
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();
  final RxBool _focused = RxBool(true);
  final PageController _pageController = PageController(keepPage: true, initialPage: pageIndex.value);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _syncPageViewWithNavigator();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkUpdates();
      _checkGameServer();
    });
  }

  void _syncPageViewWithNavigator() {
    var lastPage = pageIndex.value;
    pageIndex.listen((index) {
      if(index == lastPage) {
        return;
      }

      lastPage = index;
      _pageController.jumpToPage(index);
      pagesController.add(null);
    });
  }

  Future<void> _checkGameServer() async {
    try {
      final address = _backendController.gameServerAddress.text;
      if(isLocalHost(address)) {
        return;
      }

      final result = await pingGameServer(address);
      if(result) {
        return;
      }

      _backendController.gameServerAddress.text = kDefaultGameServerHost;
      WidgetsBinding.instance.addPostFrameCallback((_) => showRebootInfoBar(
          translations.serverNoLongerAvailableUnnamed,
          severity: InfoBarSeverity.warning,
          duration: infoBarLongDuration
      ));
    }catch(_) {
      // Intended behaviour
      // Just ignore the error
    }
  }

  void _checkUpdates() {
    checkLauncherUpdate(
      onUpdate: (latestVersion) {
        late InfoBarEntry infoBar;
        infoBar = showRebootInfoBar(
            translations.updateAvailable(latestVersion.toString()),
            duration: null,
            severity: InfoBarSeverity.warning,
            action: Button(
              child: Text(translations.updateAvailableAction),
              onPressed: () {
                infoBar.close();
                launchUrl(Uri.parse("https://github.com/Auties00/reboot_launcher/releases"));
              },
            )
        );
      }
    );

    if(!dllsDirectory.existsSync()) {
      dllsDirectory.createSync(recursive: true);
    }

    _dllController.downloadAndGuardDependencies();
  }

  @override
  void onWindowClose() async {
    try {
      await windowManager.hide();
    }catch(error) {
      log("[WINDOW] Cannot hide window: $error");
    }

    try {
      await _serverBrowserController.removeServer(_hostingController.uuid);
    }catch(error) {
      log("[HOSTING] Cannot discard server on exit: $error");
    }

    try {
      await _backendController.stop();
    }catch(error) {
      log("[BACKEND] Cannot stop backend on exit: $error");
    }

    try {
      _gameController.instance.value?.kill();
    }catch(error) {
      log("[GAME] Cannot stop game on exit: $error");
    }

    try {
      _hostingController.instance.value?.kill();
    }catch(error) {
      log("[HOST] Cannot stop host on exit: $error");
    }

    try {
      await stopDownloadServer();
    }catch(error) {
      log("[ARIA] Cannot stop aria server on exit: $error");
    }

    exit(0);
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchController.dispose();
    pagesController.close();
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowFocus() {
    _focused.value = true;
  }

  @override
  void onWindowBlur() {
    _focused.value = !_focused.value;
  }

  @override
  void onWindowDocked() {
    _focused.value = true;
  }

  @override
  void onWindowMaximize() {
    _focused.value = true;
  }

  @override
  void onWindowMinimize() {
    _focused.value = false;
  }

  @override
  void onWindowResize() {
    _focused.value = true;
  }

  @override
  void onWindowMove() {
    _focused.value = true;
  }

  @override
  void onWindowRestore() {
    _focused.value = true;
  }

  @override
  void onWindowUndocked() {
    _focused.value = true;
  }

  @override
  void onWindowUnmaximize() {
    _focused.value = true;
  }

  @override
  void onWindowResized() {
    _focused.value = true;
    windowManager.getSize().then((size) {
      _settingsController.saveWindowSize(size);
    });
  }

  @override
  void onWindowMoved() {
    _focused.value = true;
    windowManager.getPosition().then((position) {
      _settingsController.saveWindowOffset(position);
    });
  }

  @override
  void onWindowEnterFullScreen() {
    _focused.value = true;
  }

  @override
  void onWindowLeaveFullScreen() {
    _focused.value = true;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    _settingsController.language.value;
    loadTranslations(context);
    return Container(
        color: FluentTheme.of(context).micaBackgroundColor.withOpacity(0.93),
        child: Navigator(
          key: appNavigatorKey,
          onPopPage: (page, data) => false,
          pages: [
            MaterialPage(
              child: Overlay(
                key: appOverlayKey,
                initialEntries: [
                  OverlayEntry(
                      maintainState: true,
                      builder: (context) => Row(
                        children: [
                          _buildLateralView(),
                          _buildBody()
                        ],
                      )
                  )
                ],
              ),
            )
          ],
        )
    );
  }

  Widget _buildBody() => Expanded(
    child: Padding(
        padding: EdgeInsets.only(
            left: _kDefaultPadding * 1.5,
            right: _kDefaultPadding * 2,
            top: _kDefaultPadding * 1.5,
            bottom: _kDefaultPadding * 1.5
        ),
        child: Column(
          children: [
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Center(
                  child: Column(
                    children: [
                      _buildBodyHeader(),
                      const SizedBox(height: 20.0),
                      Expanded(
                          child: Stack(
                            fit: StackFit.loose,
                            children: [
                              _buildBodyContent(),
                              InfoBarArea(
                                  key: infoBarAreaKey
                              )
                            ],
                          )
                      ),
                    ],
                  ),
                ),
              ),
            )
          ],
        )
    ),
  );

  Widget _buildBodyContent() => PageView.builder(
      physics: const NeverScrollableScrollPhysics(),
      controller: _pageController,
      itemBuilder: (context, index) => Navigator(
        onPopPage: (page, data) => true,
        observers: [
          _NestedPageObserver(
              onChanged: (routeName) {
                if(routeName != null) {
                  pageIndex.refresh();
                  addSubPageToCurrent(routeName);
                }
              }
          )
        ],
        pages: [
          MaterialPage(
              child: KeyedSubtree(
                  key: getPageKeyByIndex(index),
                  child: pages[index]
              )
          )
        ],
      ),
      itemCount: pages.length
  );

  Widget _buildBodyHeader() {
    final inactiveColor = Colors.grey[60];
    return StreamBuilder(
      stream: pagesController.stream,
      builder: (context, _) {
        final elements = <TextSpan>[];
        final subPagesLength = currentPageStack.length;
        final pagesLength = subPagesLength + 1;
        elements.add(_buildBodyHeaderNestedPage(
            name: currentPage.name,
            index: 0,
            length: pagesLength,
            inactiveColor: inactiveColor
        ));
        for(var index = 0; index < subPagesLength; index++) {
          elements.add(_buildBodyHeaderPageSeparator(inactiveColor));
          elements.add(_buildBodyHeaderNestedPage(
              name: currentPageStack.elementAt(index),
              index: index + 1,
              length: pagesLength,
              inactiveColor: inactiveColor
          ));
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF111014),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x22FF4F9A)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0x33FF4F9A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SizedBox.square(
                  dimension: 24,
                  child: _pageIcon(currentPage),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "PEBBIL  /  LAUNCHER",
                      style: TextStyle(
                        color: inactiveColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(children: elements),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  TextSpan _buildBodyHeaderPageSeparator(Color inactiveColor) => TextSpan(
      text: " > ",
      style: TextStyle(
          color: inactiveColor
      )
  );

  TextSpan _buildBodyHeaderNestedPage({
    required String name,
    required int index,
    required int length,
    required Color inactiveColor
  }) {
    final last = index == length - 1;
    return TextSpan(
      text: name,
      recognizer: last ? null : (TapGestureRecognizer()..onTap = () {
        if(inDialog) {
          return;
        }

        var pops = length - 1 - index;
        while(pops-- > 0) {
          Navigator.of(pageKey.currentContext!).pop();
          final element = currentPageStack.removeLast();
          appStack.remove(element);
        }
        pagesController.add(null);
      }),
      style: TextStyle(
          color: last ? null : inactiveColor
      )
  );
  }

  Widget _buildLateralView() => Container(
    width: 264,
    decoration: BoxDecoration(
      color: const Color(0xFF111014),
      border: Border(
        right: BorderSide(color: const Color(0xFFFF4F9A).withOpacity(0.18)),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBrand(),
        _autoSuggestBox,
        _buildNavigationTrail(),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Divider(),
        ),
        Obx(() {
          pageIndex.value;
          return ProfileWidget(
              overlayKey: profileOverlayKey
          );
        }),
      ],
    ),
  );

  Widget _buildBrand() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 16, 10),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFFF4F9A),
            borderRadius: BorderRadius.circular(13),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF4F9A).withOpacity(0.25),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Text(
            "P",
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "PEBBIL",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
              ),
            ),
            Text(
              "GAME LAUNCHER",
              style: TextStyle(
                color: Colors.grey[80],
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _buildNavigationTrail() => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: 16.0
        ),
        child: Scrollbar(
          child: ListView.separated(
            primary: true,
            itemCount: pages.length + 2,
            separatorBuilder: (context, index) => SizedBox(
              height: index == 0 || index == 5 ? 10 : 4,
            ),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _buildNavigationLabel("PLAY");
              }
              if (index == 5) {
                return _buildNavigationLabel("MORE");
              }

              final pageIndex = index < 5 ? index - 1 : index - 2;
              return _buildNavigationItem(pages[pageIndex]);
            },
          ),
        ),
      )
  );

  Widget _buildNavigationLabel(String label) => Padding(
    padding: const EdgeInsets.only(left: 12, top: 8, bottom: 2),
    child: Text(
      label,
      style: TextStyle(
        color: Colors.grey[80],
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    ),
  );

  Widget _buildNavigationItem(AbstractPage page) {
    final index = page.type.index;
    return OverlayTarget(
      key: getOverlayTargetKeyByPage(index),
      child: HoverButton(
        onPressed: () {
          final lastPageIndex = pageIndex.value;
          if(lastPageIndex != index) {
            pageIndex.value = index;
          }else if(currentPageStack.isNotEmpty) {
            Navigator.of(pageKey.currentContext!).pop();
            final element = currentPageStack.removeLast();
            appStack.remove(element);
            pagesController.add(null);
          }
        },
        builder: (context, states) => Obx(() => Container(
          height: 42,
          decoration: BoxDecoration(
              color: pageIndex.value == index
                  ? const Color(0x33FF4F9A)
                  : ButtonThemeData.uncheckedInputColor(
                      FluentTheme.of(context),
                      states,
                      transparentWhenNone: true,
                    ),
              borderRadius: const BorderRadius.all(Radius.circular(10.0))
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 8.0
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 3,
                  height: 22,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: pageIndex.value == index
                          ? FluentTheme.of(context).accentColor
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                SizedBox.square(
                  dimension: 24,
                  child: _pageIcon(page),
                ),
                const SizedBox(width: 12.0),
                Text(page.name)
              ],
            ),
          ),
        )),
      ),
    );
  }

  Widget get _autoSuggestBox => Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: 16.0,
          vertical: 8.0
      ),
      child: AutoSuggestBox<PageSuggestion>(
        key: _searchKey,
        controller: _searchController,
        placeholder: translations.find,
        focusNode: _searchFocusNode,
        selectionHeightStyle: BoxHeightStyle.max,
        itemBuilder: (context, item) {
          final suggestion = item.value;
          if (suggestion == null) {
            return const SizedBox.shrink();
          }

          return ListTile(
              onPressed: () {
                pageIndex.value = suggestion.pageIndex;
                _searchController.clear();
                _searchFocusNode.unfocus();
              },
              leading: item.child,
              title: Text(
                  suggestion.name,
                  overflow: TextOverflow.clip,
                  maxLines: 1
              )
          );
        },
        items: _suggestedItems,
        autofocus: true,
        trailingIcon: IgnorePointer(
            child: IconButton(
              onPressed: () {},
              icon: Transform.flip(
                  flipX: true,
                  child: const Icon(FluentIcons.search)
              ),
            )
        ),
      )
  );

  List<AutoSuggestBoxItem<PageSuggestion>> get _suggestedItems => pages.mapMany((page) {
    final pageIcon = SizedBox.square(
        dimension: 24,
        child: _pageIcon(page)
    );
    final results = <AutoSuggestBoxItem<PageSuggestion>>[];
    results.add(AutoSuggestBoxItem(
        value: PageSuggestion(
            name: page.name,
            description: "",
            pageIndex: page.index
        ),
        label: page.name,
        child: pageIcon
    ));
    return results;
  }).toList();

  Widget _pageIcon(AbstractPage page) {
    if (page.type == PageType.library) {
      return const Icon(fluentIcons.FluentIcons.folder_24_regular);
    }
    if (page.type == PageType.shop) {
      return const Icon(fluentIcons.FluentIcons.shopping_bag_24_regular);
    }
    return Image.asset(page.iconAsset);
  }
}

class _NestedPageObserver extends NavigatorObserver {
  final void Function(String?) onChanged;

  _NestedPageObserver({required this.onChanged});

  @override
  void didPush(Route route, Route? previousRoute) {
    if(previousRoute != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onChanged(route.settings.name));
    }
  }
}