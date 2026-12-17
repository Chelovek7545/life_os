import 'dart:convert';

class SyncAnnualFocus {
  const SyncAnnualFocus(this.year, this.goalIds);

  final int year;
  final List<String> goalIds;
  String get id => year.toString();

  String encode() => jsonEncode({'year': year, 'goalIds': goalIds});

  static SyncAnnualFocus decode(String payload) {
    if (jsonDecode(payload)
        case {'year': final int year, 'goalIds': final List ids}
        when year >= 1 &&
            year <= 9999 &&
            ids.length <= 3 &&
            ids.every((id) => id is String && id.isNotEmpty) &&
            ids.toSet().length == ids.length) {
      return SyncAnnualFocus(year, List<String>.unmodifiable(ids));
    }
    throw const FormatException('Invalid annual focus selection.');
  }
}
