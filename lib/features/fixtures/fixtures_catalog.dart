// "Matches": the competitions the schedule knows by name (with their
// Arabic names and their usual Middle East broadcasters) and the Arabic
// names of the clubs that play in them.
//
// Ids are the public football feed's (see fixtures_feed.dart). A
// competition or club missing here still shows: under its feed name, and
// among "All competitions" only.

/// A competition the schedule knows.
class FixtureCompetition {
  const FixtureCompetition({
    required this.id,
    required this.en,
    required this.ar,
    required this.rank,
    this.featured = true,
    this.broadcasters = const [],
    this.international = const [],
  });

  /// The feed's league id.
  final int id;
  final String en;
  final String ar;

  /// Lower first, inside a day.
  final int rank;

  /// Shown under "Top competitions" (the default); otherwise only under
  /// "All competitions".
  final bool featured;

  /// The channel families that usually carry it in the Middle East. Only a
  /// hint: the page says the channels found this way are not confirmed.
  final List<FixtureBroadcaster> broadcasters;

  /// Channels that carry it elsewhere (Spain, the UK, Africa...): listed
  /// after the regional ones, also not confirmed.
  final List<FixtureBroadcaster> international;

  String name(bool arabic) => arabic ? ar : en;
}

/// A family of channels, found by name in the user's sources.
///
/// A channel belongs to it when its folded name contains every word of one
/// of [patterns] (e.g. `bein` and `sport`).
class FixtureBroadcaster {
  const FixtureBroadcaster(this.id, this.patterns, {this.exclude = const []});

  final String id;
  final List<List<String>> patterns;

  /// Words that rule a channel out (`hypermotion`: LaLiga's second
  /// division channel).
  final List<String> exclude;
}

const kBroadcasterBein = FixtureBroadcaster(
  'bein',
  [
    ['bein', 'sport'],
    ['بي ان', 'سبورت'],
    ['بين', 'سبورت'],
  ],
  exclude: ['news', 'haber'],
);
const kBroadcasterSsc = FixtureBroadcaster('ssc', [
  ['ssc'],
]);
const kBroadcasterThmanyah = FixtureBroadcaster('thmanyah', [
  ['thmanyah'],
  ['ثمانيه'],
]);
const kBroadcasterAdSports = FixtureBroadcaster('ad', [
  ['ad sport'],
  ['abu dhabi sport'],
  ['ابوظبي', 'رياض'],
  ['ابو ظبي', 'رياض'],
]);

// Elsewhere: the league's own channels and the main rights holders.
const _intlLaliga = [
  FixtureBroadcaster(
    'laliga',
    [
      ['laliga'],
      ['la liga'],
    ],
    exclude: ['hypermotion', 'smartbank', 'campeones', 'replay', 'highlight'],
  ),
  FixtureBroadcaster(
    'premier-sports',
    [
      ['premier sport'],
    ],
    exclude: ['rugby'],
  ),
  FixtureBroadcaster('supersport-laliga', [
    ['supersport', 'liga'],
  ]),
];
const _intlPremierLeague = [
  FixtureBroadcaster('sky-pl', [
    ['sky sport', 'premier league'],
    ['sky sport', 'main event'],
  ]),
  FixtureBroadcaster(
    'tnt-sports',
    [
      ['tnt sport'],
    ],
    exclude: ['cl', 'chile', 'argentina', 'mexico'],
  ),
  FixtureBroadcaster('supersport-pl', [
    ['supersport', 'premier'],
    ['supersport pl'],
  ]),
];
const _intlChampionsLeague = [
  FixtureBroadcaster(
    'tnt-sports',
    [
      ['tnt sport'],
    ],
    exclude: ['cl', 'chile', 'argentina', 'mexico'],
  ),
  FixtureBroadcaster('movistar-champions', [
    ['liga de campeones'],
    ['m+', 'champions'],
  ]),
  FixtureBroadcaster('canal-plus-foot', [
    ['canal+ foot'],
  ]),
];
const _intlSerieA = [
  FixtureBroadcaster('dazn-it', [
    ['dazn', 'it'],
  ]),
  FixtureBroadcaster('sky-calcio', [
    ['sky sport', 'calcio'],
  ]),
];
const _intlBundesliga = [
  FixtureBroadcaster('sky-bundesliga', [
    ['sky sport', 'bundesliga'],
  ]),
];

const _bein = [kBroadcasterBein];
const _saudi = [kBroadcasterThmanyah, kBroadcasterSsc];
const _afc = [kBroadcasterSsc, kBroadcasterBein, kBroadcasterAdSports];

/// The competitions the schedule names, by feed id.
const kFixtureCompetitions = <int, FixtureCompetition>{
  775: FixtureCompetition(
    id: 775,
    en: 'UEFA Champions League',
    ar: 'دوري أبطال أوروبا',
    rank: 0,
    broadcasters: _bein,
    international: _intlChampionsLeague,
  ),
  21231: FixtureCompetition(
    id: 21231,
    en: 'Saudi Pro League',
    ar: 'دوري روشن السعودي',
    rank: 1,
    broadcasters: _saudi,
  ),
  700: FixtureCompetition(
    id: 700,
    en: 'Premier League',
    ar: 'الدوري الإنجليزي',
    rank: 2,
    broadcasters: _bein,
    international: _intlPremierLeague,
  ),
  740: FixtureCompetition(
    id: 740,
    en: 'LALIGA',
    ar: 'الدوري الإسباني',
    rank: 3,
    broadcasters: _bein,
    international: _intlLaliga,
  ),
  3902: FixtureCompetition(
    id: 3902,
    en: 'AFC Champions League Elite',
    ar: 'دوري أبطال آسيا للنخبة',
    rank: 4,
    broadcasters: _afc,
  ),
  730: FixtureCompetition(
    id: 730,
    en: 'Serie A',
    ar: 'الدوري الإيطالي',
    rank: 5,
    broadcasters: _bein,
    international: _intlSerieA,
  ),
  720: FixtureCompetition(
    id: 720,
    en: 'Bundesliga',
    ar: 'الدوري الألماني',
    rank: 6,
    broadcasters: _bein,
    international: _intlBundesliga,
  ),
  710: FixtureCompetition(
    id: 710,
    en: 'Ligue 1',
    ar: 'الدوري الفرنسي',
    rank: 7,
    broadcasters: _bein,
  ),
  776: FixtureCompetition(
    id: 776,
    en: 'UEFA Europa League',
    ar: 'الدوري الأوروبي',
    rank: 8,
    broadcasters: _bein,
  ),
  20296: FixtureCompetition(
    id: 20296,
    en: 'UEFA Conference League',
    ar: 'دوري المؤتمر الأوروبي',
    rank: 9,
    broadcasters: _bein,
  ),
  22057: FixtureCompetition(
    id: 22057,
    en: "Saudi King's Cup",
    ar: 'كأس خادم الحرمين الشريفين',
    rank: 10,
    broadcasters: _saudi,
  ),
  2466: FixtureCompetition(
    id: 2466,
    en: 'AFC Champions League Two',
    ar: 'دوري أبطال آسيا 2',
    rank: 11,
    broadcasters: _afc,
  ),
  606: FixtureCompetition(
    id: 606,
    en: 'FIFA World Cup',
    ar: 'كأس العالم',
    rank: 12,
    broadcasters: _bein,
  ),
  5501: FixtureCompetition(
    id: 5501,
    en: 'FIFA Club World Cup',
    ar: 'كأس العالم للأندية',
    rank: 13,
    broadcasters: _bein,
  ),
  22902: FixtureCompetition(
    id: 22902,
    en: 'FIFA Intercontinental Cup',
    ar: 'كأس القارات للأندية',
    rank: 14,
    broadcasters: _bein,
  ),
  789: FixtureCompetition(
    id: 789,
    en: 'World Cup Qualifying - AFC',
    ar: 'تصفيات كأس العالم - آسيا',
    rank: 15,
    broadcasters: _afc,
  ),
  20219: FixtureCompetition(
    id: 20219,
    en: 'AFC Asian Cup',
    ar: 'كأس آسيا',
    rank: 16,
    broadcasters: _afc,
  ),
  3908: FixtureCompetition(
    id: 3908,
    en: 'Africa Cup of Nations',
    ar: 'كأس أمم أفريقيا',
    rank: 17,
    broadcasters: _bein,
  ),
  2391: FixtureCompetition(
    id: 2391,
    en: 'CAF Champions League',
    ar: 'دوري أبطال أفريقيا',
    rank: 18,
    broadcasters: _bein,
  ),
  2395: FixtureCompetition(
    id: 2395,
    en: 'UEFA Nations League',
    ar: 'دوري الأمم الأوروبية',
    rank: 19,
    broadcasters: _bein,
  ),
  3918: FixtureCompetition(
    id: 3918,
    en: 'FA Cup',
    ar: 'كأس الاتحاد الإنجليزي',
    rank: 20,
    broadcasters: _bein,
  ),
  3920: FixtureCompetition(
    id: 3920,
    en: 'Carabao Cup',
    ar: 'كأس الرابطة الإنجليزية',
    rank: 21,
    broadcasters: _bein,
  ),
  3951: FixtureCompetition(
    id: 3951,
    en: 'Copa del Rey',
    ar: 'كأس ملك إسبانيا',
    rank: 22,
    broadcasters: _bein,
  ),
  8102: FixtureCompetition(
    id: 8102,
    en: 'Spanish Supercopa',
    ar: 'كأس السوبر الإسباني',
    rank: 23,
    broadcasters: _bein,
  ),
  3956: FixtureCompetition(
    id: 3956,
    en: 'Coppa Italia',
    ar: 'كأس إيطاليا',
    rank: 24,
    broadcasters: _bein,
  ),
  8103: FixtureCompetition(
    id: 8103,
    en: 'Italian Supercoppa',
    ar: 'كأس السوبر الإيطالي',
    rank: 25,
    broadcasters: _bein,
  ),
  3954: FixtureCompetition(
    id: 3954,
    en: 'DFB-Pokal',
    ar: 'كأس ألمانيا',
    rank: 26,
    broadcasters: _bein,
  ),
  3952: FixtureCompetition(
    id: 3952,
    en: 'Coupe de France',
    ar: 'كأس فرنسا',
    rank: 27,
    broadcasters: _bein,
  ),
  3922: FixtureCompetition(
    id: 3922,
    en: 'International Friendly',
    ar: 'مباريات دولية ودية',
    rank: 28,
    broadcasters: _bein,
  ),
  715: FixtureCompetition(
    id: 715,
    en: 'Primeira Liga',
    ar: 'الدوري البرتغالي',
    rank: 40,
    featured: false,
  ),
  725: FixtureCompetition(
    id: 725,
    en: 'Eredivisie',
    ar: 'الدوري الهولندي',
    rank: 41,
    featured: false,
  ),
  3946: FixtureCompetition(
    id: 3946,
    en: 'Turkish Super Lig',
    ar: 'الدوري التركي',
    rank: 42,
    featured: false,
  ),
  3914: FixtureCompetition(
    id: 3914,
    en: 'EFL Championship',
    ar: 'دوري البطولة الإنجليزية',
    rank: 43,
    featured: false,
  ),
  19834: FixtureCompetition(
    id: 19834,
    en: 'Club Friendly',
    ar: 'مباريات ودية للأندية',
    rank: 44,
    featured: false,
  ),
  770: FixtureCompetition(
    id: 770,
    en: 'MLS',
    ar: 'الدوري الأمريكي',
    rank: 45,
    featured: false,
  ),
  630: FixtureCompetition(
    id: 630,
    en: 'Brazil Serie A',
    ar: 'الدوري البرازيلي',
    rank: 46,
    featured: false,
  ),
  745: FixtureCompetition(
    id: 745,
    en: 'Argentine LPF',
    ar: 'الدوري الأرجنتيني',
    rank: 47,
    featured: false,
  ),
  760: FixtureCompetition(
    id: 760,
    en: 'Liga MX',
    ar: 'الدوري المكسيكي',
    rank: 48,
    featured: false,
  ),
};

/// The Arabic names of clubs (and a few national teams), by feed team id.
/// The first name is shown; every name is also looked for in TV guides.
const kFixtureTeamNamesAr = <String, List<String>>{
  // England.
  '349': ['بورنموث'],
  '359': ['أرسنال', 'آرسنال'],
  '362': ['أستون فيلا'],
  '337': ['برينتفورد'],
  '331': ['برايتون'],
  '363': ['تشيلسي'],
  '388': ['كوفنتري سيتي', 'كوفنتري'],
  '384': ['كريستال بالاس'],
  '368': ['إيفرتون'],
  '370': ['فولهام'],
  '306': ['هال سيتي'],
  '373': ['إيبسويتش تاون', 'إيبسويتش'],
  '357': ['ليدز يونايتد', 'ليدز'],
  '364': ['ليفربول'],
  '382': ['مانشستر سيتي', 'مان سيتي'],
  '360': ['مانشستر يونايتد', 'مان يونايتد'],
  '361': ['نيوكاسل يونايتد', 'نيوكاسل'],
  '393': ['نوتنغهام فورست', 'نوتينغهام فورست'],
  '366': ['سندرلاند'],
  '367': ['توتنهام هوتسبير', 'توتنهام'],
  '380': ['وولفرهامبتون', 'وولفز'],
  '371': ['وست هام يونايتد', 'وست هام'],
  '375': ['ليستر سيتي', 'ليستر'],
  '376': ['ساوثهامبتون'],
  '379': ['بيرنلي'],
  // Spain.
  '96': ['ديبورتيفو ألافيس', 'ألافيس'],
  '93': ['أتلتيك بلباو', 'أتلتيك كلوب'],
  '1068': ['أتلتيكو مدريد'],
  '83': ['برشلونة'],
  '85': ['سيلتا فيغو'],
  '90': ['ديبورتيفو لاكورونيا', 'ديبورتيفو'],
  '3751': ['إلتشي'],
  '88': ['إسبانيول'],
  '2922': ['خيتافي'],
  '1538': ['ليفانتي'],
  '99': ['مالقا'],
  '97': ['أوساسونا'],
  '87': ['راسينغ سانتاندير'],
  '101': ['رايو فايكانو'],
  '244': ['ريال بيتيس'],
  '86': ['ريال مدريد'],
  '89': ['ريال سوسيداد'],
  '243': ['إشبيلية'],
  '94': ['فالنسيا'],
  '102': ['فياريال'],
  '84': ['مايوركا'],
  '9812': ['جيرونا'],
  // Italy.
  '103': ['ميلان', 'إيه سي ميلان'],
  '104': ['روما'],
  '105': ['أتالانتا'],
  '107': ['بولونيا'],
  '2925': ['كالياري'],
  '2572': ['كومو'],
  '109': ['فيورنتينا'],
  '4057': ['فروزينوني'],
  '3263': ['جنوى'],
  '110': ['إنتر ميلان', 'إنتر'],
  '111': ['يوفنتوس'],
  '112': ['لاتسيو'],
  '113': ['ليتشي'],
  '4007': ['مونزا'],
  '114': ['نابولي'],
  '115': ['بارما'],
  '3997': ['ساسولو'],
  '239': ['تورينو'],
  '118': ['أودينيزي'],
  '17530': ['فينيسيا'],
  // Germany.
  '598': ['يونيون برلين'],
  '131': ['باير ليفركوزن', 'ليفركوزن'],
  '132': ['بايرن ميونخ', 'بايرن ميونيخ'],
  '124': ['بوروسيا دورتموند', 'دورتموند'],
  '268': ['بوروسيا مونشنغلادباخ', 'مونشنغلادباخ'],
  '125': ['آينتراخت فرانكفورت', 'فرانكفورت'],
  '3841': ['أوغسبورغ'],
  '122': ['كولن'],
  '127': ['هامبورغ'],
  '2950': ['ماينز'],
  '11420': ['لايبزيغ', 'آر بي لايبزيغ'],
  '126': ['فرايبورغ'],
  '133': ['شالكه'],
  '7911': ['هوفنهايم'],
  '134': ['شتوتغارت'],
  '137': ['فيردر بريمن'],
  '138': ['فولفسبورغ'],
  // France.
  '172': ['أوكسير'],
  '174': ['موناكو'],
  '7868': ['أنجيه'],
  '6997': ['بريست'],
  '3236': ['لوهافر'],
  '175': ['لانس'],
  '166': ['ليل'],
  '273': ['لوريان'],
  '167': ['ليون'],
  '176': ['مارسيليا'],
  '2502': ['نيس'],
  '6851': ['باريس إف سي'],
  '160': ['باريس سان جيرمان'],
  '169': ['رين'],
  '180': ['ستراسبورغ'],
  '179': ['تولوز'],
  // Saudi Arabia.
  '21833': ['أبها'],
  '8346': ['الأهلي'],
  '131746': ['الدرعية'],
  '8363': ['الاتفاق'],
  '21446': ['الفيصلي'],
  '13033': ['الفتح'],
  '21827': ['الفيحاء'],
  '21964': ['الحزم'],
  '929': ['الهلال'],
  '2276': ['الاتحاد'],
  '21829': ['الخليج'],
  '22028': ['الخلود'],
  '817': ['النصر'],
  '22022': ['القادسية'],
  '21965': ['الرياض'],
  '793': ['الشباب'],
  '18459': ['التعاون'],
  '130899': ['نيوم'],
  '21966': ['الأخدود'],
  '21828': ['ضمك'],
  // Portugal, the Netherlands, Turkey.
  '1929': ['بنفيكا'],
  '2994': ['براغا'],
  '437': ['بورتو'],
  '2250': ['سبورتينغ لشبونة'],
  '139': ['أياكس'],
  '142': ['فينورد'],
  '148': ['آيندهوفن'],
  '140': ['ألكمار'],
  '1895': ['بشكتاش'],
  '436': ['فنربخشة'],
  '432': ['غلطة سراي'],
  '997': ['طرابزون سبور'],
};

/// More English names a club goes by in TV guides, by feed team id.
const kFixtureTeamAliasesEn = <String, List<String>>{
  '360': ['Man United', 'Man Utd'],
  '382': ['Man City'],
  '367': ['Tottenham', 'Spurs'],
  '349': ['Bournemouth'],
  '331': ['Brighton'],
  '361': ['Newcastle'],
  '393': ["Nott'm Forest", 'Nottingham'],
  '1068': ['Atletico Madrid', 'Atleti'],
  '93': ['Athletic Bilbao'],
  '110': ['Inter Milan', 'Inter'],
  '103': ['Milan'],
  '104': ['Roma'],
  '132': ['Bayern', 'Bayern Munchen', 'Bayern München'],
  '124': ['Dortmund', 'BVB'],
  '131': ['Leverkusen'],
  '11420': ['Leipzig'],
  '160': ['PSG', 'Paris SG', 'Paris Saint Germain'],
  '176': ['Olympique Marseille', 'OM'],
  '167': ['Olympique Lyonnais'],
  '2250': ['Sporting Lisbon', 'Sporting'],
  '148': ['PSV'],
  '139': ['Ajax'],
  '142': ['Feyenoord'],
  '929': ['Al-Hilal', 'Alhilal'],
  '817': ['Al-Nassr', 'Alnassr'],
  '2276': ['Al-Ittihad', 'Ittihad'],
  '8346': ['Al-Ahli', 'Al Ahli Saudi'],
  '793': ['Al-Shabab'],
  '8363': ['Al-Ettifaq', 'Al Ettifaq'],
  '22022': ['Al-Qadsiah', 'Al Qadisiyah'],
  '18459': ['Al-Taawoun', 'Al Taawon'],
};
