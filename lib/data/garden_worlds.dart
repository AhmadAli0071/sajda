import '../models/garden.dart';

/// Six-world Prayer Garden journey.
///
/// Flowers unlock worlds; active prayer days grow each garden through four
/// stages. Stage thresholds are absolute cumulative active-day counts so
/// progression remains stable as more worlds are added later.
const List<GardenWorld> gardenWorlds = [
  GardenWorld(
    id: 'desert_oasis',
    nameEn: 'Oasis',
    nameUr: 'نخلستان',
    descriptionEn:
        'Dry sands slowly awaken into a palm-fringed oasis with clear water.',
    descriptionUr:
        'خشک ریت آہستہ آہستہ کھجوروں سے گھرے صاف پانی کے نخلستان میں بدلتی ہے۔',
    unlockFlowers: 0,
    stageActiveDays: [0, 3, 6, 10],
  ),
  GardenWorld(
    id: 'mountain_valley',
    nameEn: 'Mountain Valley',
    nameUr: 'پہاڑی وادی',
    descriptionEn:
        'A quiet alpine valley where pines, clouds and streams return to life.',
    descriptionUr:
        'ایک پرسکون پہاڑی وادی جہاں دیودار، بادل اور ندیاں پھر سے زندہ ہوتی ہیں۔',
    unlockFlowers: 10,
    stageActiveDays: [10, 15, 20, 25],
  ),
  GardenWorld(
    id: 'emerald_forest',
    nameEn: 'Emerald Forest',
    nameUr: 'زمرد جنگل',
    descriptionEn:
        'A shaded forest of mossy trunks, ferns, light shafts and a winding stream.',
    descriptionUr:
        'کائی والے تنوں، سروں، روشنی کی کرنوں اور بل کھاتی ندی کا سایہ دار جنگل۔',
    unlockFlowers: 20,
    stageActiveDays: [25, 32, 39, 45],
  ),
  GardenWorld(
    id: 'garden_of_peace',
    nameEn: 'Garden of Peace',
    nameUr: 'باغِ سکون',
    descriptionEn:
        'An elegant garden of flowering trees, stone paths, ponds and a fountain.',
    descriptionUr:
        'پھول دار درختوں، پتھریلے راستوں، تالابوں اور فوارے والا خوبصورت باغ۔',
    unlockFlowers: 30,
    stageActiveDays: [45, 53, 62, 70],
  ),
  GardenWorld(
    id: 'snow_garden',
    nameEn: 'Snow Garden',
    nameUr: 'برفانی باغ',
    descriptionEn:
        'A still winter garden beneath snowy peaks, frozen water and soft aurora light.',
    descriptionUr:
        'برفانی چوٹیوں، جمے ہوئے پانی اور ہلکی شفق کی روشنی میں خاموش سردیوں کا باغ۔',
    unlockFlowers: 40,
    stageActiveDays: [70, 80, 90, 100],
  ),
  GardenWorld(
    id: 'coastal_garden',
    nameEn: 'Coastal Garden',
    nameUr: 'ساحلی باغ',
    descriptionEn:
        'A turquoise coastline of cliffs, palms and flowers where the garden meets the sea.',
    descriptionUr:
        'چٹانوں، کھجوروں اور پھولوں والا فیروزی ساحل جہاں باغ سمندر سے ملتا ہے۔',
    unlockFlowers: 50,
    stageActiveDays: [100, 113, 127, 140],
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
