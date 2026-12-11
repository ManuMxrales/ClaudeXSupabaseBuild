import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../core/bill_controller.dart';
import '../core/config.dart';
import '../core/identity.dart';
import '../core/models.dart';
import '../core/split.dart';
import '../core/utils.dart';
import '../widgets/theme.dart';
import '../widgets/ui.dart';

const _tipOptions = [0, 10, 15, 20];

/// Port de `src/pages/BillPage.tsx`: la mesa en vivo.
class BillPage extends StatefulWidget {
  const BillPage({super.key, required this.code});

  final String code;

  @override
  State<BillPage> createState() => _BillPageState();
}

class _BillPageState extends State<BillPage> with WidgetsBindingObserver {
  late final String _code = widget.code.toUpperCase();
  late final BillController _bill = BillController(_code);
  late Me? _me = Identity.instance.getMe(_code);
  bool _showShare = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bill.load().then((_) => _bill.connect(_me?.id));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Al volver de segundo plano pudimos perdernos cambios: recargamos.
    if (state == AppLifecycleState.resumed) _bill.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bill.dispose();
    super.dispose();
  }

  Future<void> _join(String name) async {
    final me = await _bill.join(name);
    await Identity.instance.saveMe(_code, me);
    setState(() => _me = me);
    _bill.connect(me.id); // reabre el canal para aparecer "en línea"
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _bill,
      builder: (context, _) {
        switch (_bill.status) {
          case BillStatus.loading:
            return const Centered(children: [Spinner()]);
          case BillStatus.notFound:
            return Centered(
              children: [
                Text.rich(TextSpan(children: [
                  const TextSpan(text: 'No existe la mesa '),
                  TextSpan(text: _code, style: const TextStyle(fontWeight: FontWeight.bold)),
                  const TextSpan(text: '.'),
                ])),
                TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: TextButton.styleFrom(foregroundColor: C.indigo600),
                  child: const Text('Volver al inicio', style: TextStyle(fontWeight: FontWeight.w500)),
                ),
              ],
            );
          case BillStatus.error:
            return Centered(
              children: [
                const Text('No se pudo cargar la mesa.'),
                TextButton(
                  onPressed: () => _bill.load().then((_) => _bill.connect(_me?.id)),
                  style: TextButton.styleFrom(foregroundColor: C.indigo600),
                  child: const Text('Reintentar'),
                ),
              ],
            );
          case BillStatus.ready:
            final bill = _bill.bill!;
            final me = _me;
            if (me == null || !_bill.participants.any((p) => p.id == me.id)) {
              return _JoinView(
                bill: bill,
                itemsCount: _bill.items.length,
                participants: _bill.participants,
                onJoin: _join,
              );
            }
            return _billView(bill, me);
        }
      },
    );
  }

  Widget _billView(Bill bill, Me me) {
    final split = computeSplit(bill, _bill.items, _bill.participants, _bill.claims);
    final byId = {for (final p in _bill.participants) p.id: p};
    String money(double n) => formatMoney(n, bill.currency);
    final mine = split.people.where((p) => p.participant.id == me.id).firstOrNull;

    return Scaffold(
      backgroundColor: C.slate50,
      body: Column(
        children: [
          _header(bill, money),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              children: [
                MaxWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 24,
                    children: [
                      _participantsRow(me),
                      _itemsSection(me, byId, money),
                      _tipSection(bill),
                      _summary(split, me, money),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: mine == null ? null : _footer(mine, money),
    );
  }

  Widget _header(Bill bill, String Function(double) money) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF2FFFFFF),
        border: Border(bottom: BorderSide(color: C.slate200)),
      ),
      child: SafeArea(
        bottom: false,
        child: MaxWidth(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  spacing: 12,
                  children: [
                    GestureDetector(onTap: () => Navigator.of(context).maybePop(), child: const Logo(size: 36)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (bill.establishment?.isNotEmpty ?? false) ? bill.establishment! : 'Mesa',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.slate900),
                          ),
                          Text(
                            'Mesa ${bill.code} · Ticket ${money(bill.total)}',
                            style: const TextStyle(fontSize: 12, color: C.slate500),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      onPressed: () => setState(() => _showShare = !_showShare),
                      style: FilledButton.styleFrom(
                        backgroundColor: C.indigo600,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      child: Text(_showShare ? 'Cerrar' : 'Invitar'),
                    ),
                  ],
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                child: _showShare ? _SharePanel(code: bill.code) : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _participantsRow(Me me) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final p in _bill.participants)
            Container(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Avatar(p: p, size: AvatarSize.sm, online: _bill.onlineIds.contains(p.id)),
                  Text(p.id == me.id ? 'Tú' : p.name, style: const TextStyle(fontSize: 14)),
                ],
              ),
            ),
        ],
      );

  Widget _itemsSection(Me me, Map<String, Participant> byId, String Function(double) money) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Toca lo que consumiste'),
        for (final item in _bill.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ItemCard(
              item: item,
              claimers: [
                for (final c in _bill.claims)
                  if (c.itemId == item.id && byId.containsKey(c.participantId)) byId[c.participantId]!,
              ],
              meId: me.id,
              money: money,
              onTap: () => _bill.toggleClaim(item.id, me.id),
            ),
          ),
      ],
    );
  }

  Widget _tipSection(Bill bill) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Propina'),
          Row(
            spacing: 8,
            children: [
              for (final t in _tipOptions)
                Expanded(
                  child: PressableScale(
                    onTap: () => _bill.setTip(t.toDouble()),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: bill.tipPercent == t ? C.slate900 : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: bill.tipPercent == t ? C.slate900 : C.slate200),
                      ),
                      child: Text(
                        '$t%',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: bill.tipPercent == t ? Colors.white : C.slate700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );

  Widget _summary(SplitResult split, Me me, String Function(double) money) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(padding: EdgeInsets.only(bottom: 4), child: SectionTitle('Cuánto paga cada quien')),
          for (final person in split.people)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                spacing: 12,
                children: [
                  Avatar(p: person.participant, size: AvatarSize.sm),
                  Expanded(
                    child: Text(
                      person.participant.id == me.id ? '${person.participant.name} (tú)' : person.participant.name,
                      style: const TextStyle(color: C.slate800),
                    ),
                  ),
                  Text(
                    money(person.total),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: tabular),
                  ),
                ],
              ),
            ),
          if (split.unassigned > 0.005)
            _banner(
              'Falta asignar ${money(split.unassigned)} · alguien se está haciendo el disimulado 👀',
              C.amber50,
              C.amber800,
            )
          else if (_bill.items.isNotEmpty)
            _banner('¡Cuadró! 🎉 Todo el ticket está asignado', C.emerald50, C.emerald800, bold: true, center: true),
          const SizedBox(height: 12),
          const Divider(height: 1, color: C.slate100),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total con propina', style: TextStyle(fontSize: 14, color: C.slate500)),
              Text(
                money(split.grandTotal),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: C.slate900,
                  fontFeatures: tabular,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _banner(String text, Color bg, Color fg, {bool bold = false, bool center = false}) => Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Text(
          text,
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: TextStyle(fontSize: 14, color: fg, fontWeight: bold ? FontWeight.w600 : FontWeight.normal),
        ),
      );

  Widget _footer(PersonTotal mine, String Function(double) money) {
    final breakdown = StringBuffer('Consumo ${money(mine.subtotal)}');
    if (mine.tax > 0) breakdown.write(' + imp. ${money(mine.tax)}');
    breakdown.write(' + propina ${money(mine.tip)}');

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF2FFFFFF),
        border: Border(top: BorderSide(color: C.slate200)),
      ),
      child: SafeArea(
        top: false,
        child: MaxWidth(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Tú pagas', style: TextStyle(fontSize: 12, color: C.slate500)),
                      Text(breakdown.toString(), style: const TextStyle(fontSize: 12, color: C.slate400)),
                    ],
                  ),
                ),
                Text(
                  money(mine.total),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: C.indigo600,
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.claimers,
    required this.meId,
    required this.money,
    required this.onTap,
  });

  final Item item;
  final List<Participant> claimers;
  final String meId;
  final String Function(double) money;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isMine = claimers.any((p) => p.id == meId);
    return PressableScale(
      scale: 0.99,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isMine ? C.indigo50 : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isMine ? C.indigo500 : C.slate200),
          boxShadow: isMine ? [BoxShadow(color: C.indigo500.withValues(alpha: 0.2), spreadRadius: 3)] : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: C.slate900),
                          children: [
                            if (item.quantity > 1)
                              TextSpan(text: '${item.quantity}× ', style: const TextStyle(color: C.slate500)),
                            TextSpan(text: item.name),
                          ],
                        ),
                      ),
                      if (claimers.length > 1)
                        Text(
                          '${money(item.lineTotal / claimers.length)} c/u entre ${claimers.length}',
                          style: const TextStyle(fontSize: 12, color: C.slate500),
                        ),
                    ],
                  ),
                ),
                Text(
                  money(item.lineTotal),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: C.slate900,
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
            if (claimers.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 8), child: AvatarStack(people: claimers))
            else
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Sin asignar',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: C.amber600),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SharePanel extends StatelessWidget {
  const _SharePanel({required this.code});

  final String code;

  Future<void> _share(BuildContext context) async {
    final url = Config.billUrl(code);
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        text: 'Únete a la mesa $code y marca lo que consumiste: $url',
        subject: 'Cuadre',
        // En iPad el menú de compartir necesita un punto de origen.
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        spacing: 12,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, 4))],
            ),
            child: QrImageView(data: Config.billUrl(code), size: 200, padding: EdgeInsets.zero),
          ),
          Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 14, color: C.slate500),
              children: [
                const TextSpan(text: 'Código de mesa: '),
                TextSpan(
                  text: code,
                  style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2.5, color: C.slate900),
                ),
              ],
            ),
          ),
          Builder(
            builder: (context) => OutlinedButton(
              onPressed: () => _share(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: C.slate900,
                backgroundColor: Colors.white,
                side: const BorderSide(color: C.slate200),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
              child: const Text('Compartir link'),
            ),
          ),
        ],
      ),
    );
  }
}

class _JoinView extends StatefulWidget {
  const _JoinView({required this.bill, required this.itemsCount, required this.participants, required this.onJoin});

  final Bill bill;
  final int itemsCount;
  final List<Participant> participants;
  final Future<void> Function(String name) onJoin;

  @override
  State<_JoinView> createState() => _JoinViewState();
}

class _JoinViewState extends State<_JoinView> {
  late final _name = TextEditingController(text: Identity.instance.lastName);
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onJoin(name);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo entrar a la mesa. Intenta de nuevo.';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.bill;
    final canSubmit = !_busy && _name.text.trim().isNotEmpty;
    return Scaffold(
      body: DecoratedBox(
        decoration: brandGradient,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: MaxWidth(
                maxWidth: 384,
                child: Column(
                  spacing: 20,
                  children: [
                    const Logo(size: 64),
                    Column(
                      children: [
                        const Text('Te invitaron a la mesa', style: TextStyle(fontSize: 14, color: C.slate500)),
                        Text(
                          (bill.establishment?.isNotEmpty ?? false) ? bill.establishment! : bill.code,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: C.slate900),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${widget.itemsCount} productos · ${formatMoney(bill.total, bill.currency)}',
                          style: const TextStyle(fontSize: 14, color: C.slate500),
                        ),
                      ],
                    ),
                    if (widget.participants.isNotEmpty)
                      AvatarStack(people: widget.participants, size: AvatarSize.md, overlap: 8),
                    TextField(
                      controller: _name,
                      autofocus: true,
                      maxLength: 20,
                      textAlign: TextAlign.center,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      style: const TextStyle(fontSize: 18),
                      decoration: const InputDecoration(hintText: '¿Cómo te llamas?', counterText: ''),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: canSubmit ? _submit : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: C.indigo600,
                          disabledBackgroundColor: C.indigo600.withValues(alpha: 0.5),
                          disabledForegroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                        child: Text(_busy ? 'Entrando…' : 'Entrar a la mesa'),
                      ),
                    ),
                    if (_error != null) Text(_error!, style: const TextStyle(fontSize: 14, color: C.red600)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
