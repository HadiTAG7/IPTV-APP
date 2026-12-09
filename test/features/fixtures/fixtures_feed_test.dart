// "Matches": reading the public scoreboard, the team names looked for in
// TV guides, and when the saved schedule is read again. Synthetic data
// shaped like the feed's.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/fixtures/fixtures_feed.dart';
import 'package:iptv_player/features/fixtures/fixtures_model.dart';
import 'package:iptv_player/features/fixtures/fixtures_store.dart';

Map<String, Object?> _event({
  required String id,
  required String date,
  String uid = 's:600~l:775~e:1',
  String slug = '2026-27-league-phase',
  String state = 'pre',
  String statusName = 'STATUS_SCHEDULED',
  String shortDetail = 'Scheduled',
  String homeId = '359',
  String home = 'Arsenal',
  String awayId = '86',
  String away = 'Real Madrid',
  String homeScore = '0',
  String awayScore = '0',
}) => {
  'id': id,
  'uid': uid,
  'date': date,
  'season': {'slug': slug},
  'status': {
    'displayClock': "67'",
    'type': {'state': state, 'name': statusName, 'shortDetail': shortDetail},
  },
  'competitions': [
    {
      'competitors': [
        {
          'homeAway': 'home',
          'score': homeScore,
          'team': {
            'id': homeId,
            'displayName': home,
            'shortDisplayName': home,
            'abbreviation': home.substring(0, 3).toUpperCase(),
            'logo': 'http://127.0.0.1:9/$homeId.png',
          },
        },
        {
          'homeAway': 'away',
          'score': awayScore,
          'team': {'id': awayId, 'displayName': away},
        },
      ],
    },
  ],
};

void main() {
  group('parseFixtures', () {
    test('reads teams, kick-off, competition, state and score', () {
      final body = jsonEncode({
        'leagues': [{}],
        'events': [
          _event(id: '1', date: '2026-12-09T20:00Z'),
          _event(
            id: '2',
            date: '2026-12-09T17:45Z',
            uid: 's:600~l:21231~e:2',
            state: 'in',
            statusName: 'STATUS_SECOND_HALF',
            shortDetail: "67'",
            homeId: '929',
            home: 'Al Hilal',
            awayId: '817',
            away: 'Al Nassr',
            homeScore: '2',
            awayScore: '1',
          ),
          _event(
            id: '3',
            date: '2026-12-09T12:00Z',
            state: 'post',
            statusName: 'STATUS_POSTPONED',
          ),
          // Without a time or a team: skipped.
          {'id': '4', 'competitions': []},
        ],
      });
      final fixtures = parseFixtures(body);
      expect(fixtures.map((f) => f.id), ['1', '2', '3']);

      final ucl = fixtures[0];
      expect(ucl.start, DateTime.utc(2026, 12, 9, 20));
      expect(ucl.leagueId, 775);
      expect(ucl.competitionName(true), 'دوري أبطال أوروبا');
      expect(ucl.featured, isTrue);
      expect(ucl.home.name, 'Arsenal');
      expect(ucl.home.display(true), 'أرسنال');
      expect(ucl.away.display(true), 'ريال مدريد');
      expect(ucl.away.display(false), 'Real Madrid');
      // Logos over https only.
      expect(ucl.home.logo, 'https://127.0.0.1:9/359.png');
      expect(ucl.state, FixtureState.scheduled);
      expect(ucl.hasScore, isFalse);

      final live = fixtures[1];
      expect(live.state, FixtureState.live);
      expect(live.clock, "67'");
      expect(live.homeScore, '2');
      expect(live.awayScore, '1');
      expect(live.hasScore, isTrue);
      expect(live.competitionName(true), 'دوري روشن السعودي');

      expect(fixtures[2].state, FixtureState.off);
    });

    test('a body that is not a scoreboard throws', () {
      expect(() => parseFixtures('{"x":1}'), throwsFormatException);
      expect(() => parseFixtures('<html>'), throwsFormatException);
    });

    test('an unknown competition is named from its season slug', () {
      expect(
        leagueNameFromSeasonSlug('2026-27-english-premier-league'),
        'English Premier League',
      );
      expect(
        leagueNameFromSeasonSlug('2026-south-african-premiership'),
        'South African Premiership',
      );
      expect(leagueNameFromSeasonSlug('2026-27-league-phase'), '');
      expect(leagueNameFromSeasonSlug('2026-round-of-32'), '');
      expect(leagueNameFromSeasonSlug(''), '');
    });
  });

  test('the feed days cover the day before today to the day after the '
      'week', () {
    final days = fixturesFeedDays(DateTime(2026, 12, 31, 23));
    expect(days.first, '20261230');
    expect(days, hasLength(kFixturesDays + 2));
    expect(days.last, '20270107');
  });

  test('a team is looked for by its English, short, Arabic and plain '
      'names', () {
    const atletico = FixtureTeam(id: '1068', name: 'Atlético Madrid');
    expect(
      atletico.guideNames,
      containsAll(['Atlético Madrid', 'Atletico Madrid', 'أتلتيكو مدريد']),
    );
    const bournemouth = FixtureTeam(id: '349', name: 'AFC Bournemouth');
    expect(bournemouth.guideNames, contains('Bournemouth'));
    const unknown = FixtureTeam(id: '', name: 'Lion City Sailors');
    expect(unknown.guideNames, ['Lion City Sailors']);
    expect(unknown.display(true), 'Lion City Sailors');
  });

  group('FixturesSnapshot', () {
    final kickoff = DateTime(2026, 12, 10, 22).toUtc();
    Fixture fixture({FixtureState state = FixtureState.scheduled}) => Fixture(
      id: '1',
      start: kickoff,
      leagueId: 700,
      leagueName: '',
      home: const FixtureTeam(id: '359', name: 'Arsenal'),
      away: const FixtureTeam(id: '363', name: 'Chelsea'),
      state: state,
    );

    test('survives the round trip through JSON', () {
      final snapshot = FixturesSnapshot(
        fixtures: [
          fixture(),
          Fixture(
            id: '2',
            start: kickoff,
            leagueId: null,
            leagueName: 'Other',
            home: const FixtureTeam(id: '', name: 'A', logo: 'https://a'),
            away: const FixtureTeam(id: '', name: 'B'),
            state: FixtureState.live,
            homeScore: '1',
            awayScore: '0',
            clock: 'HT',
          ),
        ],
        fetchedAt: DateTime.utc(2026, 12, 10, 9),
      );
      final back = FixturesSnapshot.fromJson(
        jsonDecode(jsonEncode(snapshot.toJson())),
      );
      expect(back, isNotNull);
      expect(back!.fixtures, snapshot.fixtures);
      expect(back.fetchedAt, snapshot.fetchedAt);
      expect(FixturesSnapshot.fromJson({'version': 2}), isNull);
    });

    test('is read again the next day, after three hours, and every two '
        'minutes around a match', () {
      final fetched = DateTime(2026, 12, 10, 12).toUtc();
      final snapshot = FixturesSnapshot(
        fixtures: [fixture()],
        fetchedAt: fetched,
      );
      expect(snapshot.isStaleAt(fetched.add(const Duration(hours: 1))), false);
      expect(snapshot.isStaleAt(fetched.add(const Duration(hours: 3))), true);
      // The next local day.
      expect(snapshot.isStaleAt(DateTime(2026, 12, 11, 0, 5).toUtc()), true);
      // The clock went back.
      expect(
        snapshot.isStaleAt(fetched.subtract(const Duration(hours: 1))),
        true,
      );

      final nearKickoff = FixturesSnapshot(
        fixtures: [fixture()],
        fetchedAt: kickoff.subtract(const Duration(minutes: 5)),
      );
      expect(nearKickoff.isStaleAt(kickoff), true);
      expect(
        nearKickoff.isStaleAt(kickoff.subtract(const Duration(minutes: 4))),
        false,
      );
      final over = FixturesSnapshot(
        fixtures: [fixture(state: FixtureState.finished)],
        fetchedAt: kickoff.add(const Duration(minutes: 100)),
      );
      expect(over.isStaleAt(kickoff.add(const Duration(minutes: 110))), false);
    });
  });
}
