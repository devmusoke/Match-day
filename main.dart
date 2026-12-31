import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const url = 'https://tepzybhcvnydwetxupic.supabase.co';
const key = 'sb_publishable_SSQ6uC3CcalldXNRja4_oQ_mu7xZWXf'; // never the secret key

void main() => runApp(MaterialApp(
      title: 'Matchday',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          colorSchemeSeed: const Color(0xFF0F3D2E), brightness: Brightness.dark),
      home: const Home(),
    ));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List games = [], picks = [], past = [];
  String note = 'Loading…';
  Timer? timer;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(minutes: 1), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<List> get(String query) async {
    final r = await http.get(Uri.parse('$url/rest/v1/$query'),
        headers: {'apikey': key}).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw Exception(r.body);
    return jsonDecode(r.body) as List;
  }

  Future<void> load() async {
    final today = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 3))
        .toIso8601String()
        .substring(0, 10);
    try {
      final r = await Future.wait([
        get('md_matches?day=eq.$today&order=kickoff'),
        get('md_picks?day=eq.$today&order=prob.desc'),
        get('md_picks?result=not.is.null&order=day.desc&limit=100'),
      ]);
      if (!mounted) return;
      final won = r[2].where((p) => p['result'] == 'Won').length;
      setState(() {
        games = r[0];
        picks = r[1];
        past = r[2];
        note = past.isEmpty
            ? 'No settled picks yet'
            : 'Last ${past.length} picks: $won won';
      });
    } catch (_) {
      if (mounted) setState(() => note = 'Can’t load data. Pull down to retry.');
    }
  }

  Widget list(List rows, Widget Function(Map) tile) => RefreshIndicator(
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(padding: const EdgeInsets.all(16), child: Text(note)),
            if (rows.isEmpty) const ListTile(title: Text('Nothing here yet.')),
            for (final r in rows) tile(r as Map),
          ],
        ),
      );

  Widget row(String title, String sub, String end) => ListTile(
        title: Text(title),
        subtitle: Text(sub),
        trailing: Text(end,
            style: const TextStyle(fontSize: 18, color: Color(0xFFFFD23F))),
      );

  Widget game(Map g) {
    final t = TimeOfDay.fromDateTime(DateTime.parse(g['kickoff']).toLocal());
    return row(
        g['name'],
        '${g['league']}, ${t.format(context)}, ${g['status'].toString().replaceAll('_', ' ').toLowerCase()}',
        g['home'] == null ? '–' : '${g['home']}–${g['away']}');
  }

  Widget pick(Map p) => row(
      p['name'],
      '${p['day']}: ${p['pick']}, ${p['prob']}%, fair odds ${(100 / p['prob']).toStringAsFixed(2)}',
      p['result'] ?? 'Pending');

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Matchday'),
            bottom: const TabBar(tabs: [
              Tab(text: 'Scores'),
              Tab(text: 'Picks'),
              Tab(text: 'Results'),
            ]),
          ),
          body: TabBarView(
              children: [list(games, game), list(picks, pick), list(past, pick)]),
          bottomNavigationBar: const SafeArea(
            child: Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                  'Scores are delayed. Picks are estimates, not guarantees. 18+.',
                  textAlign: TextAlign.center),
            ),
          ),
        ),
      );
}
