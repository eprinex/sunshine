enum Industrial3dCategory {
  primitive,
  pipe,
  profile,
  flange,
  mill,
  elbow,
}

class Industrial3dCatalogItem {
  final String id;
  final String name;
  final String description;
  final Industrial3dCategory category;

  const Industrial3dCatalogItem({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
  });

  String get categoryLabel {
    switch (category) {
      case Industrial3dCategory.primitive:
        return 'Temel 3D';
      case Industrial3dCategory.pipe:
        return 'Boru';
      case Industrial3dCategory.profile:
        return 'Profil';
      case Industrial3dCategory.flange:
        return 'Flanş';
      case Industrial3dCategory.mill:
        return 'Mil';
      case Industrial3dCategory.elbow:
        return 'Dirsek';
    }
  }
}

final industrial3dCatalog = <Industrial3dCatalogItem>[
  Industrial3dCatalogItem(
    id: 'cube',
    name: 'Küp',
    description: 'Tek parça döndürülebilir küp',
    category: Industrial3dCategory.primitive,
  ),
  Industrial3dCatalogItem(
    id: 'prism',
    name: 'Prizma',
    description: 'Tek parça dikdörtgen prizma',
    category: Industrial3dCategory.primitive,
  ),
  Industrial3dCatalogItem(
    id: 'pipe',
    name: 'Boru',
    description: 'Düz boru segmenti',
    category: Industrial3dCategory.pipe,
  ),
  Industrial3dCatalogItem(
    id: 'prof_sq_45',
    name: 'Kare Profil 45°',
    description: '45° kare kesit profil',
    category: Industrial3dCategory.profile,
  ),
  Industrial3dCatalogItem(
    id: 'prof_sq_60',
    name: 'Kare Profil 60°',
    description: '60° kare kesit profil',
    category: Industrial3dCategory.profile,
  ),
  Industrial3dCatalogItem(
    id: 'prof_sq_90',
    name: 'Kare Profil 90°',
    description: '90° kare kesit profil',
    category: Industrial3dCategory.profile,
  ),
  Industrial3dCatalogItem(
    id: 'prof_sq_110',
    name: 'Kare Profil 110°',
    description: '110° kare kesit profil',
    category: Industrial3dCategory.profile,
  ),
  Industrial3dCatalogItem(
    id: 'prof_rd_45',
    name: 'Yuvarlak Profil 45°',
    description: '45° yuvarlak kesit profil',
    category: Industrial3dCategory.profile,
  ),
  Industrial3dCatalogItem(
    id: 'prof_rd_60',
    name: 'Yuvarlak Profil 60°',
    description: '60° yuvarlak kesit profil',
    category: Industrial3dCategory.profile,
  ),
  Industrial3dCatalogItem(
    id: 'prof_rd_90',
    name: 'Yuvarlak Profil 90°',
    description: '90° yuvarlak kesit profil',
    category: Industrial3dCategory.profile,
  ),
  Industrial3dCatalogItem(
    id: 'prof_rd_110',
    name: 'Yuvarlak Profil 110°',
    description: '110° yuvarlak kesit profil',
    category: Industrial3dCategory.profile,
  ),
  for (final d in [60, 90, 110])
    for (final h in [4, 6, 8])
      Industrial3dCatalogItem(
        id: 'flange_${d}_$h',
        name: 'Flanş ${d}mm ($h delik)',
        description: '$d mm flanş, $h delik',
        category: Industrial3dCategory.flange,
      ),
  Industrial3dCatalogItem(
    id: 'mill_6',
    name: 'Mil 6mm',
    description: '6 mm çap mil',
    category: Industrial3dCategory.mill,
  ),
  Industrial3dCatalogItem(
    id: 'mill_16',
    name: 'Mil 16mm',
    description: '16 mm çap mil',
    category: Industrial3dCategory.mill,
  ),
  Industrial3dCatalogItem(
    id: 'mill_25',
    name: 'Mil 25mm',
    description: '25 mm çap mil',
    category: Industrial3dCategory.mill,
  ),
  for (final d in [60, 90, 110])
    for (final len in ['short', 'long'])
      Industrial3dCatalogItem(
        id: 'elbow_${d}_$len',
        name: 'Dirsek ${d}mm (${len == 'short' ? 'kısa' : 'uzun'})',
        description: '$d mm ${len == 'short' ? 'kısa' : 'uzun'} dirsek',
        category: Industrial3dCategory.elbow,
      ),
];

Industrial3dCatalogItem? catalogItemById(String id) {
  for (final item in industrial3dCatalog) {
    if (item.id == id) return item;
  }
  return null;
}
