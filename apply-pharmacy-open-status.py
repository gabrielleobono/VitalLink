from pathlib import Path
import re
import shutil

ROOT = Path.cwd()
FILES = [
    ROOT / 'lib/features/pharmacy/data/models/pharmacy.dart',
    ROOT / 'lib/features/pharmacy/presentation/providers/pharmacy_provider.dart',
    ROOT / 'lib/features/pharmacy/presentation/screens/pharmacy_list_screen.dart',
    ROOT / 'tool/seed_demo_data.dart',
    ROOT / 'tool/seed_pharmacies.dart',
]

for path in FILES:
    if not path.exists():
        raise SystemExit(f'Fichier introuvable : {path}')

for path in FILES:
    backup = path.with_suffix(path.suffix + '.before-open-status')
    if not backup.exists():
        shutil.copy2(path, backup)

# Modèle Pharmacy : statut distinct d'ouverture et de garde.
path = ROOT / 'lib/features/pharmacy/data/models/pharmacy.dart'
s = path.read_text()
if 'final bool isOpen;' not in s:
    s = s.replace('  final double longitude;\n', '  final double longitude;\n  final bool isOpen;\n', 1)
if 'this.isOpen = false,' not in s:
    s = s.replace('    required this.longitude,\n    required this.isOnDuty,', '    required this.longitude,\n    this.isOpen = false,\n    required this.isOnDuty,', 1)
if "isOpen: map['isOpen']" not in s:
    s = s.replace(
        "      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,\n",
        "      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,\n      isOpen: map['isOpen'] as bool? ?? (map['isOnDuty'] as bool? ?? false),\n",
        1,
    )
if "'isOpen': isOpen" not in s:
    s = s.replace("      'longitude': longitude,\n", "      'longitude': longitude,\n      'isOpen': isOpen,\n", 1)
# copyWith: preserve isOpen when distance is recalculated.
copy_marker = '      longitude: longitude,\n'
pos = s.find(copy_marker, s.find('Pharmacy copyWith'))
if pos >= 0 and s.find('      isOpen: isOpen,', pos, pos + 180) < 0:
    s = s[:pos + len(copy_marker)] + '      isOpen: isOpen,\n' + s[pos + len(copy_marker):]
path.write_text(s)

# Provider : filtre par défaut ouvert/de garde, jamais les pharmacies fermées.
path = ROOT / 'lib/features/pharmacy/presentation/providers/pharmacy_provider.dart'
s = path.read_text()
s = s.replace('enum PharmacyFilter { all, onDutyOnly }', 'enum PharmacyFilter { openNow, onDutyOnly }')
s = s.replace('PharmacyFilter build() => PharmacyFilter.all;', 'PharmacyFilter build() => PharmacyFilter.openNow;')
if 'list = list.where((pharmacy) => pharmacy.isOpen || pharmacy.isOnDuty)' not in s:
    marker = '  // Filtrage : Officines de garde confirmée uniquement\n'
    insertion = ('  // Les pharmacies fermées et non de garde ne sont jamais affichées.\n'
                 '  list = list.where((pharmacy) => pharmacy.isOpen || pharmacy.isOnDuty).toList();\n\n')
    if marker not in s:
        raise SystemExit('Bloc de filtrage introuvable dans pharmacy_provider.dart')
    s = s.replace(marker, insertion + marker, 1)
path.write_text(s)

# Libellés de l'interface et filtre actif par défaut.
path = ROOT / 'lib/features/pharmacy/presentation/screens/pharmacy_list_screen.dart'
s = path.read_text()
s = s.replace('PharmacyFilter.all', 'PharmacyFilter.openNow')
s = s.replace("'Toutes les officines'", "'Ouverte maintenant'")
s = s.replace("'De garde uniquement'", "'Officine de garde'")
path.write_text(s)

# Seeds : les pharmacies de garde sont disponibles ; la pharmacie explicitement
# marquée isOnDuty=false est fermée dans les données de démonstration.
for name in ['tool/seed_demo_data.dart', 'tool/seed_pharmacies.dart']:
    path = ROOT / name
    lines = path.read_text().splitlines()
    out = []
    for i, line in enumerate(lines):
        out.append(line)
        if "'isOnDuty':" in line:
            next_line = lines[i + 1] if i + 1 < len(lines) else ''
            if "'isOpen':" not in next_line:
                value = line.split(':', 1)[1].strip().rstrip(',')
                is_open = 'false' if value == 'false' else 'true'
                indent = line[:len(line) - len(line.lstrip())]
                out.append(f"{indent}'isOpen': {is_open},")
    path.write_text('\n'.join(out) + '\n')

print('Correction appliquee.')
print('Sauvegardes creees avec le suffixe .before-open-status')
