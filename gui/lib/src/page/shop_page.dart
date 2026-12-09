import 'package:fluent_ui/fluent_ui.dart' hide FluentIcons;
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:get/get.dart';
import 'package:reboot_common/common.dart';
import 'package:reboot_launcher/src/controller/backend_controller.dart';
import 'package:reboot_launcher/src/controller/shop_controller.dart';
import 'package:reboot_launcher/src/pager/abstract_page.dart';
import 'package:reboot_launcher/src/pager/page_type.dart';

class ShopPage extends AbstractPage {
  const ShopPage({Key? key}) : super(key: key);

  @override
  String get name => "Shop";

  @override
  String get iconAsset => "assets/images/shop.png";

  @override
  PageType get type => PageType.shop;

  @override
  bool hasButton(String? pageName) => false;

  @override
  AbstractPageState<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends AbstractPageState<ShopPage> {
  final ShopController _shopController = Get.find<ShopController>();

  @override
  void initState() {
    super.initState();
    _shopController.load();
  }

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
        Text(
          "12.41 Item Shop",
          style: FluentTheme.of(context).typography.subtitle,
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Obx(() {
            if (_shopController.loading.value) {
              return const Center(child: ProgressRing());
            }

            final error = _shopController.error.value;
            if (error != null) {
              return Center(
                child: Text(error, style: TextStyle(color: Colors.red)),
              );
            }

            final entries = _shopController.slots
                .where((slot) => slot.itemIds.text.trim().isNotEmpty)
                .toList();
            if (entries.isEmpty) {
              return const Center(
                child: Text("The embedded shop is empty. Add items from Host settings."),
              );
            }

            return LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 560 ? 1 : 2;
                return GridView.builder(
                  padding: const EdgeInsets.only(bottom: 12),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 250,
                  ),
                  itemCount: entries.length,
                  itemBuilder: (context, index) =>
                      _ShopItemCard(slot: entries[index]),
                );
              },
            );
          }),
        ),
      ],
    );
  }
}

class _ShopItemCard extends StatelessWidget {
  final ShopSlot slot;

  const _ShopItemCard({required this.slot});

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final ids = slot.itemIds.text.trim();
    final name = slot.displayName.text.trim();
    final imageUrl = slot.imageUrl.text.trim();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF1A171D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x33FF4F9A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 145,
            child: imageUrl.isEmpty
                ? _imagePlaceholder(theme)
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        _imagePlaceholder(theme),
                  ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          slot.key.startsWith("daily") ? "DAILY" : "FEATURED",
                          style: TextStyle(
                            color: theme.accentColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          name.isEmpty ? ids : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (name.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            ids,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.typography.caption,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "${slot.price.text} V-Bucks",
                    style: TextStyle(
                      color: theme.accentColor,
                      fontWeight: FontWeight.w700,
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

  Widget _imagePlaceholder(FluentThemeData theme) => ColoredBox(
        color: const Color(0xFF242027),
        child: Center(
          child: Icon(
            FluentIcons.shopping_bag_24_regular,
            color: theme.accentColor,
            size: 40,
          ),
        ),
      );
}

class ShopEditor extends StatefulWidget {
  const ShopEditor({super.key});

  @override
  State<ShopEditor> createState() => _ShopEditorState();
}

class _ShopEditorState extends State<ShopEditor> {
  final ShopController _shopController = Get.find<ShopController>();
  final BackendController _backendController = Get.find<BackendController>();

  @override
  void initState() {
    super.initState();
    _shopController.load();
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        if (_shopController.loading.value) {
          return const Center(child: ProgressRing());
        }

        final error = _shopController.error.value;
        if (error != null) {
          return Text(error, style: TextStyle(color: Colors.red));
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "Edit the embedded shop here. Changes appear in this tab and in the local backend.",
            ),
            const SizedBox(height: 12),
            for (final slot in _shopController.slots) ...[
              Text(
                slot.key.toUpperCase(),
                style: TextStyle(
                  color: FluentTheme.of(context).accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              InfoLabel(
                label: "Item IDs (comma-separated)",
                child: TextFormBox(
                  controller: slot.itemIds,
                  onChanged: (_) => _shopController.markChanged(),
                ),
              ),
              const SizedBox(height: 6),
              InfoLabel(
                label: "Display name",
                child: TextFormBox(
                  controller: slot.displayName,
                  onChanged: (_) => _shopController.markChanged(),
                ),
              ),
              const SizedBox(height: 6),
              InfoLabel(
                label: "Image URL (optional)",
                child: TextFormBox(
                  controller: slot.imageUrl,
                  onChanged: (_) => _shopController.markChanged(),
                ),
              ),
              const SizedBox(height: 6),
              InfoLabel(
                label: "Price in V-Bucks",
                child: TextFormBox(
                  controller: slot.price,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => _shopController.markChanged(),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Obx(() {
              final embedded =
                  _backendController.type.value == AuthBackendType.embedded;
              return Button(
                onPressed: embedded && !_shopController.saving.value
                    ? _shopController.save
                    : null,
                child: Text(
                  !embedded
                      ? "Select the embedded backend to edit its shop"
                      : _shopController.saving.value
                          ? "Saving..."
                          : _shopController.saved.value
                              ? "Saved"
                              : "Save shop",
                ),
              );
            }),
            if (_shopController.error.value != null) ...[
              const SizedBox(height: 8),
              Text(
                _shopController.error.value!,
                style: TextStyle(color: Colors.red),
              ),
            ],
          ],
        );
      });
}
