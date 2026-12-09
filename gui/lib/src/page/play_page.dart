import 'package:fluent_ui/fluent_ui.dart' hide FluentIcons;
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:get/get.dart';
import 'package:reboot_launcher/src/controller/dll_controller.dart';
import 'package:reboot_launcher/src/controller/game_controller.dart';
import 'package:reboot_launcher/src/pager/page_type.dart';
import 'package:reboot_launcher/src/util/translations.dart';
import 'package:reboot_launcher/src/tile/setting_tile.dart';
import 'package:reboot_launcher/src/message/data.dart';
import 'package:reboot_launcher/src/messenger/overlay.dart';
import 'package:reboot_launcher/src/messenger/info_bar.dart';
import 'package:reboot_launcher/src/pager/abstract_page.dart';
import 'package:reboot_launcher/src/button/game_start_button.dart';
import 'package:reboot_launcher/src/button/version_selector.dart';

final GlobalKey<OverlayTargetState> gameVersionOverlayTargetKey = GlobalKey();

class PlayPage extends AbstractPage {
  const PlayPage({Key? key}) : super(key: key);

  @override
  AbstractPageState<PlayPage> createState() => _PlayPageState();

  @override
  bool hasButton(String? pageName) => pageName == null;

  @override
  String get name => translations.playName;

  @override
  String get iconAsset => "assets/images/play.png";

  @override
  PageType get type => PageType.play;
}

class _PlayPageState extends AbstractPageState<PlayPage> {
  final GameController _gameController = Get.find<GameController>();
  final DllController _dllController = Get.find<DllController>();

  @override
  Widget? get button => LaunchButton(
      startLabel: translations.launchFortnite,
      stopLabel: translations.closeFortnite,
      host: false
  );

  @override
  List<SettingTile> get settings => [
    VersionSelector.buildTile(
      key: gameVersionOverlayTargetKey
    ),
    _options,
    _gameplay,
    _resetDefaults
  ];

  SettingTile get _gameplay => SettingTile(
      icon: Icon(FluentIcons.keyboard_24_regular),
      title: const Text("Gameplay controls"),
      subtitle: const Text("Configure edit controls for Fortnite"),
      children: [
        SettingTile(
          icon: Icon(FluentIcons.arrow_hook_up_left_24_regular),
          title: const Text("Confirm Edit on Release"),
          subtitle: const Text("Confirm edits automatically when you release the edit key"),
          content: Obx(() => ToggleSwitch(
            checked: _gameController.confirmEditOnRelease.value,
            onChanged: (value) => _gameController.confirmEditOnRelease.value = value,
          )),
        ),
        SettingTile(
          icon: Icon(FluentIcons.key_24_regular),
          title: const Text("Alternate edit key 1"),
          subtitle: const Text("Adds an alternate key for BuildingEdit"),
          content: TextFormBox(
            controller: _gameController.doubleEditKey,
            placeholder: "F",
          ),
        ),
        SettingTile(
          icon: Icon(FluentIcons.key_24_regular),
          title: const Text("Alternate edit key 2"),
          subtitle: const Text("Adds another alternate key for BuildingEdit"),
          content: TextFormBox(
            controller: _gameController.doubleEditSecondKey,
            placeholder: "E",
          ),
        ),
        SettingTile(
          icon: Icon(FluentIcons.save_24_regular),
          title: const Text("Apply gameplay controls"),
          subtitle: const Text(
            "Writes edit key mappings to Fortnite's user config; this is not an edit macro",
          ),
          content: Button(
            onPressed: _applyGameplaySettings,
            child: const Text("Apply"),
          ),
        ),
      ],
  );

  Future<void> _applyGameplaySettings() async {
    try {
      await _gameController.applyGameplaySettings();
      showRebootInfoBar("Fortnite gameplay controls updated.");
    } catch (error) {
      showRebootInfoBar(
        "Could not update Fortnite gameplay controls: $error",
        severity: InfoBarSeverity.error,
      );
    }
  }

  SettingTile get _options => SettingTile(
      icon: Icon(
          FluentIcons.options_24_regular
      ),
      title: Text(translations.settingsClientOptionsName),
      subtitle: Text(translations.settingsClientOptionsDescription),
      children: [
        SettingTile(
            icon: Icon(
                FluentIcons.options_24_regular
            ),
            title: Text(translations.settingsClientArgsName),
            subtitle: Text(translations.settingsClientArgsDescription),
            content: TextFormBox(
              placeholder: translations.settingsClientArgsPlaceholder,
              controller: _gameController.customLaunchArgs,
            )
        )
      ]
  );

  SettingTile get _resetDefaults => SettingTile(
      icon: Icon(
          FluentIcons.arrow_reset_24_regular
      ),
      title: Text(translations.gameResetDefaultsName),
      subtitle: Text(translations.gameResetDefaultsDescription),
      content: Button(
        onPressed: () => showResetDialog(() {
          _gameController.reset();
          _dllController.resetGame();
        }),
        child: Text(translations.gameResetDefaultsContent),
      )
  );
}