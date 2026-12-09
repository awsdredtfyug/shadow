import 'package:fluent_ui/fluent_ui.dart' hide FluentIcons;
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:get/get.dart';
import 'package:reboot_common/common.dart';
import 'package:reboot_launcher/src/button/game_start_button.dart';
import 'package:reboot_launcher/src/button/version_selector.dart';
import 'package:reboot_launcher/src/controller/game_controller.dart';
import 'package:reboot_launcher/src/messenger/dialog.dart';
import 'package:reboot_launcher/src/messenger/info_bar.dart';
import 'package:reboot_launcher/src/pager/abstract_page.dart';
import 'package:reboot_launcher/src/pager/page_type.dart';
import 'package:reboot_launcher/src/util/translations.dart';

class LibraryPage extends AbstractPage {
  const LibraryPage({Key? key}) : super(key: key);

  @override
  String get name => translations.libraryName;

  @override
  String get iconAsset => "assets/images/play.png";

  @override
  PageType get type => PageType.library;

  @override
  bool hasButton(String? pageName) => false;

  @override
  AbstractPageState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends AbstractPageState<LibraryPage> {
  static const String _kFortnite1241Artwork = "assets/images/fortnite_12_41.jpg";
  final GameController _gameController = Get.find<GameController>();

  @override
  List<Widget> get settings => const [];

  @override
  Widget? get button => null;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(context),
        const SizedBox(height: 20),
        Expanded(
          child: Obx(() {
            final versions = _gameController.versions.value;
            if (versions.isEmpty) {
              return _buildEmptyState(context);
            }

            final selectedVersion = _gameController.selectedVersion.value;
            return LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 560
                    ? 1
                    : constraints.maxWidth < 820
                        ? 2
                        : 3;
                return GridView.builder(
                  padding: const EdgeInsets.only(bottom: 12),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 148,
                  ),
                  itemCount: versions.length,
                  itemBuilder: (context, index) {
                    final version = versions[index];
                    return _buildVersionCard(
                      context,
                      version,
                      version == selectedVersion,
                    );
                  },
                );
              },
            );
          }),
        ),
        Obx(() {
          if (!_gameController.hasVersions) {
            return const SizedBox.shrink();
          }

          return ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: LaunchButton(
              startLabel: translations.launchFortnite,
              stopLabel: translations.closeFortnite,
              host: false,
            ),
          );
        }),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              translations.libraryDescription,
              style: FluentTheme.of(context).typography.body,
            ),
          ),
          const SizedBox(width: 12),
          Button(
            onPressed: () => VersionSelector.openImportDialog(null),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(FluentIcons.add_24_regular, size: 16),
                const SizedBox(width: 6),
                Text(translations.addVersion),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Button(
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.all(
                FluentTheme.of(context).accentColor,
              ),
            ),
            onPressed: VersionSelector.openDownloadDialog,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(FluentIcons.arrow_download_24_regular, size: 16),
                const SizedBox(width: 6),
                Text(translations.downloadVersion),
              ],
            ),
          ),
        ],
      );

  Widget _buildEmptyState(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                FluentIcons.folder_24_regular,
                size: 44,
                color: FluentTheme.of(context).accentColor,
              ),
              const SizedBox(height: 16),
              Text(
                translations.libraryEmptyTitle,
                textAlign: TextAlign.center,
                style: FluentTheme.of(context).typography.subtitle,
              ),
              const SizedBox(height: 8),
              Text(
                translations.libraryEmptyDescription,
                textAlign: TextAlign.center,
                style: FluentTheme.of(context).typography.body,
              ),
            ],
          ),
        ),
      );

  Widget _buildVersionCard(
    BuildContext context,
    GameVersion version,
    bool selected,
  ) {
    final theme = FluentTheme.of(context);
    final featured = "${version.name} ${version.gameVersion}"
        .toLowerCase()
        .contains("12.41");
    return HoverButton(
      onPressed: () => _gameController.selectedVersion.value = version,
      builder: (context, states) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: featured
              ? null
              : ButtonThemeData.uncheckedInputColor(
                  theme,
                  states,
                  transparentWhenNone: true,
                ),
          image: featured
              ? const DecorationImage(
                  image: AssetImage(_kFortnite1241Artwork),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                    Color(0x99000000),
                    BlendMode.darken,
                  ),
                )
              : null,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? theme.accentColor
                : Colors.grey.withOpacity(0.25),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  FluentIcons.folder_24_regular,
                  color: selected ? theme.accentColor : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    version.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: () => _deleteVersion(version),
                  icon: const Icon(
                    FluentIcons.delete_24_regular,
                    size: 18,
                  ),
                ),
                if (selected)
                  Icon(
                    FluentIcons.checkmark_circle_24_filled,
                    color: theme.accentColor,
                    size: 18,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              translations.libraryVersion(version.gameVersion),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.typography.body,
            ),
            const Spacer(),
            Text(
              version.location.path,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.typography.caption,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteVersion(GameVersion version) async {
    if (_gameController.started.value) {
      showRebootInfoBar(
        "Close Fortnite before deleting an installed version.",
        severity: InfoBarSeverity.warning,
      );
      return;
    }

    final confirmed = await showRebootDialog<bool>(
      builder: (context) => ContentDialog(
        title: const Text("Delete download?"),
        content: Text(
          "This will permanently delete ${version.name} (${version.gameVersion}) "
          "and its files from ${version.location.path}.",
        ),
        actions: [
          DialogButton(
            type: ButtonType.secondary,
            text: "Cancel",
            onTap: () => Navigator.of(context).pop(false),
          ),
          DialogButton(
            type: ButtonType.primary,
            text: "Delete download",
            onTap: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    if (await version.location.exists() && !await delete(version.location)) {
      showRebootInfoBar(
        "Could not delete ${version.location.path}. The download remains in your library.",
        severity: InfoBarSeverity.error,
      );
      return;
    }

    _gameController.removeVersion(version);
    showRebootInfoBar("${version.name} was deleted.");
  }
}
