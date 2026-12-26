class CategoryFolder {
  final int? id;
  final String name;
  final int colorValue;
  final int? parentId;
  final bool isLocked;

  CategoryFolder({
    this.id,
    required this.name,
    this.colorValue = 0xFF1E6B7B,
    this.parentId,
    this.isLocked = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'color_value': colorValue,
        'parent_id': parentId,
        'is_locked': isLocked ? 1 : 0,
      };

  factory CategoryFolder.fromMap(Map<String, dynamic> map) => CategoryFolder(
        id: map['id'],
        name: map['name'],
        colorValue: map['color_value'] ?? 0xFF1E6B7B,
        parentId: map['parent_id'],
        isLocked: (map['is_locked'] ?? 0) == 1,
      );

  CategoryFolder copyWith({
    int? id,
    String? name,
    int? colorValue,
    int? parentId,
    bool? isLocked,
  }) {
    return CategoryFolder(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      parentId: parentId ?? this.parentId,
      isLocked: isLocked ?? this.isLocked,
    );
  }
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
  final bool inPrintBasket;
  final int? linkedFileId;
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
    this.inPrintBasket = false,
    this.linkedFileId,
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
        'in_print_basket': inPrintBasket ? 1 : 0,
        'linked_file_id': linkedFileId,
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
      inPrintBasket: (map['in_print_basket'] ?? 0) == 1,
      linkedFileId: map['linked_file_id'],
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
    bool? inPrintBasket,
    int? linkedFileId,
    bool clearLinkedFile = false,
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
      inPrintBasket: inPrintBasket ?? this.inPrintBasket,
      linkedFileId: clearLinkedFile ? null : (linkedFileId ?? this.linkedFileId),
      createdAt: createdAt ?? this.createdAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
    );
  }
}

class TeachingLog {
  final int? id;
  final int fileId;
  final String placeName; // اسم المعهد أو المدرسة
  final String sectionName; // الصف أو الشعبة
  final String givenDate; // تاريخ الإعطاء
  final String notes;

  TeachingLog({
    this.id,
    required this.fileId,
    required this.placeName,
    required this.sectionName,
    required this.givenDate,
    this.notes = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'file_id': fileId,
        'place_name': placeName,
        'section_name': sectionName,
        'given_date': givenDate,
        'notes': notes,
      };

  factory TeachingLog.fromMap(Map<String, dynamic> map) => TeachingLog(
        id: map['id'],
        fileId: map['file_id'],
        placeName: map['place_name'],
        sectionName: map['section_name'] ?? '',
        givenDate: map['given_date'],
        notes: map['notes'] ?? '',
      );
}

class ScheduleItem {
  final int? id;
  final int dayOfWeek; // 1=الاثنين .. 7=الأحد
  final String timeText;
  final String title;
  final int? folderId;

  ScheduleItem({
    this.id,
    required this.dayOfWeek,
    required this.timeText,
    required this.title,
    this.folderId,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'day_of_week': dayOfWeek,
        'time_text': timeText,
        'title': title,
        'folder_id': folderId,
      };

  factory ScheduleItem.fromMap(Map<String, dynamic> map) => ScheduleItem(
        id: map['id'],
        dayOfWeek: map['day_of_week'],
        timeText: map['time_text'],
        title: map['title'],
        folderId: map['folder_id'],
      );
}
