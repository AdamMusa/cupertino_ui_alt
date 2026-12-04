import 'package:flutter/widgets.dart';

/// Minimal mirror of Material's `DataTable` shape (columns/rows),
/// composited from Dart layout primitives. Sorting, row selection, and
/// per-cell numeric alignment from the real DataTable are not yet
/// implemented.
class DataTable extends StatelessWidget {
  const DataTable({super.key, required this.columns, required this.rows});

  final List<DataColumn> columns;
  final List<DataRow> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0x33000000))),
          ),
          child: Row(children: [for (final c in columns) Expanded(child: c.label)]),
        ),
        for (final row in rows)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0x14000000))),
            ),
            child: Row(children: [for (final cell in row.cells) Expanded(child: cell.child)]),
          ),
      ],
    );
  }
}

@immutable
class DataColumn {
  const DataColumn({required this.label});
  final Widget label;
}

@immutable
class DataCell {
  const DataCell(this.child);
  final Widget child;
}

@immutable
class DataRow {
  const DataRow({required this.cells});
  final List<DataCell> cells;
}
