import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:teeth_kids_flutter/domain.dart';

void main() {
  test('invalid forms and ratings cannot become submissions', () {
    expect(validateName(' '), isNotNull);
    expect(validatePhone('telefone'), isNotNull);
    expect(validatePhone('(202) 555-0100'), isNull);
    expect(
      () => RequestDraft(
        submissionId: 'short',
        name: 'Teste',
        address: 'Rua fictícia',
        phone: '2025550100',
      ),
      throwsFormatException,
    );
    expect(
      () => FeedbackDraft(dentistRating: 0, appRating: 5),
      throwsFormatException,
    );
    expect(
      () => FeedbackDraft(dentistRating: 5, appRating: 6),
      throwsFormatException,
    );
  });
  test('photo formats, limits and immutable request list', () {
    expect(
      () => PhotoDraft(Uint8List.fromList([1, 2, 3])),
      throwsFormatException,
    );
    expect(() => PhotoDraft(Uint8List(1024 * 1024 + 1)), throwsFormatException);
    final bytes = Uint8List.fromList([255, 216, 255, 217]);
    final photo = PhotoDraft(bytes);
    bytes[0] = 0;
    expect(photo.bytes[0], 255);
    final photos = [photo];
    final draft = RequestDraft(
      submissionId: 'submission-test-001',
      name: ' Teste ',
      address: ' Rua fictícia ',
      phone: '2025550100',
      photos: photos,
    );
    photos.clear();
    expect(draft.photos, hasLength(1));
    expect(draft.toJson()['name'], 'Teste');
    expect(() => draft.photos.add(photo), throwsUnsupportedError);
    expect(
      () => RequestDraft(
        submissionId: 'submission-test-002',
        name: 'Teste',
        address: 'Rua fictícia',
        phone: '2025550100',
        photos: List.filled(4, photo),
      ),
      throwsFormatException,
    );
  });
}
