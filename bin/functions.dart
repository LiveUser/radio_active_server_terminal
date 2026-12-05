import 'dart:convert';
import 'package:objective_db/objective_db.dart';
import 'package:ham_contest_parser/ham_contest_parser.dart';
import 'package:dating/dating.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

String _dbPath() => "./database";

/// Returns an empty list instead of throwing when [key] does not exist
/// (or the underlying read fails) on [object].
List<DbObject> _selectMultipleOrEmpty(DbObject object, String key) {
  try {
    return object.selectMultiple(key: key);
  } catch (_) {
    return [];
  }
}

/// Parses a required date field, throwing a clear message when the key is
/// missing or not a valid date instead of a raw DateTime.parse error.
DateTime _requireDate(Map<String, dynamic> view, String key) {
  final DateTime? parsed = DateTime.tryParse(view[key]?.toString() ?? "");
  if (parsed == null) {
    throw "Contest is missing a valid '$key' date";
  }
  return parsed;
}

/// Shared submission-window check for createEntry/updateEntry/importFiles.
Future<void> _assertSubmissionOpen(DbObject contest) async {
  final Map<String, dynamic> view = contest.view();
  final DateTime from = _requireDate(view, "from");
  final DateTime to = _requireDate(view, "to");
  final DateTime now = DateTime.now().toUtc();
  if (!now.isInRange(from: from, to: to, onlyCheckDate: true)) {
    throw "Outside contest submission window";
  }
}

/// Encodes a `{String: num}` scoring map to a JSON string.
///
/// Stored as a JSON string rather than a nested `Map` because `objective_db`
/// doesn't reliably round-trip nested maps on a DbObject. Strings are
/// primitives and always survive the round-trip.
///
/// Throws a descriptive error when the input is empty, has empty keys, or
/// contains non-numeric values — so a malformed payload from the client
/// fails loudly instead of silently persisting garbage.
String _encodeNumMap(Map<String, dynamic> input, String label) {
  if (input.isEmpty) {
    throw "$label cannot be empty";
  }
  final normalized = <String, num>{};
  for (final entry in input.entries) {
    final String key = entry.key.trim();
    if (key.isEmpty) {
      throw "$label contains an empty key";
    }
    final num? value = entry.value is num
        ? entry.value as num
        : num.tryParse(entry.value?.toString() ?? "");
    if (value == null) {
      throw "$label['$key'] is not numeric: ${entry.value}";
    }
    normalized[key] = value;
  }
  return jsonEncode(normalized);
}

/// Decodes a stored scoring map back to `{String: num}`.
///
/// Handles both the current JSON-string format and the legacy `Map` format,
/// plus `null` / unparseable data (returns an empty map so the client's
/// `_readNumMap` can fall back to defaults).
Map<String, num> _decodeNumMap(dynamic raw) {
  dynamic decoded = raw;

  // New format: JSON string.
  if (raw is String) {
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return {};
    }
  }

  // Legacy / future format: a Map. Normalize keys and value types.
  if (decoded is Map) {
    final result = <String, num>{};
    decoded.forEach((key, value) {
      final num? n = value is num
          ? value
          : num.tryParse(value?.toString() ?? "");
      if (n != null) result[key.toString()] = n;
    });
    return result;
  }

  return {};
}

// ---------------------------------------------------------------------------
// Auth
// ---------------------------------------------------------------------------

Future<bool> credentialsAreValid({
  required String password,
}) async {
  try {
    final Entry entry = Entry(dbPath: _dbPath());
    final Map<String, dynamic> entryContent = entry.select().view();
    final dynamic stored = entryContent["adminPassword"];
    if (stored is! String) {
      return password == "radio_active";
    }
    return stored == password;
  } catch (_) {
    return password == "radio_active";
  }
}

Future<String> updateAdminPassword({
  required String currentPassword,
  required String newPassword,
}) async {
  if (await credentialsAreValid(password: currentPassword)) {
    final Entry entry = Entry(dbPath: _dbPath());
    entry.select().insert(key: "adminPassword", value: newPassword);
    return "Password updated successfully";
  } else {
    throw "Invalid credentials";
  }
}

// ---------------------------------------------------------------------------
// Contests
// ---------------------------------------------------------------------------

Future<String> addContest({
  required String password,
  required String contestName,
  required DateTime from,
  required DateTime to,
  required int toleranceInMinutes,
  required String rules,
  required String description,
  required Map<String, dynamic> rubric,
  required Map<String, dynamic> multipliers,
}) async {
  if (await credentialsAreValid(password: password)) {
    // Validate and encode before touching the database so a bad payload
    // doesn't leave a half-written contest behind.
    final String encodedRubric = _encodeNumMap(rubric, "Rubric");
    final String encodedMultipliers =
        _encodeNumMap(multipliers, "Multipliers");

    final Entry entry = Entry(dbPath: _dbPath());
    entry.select().insert(
      key: "contests",
      value: [
        {
          "contestName": contestName,
          "from": from.toUtc().toString(),
          "to": to.toUtc().toString(),
          "toleranceInMinutes": toleranceInMinutes,
          "rules": rules,
          "description": description,
          "rubric": encodedRubric,
          "multipliers": encodedMultipliers,
        }
      ],
    );
    return "Contest added successfully";
  } else {
    throw "Invalid credentials";
  }
}

Future<String> updateContest({
  required String password,
  required String uuid,
  required String contestName,
  required DateTime from,
  required DateTime to,
  required int toleranceInMinutes,
  required String rules,
  required String description,
  required Map<String, dynamic> rubric,
  required Map<String, dynamic> multipliers,
}) async {
  if (await credentialsAreValid(password: password)) {
    final String encodedRubric = _encodeNumMap(rubric, "Rubric");
    final String encodedMultipliers =
        _encodeNumMap(multipliers, "Multipliers");

    final DbObject contest = DbObject(
      uuid: uuid,
      dbPath: _dbPath(),
      cipherKeys: null,
    );
    contest.insert(key: "contestName", value: contestName);
    contest.insert(key: "from", value: from.toUtc().toString());
    contest.insert(key: "to", value: to.toUtc().toString());
    contest.insert(key: "toleranceInMinutes", value: toleranceInMinutes);
    contest.insert(key: "rules", value: rules);
    contest.insert(key: "description", value: description);
    // delete-then-insert is required to replace an existing key on a DbObject.
    contest.deleteKey(key: "rubric");
    contest.insert(key: "rubric", value: encodedRubric);
    contest.deleteKey(key: "multipliers");
    contest.insert(key: "multipliers", value: encodedMultipliers);
    return "Contest updated successfully";
  } else {
    throw "Invalid credentials";
  }
}

Future<String> deleteContest({
  required String password,
  required String uuid,
}) async {
  if (await credentialsAreValid(password: password)) {
    final Entry entry = Entry(dbPath: _dbPath());
    entry.select().delete(key: "contests", uuid: uuid);
    return "Contest deleted successfully";
  } else {
    throw "Invalid credentials";
  }
}

Future<List<Map<String, dynamic>>> getContests() async {
  try {
    final Entry entry = Entry(dbPath: _dbPath());
    final List<DbObject> contestObjects =
        entry.select().selectMultiple(key: "contests");
    return contestObjects.map((o) {
      final view = o.view();
      // Decode the stored JSON strings back into maps so callers see the
      // same shape they always have.
      view["rubric"] = _decodeNumMap(view["rubric"]);
      view["multipliers"] = _decodeNumMap(view["multipliers"]);
      return view;
    }).toList();
  } catch (_) {
    return [];
  }
}

// ---------------------------------------------------------------------------
// Entries
// ---------------------------------------------------------------------------

Future<List<Map<String, dynamic>>> getUserEntries({
  required String contestUUID,
  required String callSign,
}) async {
  try {
    final DbObject contest = DbObject(
      uuid: contestUUID,
      dbPath: _dbPath(),
      cipherKeys: null,
    );
    final List<DbObject> contestants =
        _selectMultipleOrEmpty(contest, "contestants");
    for (final DbObject contestant in contestants) {
      final Map<String, dynamic> content = contestant.view();
      if (content["callSign"] == callSign) {
        final List<DbObject> entryObjects =
            _selectMultipleOrEmpty(contestant, "entries");
        return entryObjects.map((e) => e.view()).toList();
      }
    }
    return [];
  } catch (_) {
    return [];
  }
}

Future<String> importFiles({
  required String contestUUID,
  required String callSign,
  required String fileString,
}) async {
  final DbObject contest = DbObject(
    uuid: contestUUID,
    dbPath: _dbPath(),
    cipherKeys: null,
  );
  await _assertSubmissionOpen(contest);

  final List<Map<String, dynamic>> entries = [];
  final List<HamContestEntry> parsedEntries = parseAdif(fileString);
  parsedEntries.addAll(parseCabrillo(fileString));

  final List<Map<String, dynamic>> storedEntries =
      await getUserEntries(contestUUID: contestUUID, callSign: callSign);

  for (final HamContestEntry newEntry in parsedEntries) {
    final Map<String, dynamic>? validated = _tryValidateParsedEntry(newEntry);
    if (validated == null) continue;

    bool duplicate = false;
    for (final Map<String, dynamic> storedEntry in storedEntries) {
      if (storedEntry["callSign"] == validated["callSign"]) {
        duplicate = true;
        break;
      }
    }
    if (!duplicate) {
      entries.add(validated);
    }
  }

  if (entries.isEmpty) {
    return "No new entries to add";
  }

  final List<DbObject> contestants =
      _selectMultipleOrEmpty(contest, "contestants");
  DbObject? existingContestant;
  for (final DbObject contestant in contestants) {
    if (contestant.view()["callSign"] == callSign) {
      existingContestant = contestant;
      break;
    }
  }

  if (existingContestant != null) {
    existingContestant.insert(key: "entries", value: entries);
  } else {
    contest.insert(
      key: "contestants",
      value: [
        {
          "callSign": callSign,
          "entries": entries,
        }
      ],
    );
  }
  return "Entries added";
}

Map<String, dynamic>? _tryValidateParsedEntry(HamContestEntry e) {
  try {
    return {
      "callSign": e.callSign,
      "dateTime": e.dateTime.toString(),
      "band": e.band,
      "mode": e.mode,
      "frequency": e.frequency,
    };
  } catch (_) {
    return null;
  }
}

Future<String> createEntry({
  required String contestUUID,
  required String callSign,
  required Map<String, dynamic> newEntry,
}) async {
  final DbObject contest = DbObject(
    uuid: contestUUID,
    dbPath: _dbPath(),
    cipherKeys: null,
  );
  await _assertSubmissionOpen(contest);

  final Map<String, dynamic> validated = newEntry;

  final List<Map<String, dynamic>> storedEntries =
      await getUserEntries(contestUUID: contestUUID, callSign: callSign);
  for (final Map<String, dynamic> storedEntry in storedEntries) {
    if (storedEntry["callSign"] == validated["callSign"]) {
      throw "Duplicate entry";
    }
  }

  final List<DbObject> contestants =
      _selectMultipleOrEmpty(contest, "contestants");
  DbObject? existingContestant;
  for (final DbObject contestant in contestants) {
    if (contestant.view()["callSign"] == callSign) {
      existingContestant = contestant;
      break;
    }
  }

  if (existingContestant != null) {
    existingContestant.insert(key: "entries", value: [validated]);
  } else {
    contest.insert(
      key: "contestants",
      value: [
        {
          "callSign": callSign,
          "entries": [validated],
        }
      ],
    );
  }
  return "Entry added";
}

Future<String> updateEntry({
  required String entryUUID,
  required String contestUUID,
  required Map<String, dynamic> updatedEntry,
}) async {
  final DbObject contest = DbObject(
    uuid: contestUUID,
    dbPath: _dbPath(),
    cipherKeys: null,
  );
  await _assertSubmissionOpen(contest);

  final Map<String, dynamic> validated = updatedEntry;

  final DbObject entry = DbObject(
    uuid: entryUUID,
    dbPath: _dbPath(),
    cipherKeys: null,
  );
  entry.insert(key: "callSign", value: validated["callSign"]);
  entry.insert(key: "dateTime", value: validated["dateTime"]);
  entry.insert(key: "band", value: validated["band"]);
  entry.insert(key: "mode", value: validated["mode"]);
  entry.insert(key: "frequency", value: validated["frequency"]);
  return "Entry updated successfully";
}

// ---------------------------------------------------------------------------
// Records
// ---------------------------------------------------------------------------

Future<Map<String, dynamic>> fetchAllRecords({
  required String contestUUID,
}) async {
  final DbObject contestObject = DbObject(
    uuid: contestUUID,
    dbPath: _dbPath(),
    cipherKeys: null,
  );
  final Map<String, dynamic> contest = contestObject.view();

  // Decode stored JSON strings back into maps so callers (and ultimately the
  // client) see the same shape they always have.
  contest["rubric"] = _decodeNumMap(contest["rubric"]);
  contest["multipliers"] = _decodeNumMap(contest["multipliers"]);

  final List<DbObject> contestantsObjects =
      _selectMultipleOrEmpty(contestObject, "contestants");

  contest["contestants"] = <Map<String, dynamic>>[];
  for (final DbObject contestantObject in contestantsObjects) {
    final Map<String, dynamic> contestant = contestantObject.view();
    contestant["entries"] = <Map<String, dynamic>>[];
    final List<DbObject> entries =
        _selectMultipleOrEmpty(contestantObject, "entries");
    for (final DbObject entry in entries) {
      (contestant["entries"] as List).add(entry.view());
    }
    (contest["contestants"] as List).add(contestant);
  }
  return contest;
}