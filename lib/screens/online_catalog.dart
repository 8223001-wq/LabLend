import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';

typedef _Item = Map<String, dynamic>;

Future<List<Map<String, dynamic>>> loadInventory() async {
  final client = HttpClient();
  try {
    final uri = Uri.https('lablend.wasmer.app', '/', {'action': 'catalog'});
    final request = await client.getUrl(uri).timeout(const Duration(seconds: 15));
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) { throw const HttpException('Catalog unavailable'); }
    final body = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 15));
    final data = jsonDecode(body) as _Item;
    return List<_Item>.from(data['items'] as List);
  } finally {
    client.close(force: true);
  }
}

class OnlineCatalog extends StatefulWidget {
  const OnlineCatalog({super.key});
  @override
  State<OnlineCatalog> createState() => _OnlineCatalogState();
}

class _OnlineCatalogState extends State<OnlineCatalog> {
  late Future<List<_Item>> inventory = loadInventory();
  String query = '';
  void reload() => setState(() => inventory = loadInventory());

  String hours(dynamic w) {
    const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    final day = days[int.parse(w['weekday_iso'].toString()) - 1];
    return "$day   ${w['opens'].substring(0, 5)} – ${w['closes'].substring(0, 5)}";
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Online inventory'), actions: [
      IconButton(onPressed: reload, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
    ]),
    body: SafeArea(child: FutureBuilder<List<_Item>>(
      future: inventory,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: TextButton(onPressed: reload,
            child: const Text('Could not load inventory. Tap to retry.')));
        }
        final items = snapshot.requireData;
        if (items.isEmpty) { return const Center(child: Text('Connected. No equipment listed yet.')); }
        final visible = items.where((item) => ['name','lab','category','bay']
          .any((key) => item[key].toString().toLowerCase().contains(query)));
        return ListView(padding: const EdgeInsets.all(16), children: [
          TextField(decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search), labelText: 'Equipment, category, lab or bay'),
            onChanged: (value) => setState(() => query = value.trim().toLowerCase())),
          const Padding(padding: EdgeInsets.symmetric(vertical: 14),
            child: Text('Stock includes reserved units. Hours are in campus time.')),
          if (visible.isEmpty) const Text('No matching equipment.'),
          for (final item in visible)
            Card(child: ExpansionTile(
              key: ValueKey(item['id']),
              title: Text(item['name']),
              subtitle: Text("${item['lab']} · ${item['bay']}\nTotal stock: ${item['stock']}"),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text(item['category']),
                Text(item['description'] ?? ''),
                Text(item['specifications'] ?? ''),
                const Divider(),
                if ((item['windows'] as List).isEmpty) const Text('No hours scheduled'),
                for (final window in item['windows'] as List) Text(hours(window)),
              ],
            )),
        ]);
      },
    )),
  );
}
