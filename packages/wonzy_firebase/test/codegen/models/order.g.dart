// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'order.dart';

// **************************************************************************
// Generator: WonzyFirebaseCodegen
// **************************************************************************

@wonzyCodegenV1
Order _$OrderFromDoc(FireDoc $doc) {
  final $fields = FireMapReader('Order', $doc.data);
  return Order(
    id: $doc.id,
    customer: $fields['customer'].asReference(),
    lines: $fields['lines'].asList(
      ($value) => $value.asModel(OrderLineFireModel.fromFireMap),
    ),
    status: $fields['status'].orDefault(
      OrderStatus.open,
      ($value) => $value.asEnum(OrderStatus.values),
    ),
    shipTo: $fields['shipTo'].orNull(
      ($value) => $value.asModel(ShippingAddressFireModel.fromFireMap),
    ),
    discount: $fields['discount'].orDefault(
      const Money(0),
      ($value) => $value.asModel(MoneyFireModel.fromFireMap),
    ),
    history: $fields['history'].orDefault(
      const {},
      ($value) => $value.asMap(($value) => $value.asDateTime()),
    ),
    note: $fields['note'].orNull(($value) => $value.asString()),
    createdAt: $fields['createdAt'].orNull(($value) => $value.asDateTime()),
    updatedAt: $fields['updatedAt'].orNull(($value) => $value.asDateTime()),
    isDeleted: $fields['isDeleted'].orDefault(
      false,
      ($value) => $value.asBool(),
    ),
    deletedAt: $fields['deletedAt'].orNull(($value) => $value.asDateTime()),
    deletedBy: $fields['deletedBy'].orNull(($value) => $value.asString()),
  );
}

Map<String, Object?> _$OrderToMap(Order $model) => {
  'customer': $model.customer,
  'lines': $model.lines
      .map(($value) => OrderLineFireModel($value).toFireMap())
      .toList(),
  'status': EnumName($model.status).name,
  'shipTo': switch ($model.shipTo) {
    final $value? => ShippingAddressFireModel($value).toFireMap(),
    null => null,
  },
  'discount': MoneyFireModel($model.discount).toFireMap(),
  'history': $model.history,
  'note': $model.note,
  'createdAt': $model.createdAt,
  'updatedAt': $model.updatedAt,
  'isDeleted': $model.isDeleted,
  'deletedAt': $model.deletedAt,
  'deletedBy': $model.deletedBy,
};

/// The fields of [Order].
final class OrderFields extends TypedFields {
  /// Creates the fields.
  const OrderFields();

  /// [Order.customer]
  FieldRef<DocumentReference<Map<String, Object?>>> get customer =>
      const FieldRef(['customer']);

  /// [Order.lines]
  ListFieldRef<OrderLine, List<OrderLine>> get lines => ListFieldRef(const [
    'lines',
  ], encodeItem: ($value) => OrderLineFireModel($value).toFireMap());

  /// [Order.status]
  FieldRef<OrderStatus> get status =>
      FieldRef(const ['status'], encode: ($value) => EnumName($value).name);

  /// [Order.shipTo]
  ShippingAddressFieldRef<ShippingAddress?> get shipTo =>
      const ShippingAddressFieldRef(['shipTo']);

  /// [Order.discount]
  MoneyFieldRef<Money> get discount => const MoneyFieldRef(['discount']);

  /// [Order.history]
  FieldRef<Map<String, DateTime>> get history => const FieldRef(['history']);

  /// [Order.note]
  FieldRef<String?> get note => const FieldRef(['note']);

  /// [Order.createdAt]
  FieldRef<DateTime?> get createdAt => const FieldRef(['createdAt']);

  /// [Order.updatedAt]
  FieldRef<DateTime?> get updatedAt => const FieldRef(['updatedAt']);

  /// [Order.isDeleted]
  FieldRef<bool> get isDeleted => const FieldRef(['isDeleted']);

  /// [Order.deletedAt]
  FieldRef<DateTime?> get deletedAt => const FieldRef(['deletedAt']);

  /// [Order.deletedBy]
  FieldRef<String?> get deletedBy => const FieldRef(['deletedBy']);
}

/// The collection of [Order].
final class OrderCollection
    extends TypedSoftDeleteCollection<Order, OrderFields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
  OrderCollection(super.fire, {super.cache})
    : super(
        path: 'orders',
        fields: const OrderFields(),
        fromDoc: _$OrderFromDoc,
        toMap: _$OrderToMap,
      );
}

/// The accessor of [OrderCollection].
extension OrderWonzyFire on WonzyFire {
  /// The collection of [Order], without a cache in memory.
  OrderCollection get orders => OrderCollection(this);
}

@wonzyCodegenV1
OrderLine _$OrderLineFromMap(
  Map<String, Object?> $map, [
  FireValueReader? $place,
]) {
  final $fields = FireMapReader('OrderLine', $map, $place);
  return OrderLine(
    product: $fields['product'].asString(),
    price: $fields['price'].asModel(MoneyFireModel.fromFireMap),
    quantity: $fields['quantity'].orDefault(1, ($value) => $value.asInt()),
  );
}

Map<String, Object?> _$OrderLineToMap(OrderLine $model) => {
  'product': $model.product,
  'price': MoneyFireModel($model.price).toFireMap(),
  'quantity': $model.quantity,
};

/// Stores the model inside of a document.
extension OrderLineFireModel on OrderLine {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static OrderLine fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$OrderLineFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$OrderLineToMap(this);
}

/// The fields of [OrderLine] inside of a document.
final class OrderLineFieldRef<V extends OrderLine?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const OrderLineFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(OrderLine? $value) =>
      $value == null ? null : _$OrderLineToMap($value);

  /// [OrderLine.product]
  FieldRef<String> get product => FieldRef(pathOf('product'));

  /// [OrderLine.price]
  MoneyFieldRef<Money> get price => MoneyFieldRef(pathOf('price'));

  /// [OrderLine.quantity]
  FieldRef<int> get quantity => FieldRef(pathOf('quantity'));
}

@wonzyCodegenV1
Money _$MoneyFromMap(Map<String, Object?> $map, [FireValueReader? $place]) {
  final $fields = FireMapReader('Money', $map, $place);
  return Money(
    $fields['cents'].asInt(),
    currency: $fields['currency'].orDefault(
      'EUR',
      ($value) => $value.asString(),
    ),
  );
}

Map<String, Object?> _$MoneyToMap(Money $model) => {
  'cents': $model.cents,
  'currency': $model.currency,
};

/// Stores the model inside of a document.
extension MoneyFireModel on Money {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static Money fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$MoneyFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$MoneyToMap(this);
}

/// The fields of [Money] inside of a document.
final class MoneyFieldRef<V extends Money?> extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const MoneyFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(Money? $value) =>
      $value == null ? null : _$MoneyToMap($value);

  /// [Money.cents]
  FieldRef<int> get cents => FieldRef(pathOf('cents'));

  /// [Money.currency]
  FieldRef<String> get currency => FieldRef(pathOf('currency'));
}

@wonzyCodegenV1
ShippingAddress _$ShippingAddressFromMap(
  Map<String, Object?> $map, [
  FireValueReader? $place,
]) {
  final $fields = FireMapReader('ShippingAddress', $map, $place);
  return ShippingAddress(
    street: $fields['street'].asString(),
    city: $fields['city'].asString(),
    postalCode: $fields['postal_code'].orNull(($value) => $value.asString()),
  );
}

Map<String, Object?> _$ShippingAddressToMap(ShippingAddress $model) => {
  'street': $model.street,
  'city': $model.city,
  'postal_code': $model.postalCode,
};

/// Stores the model inside of a document.
extension ShippingAddressFireModel on ShippingAddress {
  /// Reads the [map] that [toFireMap] wrote. Every time in it is a [DateTime],
  /// not a `Timestamp` of the SDK.
  ///
  /// Throws a [FormatException] with the name of a field that does not fit.
  static ShippingAddress fromFireMap(
    Map<String, Object?> map, [
    FireValueReader? place,
  ]) => _$ShippingAddressFromMap(map, place);

  /// The map that Firestore stores.
  Map<String, Object?> toFireMap() => _$ShippingAddressToMap(this);
}

/// The fields of [ShippingAddress] inside of a document.
final class ShippingAddressFieldRef<V extends ShippingAddress?>
    extends MapFieldRef<V> {
  /// Creates a reference to the map at a path.
  const ShippingAddressFieldRef(super.segments) : super(encode: _encode);

  static Object? _encode(ShippingAddress? $value) =>
      $value == null ? null : _$ShippingAddressToMap($value);

  /// [ShippingAddress.street]
  FieldRef<String> get street => FieldRef(pathOf('street'));

  /// [ShippingAddress.city]
  FieldRef<String> get city => FieldRef(pathOf('city'));

  /// [ShippingAddress.postalCode]
  FieldRef<String?> get postalCode => FieldRef(pathOf('postal_code'));
}
