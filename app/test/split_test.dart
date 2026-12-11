import 'package:cuadre/core/models.dart';
import 'package:cuadre/core/split.dart';
import 'package:flutter_test/flutter_test.dart';

Bill bill({double tip = 10, double tax = 0}) =>
    Bill(id: 'b', code: 'ABC123', establishment: null, currency: 'MXN', tipPercent: tip, tax: tax, total: 0);

Item item(String id, double total) =>
    Item(id: id, billId: 'b', name: id, quantity: 1, lineTotal: total, position: 0);

Participant person(String id) => Participant(id: id, billId: 'b', name: id, color: '#6366f1');

Claim claim(String itemId, String who) => Claim(itemId: itemId, participantId: who, billId: 'b');

void main() {
  test('un producto compartido se divide en partes iguales', () {
    final r = computeSplit(
      bill(tip: 0),
      [item('pizza', 300), item('agua', 30)],
      [person('ana'), person('beto')],
      [claim('pizza', 'ana'), claim('pizza', 'beto'), claim('agua', 'ana')],
    );
    expect(r.people[0].total, 180);
    expect(r.people[1].total, 150);
    expect(r.unassigned, 0);
    expect(r.grandTotal, 330);
  });

  test('propina e impuesto se reparten en proporción al consumo', () {
    final r = computeSplit(
      bill(tip: 10, tax: 20),
      [item('a', 100), item('b', 100)],
      [person('ana'), person('beto')],
      [claim('a', 'ana'), claim('b', 'beto')],
    );
    expect(r.people[0].tip, closeTo(10, 1e-9));
    expect(r.people[0].tax, closeTo(10, 1e-9));
    expect(r.people[0].total, closeTo(120, 1e-9));
    expect(r.grandTotal, closeTo(240, 1e-9));
  });

  test('lo que nadie marcó queda sin asignar', () {
    final r = computeSplit(bill(), [item('a', 50), item('b', 70)], [person('ana')], [claim('a', 'ana')]);
    expect(r.unassigned, 70);
    expect(r.people.single.subtotal, 50);
  });

  test('ignora marcas de personas que ya no están en la mesa', () {
    final r = computeSplit(bill(tip: 0), [item('a', 100)], [person('ana')], [claim('a', 'ana'), claim('a', 'fantasma')]);
    expect(r.people.single.subtotal, 100);
  });
}
