import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/utils.dart';
import '../widgets/theme.dart';
import '../widgets/ui.dart';
import 'bill_page.dart';

/// Port de `src/pages/Home.tsx`: escanear el ticket y crear la mesa.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _picker = ImagePicker();
  final _joinCode = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _joinCode.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      // El picker ya reduce la foto; luego la normalizamos a JPEG.
      final photo = await _picker.pickImage(source: source, maxWidth: 2048, maxHeight: 2048, imageQuality: 90);
      if (photo == null) return;
      await _handleBytes(await photo.readAsBytes());
    } on PlatformException {
      setState(() => _error = source == ImageSource.camera
          ? 'No pudimos abrir la cámara. Revisa el permiso en Ajustes o elige una foto.'
          : 'No pudimos abrir tus fotos. Revisa el permiso en Ajustes.');
    }
  }

  Future<void> _tryExample() async {
    try {
      final data = await rootBundle.load('assets/ticket-ejemplo.jpg');
      await _handleBytes(data.buffer.asUint8List());
    } catch (_) {
      setState(() => _error = 'No se pudo cargar el ticket de ejemplo.');
    }
  }

  Future<void> _handleBytes(Uint8List bytes) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final imageBase64 = await toJpegBase64(bytes);
      final db = Supabase.instance.client;

      final ScanResult data;
      try {
        final res = await db.functions.invoke('scan-ticket', body: {'image_base64': imageBase64});
        data = ScanResult.fromJson(res.data as Map<String, dynamic>);
      } catch (e) {
        debugPrint('scan-ticket: $e');
        throw const _UserError('Claude no pudo leer el ticket. Intenta con otra foto.');
      }
      if (data.items.isEmpty) throw const _UserError('No encontramos productos en la foto.');

      final code = generateCode();
      final String billId;
      try {
        final bill = await db
            .from('bills')
            .insert({
              'code': code,
              'establishment': data.establishment,
              'currency': data.currency,
              'tax': data.tax,
              'total': data.total,
            })
            .select('id')
            .single();
        billId = bill['id'] as String;
      } catch (_) {
        throw const _UserError('No se pudo crear la mesa.');
      }

      try {
        await db.from('items').insert([
          for (final (position, it) in data.items.indexed)
            {
              'bill_id': billId,
              'name': it.name,
              'quantity': it.quantity,
              'line_total': it.lineTotal,
              'position': position,
            },
        ]);
      } catch (_) {
        throw const _UserError('No se pudieron guardar los productos.');
      }

      if (!mounted) return;
      setState(() => _busy = false);
      _openBill(code);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is _UserError ? e.message : 'Algo salió mal.';
        _busy = false;
      });
    }
  }

  void _openBill(String code) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BillPage(code: code)));
  }

  void _join() {
    final code = _joinCode.text.trim().toUpperCase();
    if (code.isEmpty) return;
    FocusScope.of(context).unfocus();
    _openBill(code);
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) {
      return const Centered(
        children: [
          Spinner(),
          Column(
            children: [
              Text(
                'Claude está leyendo tu ticket…',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.slate900),
              ),
              SizedBox(height: 4),
              Text('Esto tarda unos segundos', style: TextStyle(fontSize: 14, color: C.slate500)),
            ],
          ),
        ],
      );
    }

    return Scaffold(
      body: DecoratedBox(
        decoration: brandGradient,
        child: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
            child: MaxWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 32,
                children: [
                  _hero(),
                  if (!Config.isSupabaseConfigured)
                    const _Notice(
                      text: 'Falta configurar Supabase: copia env.example.json a env.json, llena las llaves y '
                          'corre con --dart-define-from-file=env.json.',
                      background: C.amber100,
                      color: C.amber800,
                    ),
                  _actions(),
                  _joinRow(),
                  const _HowItWorks(),
                  const Text(
                    'Hecho en el Builder Day con Claude + Supabase',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: C.slate400),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero() => const Column(
        children: [
          Logo(size: 80, shadow: true),
          SizedBox(height: 16),
          Text(
            'Cuadre',
            style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, letterSpacing: -0.9, color: C.slate900),
          ),
          SizedBox(height: 12),
          Text.rich(
            TextSpan(
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: C.slate900, height: 1.3),
              children: [
                TextSpan(text: 'Se acabó el '),
                TextSpan(text: '“yo nomás tomé agua”', style: TextStyle(color: C.indigo600)),
                TextSpan(text: '.'),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 8),
          Text(
            'Escanea el ticket, comparte el QR y que cada quien marque lo suyo. Las cuentas cuadran en vivo.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: C.slate600, height: 1.4),
          ),
        ],
      );

  Widget _actions() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          PressableScale(
            onTap: () => _pick(ImageSource.camera),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: C.indigo600,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(color: C.indigo600.withValues(alpha: 0.3), blurRadius: 15, offset: const Offset(0, 10)),
                ],
              ),
              child: const Text(
                '📸 Escanear ticket',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ),
          PressableScale(
            onTap: () => _pick(ImageSource.gallery),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: C.slate200),
              ),
              child: const Text(
                'Elegir foto de la galería',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: C.slate700),
              ),
            ),
          ),
          TextButton(
            onPressed: _tryExample,
            style: TextButton.styleFrom(foregroundColor: C.indigo600),
            child: const Text(
              '¿Sin ticket a la mano? Prueba con uno de ejemplo',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
          if (_error != null) _Notice(text: _error!, background: C.red50, color: C.red700, center: true),
        ],
      );

  Widget _joinRow() => Row(
        spacing: 8,
        children: [
          Expanded(
            child: TextField(
              controller: _joinCode,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _join(),
              inputFormatters: [
                TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
              ],
              decoration: const InputDecoration(hintText: '¿Tienes un código de mesa?', counterText: ''),
            ),
          ),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _join,
              style: FilledButton.styleFrom(
                backgroundColor: C.slate900,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: const Text('Entrar', style: TextStyle(fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      );
}

class _UserError implements Exception {
  const _UserError(this.message);
  final String message;
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.background, required this.color, this.center = false});

  final String text;
  final Color background;
  final Color color;
  final bool center;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
        child: Text(
          text,
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: TextStyle(fontSize: 14, color: color),
        ),
      );
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    Widget step(int n, String bold, String rest) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: C.indigo100, shape: BoxShape.circle),
              child: Text('$n', style: const TextStyle(fontWeight: FontWeight.bold, color: C.indigo700)),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(fontSize: 14, color: C.slate700, height: 1.45),
                  children: [
                    TextSpan(text: bold, style: const TextStyle(fontWeight: FontWeight.bold)),
                    TextSpan(text: ' $rest'),
                  ],
                ),
              ),
            ),
          ],
        );

    Widget badge(String text, Color bg, Color fg) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
          child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
        );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          const Text('¿Cómo funciona?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: C.slate900)),
          step(1, 'Le tomas foto al ticket.',
              'Claude (la IA de Anthropic) lo lee y saca cada producto con su precio, aunque tenga rayones o promos.'),
          step(2, 'Compartes el QR con la mesa.',
              'Tus amigos entran desde su celular, sin descargar nada ni crear cuenta.'),
          step(3, 'Cada quien toca lo que consumió.',
              'Gracias a Supabase Realtime todos ven en vivo cuánto paga cada uno, con todo y propina.'),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              badge('Claude · Anthropic', C.orange100, C.orange800),
              badge('Supabase Realtime + Postgres', C.emerald100, C.emerald800),
              badge('App Flutter', C.sky100, C.sky800),
            ],
          ),
        ],
      ),
    );
  }
}
