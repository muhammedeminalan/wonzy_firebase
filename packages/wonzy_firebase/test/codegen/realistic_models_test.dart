// What was written shows in the next read.
// ignore_for_file: unused_result

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import 'models/message.dart';
import 'models/movie.dart';
import 'models/movie_collection.dart' as c;
import 'models/order.dart';
import 'models/profile.dart';

final _time = DateTime.utc(2027, 1, 2, 3, 4, 5);

void main() {
  late FakeFirebaseFirestore db;
  late WonzyFire fire;

  setUp(() {
    db = FakeFirebaseFirestore();
    fire = WonzyFire(db);
  });

  Future<Map<String, Object?>> stored(String path) async =>
      (await db.doc(path).get()).data()!;

  test('an order', () async {
    final customer = db.doc('users/ada');
    await fire.orders.set(
      'a',
      Order(
        id: 'a',
        customer: customer,
        lines: const [
          OrderLine(product: 'board', price: Money(2500)),
          OrderLine(product: 'pawn', price: Money(150), quantity: 2),
        ],
        discount: const Money(300),
        history: {'open': _time},
      ),
    );

    expect(await stored('orders/a'), {
      'customer': customer,
      'lines': [
        {
          'product': 'board',
          'price': {'cents': 2500, 'currency': 'EUR'},
          'quantity': 1,
        },
        {
          'product': 'pawn',
          'price': {'cents': 150, 'currency': 'EUR'},
          'quantity': 2,
        },
      ],
      'status': 'open',
      'shipTo': null,
      'discount': {'cents': 300, 'currency': 'EUR'},
      'history': {'open': Timestamp.fromDate(_time)},
      'note': null,
      'createdAt': isNotNull,
      'updatedAt': isNotNull,
      'isDeleted': false,
      'deletedAt': null,
      'deletedBy': null,
    });

    await fire.orders.update(
      'a',
      (o) => [
        o.status.set(OrderStatus.paid),
        o.discount.cents.increment(100),
        o.shipTo.set(const ShippingAddress(street: 'x', city: 'Izmir')),
      ],
    );
    final paid = await fire.orders
        .where((o) => o.shipTo.city.isEqualTo('Izmir'))
        .where((o) => o.status.isIn([OrderStatus.paid, OrderStatus.shipped]))
        .getList();
    final order = paid.dataOrNull!.single;
    expect(order.cents, 2400);
    expect(order.customer.path, 'users/ada');
    expect(order.history, {'open': _time});
    expect(order.lines.last.quantity, 2);

    await fire.orders.softDelete('a', actorId: 'ada');
    final deleted = await fire.orders.includeDeleted().getList();
    expect(deleted.dataOrNull!.single.isDeleted, isTrue);
    expect(deleted.dataOrNull!.single.deletedBy, 'ada');
  });

  test('a profile', () async {
    await fire.profiles.set(
      'ada',
      Profile(
        uid: 'ada',
        displayName: 'Ada',
        birthday: _time,
        interests: const {Interest.chess, Interest.music},
        home: const GeoPoint(38.4, 27.1),
        isOnline: true,
      ),
    );

    expect(await stored('users/ada'), {
      'display_name': 'Ada',
      'birthday': Timestamp.fromDate(_time),
      'photo_url': null,
      'interests': ['chess', 'music'],
      'home': const GeoPoint(38.4, 27.1),
      'settings': {
        'language': 'en',
        'textScale': 1.0,
        'mutedChats': <Object?>[],
      },
      'createdAt': isNotNull,
      'updatedAt': isNotNull,
    });

    await fire.profiles.update(
      'ada',
      (p) => [
        p.settings.mutedChats.arrayUnion(['a']),
        p.interests.arrayRemove([Interest.music]),
      ],
    );
    final found = await fire.profiles
        .where((p) => p.interests.contains(Interest.chess))
        .where((p) => p.documentId.isEqualTo('ada'))
        .getList();
    final profile = found.dataOrNull!.single;
    expect(profile.uid, 'ada');
    expect(profile.birthday, _time);
    expect(profile.interests, {Interest.chess});
    expect(profile.settings.mutedChats, ['a']);
    expect(profile.isOnline, isFalse);
  });

  test('a message, which has two parents', () async {
    final messages = fire.messages(teamId: 't', channelId: 'c');
    final thumbnail = Blob(Uint8List.fromList([1, 2]));
    await messages.set(
      'm',
      Message(
        'm',
        const MessageAuthor(id: 'ada', name: 'Ada'),
        'Hello',
        attachments: [Attachment(url: 'x', thumbnail: thumbnail)],
        reactions: const {
          'heart': ['bob'],
        },
        seenBy: {'bob': _time, 'eve': null},
      ),
    );

    expect(await stored('teams/t/channels/c/messages/m'), {
      'author': {'id': 'ada', 'name': 'Ada'},
      'text': 'Hello',
      'kind': 'text',
      'attachments': [
        {'url': 'x', 'size': null, 'thumbnail': thumbnail},
      ],
      'reactions': {
        'heart': ['bob'],
      },
      'seenBy': {'bob': Timestamp.fromDate(_time), 'eve': null},
      'replyTo': null,
      'createdAt': isNotNull,
      'updatedAt': isNotNull,
    });

    final found = await messages
        .where((m) => m.author.id.isEqualTo('ada'))
        .orderBy((m) => m.createdAt.descending())
        .getList();
    final message = found.dataOrNull!.single;
    expect(message.author.name, 'Ada');
    expect(message.reactions, {
      'heart': ['bob'],
    });
    expect(message.seenBy, {'bob': _time, 'eve': null});
    expect(message.attachments.single.thumbnail, thumbnail);
  });

  test('a movie, whose factories create objects of one class', () async {
    await fire.movies.set(
      'a',
      const Movie(
        id: 'a',
        title: 'Alien',
        lead: Role('Ripley', salary: 9),
        partOf: c.MovieCollection('Alien'),
      ),
    );
    await fire.movies.set('b', const Movie.untitled(id: 'b'));
    await fire.movies.update('b', (m) => [m.lead.set(const Role.extra())]);

    expect(await stored('movies/a'), {
      'title': 'Alien',
      'lead': {'name': 'Ripley', 'salary': 9},
      'partOf': {'title': 'Alien'},
      'createdAt': isNotNull,
      'updatedAt': isNotNull,
    });
    final found = await fire.movies
        .orderBy((m) => m.title.ascending())
        .getList();
    final [alien, untitled] = found.dataOrNull!;
    expect((alien.id, alien.title), ('a', 'Alien'));
    expect((alien.lead?.name, alien.lead?.salary), ('Ripley', 9));
    expect(alien.partOf?.title, 'Alien');
    expect((untitled.id, untitled.title), ('b', 'Untitled'));
    expect((untitled.lead?.name, untitled.lead?.salary), ('Extra', 1));
  });
}
