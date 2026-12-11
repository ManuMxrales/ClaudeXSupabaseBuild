import 'models.dart';

class PersonTotal {
  const PersonTotal({
    required this.participant,
    required this.subtotal,
    required this.tax,
    required this.tip,
    required this.total,
  });

  final Participant participant;
  final double subtotal;
  final double tax;
  final double tip;
  final double total;
}

class SplitResult {
  const SplitResult({required this.people, required this.unassigned, required this.itemsSum, required this.grandTotal});

  final List<PersonTotal> people;
  final double unassigned;
  final double itemsSum;
  final double grandTotal;
}

/// Port de `src/lib/split.ts`.
/// Cada producto se divide en partes iguales entre quienes lo marcaron.
/// Impuesto (si se suma aparte) y propina se reparten en proporción al consumo.
SplitResult computeSplit(Bill bill, List<Item> items, List<Participant> participants, List<Claim> claims) {
  final subtotals = {for (final p in participants) p.id: 0.0};
  var itemsSum = 0.0;
  var unassigned = 0.0;

  for (final item in items) {
    final amount = item.lineTotal;
    itemsSum += amount;
    final who = [
      for (final c in claims)
        if (c.itemId == item.id && subtotals.containsKey(c.participantId)) c.participantId,
    ];
    if (who.isEmpty) {
      unassigned += amount;
      continue;
    }
    final share = amount / who.length;
    for (final id in who) {
      subtotals[id] = subtotals[id]! + share;
    }
  }

  final tipRate = bill.tipPercent / 100;
  final taxRate = itemsSum > 0 ? bill.tax / itemsSum : 0.0;

  final people = [
    for (final p in participants)
      () {
        final subtotal = subtotals[p.id] ?? 0;
        final tax = subtotal * taxRate;
        final tip = subtotal * tipRate;
        return PersonTotal(participant: p, subtotal: subtotal, tax: tax, tip: tip, total: subtotal + tax + tip);
      }(),
  ];

  final grandTotal = itemsSum + bill.tax + itemsSum * tipRate;
  return SplitResult(people: people, unassigned: unassigned, itemsSum: itemsSum, grandTotal: grandTotal);
}
