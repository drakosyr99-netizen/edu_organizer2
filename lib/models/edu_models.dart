class CategoryFolder {
  final int? id;
  final String name;
  final int colorValue;

  CategoryFolder({
    this.id,
    required this.name,
    this.colorValue = 0xFF1E6B7B,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'color_value': colorValue,
      };

  factory CategoryFolder.fromMap(Map<String, dynamic> map) => CategoryFolder(
        id: map['id'],
        name: map['name'],
        colorValue: map['color_value'] ?? 0xFF1E6B7B,
      );
}

class EduFile {
  final int? id;
  final String title;
  final String filePath;
  final String fileType; // pdf, doc, docx, image
  final int? folderId;
  final List<String> tags;
  final String notes;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime? lastOpenedAt;

  EduFile({
    this.id,
    required this.title,
    required this.filePath,
    required this.fileType,
    this.folderId,
    this.tags = const [],
    this.notes = '',
    this.isFavorite = false,
    required this.createdAt,
    this.lastOpenedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'file_path': filePath,
        'file_type': fileType,
        'folder_id': folderId,
        'tags': tags.join(','),
        'notes': notes,
        'is_favorite': isFavorite ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'last_opened_at': lastOpenedAt?.toIso8601String(),
      };

  factory EduFile.fromMap(Map<String, dynamic> map) {
    final rawTags = (map['tags'] as String? ?? '').trim();
    return EduFile(
      id: map['id'],
      title: map['title'],
      filePath: map['file_path'],
      fileType: map['file_type'],
      folderId: map['folder_id'],
      tags: rawTags.isEmpty
          ? []
          : rawTags.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      notes: map['notes'] ?? '',
      isFavorite: (map['is_favorite'] ?? 0) == 1,
      createdAt: DateTime.parse(map['created_at']),
      lastOpenedAt: map['last_opened_at'] != null
          ? DateTime.tryParse(map['last_opened_at'])
          : null,
    );
  }

  EduFile copyWith({
    int? id,
    String? title,
    String? filePath,
    String? fileType,
    int? folderId,
    bool clearFolder = false,
    List<String>? tags,
    String? notes,
    bool? isFavorite,
    DateTime? createdAt,
    DateTime? lastOpenedAt,
  }) {
    return EduFile(
      id: id ?? this.id,
      title: title ?? this.title,
      filePath: filePath ?? this.filePath,
      fileType: fileType ?? this.fileType,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      tags: tags ?? this.tags,
      notes: notes ?? this.notes,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt ?? this.createdAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
    );
  }
}
