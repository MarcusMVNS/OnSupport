import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/validation/image_file_validation.dart';
import 'package:onsupport/screens/company/company_validation.dart';

void main() {
  group('CompanyValidation', () {
    test('indica os dados essenciais pendentes', () {
      expect(CompanyValidation.tradeName(''), isNotNull);
      expect(CompanyValidation.legalName(null), isNotNull);
      expect(CompanyValidation.taxId(''), isNotNull);
      expect(CompanyValidation.corporateEmail(''), isNotNull);
      expect(CompanyValidation.phone(''), isNotNull);
    });

    test('aceita endereço em branco, pois ele é opcional', () {
      expect(CompanyValidation.postalCode(''), isNull);
      expect(CompanyValidation.street(null), isNull);
      expect(CompanyValidation.addressNumber(' '), isNull);
      expect(CompanyValidation.addressComplement(''), isNull);
      expect(CompanyValidation.district(''), isNull);
      expect(CompanyValidation.city(''), isNull);
      expect(CompanyValidation.state(''), isNull);
    });

    test('continua validando o formato do endereço informado', () {
      expect(CompanyValidation.street('A'), isNotNull);
      expect(CompanyValidation.district('B'), isNotNull);
      expect(CompanyValidation.city('C'), isNotNull);
      expect(CompanyValidation.addressNumber('12#'), isNotNull);
    });

    test('aceita cadastro institucional brasileiro válido', () {
      expect(CompanyValidation.tradeName('OnSupport Brasil'), isNull);
      expect(CompanyValidation.legalName('OnSupport Tecnologia Ltda.'), isNull);
      expect(CompanyValidation.taxId('04.252.011/0001-10'), isNull);
      expect(CompanyValidation.stateRegistration('110.042.490.114'), isNull);
      expect(
        CompanyValidation.corporateEmail('contato@onsupport.com.br'),
        isNull,
      );
      expect(CompanyValidation.phone('+55 (11) 98765-4321'), isNull);
      expect(CompanyValidation.website('onsupport.com.br'), isNull);
      expect(CompanyValidation.postalCode('01310-100'), isNull);
      expect(CompanyValidation.street('Avenida Paulista'), isNull);
      expect(CompanyValidation.addressNumber('1000'), isNull);
      expect(CompanyValidation.district('Bela Vista'), isNull);
      expect(CompanyValidation.city('São Paulo'), isNull);
      expect(CompanyValidation.state('SP'), isNull);
    });

    test('recusa formatos inconsistentes', () {
      expect(CompanyValidation.taxId('11.111.111/1111-11'), isNull);
      expect(CompanyValidation.taxId('11111111111111'), isNull);
      expect(
        CompanyValidation.taxId('abc04.252.011/0001-10'),
        contains('máscara'),
      );
      expect(
        CompanyValidation.taxId('04-252-011/0001.10'),
        contains('máscara'),
      );
      expect(CompanyValidation.corporateEmail('empresa@'), contains('válido'));
      expect(CompanyValidation.phone('123'), contains('10 a 15'));
      expect(
        CompanyValidation.website('endereço inválido'),
        contains('válido'),
      );
      expect(CompanyValidation.postalCode('123'), contains('8 números'));
      expect(CompanyValidation.postalCode('abc01310-100'), contains('máscara'));
      expect(
        CompanyValidation.postalCode('0-1-3-1-0-1-0-0'),
        contains('máscara'),
      );
      expect(CompanyValidation.state('ZZ'), contains('UF brasileira'));
      expect(
        CompanyValidation.tradeName('Empresa\nem outra linha'),
        contains('caracteres inválidos'),
      );
      expect(
        CompanyValidation.description('Descrição\nem duas linhas'),
        isNull,
      );
    });

    test('valida assinatura e tamanho da logo', () {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
        '+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      expect(CompanyValidation.validateLogo(png), isNull);
      expect(CompanyValidation.detectLogoContentType(png), 'image/png');
      expect(
        CompanyValidation.validateLogo(
          Uint8List.fromList(<int>[
            0x89,
            0x50,
            0x4E,
            0x47,
            0x0D,
            0x0A,
            0x1A,
            0x0A,
          ]),
        ),
        contains('JPEG, PNG ou WebP'),
      );
      expect(
        CompanyValidation.validateLogo(Uint8List.fromList([1, 2, 3])),
        contains('JPEG, PNG ou WebP'),
      );
      expect(
        CompanyValidation.validateLogo(
          Uint8List(CompanyValidation.maxLogoBytes + 1),
        ),
        contains('2 MB'),
      );
    });

    test('confirma que o conteúdo pode ser decodificado', () async {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
        '+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      final jpegSintetico = Uint8List.fromList(<int>[
        0xFF,
        0xD8,
        0xFF,
        ...List<int>.filled(15, 0),
        0xFF,
        0xD9,
      ]);

      expect(await ImageFileValidation.canDecode(png), isTrue);
      expect(
        ImageFileValidation.detectContentType(jpegSintetico),
        'image/jpeg',
      );
      expect(await ImageFileValidation.canDecode(jpegSintetico), isFalse);
    });
  });
}
