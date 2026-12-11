// Mismas tablas que supabase/migrations: bills, items, participants, claims.

/// Postgres `numeric` puede llegar como int, double o string.
double toDouble(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

class Bill {
  const Bill({
    required this.id,
    required this.code,
    required this.establishment,
    required this.currency,
    required this.tipPercent,
    required this.tax,
    required this.total,
  });

  final String id;
  final String code;
  final String? establishment;
  final String currency;
  final double tipPercent;
  final double tax;
  final double total;

  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
        id: j['id'] as String,
        code: j['code'] as String,
        establishment: j['establishment'] as String?,
        currency: (j['currency'] as String?) ?? 'MXN',
        tipPercent: toDouble(j['tip_percent']),
        tax: toDouble(j['tax']),
        total: toDouble(j['total']),
      );

  Bill copyWith({double? tipPercent}) => Bill(
        id: id,
        code: code,
        establishment: establishment,
        currency: currency,
        tipPercent: tipPercent ?? this.tipPercent,
        tax: tax,
        total: total,
      );
}

class Item {
  const Item({
    required this.id,
    required this.billId,
    required this.name,
    required this.quantity,
    required this.lineTotal,
    required this.position,
  });

  final String id;
  final String billId;
  final String name;
  final int quantity;
  final double lineTotal;
  final int position;

  factory Item.fromJson(Map<String, dynamic> j) => Item(
        id: j['id'] as String,
        billId: j['bill_id'] as String,
        name: j['name'] as String,
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        lineTotal: toDouble(j['line_total']),
        position: (j['position'] as num?)?.toInt() ?? 0,
      );
}

class Participant {
  const Participant({required this.id, required this.billId, required this.name, required this.color});

  final String id;
  final String billId;
  final String name;

  /// Hex `#rrggbb`, igual que en la web.
  final String color;

  factory Participant.fromJson(Map<String, dynamic> j) => Participant(
        id: j['id'] as String,
        billId: j['bill_id'] as String,
        name: j['name'] as String,
        color: j['color'] as String,
      );

  Map<String, dynamic> toJson() => {'id': id, 'bill_id': billId, 'name': name, 'color': color};
}

class Claim {
  const Claim({required this.itemId, required this.participantId, required this.billId});

  final String itemId;
  final String participantId;
  final String billId;

  factory Claim.fromJson(Map<String, dynamic> j) => Claim(
        itemId: j['item_id'] as String,
        participantId: j['participant_id'] as String,
        billId: j['bill_id'] as String,
      );

  Map<String, dynamic> toJson() => {'item_id': itemId, 'participant_id': participantId, 'bill_id': billId};
}

class ScannedItem {
  const ScannedItem({required this.name, required this.quantity, required this.lineTotal});

  final String name;
  final int quantity;
  final double lineTotal;
}

/// Respuesta de la Edge Function scan-ticket.
class ScanResult {
  const ScanResult({
    required this.establishment,
    required this.currency,
    required this.tax,
    required this.total,
    required this.items,
  });

  final String? establishment;
  final String currency;
  final double tax;
  final double total;
  final List<ScannedItem> items;

  factory ScanResult.fromJson(Map<String, dynamic> j) => ScanResult(
        establishment: j['establishment'] as String?,
        currency: (j['currency'] as String?) ?? 'MXN',
        tax: toDouble(j['tax']),
        total: toDouble(j['total']),
        items: [
          for (final it in (j['items'] as List? ?? const []).cast<Map<String, dynamic>>())
            ScannedItem(
              name: (it['name'] as String?) ?? 'Producto',
              quantity: (it['quantity'] as num?)?.toInt() ?? 1,
              lineTotal: toDouble(it['line_total']),
            ),
        ],
      );
}
