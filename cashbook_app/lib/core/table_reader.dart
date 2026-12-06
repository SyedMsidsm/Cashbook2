import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

/// Reading a spreadsheet file he picks: **.xlsx** and **.csv**. A small zip,
/// XML and CSV reader of our own (copied from the shop app, where it read his
/// old file). It only READS values; it never runs formulas or macros.

/// One sheet: every row is a list of text cells (numbers as plain text, e.g.
/// "58.5"), empty cells are "". Rows keep their position (a blank row is an
/// empty list) so a header that is not on row 1 can still be found.
class TableSheet {
  const TableSheet({
    required this.name,
    required this.rows,
    this.hidden = false,
  });
  final String name;
  final List<List<String>> rows;
  final bool hidden;

  int get columnCount =>
      rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
  bool get isEmpty => rows.every((r) => r.every((c) => c.trim().isEmpty));
}

enum TableProblem {
  /// An old .xls file (or a password-protected one): save it as .xlsx or CSV.
  oldFormat,

  /// Not a spreadsheet we can read.
  notASpreadsheet,

  /// Damaged or unreadable.
  unreadable,

  /// Far too big for a phone.
  tooBig,
}

class TableFormatException implements Exception {
  const TableFormatException(this.problem, [this.detail = '']);
  final TableProblem problem;
  final String detail;
  @override
  String toString() =>
      'TableFormatException(${problem.name}${detail.isEmpty ? '' : ': $detail'})';
}

const _maxRows = 200000;
const _maxCols = 500;
const _maxEntryBytes = 100 * 1024 * 1024;

/// Reads a picked file by what is inside it (and its name for .csv / .txt).
List<TableSheet> readTableFile(Uint8List bytes, String fileName) {
  if (bytes.isEmpty) {
    throw const TableFormatException(TableProblem.unreadable, 'empty file');
  }
  if (bytes.length >= 4 && bytes[0] == 0x50 && bytes[1] == 0x4B) {
    return readXlsx(bytes);
  }
  // The old Excel format (.xls) and password-protected .xlsx files are both
  // "OLE" files that start like this.
  if (bytes.length >= 8 &&
      bytes[0] == 0xD0 &&
      bytes[1] == 0xCF &&
      bytes[2] == 0x11 &&
      bytes[3] == 0xE0) {
    throw const TableFormatException(TableProblem.oldFormat);
  }
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.csv') ||
      lower.endsWith('.txt') ||
      lower.endsWith('.tsv')) {
    return readCsv(bytes);
  }
  throw const TableFormatException(TableProblem.notASpreadsheet);
}

// ====================================================================
// .xlsx
// ====================================================================

List<TableSheet> readXlsx(Uint8List bytes) {
  final zip = _Zip.open(bytes);

  // which sheets, in which order, and where they are stored
  final workbookXml = zip.text('xl/workbook.xml');
  if (workbookXml == null) {
    throw const TableFormatException(
      TableProblem.notASpreadsheet,
      'no workbook',
    );
  }
  final sheets = <({String name, String rid, bool hidden})>[];
  for (final e in _events(workbookXml)) {
    if (e is _Start && e.name == 'sheet') {
      sheets.add((
        name: e.attrs['name'] ?? 'Sheet${sheets.length + 1}',
        rid: e.attrs['id'] ?? '',
        hidden: (e.attrs['state'] ?? 'visible') != 'visible',
      ));
    }
  }
  final targets = <String, String>{};
  final rels = zip.text('xl/_rels/workbook.xml.rels');
  if (rels != null) {
    for (final e in _events(rels)) {
      if (e is _Start && e.name == 'Relationship') {
        final id = e.attrs['Id'], t = e.attrs['Target'];
        if (id != null && t != null) targets[id] = t;
      }
    }
  }

  final shared = _sharedStrings(zip.text('xl/sharedStrings.xml'));

  final out = <TableSheet>[];
  for (var i = 0; i < sheets.length; i++) {
    final s = sheets[i];
    var target = targets[s.rid];
    // without a usable relationship, fall back on the usual file name
    target ??= 'worksheets/sheet${i + 1}.xml';
    final path = target.startsWith('/') ? target.substring(1) : 'xl/$target';
    final xml = zip.text(path);
    if (xml == null) continue;
    out.add(
      TableSheet(name: s.name, rows: _sheetRows(xml, shared), hidden: s.hidden),
    );
  }
  if (out.isEmpty) {
    throw const TableFormatException(TableProblem.notASpreadsheet, 'no sheets');
  }
  return out;
}

List<String> _sharedStrings(String? xml) {
  if (xml == null) return const [];
  final list = <String>[];
  StringBuffer? cur;
  var inT = false;
  var skip = 0; // inside <rPh> (phonetic text): not part of the cell
  for (final e in _events(xml)) {
    if (e is _Start) {
      if (e.name == 'si') {
        cur = StringBuffer();
        if (e.selfClosing) {
          list.add('');
          cur = null;
        }
      } else if (e.name == 'rPh' || e.name == 'phoneticPr') {
        if (!e.selfClosing) skip++;
      } else if (e.name == 't' && cur != null && skip == 0) {
        inT = !e.selfClosing;
      }
    } else if (e is _End) {
      if (e.name == 'si' && cur != null) {
        list.add(cur.toString());
        cur = null;
      } else if (e.name == 't') {
        inT = false;
      } else if (e.name == 'rPh' || e.name == 'phoneticPr') {
        if (skip > 0) skip--;
      }
    } else if (e is _Text && inT && cur != null) {
      cur.write(_unescapeXl(e.text));
    }
  }
  return list;
}

List<List<String>> _sheetRows(String xml, List<String> shared) {
  final cells = <int, Map<int, String>>{};
  var rowNo = 0; // the row being read (1-based)
  var colNo = 0; // the next column when a cell has no reference
  // current cell
  String? type;
  int? cellCol;
  final value = StringBuffer();
  final inline = StringBuffer();
  var inV = false, inT = false, inIs = false, skipF = false;
  var inCell = false;
  var tooBig = false;

  for (final e in _events(xml)) {
    if (e is _Start) {
      switch (e.name) {
        case 'row':
          final r = int.tryParse(e.attrs['r'] ?? '');
          rowNo = r ?? rowNo + 1;
          colNo = 0;
          if (rowNo > _maxRows) tooBig = true;
        case 'c':
          inCell = true;
          type = e.attrs['t'];
          final ref = e.attrs['r'];
          final parsed = ref == null ? null : _columnOf(ref);
          cellCol = parsed ?? colNo;
          colNo = cellCol + 1;
          value.clear();
          inline.clear();
          if (e.selfClosing) inCell = false;
        case 'v':
          inV = !e.selfClosing;
        case 'is':
          inIs = !e.selfClosing;
        case 't':
          if (inIs) inT = !e.selfClosing;
        case 'f':
          skipF = !e.selfClosing;
      }
    } else if (e is _End) {
      switch (e.name) {
        case 'v':
          inV = false;
        case 'is':
          inIs = false;
        case 't':
          inT = false;
        case 'f':
          skipF = false;
        case 'c':
          if (inCell &&
              cellCol != null &&
              rowNo >= 1 &&
              !tooBig &&
              cellCol < _maxCols) {
            final text = _cellText(
              type,
              value.toString(),
              inline.toString(),
              shared,
            );
            if (text.isNotEmpty) (cells[rowNo] ??= {})[cellCol] = text;
          }
          inCell = false;
          type = null;
          cellCol = null;
      }
    } else if (e is _Text) {
      if (skipF) continue;
      if (inV) {
        value.write(e.text);
      } else if (inT) {
        inline.write(_unescapeXl(e.text));
      }
    }
  }
  if (tooBig) {
    throw const TableFormatException(TableProblem.tooBig, 'too many rows');
  }

  if (cells.isEmpty) return const [];
  final last = cells.keys.reduce((a, b) => a > b ? a : b);
  final rows = <List<String>>[];
  for (var r = 1; r <= last; r++) {
    final m = cells[r];
    if (m == null) {
      rows.add(const []);
      continue;
    }
    final width = m.keys.reduce((a, b) => a > b ? a : b) + 1;
    rows.add([for (var c = 0; c < width; c++) m[c] ?? '']);
  }
  return rows;
}

String _cellText(String? type, String v, String inline, List<String> shared) {
  switch (type) {
    case 's':
      final i = int.tryParse(v.trim());
      return i != null && i >= 0 && i < shared.length ? shared[i] : '';
    case 'inlineStr':
      return inline;
    case 'str':
      return _unescapeXl(v);
    case 'b':
      return v.trim() == '1' ? 'TRUE' : 'FALSE';
    case 'e':
      return ''; // #N/A, #DIV/0! … are not values
    case 'd':
      return v.trim();
    default:
      return _plainNumber(v.trim());
  }
}

/// Excel keeps numbers with up to 17 digits ("0.30000000000000004",
/// "8.901234567897E12"): shown as the plain number the owner typed.
String _plainNumber(String raw) {
  if (raw.isEmpty) return '';
  if (!raw.contains('.') && !raw.contains('E') && !raw.contains('e')) {
    return raw;
  }
  final d = double.tryParse(raw);
  if (d == null || d.isNaN || d.isInfinite) return raw;
  if (d.abs() >= 1e15) return raw;
  if (d == d.truncateToDouble()) return d.toInt().toString();
  var s = d.toStringAsFixed(10);
  s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return s;
}

/// "C12" -> column index 2 (null if the reference is unreadable).
int? _columnOf(String ref) {
  var n = 0;
  var any = false;
  for (final u in ref.codeUnits) {
    if (u >= 65 && u <= 90) {
      n = n * 26 + (u - 64);
      any = true;
    } else if (u >= 97 && u <= 122) {
      n = n * 26 + (u - 96);
      any = true;
    } else {
      break;
    }
  }
  return any ? n - 1 : null;
}

/// Excel writes some characters as _x000D_ (and a real "_x…_" as _x005F_x…_).
String _unescapeXl(String s) {
  if (!s.contains('_x')) return s;
  return s.replaceAllMapped(RegExp(r'_x([0-9A-Fa-f]{4})_'), (m) {
    final code = int.parse(m.group(1)!, radix: 16);
    return String.fromCharCode(code);
  });
}

// ====================================================================
// a small XML reader (only what spreadsheets use)
// ====================================================================

sealed class _Event {}

class _Start extends _Event {
  _Start(this.name, this.attrs, this.selfClosing);

  /// Without any namespace prefix: "x:row" -> "row".
  final String name;
  final Map<String, String> attrs;
  final bool selfClosing;
}

class _End extends _Event {
  _End(this.name);
  final String name;
}

class _Text extends _Event {
  _Text(this.text);
  final String text;
}

String _local(String n) {
  final i = n.indexOf(':');
  return i < 0 ? n : n.substring(i + 1);
}

final _entity = RegExp(r'&(#x[0-9A-Fa-f]+|#[0-9]+|amp|lt|gt|quot|apos);');

String _decodeEntities(String s) {
  if (!s.contains('&')) return s;
  return s.replaceAllMapped(_entity, (m) {
    final g = m.group(1)!;
    switch (g) {
      case 'amp':
        return '&';
      case 'lt':
        return '<';
      case 'gt':
        return '>';
      case 'quot':
        return '"';
      case 'apos':
        return "'";
    }
    final code = g.startsWith('#x')
        ? int.tryParse(g.substring(2), radix: 16)
        : int.tryParse(g.substring(1));
    if (code == null || code < 0 || code > 0x10FFFF) return m.group(0)!;
    return String.fromCharCode(code);
  });
}

/// Walks through the XML text and gives start tags (with attributes), end
/// tags and text. Comments, processing instructions and DOCTYPE are skipped.
Iterable<_Event> _events(String s) sync* {
  var i = 0;
  final n = s.length;
  while (i < n) {
    final lt = s.indexOf('<', i);
    if (lt < 0) {
      final t = s.substring(i);
      if (t.trim().isNotEmpty) yield _Text(_decodeEntities(t));
      return;
    }
    if (lt > i) {
      // text between tags (kept as is: spaces can matter inside <t>)
      yield _Text(_decodeEntities(s.substring(i, lt)));
    }
    if (s.startsWith('<!--', lt)) {
      final end = s.indexOf('-->', lt + 4);
      if (end < 0) return;
      i = end + 3;
    } else if (s.startsWith('<![CDATA[', lt)) {
      final end = s.indexOf(']]>', lt + 9);
      if (end < 0) return;
      yield _Text(s.substring(lt + 9, end));
      i = end + 3;
    } else if (s.startsWith('<?', lt)) {
      final end = s.indexOf('?>', lt + 2);
      if (end < 0) return;
      i = end + 2;
    } else if (s.startsWith('<!', lt)) {
      final end = s.indexOf('>', lt + 2);
      if (end < 0) return;
      i = end + 1;
    } else if (s.startsWith('</', lt)) {
      final end = s.indexOf('>', lt + 2);
      if (end < 0) return;
      yield _End(_local(s.substring(lt + 2, end).trim()));
      i = end + 1;
    } else {
      // a start tag: name, attributes, "/>" or ">"
      var j = lt + 1;
      while (j < n &&
          !_isSpace(s.codeUnitAt(j)) &&
          s[j] != '/' &&
          s[j] != '>') {
        j++;
      }
      final name = _local(s.substring(lt + 1, j));
      final attrs = <String, String>{};
      var selfClosing = false;
      while (j < n) {
        while (j < n && _isSpace(s.codeUnitAt(j))) {
          j++;
        }
        if (j >= n) return;
        if (s[j] == '>') {
          j++;
          break;
        }
        if (s[j] == '/') {
          selfClosing = true;
          j++;
          continue;
        }
        final ns = j;
        while (j < n &&
            !_isSpace(s.codeUnitAt(j)) &&
            s[j] != '=' &&
            s[j] != '>' &&
            s[j] != '/') {
          j++;
        }
        final an = _local(s.substring(ns, j));
        while (j < n && _isSpace(s.codeUnitAt(j))) {
          j++;
        }
        if (j < n && s[j] == '=') {
          j++;
          while (j < n && _isSpace(s.codeUnitAt(j))) {
            j++;
          }
          if (j < n && (s[j] == '"' || s[j] == "'")) {
            final q = s[j];
            final end = s.indexOf(q, j + 1);
            if (end < 0) return;
            // (a name seen twice, e.g. xmlns:r and r:id, keeps the first)
            attrs.putIfAbsent(
              an,
              () => _decodeEntities(s.substring(j + 1, end)),
            );
            j = end + 1;
          }
        }
      }
      i = j;
      yield _Start(name, attrs, selfClosing);
      if (selfClosing) yield _End(name);
    }
  }
}

bool _isSpace(int c) => c == 32 || c == 9 || c == 10 || c == 13;

// ====================================================================
// a zip reader (stored and deflated entries)
// ====================================================================

class _ZipEntry {
  _ZipEntry(
    this.name,
    this.method,
    this.flags,
    this.compressed,
    this.size,
    this.offset,
  );
  final String name;
  final int method;
  final int flags;
  final int compressed;
  final int size;
  final int offset;
}

class _Zip {
  _Zip._(this._bytes, this._entries);
  final Uint8List _bytes;
  final Map<String, _ZipEntry> _entries;

  static _Zip open(Uint8List b) {
    final d = ByteData.sublistView(b);
    int u16(int o) => d.getUint16(o, Endian.little);
    int u32(int o) => d.getUint32(o, Endian.little);
    try {
      // end of central directory: search from the back (a comment may follow)
      var e = b.length - 22;
      final stop = e - 65535 < 0 ? 0 : e - 65535;
      while (e >= stop && u32(e) != 0x06054b50) {
        e--;
      }
      if (e < stop) {
        throw const TableFormatException(
          TableProblem.unreadable,
          'not a zip file',
        );
      }
      final count = u16(e + 10);
      final cdOffset = u32(e + 16);
      if (count == 0xFFFF || cdOffset == 0xFFFFFFFF) {
        throw const TableFormatException(
          TableProblem.unreadable,
          'zip64 is not supported',
        );
      }
      final entries = <String, _ZipEntry>{};
      var p = cdOffset;
      for (var i = 0; i < count; i++) {
        if (u32(p) != 0x02014b50) {
          throw const TableFormatException(
            TableProblem.unreadable,
            'damaged zip',
          );
        }
        final flags = u16(p + 8);
        final method = u16(p + 10);
        final csize = u32(p + 20);
        final usize = u32(p + 24);
        final nameLen = u16(p + 28),
            extraLen = u16(p + 30),
            cmtLen = u16(p + 32);
        final local = u32(p + 42);
        final raw = b.sublist(p + 46, p + 46 + nameLen);
        final name =
            ((flags & 0x800) != 0
                    ? utf8.decode(raw, allowMalformed: true)
                    : latin1.decode(raw))
                .replaceAll('\\', '/');
        entries[name] = _ZipEntry(name, method, flags, csize, usize, local);
        p += 46 + nameLen + extraLen + cmtLen;
      }
      return _Zip._(b, entries);
    } on RangeError {
      throw const TableFormatException(TableProblem.unreadable, 'damaged zip');
    }
  }

  _ZipEntry? _find(String name) {
    final hit = _entries[name];
    if (hit != null) return hit;
    final low = name.toLowerCase();
    for (final e in _entries.values) {
      if (e.name.toLowerCase() == low) return e;
    }
    return null;
  }

  /// The text of a file in the zip, or null when there is none.
  String? text(String name) {
    final e = _find(name);
    if (e == null) return null;
    if ((e.flags & 1) != 0) {
      throw const TableFormatException(
        TableProblem.oldFormat,
        'password-protected',
      );
    }
    if (e.size > _maxEntryBytes) {
      throw const TableFormatException(
        TableProblem.tooBig,
        'a part is too big',
      );
    }
    try {
      final d = ByteData.sublistView(_bytes);
      if (d.getUint32(e.offset, Endian.little) != 0x04034b50) {
        throw const TableFormatException(
          TableProblem.unreadable,
          'damaged zip',
        );
      }
      final nameLen = d.getUint16(e.offset + 26, Endian.little);
      final extraLen = d.getUint16(e.offset + 28, Endian.little);
      final start = e.offset + 30 + nameLen + extraLen;
      final slice = _bytes.sublist(start, start + e.compressed);
      final List<int> data;
      if (e.method == 0) {
        data = slice;
      } else if (e.method == 8) {
        data = ZLibCodec(raw: true).decode(slice);
      } else {
        throw const TableFormatException(
          TableProblem.unreadable,
          'unsupported zip method',
        );
      }
      if (data.length > _maxEntryBytes) {
        throw const TableFormatException(
          TableProblem.tooBig,
          'a part is too big',
        );
      }
      var t = utf8.decode(data, allowMalformed: true);
      if (t.isNotEmpty && t.codeUnitAt(0) == 0xFEFF) t = t.substring(1);
      return t;
    } on RangeError {
      throw const TableFormatException(TableProblem.unreadable, 'damaged zip');
    } on FormatException {
      throw const TableFormatException(TableProblem.unreadable, 'damaged zip');
    }
  }
}

// ====================================================================
// .csv
// ====================================================================

/// Reads a CSV / text file. Handles a BOM, UTF-8 or the old Windows 8-bit text,
/// UTF-16 ("Unicode text" from Excel), commas / semicolons / tabs / bars,
/// quoted cells with commas, quotes ("") and line breaks inside.
List<TableSheet> readCsv(Uint8List bytes) {
  final text = _decodeText(bytes);
  final rows = parseCsv(text);
  return [TableSheet(name: 'CSV', rows: rows)];
}

String _decodeText(Uint8List b) {
  if (b.length >= 2 && b[0] == 0xFF && b[1] == 0xFE) {
    return String.fromCharCodes([
      for (var i = 2; i + 1 < b.length; i += 2) b[i] | (b[i + 1] << 8),
    ]);
  }
  if (b.length >= 2 && b[0] == 0xFE && b[1] == 0xFF) {
    return String.fromCharCodes([
      for (var i = 2; i + 1 < b.length; i += 2) (b[i] << 8) | b[i + 1],
    ]);
  }
  var start = 0;
  if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) start = 3;
  final body = start == 0 ? b : Uint8List.sublistView(b, start);
  try {
    return utf8.decode(body);
  } on FormatException {
    // old Windows files: one byte per letter (é, ñ, ₹ is 0x80 in cp1252)
    return String.fromCharCodes([for (final c in body) c == 0x80 ? 0x20B9 : c]);
  }
}

List<List<String>> parseCsv(String text, {String? delimiter}) {
  final d = delimiter ?? _guessDelimiter(text);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  var cellWasQuoted = false;
  var any = false; // something was seen on this line

  void endCell() {
    row.add(cell.toString());
    cell.clear();
    cellWasQuoted = false;
  }

  void endRow() {
    endCell();
    // trailing empty cells are not data
    while (row.isNotEmpty && row.last.isEmpty) {
      row.removeLast();
    }
    rows.add(row);
    row = <String>[];
    any = false;
  }

  final n = text.length;
  for (var i = 0; i < n; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < n && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
      continue;
    }
    if (ch == '"' && cell.isEmpty && !cellWasQuoted) {
      inQuotes = true;
      cellWasQuoted = true;
      any = true;
    } else if (ch == d) {
      endCell();
      any = true;
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < n && text[i + 1] == '\n') i++;
      endRow();
      if (rows.length > _maxRows) {
        throw const TableFormatException(TableProblem.tooBig, 'too many rows');
      }
    } else {
      cell.write(ch);
      any = true;
    }
  }
  if (any || cell.isNotEmpty || row.isNotEmpty) endRow();
  // blank lines at the very end
  while (rows.isNotEmpty && rows.last.isEmpty) {
    rows.removeLast();
  }
  return rows;
}

/// The separator most used on the first lines (outside quotes).
String _guessDelimiter(String text) {
  const candidates = [',', ';', '\t', '|'];
  final counts = {for (final c in candidates) c: 0};
  var inQuotes = false;
  var lines = 0;
  for (var i = 0; i < text.length && lines < 5; i++) {
    final ch = text[i];
    if (ch == '"') {
      inQuotes = !inQuotes;
    } else if (!inQuotes) {
      if (ch == '\n') {
        lines++;
      } else if (counts.containsKey(ch)) {
        counts[ch] = counts[ch]! + 1;
      }
    }
  }
  var best = ',';
  var bestN = 0;
  for (final c in candidates) {
    if (counts[c]! > bestN) {
      best = c;
      bestN = counts[c]!;
    }
  }
  return best;
}
