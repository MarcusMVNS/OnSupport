import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/backend/onsupport_repository.dart';

Map<String, dynamic> _response({Object? aiAvailable = _omit}) => {
  'triagem_id': '00000000-0000-0000-0000-000000000001',
  'dentro_escopo': true,
  'mensagem': 'Mensagem da triagem.',
  'solucoes': ['Primeira verificação.', 'Segunda verificação.'],
  if (!identical(aiAvailable, _omit)) 'ia_disponivel': aiAvailable,
};

const _omit = Object();

void main() {
  test('triagem respondida pela IA mantém o fluxo das duas soluções', () {
    final result = AiTriageResult.fromJson(_response(aiAvailable: true));
    expect(result.aiAvailable, isTrue);
    expect(result.solutions, hasLength(2));
  });

  test('classificação local sem IA é sinalizada para ir direto à fila', () {
    final result = AiTriageResult.fromJson(_response(aiAvailable: false));
    expect(result.aiAvailable, isFalse);
    expect(result.inScope, isTrue);
  });

  test('versão anterior da função, sem o campo, continua como IA ativa', () {
    expect(AiTriageResult.fromJson(_response()).aiAvailable, isTrue);
  });
}
