import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path/path.dart' as path;
import 'package:reboot_common/common.dart';
import 'package:reboot_launcher/main.dart';
import 'package:version/version.dart';

class GameController extends GetxController {
  static const String storageName = "v3_game_storage";

  late final GetStorage? _storage;
  late final TextEditingController username;
  late final TextEditingController password;
  late final TextEditingController customLaunchArgs;
  late final RxBool confirmEditOnRelease;
  late final TextEditingController doubleEditKey;
  late final TextEditingController doubleEditSecondKey;
  late final Rx<List<GameVersion>> versions;
  late final Rxn<GameVersion> selectedVersion;
  late final RxBool started;
  late final Rxn<GameInstance> instance;
  
  GameController() {
    _storage = appWithNoStorage ? null : GetStorage(storageName);
    Iterable decodedVersionsJson = jsonDecode(_storage?.read("versions") ?? "[]");
    final decodedVersions = decodedVersionsJson
        .map((entry) => GameVersion.fromJson(entry))
        .toList();
    versions = Rx(decodedVersions);
    versions.listen((data) => _saveVersions());
    final decodedSelectedVersionName = _storage?.read("version");
    selectedVersion = Rxn(decodedVersions.firstWhereOrNull((element) => element.name == decodedSelectedVersionName));
    selectedVersion.listen((version) => _storage?.write("version", version?.name));
    username = TextEditingController(
        text: _storage?.read("username") ?? kDefaultPlayerName);
    username.addListener(() => _storage?.write("username", username.text));
    password = TextEditingController(text: _storage?.read("password") ?? "");
    password.addListener(() => _storage?.write("password", password.text));
    customLaunchArgs = TextEditingController(text: _storage?.read("custom_launch_args") ?? "");
    customLaunchArgs.addListener(() => _storage?.write("custom_launch_args", customLaunchArgs.text));
    confirmEditOnRelease = RxBool(_storage?.read("confirm_edit_on_release") ?? false);
    confirmEditOnRelease.listen((value) => _storage?.write("confirm_edit_on_release", value));
    doubleEditKey = TextEditingController(text: _storage?.read("double_edit_key") ?? "");
    doubleEditKey.addListener(() => _storage?.write("double_edit_key", doubleEditKey.text));
    doubleEditSecondKey = TextEditingController(text: _storage?.read("double_edit_second_key") ?? "");
    doubleEditSecondKey.addListener(() => _storage?.write("double_edit_second_key", doubleEditSecondKey.text));
    started = RxBool(false);
    instance = Rxn();
  }

  void reset() {
    username.text = kDefaultPlayerName;
    password.text = "";
    customLaunchArgs.text = "";
    confirmEditOnRelease.value = false;
    doubleEditKey.clear();
    doubleEditSecondKey.clear();
    versions.value = [];
    selectedVersion.value = null;
    instance.value = null;
  }

  GameVersion? getVersionByName(String name) {
    name = name.trim();
    return versions.value.firstWhereOrNull((element) => element.name == name);
  }

  GameVersion? getVersionByGame(String gameVersion) {
    gameVersion = gameVersion.trim();
    final parsedGameVersion = Version.parse(gameVersion);
    return versions.value.firstWhereOrNull((element) {
      final compare = element.gameVersion.trim();
      try {
        final parsedCompare = Version.parse(compare);
        return parsedCompare.major == parsedGameVersion.major
            && parsedCompare.minor == parsedGameVersion.minor;
      } on FormatException {
        return compare == gameVersion;
      }
    });
  }

  void addVersion(GameVersion version) {
    versions.update((val) => val?.add(version));
    selectedVersion.value = version;
  }

  void removeVersion(GameVersion version) {
    final index = versions.value.indexOf(version);
    if (index == -1) {
      return;
    }

    final wasSelected = selectedVersion.value == version;
    versions.update((val) => val?.removeAt(index));
    if (!wasSelected) {
      return;
    }

    if (hasNoVersions) {
      selectedVersion.value = null;
    } else {
      selectedVersion.value = versions.value.elementAt(max(0, index - 1));
    }
  }

  Future<void> _saveVersions() async {
    var serialized = jsonEncode(versions.value.map((entry) => entry.toJson()).toList());
    await _storage?.write("versions", serialized);
  }

  Future<void> applyGameplaySettings() async {
    final firstKey = doubleEditKey.text.trim();
    final secondKey = doubleEditSecondKey.text.trim();
    if (firstKey.isNotEmpty != secondKey.isNotEmpty) {
      throw const FormatException("Enter both double-edit keys or leave both empty");
    }

    for (final key in [firstKey, secondKey]) {
      if (key.isNotEmpty && !RegExp(r"^[A-Za-z0-9_]+$").hasMatch(key)) {
        throw const FormatException(
          "Use Unreal key names such as F, E, or LeftMouseButton",
        );
      }
    }

    final localAppData = Platform.environment["LOCALAPPDATA"];
    if (localAppData == null || localAppData.isEmpty) {
      throw StateError("Cannot locate the Fortnite user settings directory");
    }

    final configDirectory = Directory(path.join(
      localAppData,
      "FortniteGame",
      "Saved",
      "Config",
      "WindowsClient",
    ));
    final gameSettingsFile = File(
      path.join(configDirectory.path, "GameUserSettings.ini"),
    );
    await _setIniValue(
      gameSettingsFile,
      "[/Script/FortniteGame.FortGameUserSettings]",
      "bConfirmEditOnRelease",
      confirmEditOnRelease.value.toString(),
    );

    final inputFile = File(path.join(configDirectory.path, "Input.ini"));
    var input = await inputFile.exists() ? await inputFile.readAsString() : "";
    const beginMarker = "; Reboot Launcher edit bindings begin";
    const endMarker = "; Reboot Launcher edit bindings end";
    final beginIndex = input.indexOf(beginMarker);
    final endIndex = beginIndex == -1
        ? -1
        : input.indexOf(endMarker, beginIndex + beginMarker.length);
    if ((beginIndex == -1) != (input.indexOf(endMarker) == -1)
        || (beginIndex != -1 && endIndex == -1)) {
      throw const FormatException(
        "The launcher-managed edit bindings in Input.ini are incomplete",
      );
    }
    if (beginIndex != -1) {
      final blockStart = input.lastIndexOf("\n", beginIndex) + 1;
      var blockEnd = endIndex + endMarker.length;
      if (input.startsWith("\r\n", blockEnd)) {
        blockEnd += 2;
      } else if (input.startsWith("\n", blockEnd)) {
        blockEnd++;
      }
      input = input.replaceRange(blockStart, blockEnd, "");
    }
    if (firstKey.isNotEmpty) {
      final separator = input.isEmpty || input.endsWith("\n") ? "" : "\n";
      input = "$input${separator}[/Script/Engine.InputSettings]\n"
          "$beginMarker\n"
          "+ActionMappings=(ActionName=\"BuildingEdit\",Key=$firstKey)\n"
          "+ActionMappings=(ActionName=\"BuildingEdit\",Key=$secondKey)\n"
          "$endMarker\n";
    }
    await inputFile.parent.create(recursive: true);
    await inputFile.writeAsString(input, flush: true);
  }

  Future<void> _setIniValue(
    File file,
    String section,
    String key,
    String value,
  ) async {
    await file.parent.create(recursive: true);
    final contents = await file.exists() ? await file.readAsString() : "";
    final lines = contents.split(RegExp(r"\r?\n"));
    if (contents.isEmpty) {
      lines.clear();
    }

    final sectionIndex = lines.indexWhere((line) => line.trim() == section);
    if (sectionIndex == -1) {
      if (lines.isNotEmpty && lines.last.isNotEmpty) {
        lines.add("");
      }
      lines
        ..add(section)
        ..add("$key=$value");
    } else {
      var sectionEnd = lines.length;
      for (var index = sectionIndex + 1; index < lines.length; index++) {
        if (lines[index].trimLeft().startsWith("[")) {
          sectionEnd = index;
          break;
        }
      }

      final relativeKeyIndex = lines
          .sublist(sectionIndex + 1, sectionEnd)
          .indexWhere((line) => RegExp(
                "^\\s*${RegExp.escape(key)}\\s*=",
              ).hasMatch(line));
      if (relativeKeyIndex == -1) {
        lines.insert(sectionEnd, "$key=$value");
      } else {
        final keyIndex = sectionIndex + 1 + relativeKeyIndex;
        lines[keyIndex] = "$key=$value";
      }
    }

    await file.writeAsString(
      lines.join(Platform.isWindows ? "\r\n" : "\n"),
      flush: true,
    );
  }

  bool get hasVersions => versions.value.isNotEmpty;

  bool get hasNoVersions => versions.value.isEmpty;

  void updateVersion(GameVersion version, Function(GameVersion) function) => versions.update((val) => function(version));
}
