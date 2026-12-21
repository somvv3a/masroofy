import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.instance.load();
  runApp(const MasroofyApp());
}

const List<String> kMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
];

class Cat {
  final String name;
  final IconData icon;
  final Color color;
  const Cat(this.name, this.icon, this.color);
}

const List<Cat> kCats = [
  Cat('طعام', Icons.restaurant_rounded, P.pink),
  Cat('مواصلات', Icons.directions_car_rounded, P.blue),
  Cat('فواتير', Icons.receipt_long_rounded, P.amber),
  Cat('تسوق', Icons.shopping_bag_rounded, P.purple),
  Cat('ترفيه', Icons.movie_rounded, P.teal),
  Cat('أخرى', Icons.more_horiz_rounded, P.muted),
];

Cat catOf(String name) => kCats.firstWhere((c) => c.name == name, orElse: () => kCats.last);

class Expense {
  String title;
  double amount;
  String cat;
  DateTime date;
  Expense(this.title, this.amount, this.cat, this.date);

  Map<String, dynamic> toJson() => {'t': title, 'a': amount, 'c': cat, 'd': date.toIso8601String()};

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        j['t'] as String,
        (j['a'] as num).toDouble(),
        j['c'] as String,
        DateTime.parse(j['d'] as String),
      );
}

class Store extends ChangeNotifier {
  Store._();
  static final Store instance = Store._();

  final List<Expense> items = [];
  double budget = 6000;
  bool ready = false;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('expenses_v1');
    if (raw != null && raw.isNotEmpty) {
      final List list = jsonDecode(raw) as List;
      items
        ..clear()
        ..addAll(list.map((e) => Expense.fromJson(e as Map<String, dynamic>)));
    }
    budget = prefs.getDouble('budget_v1') ?? 6000;
    if (items.isEmpty) {
      _seed();
      await _save();
    }
    ready = true;
  }

  void _seed() {
    final now = DateTime.now();
    final rows = <List<dynamic>>[
      ['قهوة وكرواسون', 85.0, 'طعام', 0],
      ['أوبر للشغل', 60.0, 'مواصلات', 0],
      ['فاتورة النت', 320.0, 'فواتير', 1],
      ['سوبر ماركت', 640.0, 'طعام', 2],
      ['تيشيرت جديد', 450.0, 'تسوق', 3],
      ['سينما', 120.0, 'ترفيه', 4],
      ['بنزين', 300.0, 'مواصلات', 5],
      ['عشاء مع أصحابي', 275.0, 'طعام', 6],
    ];
    for (final r in rows) {
      items.add(Expense(r[0] as String, r[1] as double, r[2] as String, now.subtract(Duration(days: r[3] as int))));
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('expenses_v1', jsonEncode(items.map((e) => e.toJson()).toList()));
    await prefs.setDouble('budget_v1', budget);
  }

  double get spent => items.fold(0.0, (s, e) => s + e.amount);
  double get left => budget - spent;
  double get ratio => budget == 0 ? 0 : (spent / budget).clamp(0.0, 1.0);

  Map<String, double> get byCat {
    final m = <String, double>{};
    for (final e in items) {
      m[e.cat] = (m[e.cat] ?? 0) + e.amount;
    }
    return m;
  }

  String get topCat {
    final m = byCat;
    if (m.isEmpty) return '-';
    final keys = m.keys.toList()..sort((a, b) => m[b]!.compareTo(m[a]!));
    return keys.first;
  }

  Future<void> add(Expense e) async {
    items.insert(0, e);
    notifyListeners();
    await _save();
  }
}

class MasroofyApp extends StatelessWidget {
  const MasroofyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مصاريفي',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(P.teal),
      initialRoute: '/',
      routes: {
        '/': (_) => const Shell(tab: 0),
        '/reports': (_) => const Shell(tab: 1),
        '/add': (_) => const AddScreen(),
      },
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    );
  }
}

class Shell extends StatefulWidget {
  final int tab;
  const Shell({super.key, this.tab = 0});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late int index = widget.tab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: index == 0 ? const HomeBody() : const ReportsBody(),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: P.teal,
        foregroundColor: const Color(0xFF06101C),
        onPressed: () => Navigator.of(context).pushNamed('/add'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('إضافة مصروف', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        backgroundColor: P.panel,
        indicatorColor: P.teal.withValues(alpha: 0.18),
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.pie_chart_rounded), label: 'التقارير'),
        ],
      ),
    );
  }
}

class HomeBody extends StatelessWidget {
  const HomeBody({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Store.instance;
    final now = DateTime.now();
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('مساء الخير 👋', style: TextStyle(color: P.muted, fontSize: 14)),
                      SizedBox(height: 2),
                      Text('إسماعيل', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
                Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [P.teal, P.purple]),
                  ),
                  alignment: Alignment.center,
                  child: const Text('إ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF06101C))),
                ),
              ],
            ),
            const SizedBox(height: 18),
            BudgetCard(store: s),
            const SizedBox(height: 18),
            Row(
              children: [
                const Text('حسب الفئة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const Spacer(),
                Text('${kMonths[now.month - 1]} ${now.year}', style: const TextStyle(color: P.muted, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: kCats.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final c = kCats[i];
                  final amount = s.byCat[c.name] ?? 0;
                  return Container(
                    width: 96,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: P.panel,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.color.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(c.icon, size: 18, color: c.color),
                        const Spacer(),
                        Text(money(amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        Text(c.name, style: const TextStyle(color: P.muted, fontSize: 11)),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            const Text('آخر المصروفات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            ...List.generate(s.items.length, (i) {
              final e = s.items[i];
              final c = catOf(e.cat);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: c.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(c.icon, size: 19, color: c.color),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            Text('${e.cat} · ${dayLabel(e.date)}', style: const TextStyle(color: P.muted, fontSize: 12)),
                          ],
                        ),
                      ),
                      Text('${money(e.amount)} ج.م', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

class BudgetCard extends StatelessWidget {
  final Store store;
  const BudgetCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final pct = (store.ratio * 100).round();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: [P.teal.withValues(alpha: 0.20), P.purple.withValues(alpha: 0.16)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        border: Border.all(color: P.teal.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('الميزانية الشهرية', style: TextStyle(color: P.muted, fontSize: 13)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: P.bg.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(99)),
                child: Text('$pct% مستخدم', style: const TextStyle(fontSize: 11, color: P.text)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('${money(store.left)} ج.م', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.1)),
          const Text('المتبقي من 6,000 ج.م', style: TextStyle(color: P.muted, fontSize: 12)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: store.ratio,
              minHeight: 9,
              backgroundColor: P.bg.withValues(alpha: 0.55),
              valueColor: AlwaysStoppedAnimation<Color>(store.ratio > 0.85 ? P.pink : P.teal),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _mini('المصروف', '${money(store.spent)} ج.م', P.pink)),
              Container(width: 1, height: 34, color: P.line),
              Expanded(child: _mini('أعلى فئة', store.topCat, P.amber)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: P.muted, fontSize: 12)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color)),
      ],
    );
  }
}

class ReportsBody extends StatelessWidget {
  const ReportsBody({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Store.instance;
    final now = DateTime.now();
    final cats = s.byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxV = cats.isEmpty ? 1.0 : cats.first.value;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
          children: [
            Text('تقارير ${kMonths[now.month - 1]}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('توزيع مصروفاتك على الفئات', style: TextStyle(color: P.muted, fontSize: 13)),
            const SizedBox(height: 16),
            Panel(
              child: Row(
                children: [
                  Expanded(child: _kv('إجمالي المصروف', '${money(s.spent)} ج.م', P.pink)),
                  Expanded(child: _kv('عدد العمليات', '${s.items.length}', P.blue)),
                  Expanded(child: _kv('المتوسط', '${money(s.items.isEmpty ? 0 : s.spent / s.items.length)} ج.م', P.amber)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ...cats.map((e) {
              final c = catOf(e.key);
              final pct = s.spent == 0 ? 0.0 : e.value / s.spent;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Panel(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(c.icon, size: 18, color: c.color),
                          const SizedBox(width: 8),
                          Text(e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const Spacer(),
                          Text('${money(e.value)} ج.م', style: const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(width: 8),
                          Text('${(pct * 100).round()}%', style: const TextStyle(color: P.muted, fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (e.value / maxV).clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: P.bg.withValues(alpha: 0.6),
                          valueColor: AlwaysStoppedAnimation<Color>(c.color),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget _kv(String k, String v, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: const TextStyle(color: P.muted, fontSize: 11)),
        const SizedBox(height: 3),
        Text(v, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color)),
      ],
    );
  }
}

class AddScreen extends StatefulWidget {
  const AddScreen({super.key});

  @override
  State<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends State<AddScreen> {
  final _amount = TextEditingController();
  final _title = TextEditingController();
  String _cat = 'طعام';

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = double.tryParse(_amount.text.trim());
    if (v == null || v <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب مبلغ صحيح')));
      return;
    }
    await Store.instance.add(Expense(
      _title.text.trim().isEmpty ? _cat : _title.text.trim(),
      v,
      _cat,
      DateTime.now(),
    ));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: P.bg,
        title: const Text('إضافة مصروف', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('المبلغ', style: TextStyle(color: P.muted, fontSize: 12)),
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
                  decoration: const InputDecoration(
                    hintText: '0',
                    border: InputBorder.none,
                    suffixText: 'ج.م',
                    suffixStyle: TextStyle(color: P.muted, fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              controller: _title,
              decoration: const InputDecoration(
                hintText: 'اسم المصروف (مثال: عشاء)',
                border: InputBorder.none,
                hintStyle: TextStyle(color: P.muted),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('الفئة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: kCats.map((c) {
              final on = c.name == _cat;
              return GestureDetector(
                onTap: () => setState(() => _cat = c.name),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: on ? c.color.withValues(alpha: 0.18) : P.panel,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: on ? c.color : P.line, width: on ? 1.6 : 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(c.icon, size: 17, color: on ? c.color : P.muted),
                      const SizedBox(width: 7),
                      Text(c.name, style: TextStyle(fontWeight: FontWeight.w700, color: on ? P.text : P.muted)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 26),
          SizedBox(
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: P.teal,
                foregroundColor: const Color(0xFF06101C),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _save,
              child: const Text('حفظ المصروف', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }
}

String dayLabel(DateTime d) {
  final now = DateTime.now();
  final t = DateTime(d.year, d.month, d.day);
  final n = DateTime(now.year, now.month, now.day);
  final diff = n.difference(t).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'أمس';
  return '${d.day}/${d.month}';
}
