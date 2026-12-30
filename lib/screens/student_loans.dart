part of 'session.dart';

class _StudentHistory extends StatefulWidget {
  const _StudentHistory({required this.rows});
  final List rows;

  @override
  State<_StudentHistory> createState() => _StudentHistoryState();
}

class _StudentHistoryState extends State<_StudentHistory> {
  String filter = 'All';

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows.where((r) => filter == 'All' || r['status'] == filter);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      leading: const Icon(Icons.history),
      title: Text('Loan history (${widget.rows.length})'),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(spacing: 6, children: [
          for (final label in ['All', 'Returned', 'Cancelled', 'Missed'])
            ChoiceChip(label: Text(label), selected: filter == label,
              onSelected: (_) => setState(() => filter = label)),
        ]),
        const SizedBox(height: 8),
        if (rows.isEmpty) const Text('No loans in this view.'),
        for (final r in rows)
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("${r['status']} · #${r['id']}", style: TextStyle(
                color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
              Text("${r['name']} × ${r['quantity']}", style: Theme.of(context).textTheme.titleMedium),
              Text("${r['lab']} · ${r['bay']}"),
              const Divider(),
              const Text('Beirut time'),
              Text("Scheduled pickup  ${r['local_start']}"),
              Text("Due  ${r['local_end']}"),
              if (r['collected'] != null) Text("Picked up  ${r['collected']}"),
              if (r['returned'] != null) Text("Returned  ${r['returned']}"),
            ],
          ))),
      ],
    );
  }
}
