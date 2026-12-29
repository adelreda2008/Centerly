import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'firebase_options.dart';

// 10.0.2.2 = جهازك من داخل محاكي أندرويد
const base = String.fromEnvironment('API', defaultValue: 'http://10.0.2.2:8080/api');

Future<dynamic> send(http.BaseRequest r) async {
  r.headers['Authorization'] = 'Bearer ${await FirebaseAuth.instance.currentUser!.getIdToken()}';
  final res = await http.Response.fromStream(await r.send());
  final data = jsonDecode(utf8.decode(res.bodyBytes));
  if (res.statusCode >= 400) throw data['message'] ?? 'حصل خطأ';
  return data;
}

Future<dynamic> api(String path, [Map? body]) {
  final r = http.Request(body == null ? 'GET' : 'POST', Uri.parse('$base/$path'));
  if (body != null) {
    r.headers['Content-Type'] = 'application/json';
    r.body = jsonEncode(body);
  }
  return send(r);
}

void toast(BuildContext c, Object m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('$m')));
void go(BuildContext c, Widget w) => Navigator.pushAndRemoveUntil(
    c, MaterialPageRoute(builder: (_) => w), (_) => false);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xFF00B8FF),
          scaffoldBackgroundColor: Colors.transparent,
          inputDecorationTheme: const InputDecorationTheme(filled: true, border: OutlineInputBorder())),
      builder: (_, child) => Backdrop(Container(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF252250), Color(0xFF0B1630), Color(0xFF12495A)])),
          child: Directionality(textDirection: TextDirection.rtl, child: child!))),
      home: const Splash()));
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _Splash();
}

class _Splash extends State<Splash> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () => route(context));
  }

  @override
  Widget build(BuildContext c) => Scaffold(
      body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/logo.png', width: 120),
        const Text('Centerly', style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
      ])));
}

Future<void> route(BuildContext c) async {
  if (FirebaseAuth.instance.currentUser == null) return go(c, const Auth());
  try {
    final role = (await api('me'))['role'];
    if (!c.mounted) return;
    go(c, role == null ? const Roles() : Home(role));
  } catch (e) {
    if (!c.mounted) return;
    go(c, Builder(builder: (x) => page('مفيش اتصال', [
          Text('$e', textAlign: TextAlign.center),
          FilledButton(onPressed: () => route(x), child: const Text('حاول تاني')),
        ])));
  }
}

class Backdrop extends StatefulWidget {
  final Widget child;
  const Backdrop(this.child, {super.key});
  @override
  State<Backdrop> createState() => _Backdrop();
}

class _Backdrop extends State<Backdrop> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat(reverse: true);
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  Widget ring(double size, Color color) => IgnorePointer(
      child: Container(width: size, height: size, decoration: BoxDecoration(
          shape: BoxShape.circle, color: color.withOpacity(.05), border: Border.all(color: color.withOpacity(.25), width: 2))));

  @override
  Widget build(BuildContext c) => Stack(children: [
        Positioned.fill(child: widget.child),
        AnimatedBuilder(animation: a, builder: (_, __) => Stack(children: [
              Positioned(top: -80 + 40 * a.value, right: -70, child: ring(220, Colors.cyan)),
              Positioned(bottom: -100, left: -90 + 50 * a.value, child: ring(280, Colors.deepPurpleAccent)),
            ])),
      ]);
}

class Appear extends StatelessWidget {
  final int i;
  final Widget child;
  const Appear(this.i, this.child, {super.key});
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 350 + 80 * i.clamp(0, 10)),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, v, w) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 30 * (1 - v)), child: w)));
}

Widget page(String title, List<Widget> children) => Scaffold(
    appBar: AppBar(backgroundColor: Colors.transparent, centerTitle: true, title: Row(mainAxisSize: MainAxisSize.min, children: [
      Image.asset('assets/logo.png', width: 30), const SizedBox(width: 8), const Text('Centerly')]), actions: [
      if (FirebaseAuth.instance.currentUser != null && title != 'الإعدادات')
        Builder(builder: (c) => IconButton(icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const Settings())))),
    ]),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
      Center(child: Container(width: 110, height: 3, margin: const EdgeInsets.only(top: 6, bottom: 22), color: Colors.cyanAccent)),
      for (var i = 0; i < children.length; i++) Appear(i, children[i]),
      const SizedBox(height: 24),
      const Text('SOLVER tech', textAlign: TextAlign.left),
    ]));

const options = {
  'grade': ['الأول الإعدادي', 'الثاني الإعدادي', 'الثالث الإعدادي', 'الأول الثانوي', 'الثاني الثانوي', 'الثالث الثانوي'],
  'status': ['نشط', 'غير نشط'],
  'subject': ['رياضيات', 'فيزياء', 'كيمياء', 'أحياء', 'لغة عربية', 'لغة إنجليزية'],
};

/// فورم عام: مفتاح الحقل -> اسمه
class FormBox extends StatefulWidget {
  final Map<String, String> fields;
  final String button;
  final Future<void> Function(Map<String, String>) onSubmit;
  const FormBox(this.fields, this.onSubmit, {this.button = 'دخول / Enter', super.key});
  @override
  State<FormBox> createState() => _FormBox();
}

class _FormBox extends State<FormBox> {
  late final ctl = {for (final k in widget.fields.keys) k: TextEditingController()};
  bool busy = false;
  Future<void> submit() async {
    final v = ctl.map((k, c) => MapEntry(k, c.text.trim()));
    if (v.values.any((s) => s.isEmpty)) return toast(context, 'املا كل الخانات');
    setState(() => busy = true);
    try {
      await widget.onSubmit(v);
    } catch (e) {
      if (mounted) toast(context, e);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final f in widget.fields.entries)
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: options.containsKey(f.key)
                  ? DropdownButtonFormField<String>(
                      decoration: InputDecoration(labelText: f.value),
                      items: [for (final o in options[f.key]!) DropdownMenuItem(value: o, child: Text(o))],
                      onChanged: (v) => ctl[f.key]!.text = v ?? '')
                  : TextField(
                  controller: ctl[f.key],
                  readOnly: f.key == 'date',
                  onTap: f.key != 'date' ? null : () async {
                    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime.now());
                    if (d != null) ctl[f.key]!.text = d.toIso8601String().substring(0, 10);
                  },
                  obscureText: f.key.startsWith('pass'),
                  decoration: InputDecoration(labelText: f.value))),
        FilledButton(onPressed: busy ? null : submit, child: Text(widget.button)),
      ]);
}

class Auth extends StatefulWidget {
  const Auth({super.key});
  @override
  State<Auth> createState() => _Auth();
}

class _Auth extends State<Auth> {
  bool login = false;
  @override
  Widget build(BuildContext c) => page(login ? 'تسجيل الدخول' : 'Register', [
        FormBox(key: ValueKey(login), {
          'email': 'Email',
          if (!login) 'phone': 'Phone Number',
          'pass': 'Password',
          if (!login) 'pass2': 'Confirm Password',
        }, (v) async {
          final a = FirebaseAuth.instance;
          if (login) {
            await a.signInWithEmailAndPassword(email: v['email']!, password: v['pass']!);
          } else {
            if (v['pass'] != v['pass2']) throw 'كلمة السر مش متطابقة';
            await a.createUserWithEmailAndPassword(email: v['email']!, password: v['pass']!);
          }
          if (c.mounted) await route(c);
        }),
        TextButton(
            onPressed: () => setState(() => login = !login),
            child: Text(login ? 'اعمل حساب جديد' : 'عندك حساب؟ Login')),
      ]);
}

class Roles extends StatelessWidget {
  const Roles({super.key});
  @override
  Widget build(BuildContext c) {
    Widget card(String title, IconData icon, String path, Map<String, String> fields) => Card(
        color: Colors.white10,
        margin: const EdgeInsets.only(bottom: 16),
        child: ListTile(
            contentPadding: const EdgeInsets.all(20),
            leading: Hero(tag: title, child: Icon(icon, size: 52, color: Colors.cyanAccent)),
            trailing: const Icon(Icons.arrow_forward_ios),
            title: Text(title, style: const TextStyle(fontSize: 20)),
            onTap: () => Navigator.push(
                c,
                MaterialPageRoute(
                    builder: (x) => page(title, [
                          FormBox(fields, (v) async {
                            await api(path, v);
                            if (x.mounted) await route(x);
                          })
                        ])))));
    return page('Select Your Role', [
      card('طالب / Student', Icons.school, 'link/student',
          {'name': 'اسمك', 'code': 'كودك اللي خدته من السنتر', 'phone': 'رقم تليفونك'}),
      card('ولي أمر / Parent', Icons.family_restroom, 'link/parent',
          {'phone': 'رقم تليفونك', 'code': 'كود ابنك'}),
      card('سنتر / Center', Icons.apartment, 'centers',
          {'name': 'اسم السنتر', 'location': 'مكان السنتر', 'phone': 'رقم تليفون السنتر'}),
    ]);
  }
}

class Home extends StatefulWidget {
  final String role;
  const Home(this.role, {super.key});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  int i = 0;
  @override
  Widget build(BuildContext c) {
    final tabs = switch (widget.role) {
      'center' => {'QR': const QrTab(), 'رفع البيانات': const Import()},
      'student' => {'مسح': const Scan(), 'درجاتي': const Records('درجاتي', 'grades',
            {'date': 'التاريخ', 'score': 'الدرجة', 'subject': 'المادة'}, advice: true), 'المساعد': const Tutor()},
      _ => {'الدرجات': const ParentView(true), 'الحضور': const ParentView(false)},
    };
    return Scaffold(
        body: AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: KeyedSubtree(key: ValueKey(i), child: tabs.values.elementAt(i))),
        bottomNavigationBar: NavigationBar(
            selectedIndex: i,
            onDestinationSelected: (n) => setState(() => i = n),
            destinations: [for (final t in tabs.keys) NavigationDestination(icon: Icon(const {'QR': Icons.qr_code, 'رفع البيانات': Icons.upload_file, 'الطلاب': Icons.groups, 'رصد': Icons.edit_note,
              'مسح': Icons.qr_code_scanner, 'درجاتي': Icons.grade, 'المساعد': Icons.auto_awesome, 'الدرجات': Icons.grade, 'الحضور': Icons.event_available, 'الإعدادات': Icons.settings}[t]), label: t)]));
  }

}

class Records extends StatefulWidget {
  final String title, path;
  final Map<String, String> cols;
  final bool advice;
  const Records(this.title, this.path, this.cols, {this.advice = false, super.key});
  @override
  State<Records> createState() => _Records();
}

class _Records extends State<Records> {
  late Future data = api(widget.path);
  String q = '';
  @override
  Widget build(BuildContext c) => FutureBuilder(
      future: data,
      builder: (_, s) {
        final rows = s.hasData ? (s.data as List).where((r) => '$r'.toLowerCase().contains(q.toLowerCase())).toList() : [];
        return page(widget.title, [
          TextField(onChanged: (v) => setState(() => q = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'بحث')),
          TextButton.icon(onPressed: () => setState(() { data = api(widget.path); }), icon: const Icon(Icons.refresh), label: const Text('تحديث')),
          if (s.hasError) Text('${s.error}'),
          if (s.connectionState == ConnectionState.waiting) const LinearProgressIndicator(),
          for (final r in rows)
            Card(color: Colors.white10, child: ListTile(
                leading: Icon(r['status'] == 'غائب' ? Icons.cancel : Icons.check_circle,
                    color: r['status'] == 'غائب' || r['status'] == 'غير نشط' ? Colors.orange : Colors.greenAccent),
                title: Text('${r[widget.cols.keys.first] ?? '-'}'),
                subtitle: Text([for (final e in widget.cols.entries.skip(1)) '${e.value}: ${r[e.key] ?? '-'}'].join('  •  ')))),
          if (widget.advice) const Advice(),
        ]);
      });
}

class Advice extends StatefulWidget {
  const Advice({super.key});
  @override
  State<Advice> createState() => _Advice();
}

class _Advice extends State<Advice> {
  late final Future text = api('advice');
  @override
  Widget build(BuildContext c) => FutureBuilder(
      future: text,
      builder: (_, s) => Card(color: Colors.deepPurple.withOpacity(.35), child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
            const Text('المواد اللي محتاج تشد فيها ✨', style: TextStyle(fontSize: 18)),
            if (s.hasData) SelectableText(s.data['text']) else if (s.hasError) Text('${s.error}') else const LinearProgressIndicator(),
          ]))));
}

class QrTab extends StatefulWidget {
  const QrTab({super.key});
  @override
  State<QrTab> createState() => _QrTab();
}

class _QrTab extends State<QrTab> {
  Map? d;
  Timer? t;
  String mode = 'in';
  Future<void> load() async {
    try {
      final m = mode;
      final r = await api('qr?type=$m');
      if (mounted && m == mode) setState(() => d = r);
    } catch (_) {
      if (mounted) setState(() => d = null);
    }
  }

  @override
  void initState() {
    super.initState();
    load();
    // تحديث كل ثانيتين؛ السيرفر بيغير الرمز كل 10 ثواني
    t = Timer.periodic(const Duration(seconds: 2), (_) => load());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => page('QR الحضور', [
        const CenterHeader(),
        SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'in', label: Text('حضور'), icon: Icon(Icons.login)),
              ButtonSegment(value: 'out', label: Text('انصراف'), icon: Icon(Icons.logout)),
            ],
            selected: {mode},
            onSelectionChanged: (v) {
              setState(() { mode = v.first; d = null; });
              load();
            }),
        const SizedBox(height: 16),
        if (d != null) ...[
          Center(child: AnimatedSwitcher(duration: const Duration(milliseconds: 500),
              transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
              child: QrImageView(key: ValueKey(d!['qr']), data: d!['qr'], size: 260, backgroundColor: Colors.white))),
          Text('كود السنتر: ${d!['code']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22)),
        ],
      ]);
}

class Scan extends StatefulWidget {
  const Scan({super.key});
  @override
  State<Scan> createState() => _Scan();
}

class _Scan extends State<Scan> {
  bool open = false;
  @override
  Widget build(BuildContext c) => page('مسح الحضور', [
        if (open)
          SizedBox(
              height: 300,
              child: Stack(children: [MobileScanner(onDetect: (cap) async {
                final qr = cap.barcodes.firstOrNull?.rawValue;
                if (qr == null || !open) return;
                open = false;
                setState(() {});
                try {
                  final r = await api('scan', {'qr': qr});
                  if (mounted) toast(context, r['out'] != null ? 'اتسجل الانصراف ✅' : 'اتسجل الحضور ✅');
                } catch (e) {
                  if (mounted) toast(context, e);
                }
              }),
              TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: 6), duration: const Duration(seconds: 12),
                  builder: (_, v, __) => Align(alignment: Alignment(0, (v % 2 - 1).abs() * 2 - 1),
                      child: Container(height: 3, color: Colors.cyanAccent)))])),
        FilledButton.icon(onPressed: () => setState(() => open = true), icon: const Icon(Icons.qr_code_scanner), label: const Text('امسح الـ QR')),
      ]);
}

class Tutor extends StatefulWidget {
  const Tutor({super.key});
  @override
  State<Tutor> createState() => _Tutor();
}

class _Tutor extends State<Tutor> {
  String text = 'ارفع PDF المادة وأنا أشرحها وأديك مسائل';
  bool busy = false;
  Future<void> upload() async {
    final f = await FilePicker.platform
        .pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
    if (f == null) return;
    setState(() => busy = true);
    try {
      final r = http.MultipartRequest('POST', Uri.parse('$base/explain'))
        ..files.add(http.MultipartFile.fromBytes('file', f.files.first.bytes!, filename: 'a.pdf'));
      text = (await send(r))['text'];
    } catch (e) {
      text = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext c) => page('مساعد المذاكرة', [
        FilledButton(onPressed: busy ? null : upload, child: Text(busy ? 'بيقرا...' : 'ارفع PDF')),
        SelectableText(text),
      ]);
}

class Import extends StatefulWidget {
  const Import({super.key});
  @override
  State<Import> createState() => _Import();
}

class _Import extends State<Import> {
  String msg = '';
  bool busy = false;
  Future<void> upload() async {
    final f = await FilePicker.platform
        .pickFiles(type: FileType.custom, allowedExtensions: ['csv'], withData: true);
    if (f == null) return;
    setState(() => busy = true);
    try {
      final r = http.MultipartRequest('POST', Uri.parse('$base/import'))
        ..files.add(http.MultipartFile.fromBytes('file', f.files.first.bytes!, filename: 'data.csv'));
      msg = (await send(r))['text'];
    } catch (e) {
      msg = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext c) => page('رفع البيانات', [
        const CenterHeader(),
        const Text('من Excel اختار Save As ثم CSV UTF-8 وارفع الملف (طلاب أو درجات)', textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: busy ? null : upload, icon: const Icon(Icons.upload_file), label: Text(busy ? 'بيرفع...' : 'اختار الملف')),
        if (busy) const LinearProgressIndicator(),
        Text(msg, textAlign: TextAlign.center),
      ]);
}

class Settings extends StatefulWidget {
  const Settings({super.key});
  @override
  State<Settings> createState() => _Settings();
}

class _Settings extends State<Settings> {
  late final Future me = api('me');
  @override
  Widget build(BuildContext c) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return page('الإعدادات', [
      FutureBuilder(
          future: me,
          builder: (_, s) => Card(color: Colors.white10, child: ListTile(
              leading: const Icon(Icons.person, size: 40),
              title: Text(s.data?['name'] ?? '...'),
              subtitle: Text('${const {'center': 'سنتر', 'student': 'طالب', 'parent': 'ولي أمر'}[s.data?['role']] ?? ''}  •  ${s.data?['ref'] ?? ''}\n$email')))),
      FutureBuilder(future: me, builder: (_, m) => m.data?['role'] != 'parent' ? const SizedBox() : ExpansionTile(
          leading: const Icon(Icons.person_add), title: const Text('ضيف ابن تاني'), children: [
            FormBox(const {'code': 'كود ابنك', 'phone': 'رقم تليفونك'}, (v) async {
              await api('link/child', v);
              if (c.mounted) toast(c, 'اتضاف ✅');
            }, button: 'إضافة')
          ])),
      ListTile(leading: const Icon(Icons.lock_reset), title: const Text('تغيير كلمة السر'), onTap: () async {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
        if (c.mounted) toast(c, 'بعتنالك رابط على الإيميل');
      }),
      ListTile(leading: const Icon(Icons.logout, color: Colors.redAccent), title: const Text('تسجيل خروج'), onTap: () async {
        await FirebaseAuth.instance.signOut();
        if (c.mounted) go(c, const Auth());
      }),
    ]);
  }
}

/// ولي الأمر: يختار الابن، وكل البيانات تحت اسمه
class ParentView extends StatefulWidget {
  final bool grades;
  const ParentView(this.grades, {super.key});
  @override
  State<ParentView> createState() => _ParentView();
}

class _ParentView extends State<ParentView> {
  List kids = [], rows = [];
  Map? kid;
  String? error;
  bool busy = true;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([Map? pick]) async {
    setState(() { busy = true; error = null; rows = []; if (pick != null) kid = pick; });
    try {
      if (kids.isEmpty) kids = await api('children');
      kid ??= kids.first;
      final code = kid!['code'];
      final r = await api('${widget.grades ? 'grades' : 'attendance'}?child=$code');
      if (mounted && code == kid!['code']) rows = r;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  Widget tile(Map r) => widget.grades
      ? ListTile(title: Text('${r['date']}'), trailing: Text('${r['score']}', style: const TextStyle(fontSize: 20, color: Colors.cyanAccent)))
      : ListTile(
          leading: Icon(r['status'] == 'غائب' ? Icons.cancel : Icons.check_circle, color: r['status'] == 'غائب' ? Colors.orange : Colors.greenAccent),
          title: Text('${r['date']}  •  ${r['status']}'),
          subtitle: Text('حضر: ${r['in'] ?? '-'}   انصرف: ${r['out'] ?? '-'}'));

  @override
  Widget build(BuildContext c) => page(widget.grades ? 'الدرجات' : 'الحضور والغياب', [
        Wrap(spacing: 8, children: [
          for (final k in kids) ChoiceChip(label: Text('${k['name']}'), selected: k['code'] == kid?['code'], onSelected: (_) => load(k))
        ]),
        if (kid != null)
          Card(color: Colors.cyan.withOpacity(.15), child: ListTile(
              leading: const Icon(Icons.school, size: 40),
              title: Text('${kid!['name']}'),
              subtitle: Text('الكود: ${kid!['code']}  •  ${kid!['grade']}'))),
        TextButton.icon(onPressed: () { kids = []; load(); }, icon: const Icon(Icons.refresh), label: const Text('تحديث')),
        if (busy) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        if (!busy && error == null && rows.isEmpty) const Text('لسه مفيش بيانات', textAlign: TextAlign.center),
        if (!widget.grades && !busy)
          for (final r in rows.where((r) => r['date'] == DateTime.now().toIso8601String().substring(0, 10)))
            Card(color: Colors.cyan.withOpacity(.25), child: ListTile(
                leading: const Icon(Icons.today, size: 36),
                title: Text(r['in'] == null ? 'النهاردة: لسه ما حضرش' : 'النهاردة حضر الساعة ${r['in']}'),
                subtitle: Text(r['out'] == null ? 'لسه ما سجلش انصراف' : 'وانصرف الساعة ${r['out']}'))),
        if (widget.grades)
          for (final subject in {for (final r in rows) r['subject']})
            Card(color: Colors.white10, child: ExpansionTile(initiallyExpanded: true, title: Text('$subject'), children: [
              for (final r in rows.where((r) => r['subject'] == subject)) tile(r)
            ]))
        else
          for (final r in rows) Card(color: Colors.white10, child: tile(r)),
      ]);
}

class CenterHeader extends StatefulWidget {
  const CenterHeader({super.key});
  @override
  State<CenterHeader> createState() => _CenterHeader();
}

class _CenterHeader extends State<CenterHeader> {
  late final Future me = api('me');
  @override
  Widget build(BuildContext c) => FutureBuilder(
      future: me,
      builder: (_, s) => Card(color: Colors.cyan.withOpacity(.15), child: ListTile(
          leading: const Icon(Icons.apartment, size: 36),
          title: Text(s.data?['name'] ?? '...'),
          subtitle: Text('كود السنتر: ${s.data?['ref'] ?? ''}'))));
}
