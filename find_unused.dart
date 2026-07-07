import 'dart:io';

void main() {
  final libDir = Directory('lib');
  if (!libDir.existsSync()) {
    print('lib directory not found');
    return;
  }

  // Find all dart files
  final allFiles = libDir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => f.path.replaceAll('\\', '/'))
      .toList();

  final allFileNames = allFiles.map((path) => path.split('/').last).toSet();
  
  // Also collect files by their relative path from lib
  final relativePaths = allFiles.map((path) {
    return path.replaceFirst('lib/', '');
  }).toSet();

  // Find all imports
  final importedPaths = <String>{};

  for (final file in allFiles) {
    final content = File(file).readAsStringSync();
    final lines = content.split('\n');
    for (final line in lines) {
      if (line.trim().startsWith('import ') || line.trim().startsWith('part ') || line.trim().startsWith('export ')) {
        // extract string between quotes
        final quoteIndex1 = line.indexOf("'");
        final quoteIndex2 = line.lastIndexOf("'");
        if (quoteIndex1 != -1 && quoteIndex2 != -1 && quoteIndex2 > quoteIndex1) {
          final importPath = line.substring(quoteIndex1 + 1, quoteIndex2);
          
          if (importPath.startsWith('package:sunshine_life_hub/')) {
            importedPaths.add(importPath.replaceFirst('package:sunshine_life_hub/', ''));
          } else if (importPath.startsWith('package:sunshine/')) {
            importedPaths.add(importPath.replaceFirst('package:sunshine/', ''));
          } else if (importPath.startsWith('package:superapp/')) {
            importedPaths.add(importPath.replaceFirst('package:superapp/', ''));
          } else if (!importPath.startsWith('dart:') && !importPath.startsWith('package:')) {
            // Relative import
            // Resolve relative to current file
            final currentDir = file.substring(0, file.lastIndexOf('/'));
            // Very simple relative path resolution (only handles simple cases)
            // It's better to just use filenames for a heuristic check
            importedPaths.add(importPath.split('/').last);
          }
        }
      }
    }
  }

  print('Total files: ${allFiles.length}');
  
  final possiblyUnused = <String>[];
  
  for (final file in allFiles) {
    if (file.endsWith('main.dart')) continue;
    
    final fileName = file.split('/').last;
    final relPath = file.replaceFirst('lib/', '');
    
    // Check if the file's exact relative path is imported
    if (!importedPaths.contains(relPath) && !importedPaths.contains(fileName)) {
      possiblyUnused.add(file);
    }
  }
  
  print('\nFiles that seem to be NEVER IMPORTED:');
  for (final file in possiblyUnused) {
    print(file);
  }
}
