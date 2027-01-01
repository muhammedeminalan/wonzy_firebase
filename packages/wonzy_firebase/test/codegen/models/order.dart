import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'order.g.dart';

enum OrderStatus { open, paid, shipped, returned }

/// An order of a shop. What a document does not store is calculated.
@FireCollection('orders', softDelete: true)
class Order {
  const Order({
    required this.id,
    required this.customer,
    required this.lines,
    this.status = OrderStatus.open,
    this.shipTo,
    this.discount = const Money(0),
    this.history = const {},
    this.note,
    this.createdAt,
    this.updatedAt,
    this.isDeleted = false,
    this.deletedAt,
    this.deletedBy,
  });

  final String id;
  final DocumentReference<Map<String, dynamic>> customer;
  final List<OrderLine> lines;
  final OrderStatus status;
  final ShippingAddress? shipTo;
  final Money discount;

  /// When the order got a status, under the name of the status.
  final Map<String, DateTime> history;
  final String? note;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isDeleted;
  final DateTime? deletedAt;
  final String? deletedBy;

  int get cents =>
      lines.fold(-discount.cents, (total, line) => total + line.cents);
}

@FireModel()
class OrderLine {
  const OrderLine({
    required this.product,
    required this.price,
    this.quantity = 1,
  });

  final String product;
  final Money price;
  final int quantity;

  int get cents => price.cents * quantity;
}

@FireModel()
class Money {
  const Money(this.cents, {this.currency = 'EUR'});

  final int cents;
  final String currency;
}

@FireModel()
class ShippingAddress {
  const ShippingAddress({
    required this.street,
    required this.city,
    this.postalCode,
  });

  final String street;
  final String city;
  @FireField(name: 'postal_code')
  final String? postalCode;
}
