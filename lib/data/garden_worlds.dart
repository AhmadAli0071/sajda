import '../models/garden.dart';

/// Ten-garden Prayer Garden journey.
///
/// Every garden starts empty and grows through earned elements: trees from
/// complete prayer days, flowers/birds/animals from tasbeeh sets. Gardens
/// unlock one after another as the previous garden is completed.
const List<GardenWorld> gardenWorlds = [
  GardenWorld(
    id: 'oasis_garden',
    nameEn: 'Oasis Garden',
    nameUr: 'نخلستان باغ',
    descriptionEn:
        'Palm trees, oasis flowers and clear water streams rising from warm sand.',
    descriptionUr:
        'کھجور کے درخت، نخلستان کے پھول اور گرم ریت سے ابلتے صاف پانی کی ندیاں۔',
    phase: GardenPhase.simple,
  ),
  GardenWorld(
    id: 'snow_garden',
    nameEn: 'Snow Garden',
    nameUr: 'برفانی باغ',
    descriptionEn:
        'Snow-dusted trees and cold-climate flowers beneath a quiet winter sky.',
    descriptionUr:
        'خاموش سردیوں کے آسمان تلے برف سے ڈھکے درخت اور سرد آب و ہوا کے پھول۔',
    phase: GardenPhase.simple,
  ),
  GardenWorld(
    id: 'orchard_garden',
    nameEn: 'Orchard Garden',
    nameUr: 'باغِ میوہ',
    descriptionEn:
        'Fruit-bearing trees in neat rows with blossoms drifting between them.',
    descriptionUr:
        'قطاروں میں پھل دار درخت اور اُن کے درمیان بکھرتے پھول۔',
    phase: GardenPhase.simple,
  ),
  GardenWorld(
    id: 'coastal_garden',
    nameEn: 'Coastal Garden',
    nameUr: 'ساحلی باغ',
    descriptionEn:
        'Coastal trees and flowers beside turquoise water where seabirds circle.',
    descriptionUr:
        'فیروزی پانی کے کنارے ساحلی درخت اور پھول، جہاں سمندری پرندے چکر لگاتے ہیں۔',
    phase: GardenPhase.moderate,
    requiredBirds: gardenBirdsTarget,
  ),
  GardenWorld(
    id: 'peace_garden',
    nameEn: 'Peace Garden',
    nameUr: 'باغِ سکون',
    descriptionEn:
        'Calm trees, serene flowers and soft white doves gliding through still air.',
    descriptionUr:
        'پرسکون درخت، سکون بخش پھول اور خاموش فضا میں اڑتے نرم سفید کبوتر۔',
    phase: GardenPhase.moderate,
    requiredBirds: gardenBirdsTarget,
  ),
  GardenWorld(
    id: 'desert_garden',
    nameEn: 'Desert Garden',
    nameUr: 'صحرائی باغ',
    descriptionEn:
        'Desert trees, hardy flowers, circling birds and camels crossing the dunes.',
    descriptionUr:
        'صحرائی درخت، مضبوط پھول، چکر لگاتے پرندے اور ٹیلوں پر چلتے اونٹ۔',
    phase: GardenPhase.immersive,
    requiredBirds: gardenBirdsTarget,
    requiredAnimals: gardenAnimalsTarget,
  ),
  GardenWorld(
    id: 'mountain_garden',
    nameEn: 'Mountain Garden',
    nameUr: 'پہاڑی باغ',
    descriptionEn:
        'Alpine trees, mountain flowers, soaring birds and goats on rocky slopes.',
    descriptionUr:
        'الپائن درخت، پہاڑی پھول، بلند اڑتے پرندے اور چٹانی ڈھلوانوں پر بکریاں۔',
    phase: GardenPhase.immersive,
    requiredBirds: gardenBirdsTarget,
    requiredAnimals: gardenAnimalsTarget,
  ),
  GardenWorld(
    id: 'emerald_forest',
    nameEn: 'Emerald Forest',
    nameUr: 'زمرد جنگل',
    descriptionEn:
        'Deep forest trees, woodland flowers, singing birds and shy deer among ferns.',
    descriptionUr:
        'گہرے جنگل کے درخت، جنگلی پھول، گاتے پرندے اور سروں کے بیچ شرماہر ہرن۔',
    phase: GardenPhase.immersive,
    requiredBirds: gardenBirdsTarget,
    requiredAnimals: gardenAnimalsTarget,
  ),
  GardenWorld(
    id: 'meadow_garden',
    nameEn: 'Meadow Garden',
    nameUr: 'مرغزار باغ',
    descriptionEn:
        'Meadow trees, bright wildflowers, sparrows and grazing sheep in soft grass.',
    descriptionUr:
        'مرغزار کے درخت، چمکدار جنگلی پھول، چڑیاں اور نرم گھاس میں چرتی بھیڑیں۔',
    phase: GardenPhase.immersive,
    requiredBirds: gardenBirdsTarget,
    requiredAnimals: gardenAnimalsTarget,
  ),
  GardenWorld(
    id: 'valley_garden',
    nameEn: 'Valley Garden',
    nameUr: 'وادی باغ',
    descriptionEn:
        'Valley trees, riverside flowers, soaring eagles and wild horses running free.',
    descriptionUr:
        'وادی کے درخت، دریا کے کنارے پھول، بلند اڑتے عقاب اور آزاد دوڑتے جنگلی گھوڑے۔',
    phase: GardenPhase.immersive,
    requiredBirds: gardenBirdsTarget,
    requiredAnimals: gardenAnimalsTarget,
  ),
];

GardenWorld? gardenWorldFor(String? id) {
  if (id == null) return null;
  for (final world in gardenWorlds) {
    if (world.id == id) return world;
  }
  return null;
}

GardenWorld get firstGardenWorld => gardenWorlds.first;
