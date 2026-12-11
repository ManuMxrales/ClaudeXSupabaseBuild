import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'identity.dart';
import 'models.dart';
import 'utils.dart';

enum BillStatus { loading, ready, notFound, error }

/// Port de `src/hooks/useBill.ts`: carga una mesa por código y la mantiene
/// sincronizada en vivo (Realtime + Presence). Comparte canal con la web.
class BillController extends ChangeNotifier {
  BillController(this.code);

  final String code;
  SupabaseClient get _db => Supabase.instance.client;

  BillStatus status = BillStatus.loading;
  Bill? bill;
  List<Item> items = const [];
  List<Participant> participants = const [];
  List<Claim> claims = const [];
  Set<String> onlineIds = const {};

  RealtimeChannel? _channel;
  String? _channelMeId;
  int _request = 0;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final request = ++_request;
    try {
      final row = await _db.from('bills').select().eq('code', code).maybeSingle();
      if (request != _request || _disposed) return;
      if (row == null) {
        status = BillStatus.notFound;
        _notify();
        return;
      }
      final b = Bill.fromJson(row);
      final results = await Future.wait([
        _db.from('items').select().eq('bill_id', b.id).order('position', ascending: true),
        _db.from('participants').select().eq('bill_id', b.id).order('created_at', ascending: true),
        _db.from('claims').select('item_id, participant_id, bill_id').eq('bill_id', b.id),
      ]);
      if (request != _request || _disposed) return; // llegó una carga más nueva
      bill = b;
      items = results[0].map(Item.fromJson).toList();
      participants = results[1].map(Participant.fromJson).toList();
      claims = results[2].map(Claim.fromJson).toList();
      status = BillStatus.ready;
      _notify();
    } catch (e) {
      debugPrint('Error cargando la mesa $code: $e');
      if (request != _request || _disposed) return;
      // Si ya teníamos datos, nos quedamos con ellos; Realtime volverá a intentar.
      if (bill == null) {
        status = BillStatus.error;
        _notify();
      }
    }
  }

  /// Abre (o reabre si cambió quién soy) el canal Realtime de la mesa.
  void connect(String? meId) {
    final b = bill;
    if (b == null || _disposed) return;
    if (_channel != null && _channelMeId == meId) return;
    _disconnect();
    _channelMeId = meId;

    final byBill = PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'bill_id', value: b.id);
    void reload(PostgresChangePayload _) => load();

    final channel = _db.channel('bill:${b.id}', opts: RealtimeChannelConfig(key: meId ?? newId()));
    channel
        .onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'items', filter: byBill, callback: reload)
        .onPostgresChanges(
            event: PostgresChangeEvent.all, schema: 'public', table: 'participants', filter: byBill, callback: reload)
        .onPostgresChanges(
            event: PostgresChangeEvent.insert, schema: 'public', table: 'claims', filter: byBill, callback: reload)
        // Los DELETE no se pueden filtrar en Realtime: recargamos y la consulta ya filtra por mesa.
        .onPostgresChanges(event: PostgresChangeEvent.delete, schema: 'public', table: 'claims', callback: reload)
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'bills',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: b.id),
          callback: reload,
        )
        .onPresenceSync((_) {
          onlineIds = channel.presenceState().map((s) => s.key).toSet();
          _notify();
        })
        .subscribe((status, error) async {
          if (status == RealtimeSubscribeStatus.subscribed && meId != null) {
            await channel.track({'online_at': DateTime.now().toUtc().toIso8601String()});
          }
        });
    _channel = channel;
  }

  void _disconnect() {
    final channel = _channel;
    _channel = null;
    if (channel != null) _db.removeChannel(channel);
  }

  Future<void> toggleClaim(String itemId, String meId) async {
    final b = bill;
    if (b == null) return;
    final mine = claims.any((c) => c.itemId == itemId && c.participantId == meId);
    // Optimista: se ve al instante; Realtime avisa a los demás.
    claims = mine
        ? claims.where((c) => !(c.itemId == itemId && c.participantId == meId)).toList()
        : [...claims, Claim(itemId: itemId, participantId: meId, billId: b.id)];
    _notify();
    try {
      if (mine) {
        await _db.from('claims').delete().match({'item_id': itemId, 'participant_id': meId});
      } else {
        await _db.from('claims').insert({'item_id': itemId, 'participant_id': meId, 'bill_id': b.id});
      }
    } catch (_) {
      await load();
    }
  }

  Future<void> setTip(double tipPercent) async {
    final b = bill;
    if (b == null) return;
    bill = b.copyWith(tipPercent: tipPercent);
    _notify();
    try {
      await _db.from('bills').update({'tip_percent': tipPercent}).eq('id', b.id);
    } catch (_) {
      await load();
    }
  }

  Future<Me> join(String name) async {
    final b = bill;
    if (b == null) throw StateError('Mesa no cargada');
    final participant = Participant(
      id: newId(),
      billId: b.id,
      name: name,
      color: participantColors[participants.length % participantColors.length],
    );
    await _db.from('participants').insert(participant.toJson());
    participants = [...participants, participant];
    _notify();
    return Me(id: participant.id, name: name);
  }

  @override
  void dispose() {
    _disposed = true;
    _disconnect();
    super.dispose();
  }
}
