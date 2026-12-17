import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/api.dart';
import '../core/stores.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

// Setel ke true bila gateway OTP WhatsApp sudah aktif
const bool _enableWhatsappOtp = false;

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            Positioned(left: -90, top: -70, child: Opacity(opacity: 0.5, child: StarMotif(size: 220, color: c.sand))),
            Positioned(right: -120, bottom: -110, child: Opacity(opacity: 0.35, child: StarMotif(size: 220, color: c.sand))),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Logo(size: 112),
                  const SizedBox(height: 16),
                  Text('Masjid Saifillah', style: context.t.heading),
                  const SizedBox(height: 4),
                  Text('Cluster Sevilla BSD', style: context.t.body.copyWith(color: c.inkMuted)),
                  const SizedBox(height: 16),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: Text('Infaq, kajian, toko jamaah, dan info masjid dalam satu aplikasi.', style: context.t.body, textAlign: TextAlign.center),
                  ),
                ]),
              ),
            ),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            child: Column(children: [
              PrimaryButton(label: 'Masuk', onPressed: () => context.go('/masuk')),
              const SizedBox(height: 12),
              OutlineButton2(label: 'Daftar akun baru', onPressed: () => context.go('/daftar')),
            ]),
          ),
        ),
      ]),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _id = TextEditingController(), _pw = TextEditingController();
  bool _busy = false;
  @override
  void dispose() {
    _id.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_id.text.trim().isEmpty || _pw.text.isEmpty) return snack(context, 'Isi nomor/email dan kata sandi');
    setState(() => _busy = true);
    final auth = context.read<AuthStore>();
    try {
      await auth.login(_id.text.trim(), _pw.text);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'NOT_VERIFIED') {
        context.push('/verifikasi', extra: {'phone': e.data?['phone'] ?? _id.text.trim(), 'purpose': 'register', 'devCode': e.data?['devCode']});
      } else {
        snack(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _otp() async {
    final id = _id.text.trim();
    if (id.isEmpty) return snack(context, 'Isi nomor WhatsApp atau email dulu');
    setState(() => _busy = true);
    try {
      final r = await context.read<Api>().post('/auth/otp/request', {'identifier': id, 'purpose': 'login'});
      if (!mounted) return;
      context.push('/verifikasi', extra: {'phone': id, 'purpose': 'login', 'devCode': r['devCode']});
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'Masuk',
      onBack: () => context.go('/'),
      child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
        Row(children: [
          const Logo(size: 64),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Selamat datang', style: context.t.heading),
            Text('Masuk untuk berinfaq dan berbelanja', style: context.t.small.copyWith(color: c.inkMuted)),
          ])),
        ]),
        const SizedBox(height: 20),
        AppField(label: 'Nomor WhatsApp atau email', controller: _id, hint: '08xx xxxx xxxx', keyboard: TextInputType.emailAddress, textInputAction: TextInputAction.next),
        const SizedBox(height: 20),
        AppField(label: 'Kata sandi', controller: _pw, hint: 'Masukkan kata sandi', obscure: true, textInputAction: TextInputAction.done),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => snack(context, 'Hubungi pengurus DKM lewat Pusat Bantuan untuk mengatur ulang kata sandi'),
            child: Text('Lupa kata sandi?', style: context.t.smallStrong.copyWith(color: c.brand)),
          ),
        ),
        PrimaryButton(label: 'Masuk', onPressed: _login, loading: _busy),
        const SizedBox(height: 20),
        if (_enableWhatsappOtp) ...[
          Row(children: [
            Expanded(child: Divider(color: c.border)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('atau', style: context.t.small.copyWith(color: c.inkMuted))),
            Expanded(child: Divider(color: c.border)),
          ]),
          const SizedBox(height: 20),
          OutlineButton2(label: 'Masuk dengan kode OTP WhatsApp', onPressed: _busy ? null : _otp),
          const SizedBox(height: 20),
        ],
        Center(
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Belum punya akun? ', style: context.t.small.copyWith(color: c.inkMuted)),
            InkWell(onTap: () => context.go('/daftar'), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('Daftar di sini', style: context.t.smallStrong.copyWith(color: c.brand, fontWeight: FontWeight.w700)))),
          ]),
        ),
      ]),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController(), _phone = TextEditingController(), _block = TextEditingController(), _pw = TextEditingController();
  bool _merchant = false, _agree = false, _busy = false;
  @override
  void dispose() {
    for (final x in [_name, _phone, _block, _pw]) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty) return snack(context, 'Nama lengkap wajib diisi');
    if (_phone.text.trim().isEmpty) return snack(context, 'Nomor WhatsApp wajib diisi');
    if (_pw.text.length < 8) return snack(context, 'Kata sandi minimal 8 karakter');
    if (!_agree) return snack(context, 'Setujui syarat dan kebijakan privasi');
    setState(() => _busy = true);
    try {
      final r = await context.read<Api>().post('/auth/register', {
        'name': _name.text.trim(), 'phone': _phone.text.trim(), 'block': _block.text.trim(),
        'password': _pw.text, 'merchant': _merchant, 'agree': _agree,
      });
      if (!mounted) return;
      if (r['token'] != null) {
        await context.read<AuthStore>().acceptSession(r);
        if (mounted) context.go('/');
      } else {
        context.push('/verifikasi', extra: {'phone': r['phone'], 'purpose': 'register', 'devCode': r['devCode']});
      }
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget check(String label, bool v, ValueChanged<bool> f) => InkWell(
          onTap: () => f(!v),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(children: [
              Icon(v ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: v ? c.brand : c.borderStrong, size: 26),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: context.t.small)),
            ]),
          ),
        );
    return Screen(
      title: 'Daftar akun',
      onBack: () => context.go('/'),
      child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
        Text('Buat akun jamaah', style: context.t.heading),
        const SizedBox(height: 4),
        Text('Cukup satu menit. Kami kirim kode verifikasi ke WhatsApp Anda.', style: context.t.small.copyWith(color: c.inkMuted)),
        const SizedBox(height: 20),
        AppField(label: 'Nama lengkap', controller: _name, textInputAction: TextInputAction.next),
        const SizedBox(height: 16),
        AppField(label: 'Nomor WhatsApp', controller: _phone, hint: '08xx xxxx xxxx', keyboard: TextInputType.phone, textInputAction: TextInputAction.next),
        const SizedBox(height: 16),
        AppField(label: 'Blok / nomor rumah', controller: _block, hint: 'Contoh: A-12'),
        const SizedBox(height: 4),
        Text('Warga Cluster Sevilla BSD. Jamaah luar cluster juga boleh mendaftar.', style: context.t.small.copyWith(color: c.inkMuted)),
        const SizedBox(height: 16),
        AppField(label: 'Kata sandi', controller: _pw, hint: 'Minimal 8 karakter', obscure: true),
        const SizedBox(height: 8),
        check('Saya ingin membuka toko di Toko Jamaah (merchant)', _merchant, (v) => setState(() => _merchant = v)),
        check('Saya setuju dengan syarat dan kebijakan privasi', _agree, (v) => setState(() => _agree = v)),
        const SizedBox(height: 16),
        PrimaryButton(label: 'Buat akun', onPressed: _submit, loading: _busy),
        const SizedBox(height: 16),
        Center(
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Sudah punya akun? ', style: context.t.small.copyWith(color: c.inkMuted)),
            InkWell(onTap: () => context.go('/masuk'), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('Masuk', style: context.t.smallStrong.copyWith(color: c.brand, fontWeight: FontWeight.w700)))),
          ]),
        ),
      ]),
    );
  }
}

class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key, required this.args});
  final Map<String, dynamic> args;
  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  int _left = 60;
  Timer? _timer;
  String? _dev;

  String get _phone => '${widget.args['phone'] ?? ''}';
  String get _purpose => '${widget.args['purpose'] ?? 'register'}';

  @override
  void initState() {
    super.initState();
    _dev = widget.args['devCode'] as String?;
    _tick();
  }

  void _tick() {
    _timer?.cancel();
    _left = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) t.cancel();
      if (mounted) setState(() => _left = _left > 0 ? _left - 1 : 0);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_code.text.length != 6) return snack(context, 'Masukkan 6 digit kode');
    setState(() => _busy = true);
    try {
      await context.read<AuthStore>().verifyOtp(_phone, _code.text, _purpose);
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      final r = await context.read<Api>().post('/auth/otp/request', {'identifier': _phone, 'purpose': _purpose});
      setState(() => _dev = r['devCode'] as String?);
      _tick();
      if (mounted) snack(context, 'Kode baru dikirim');
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final code = _code.text;
    return Screen(
      title: 'Verifikasi',
      child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
        Center(child: IconBox(icon: Icons.sms_outlined, size: 64, radius: 16)),
        const SizedBox(height: 16),
        Text('Masukkan kode', style: context.t.heading, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text('Kode 6 digit dikirim ke WhatsApp $_phone', style: context.t.small.copyWith(color: c.inkMuted), textAlign: TextAlign.center),
        if (_dev != null) ...[
          const SizedBox(height: 8),
          Text('Mode pengembangan, kode: $_dev', style: context.t.small.copyWith(color: c.brown), textAlign: TextAlign.center),
        ],
        const SizedBox(height: 24),
        // 6 kotak tampilan, satu input tersembunyi
        Stack(children: [
          GestureDetector(
            onTap: () => _focus.requestFocus(),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 6; i++)
                Container(
                  width: 46, height: 56, margin: const EdgeInsets.symmetric(horizontal: 4), alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: Rad.rMd, color: c.surface,
                    border: Border.all(color: i == code.length ? c.focus : c.borderStrong, width: i == code.length ? 2 : 1.5),
                  ),
                  child: Text(i < code.length ? code[i] : '', style: context.t.heading),
                ),
            ]),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: _code, focusNode: _focus, autofocus: true, keyboardType: TextInputType.number, maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => setState(() {}),
                enableInteractiveSelection: false, showCursor: false,
              ),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        Center(child: Text(_left > 0 ? 'Belum menerima kode? Kirim ulang dalam 00:${_left.toString().padLeft(2, '0')}' : 'Belum menerima kode?', style: context.t.small.copyWith(color: c.inkMuted), textAlign: TextAlign.center)),
        if (_left == 0) Center(child: TextButton(onPressed: _resend, child: Text('Kirim ulang kode', style: context.t.smallStrong.copyWith(color: c.brand)))),
        Center(child: TextButton(onPressed: () => context.go('/daftar'), child: Text('Ganti nomor WhatsApp', style: context.t.smallStrong.copyWith(color: c.brand)))),
        const SizedBox(height: 16),
        PrimaryButton(label: 'Verifikasi dan lanjut', onPressed: _verify, loading: _busy),
      ]),
    );
  }
}
