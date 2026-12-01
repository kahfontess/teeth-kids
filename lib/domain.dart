import 'dart:convert';
import 'dart:typed_data';

String? validateName(String? value) =>
    (value?.trim().length ?? 0) < 2 ? 'Informe um nome de teste.' : null;
String? validateAddress(String? value) =>
    (value?.trim().length ?? 0) < 5 ? 'Informe um endereço fictício.' : null;
String? validatePhone(String? value) {
  final text = value?.trim() ?? '';
  return RegExp(r'^[+()\d\s.-]+$').hasMatch(text) &&
          RegExp(r'^\d{10,15}$').hasMatch(text.replaceAll(RegExp(r'\D'), ''))
      ? null
      : 'Use um telefone de teste com 10 a 15 dígitos.';
}

class PhotoDraft {
  final Uint8List bytes;
  PhotoDraft(Uint8List value) : bytes = Uint8List.fromList(value) {
    if (bytes.isEmpty || bytes.length > 1024 * 1024) {
      throw const FormatException('A imagem deve ter até 1 MB.');
    }
    final png =
        bytes.length >= 8 &&
        List.generate(8, (i) => bytes[i]).join(',') ==
            '137,80,78,71,13,10,26,10';
    final jpeg =
        bytes.length >= 4 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255 &&
        bytes[bytes.length - 2] == 255 &&
        bytes.last == 217;
    if (!png && !jpeg) {
      throw const FormatException('Use uma imagem JPEG ou PNG.');
    }
  }
  Map<String, Object> toJson() => {'base64': base64Encode(bytes)};
}

class RequestDraft {
  final String submissionId, name, address, phone;
  final List<PhotoDraft> photos;
  RequestDraft({
    required this.submissionId,
    required this.name,
    required this.address,
    required this.phone,
    List<PhotoDraft> photos = const [],
  }) : photos = List.unmodifiable(photos) {
    if (!RegExp(r'^[A-Za-z0-9_-]{16,64}$').hasMatch(submissionId)) {
      throw const FormatException('Identificador de envio inválido.');
    }
    final error =
        validateName(name) ?? validateAddress(address) ?? validatePhone(phone);
    if (error != null) {
      throw FormatException(error);
    }
    if (photos.length > 3) {
      throw const FormatException('Use até três imagens de teste.');
    }
  }
  Map<String, Object> toJson() => {
    'submissionId': submissionId,
    'name': name.trim(),
    'address': address.trim(),
    'phone': phone.trim(),
    'photos': photos.map((p) => p.toJson()).toList(),
  };
}

class Dentist {
  final String id, name, address;
  const Dentist({required this.id, required this.name, required this.address});
  factory Dentist.fromJson(Map<String, dynamic> json) => Dentist(
    id: json['id'] as String,
    name: json['name'] as String,
    address: json['address'] as String,
  );
}

class RequestReceipt {
  final String id;
  final int photoCount;
  const RequestReceipt(this.id, this.photoCount);
  factory RequestReceipt.fromJson(Map<String, dynamic> json) =>
      RequestReceipt(json['id'] as String, json['photoCount'] as int);
}

class FeedbackDraft {
  final int dentistRating, appRating;
  final String dentistComment, appComment;
  FeedbackDraft({
    required this.dentistRating,
    required this.appRating,
    this.dentistComment = '',
    this.appComment = '',
  }) {
    if (dentistRating < 1 ||
        dentistRating > 5 ||
        appRating < 1 ||
        appRating > 5) {
      throw const FormatException('Selecione as duas notas, de 1 a 5.');
    }
    if (dentistComment.length > 1000 || appComment.length > 1000) {
      throw const FormatException('Use comentários de até 1000 caracteres.');
    }
  }
  Map<String, Object> toJson() => {
    'dentistRating': dentistRating,
    'appRating': appRating,
    'dentistComment': dentistComment.trim(),
    'appComment': appComment.trim(),
  };
}

abstract interface class DentalService {
  String newSubmissionId();
  Future<void> signIn();
  Future<void> signOut();
  Future<RequestReceipt> submit(RequestDraft draft);
  Future<List<Dentist>> listDentists();
  Future<void> selectDentist(String requestId, String dentistId);
  Future<void> review(String requestId, FeedbackDraft feedback);
}
