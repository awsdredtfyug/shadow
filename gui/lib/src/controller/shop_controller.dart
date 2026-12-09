import 'dart:convert';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:get/get.dart';
import 'package:reboot_common/common.dart';
import 'package:reboot_launcher/src/controller/backend_controller.dart';

class ShopSlot {
  final String key;
  final TextEditingController itemIds;
  final TextEditingController displayName;
  final TextEditingController imageUrl;
  final TextEditingController price;

  ShopSlot({
    required this.key,
    required String itemIds,
    required String displayName,
    required String imageUrl,
    required String price,
  })  : itemIds = TextEditingController(text: itemIds),
        displayName = TextEditingController(text: displayName),
        imageUrl = TextEditingController(text: imageUrl),
        price = TextEditingController(text: price);

  factory ShopSlot.fromJson(String key, dynamic json) {
    if (json is! Map) {
      throw FormatException("Invalid shop slot: $key");
    }

    final grants = json["itemGrants"];
    if (grants is! List || grants.any((grant) => grant is! String)) {
      throw FormatException("Invalid item list in shop slot: $key");
    }

    final price = json["price"];
    if (price is! num) {
      throw FormatException("Invalid price in shop slot: $key");
    }

    return ShopSlot(
      key: key,
      itemIds: grants.join(", "),
      displayName: json["displayName"]?.toString() ?? "",
      imageUrl: json["imageUrl"]?.toString() ?? "",
      price: price.toInt().toString(),
    );
  }
}

class ShopController extends GetxController {
  static const List<String> _slotKeys = [
    "daily1",
    "daily2",
    "daily3",
    "daily4",
    "daily5",
    "daily6",
    "featured1",
    "featured2",
  ];

  final RxList<ShopSlot> slots = <ShopSlot>[].obs;
  final RxBool loading = false.obs;
  final RxBool saving = false.obs;
  final RxBool loaded = false.obs;
  final RxBool saved = false.obs;
  final RxnString error = RxnString();

  File get _configFile =>
      File("${backendDirectory.path}\\Config\\catalog_config.json");

  Future<void> load() async {
    if (loaded.value || loading.value) {
      return;
    }

    loading.value = true;
    error.value = null;
    try {
      final decoded = jsonDecode(await _configFile.readAsString());
      if (decoded is! Map) {
        throw const FormatException("Shop configuration must be a JSON object");
      }

      final config = Map<String, dynamic>.from(decoded);
      slots.assignAll(
        _slotKeys.map((key) => ShopSlot.fromJson(key, config[key])),
      );
      loaded.value = true;
    } catch (exception) {
      error.value = "Could not load the local shop configuration: $exception";
    } finally {
      loading.value = false;
    }
  }

  void markChanged() {
    saved.value = false;
  }

  Future<void> save() async {
    if (saving.value) {
      return;
    }

    saving.value = true;
    error.value = null;
    saved.value = false;
    try {
      if (Get.find<BackendController>().type.value != AuthBackendType.embedded) {
        throw StateError("Shop editing requires the embedded backend");
      }

      final decoded = jsonDecode(await _configFile.readAsString());
      if (decoded is! Map) {
        throw const FormatException("Shop configuration must be a JSON object");
      }

      final config = Map<String, dynamic>.from(decoded);
      for (final slot in slots) {
        final price = int.tryParse(slot.price.text.trim());
        if (price == null || price < 0) {
          throw FormatException("Enter a non-negative whole-number price for ${slot.key}");
        }

        final imageUrl = slot.imageUrl.text.trim();
        if (imageUrl.isNotEmpty) {
          final uri = Uri.tryParse(imageUrl);
          if (uri == null
              || !{"http", "https"}.contains(uri.scheme)
              || uri.host.isEmpty) {
            throw FormatException("Enter a valid HTTP or HTTPS image URL for ${slot.key}");
          }
        }

        final grants = slot.itemIds.text
            .split(",")
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .toList();
        final existing = config[slot.key];
        final slotConfig = existing is Map
            ? Map<String, dynamic>.from(existing)
            : <String, dynamic>{};
        slotConfig["itemGrants"] = grants;
        slotConfig["price"] = price;
        slotConfig["displayName"] = slot.displayName.text.trim();
        slotConfig["imageUrl"] = imageUrl;
        config[slot.key] = slotConfig;
      }

      await _configFile.writeAsString(
        const JsonEncoder.withIndent("  ").convert(config),
        flush: true,
      );
      slots.refresh();
      saved.value = true;
    } catch (exception) {
      error.value = "Could not save the local shop configuration: $exception";
    } finally {
      saving.value = false;
    }
  }
}
