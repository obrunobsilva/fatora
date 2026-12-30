import 'package:flutter_test/flutter_test.dart';
import 'package:fatora/models/compra_model.dart';
import 'package:fatora/services/storage_service.dart';
import 'package:fatora/utils/formatadores.dart';

CompraModel compra(
  DateTime data, {
  int parcelas = 1,
  int parcelaInicial = 1,
  int centavos = 10000,
}) {
  return CompraModel(
    id: 'x',
    parente: 'Ana',
    valorTotalCentavos: centavos,
    local: 'Mercado',
    cartao: 'Cartão',
    totalParcelas: parcelas,
    parcelaInicial: parcelaInicial,
    dataCompra: data,
  );
}

void main() {
  group('dias do mês', () {
    test('28, 29 (bissexto), 30 e 31 dias', () {
      expect(CompraModel.diasNoMes(2027, 2), 28);
      expect(CompraModel.diasNoMes(2028, 2), 29);
      expect(CompraModel.diasNoMes(2027, 4), 30);
      expect(CompraModel.diasNoMes(2027, 12), 31);
    });
  });

  group('primeira fatura (fechamento, regra do MyHub)', () {
    test('fechamento 10: dia 10 fica no mês, dia 11 vai para o seguinte', () {
      expect(
        compra(DateTime(2027, 1, 9)).mesPrimeiraFatura(10),
        DateTime(2027, 1),
      );
      expect(
        compra(DateTime(2027, 1, 10)).mesPrimeiraFatura(10),
        DateTime(2027, 1),
      );
      expect(
        compra(DateTime(2027, 1, 11)).mesPrimeiraFatura(10),
        DateTime(2027, 2),
      );
    });

    test('fechamento 31 em fevereiro vale o último dia (28 ou 29)', () {
      expect(
        compra(DateTime(2027, 2, 28)).mesPrimeiraFatura(31),
        DateTime(2027, 2),
      );
      expect(
        compra(DateTime(2028, 2, 29)).mesPrimeiraFatura(31),
        DateTime(2028, 2),
      );
      expect(
        compra(DateTime(2027, 3, 31)).mesPrimeiraFatura(31),
        DateTime(2027, 3),
      );
    });

    test('fechamento 30: dia 30 fica, dia 31 vai para o seguinte', () {
      expect(
        compra(DateTime(2027, 4, 30)).mesPrimeiraFatura(30),
        DateTime(2027, 4),
      );
      expect(
        compra(DateTime(2027, 5, 30)).mesPrimeiraFatura(30),
        DateTime(2027, 5),
      );
      expect(
        compra(DateTime(2027, 5, 31)).mesPrimeiraFatura(30),
        DateTime(2027, 6),
      );
    });

    test('fechamento 28 em fevereiro bissexto: dia 29 vai para março', () {
      expect(
        compra(DateTime(2028, 2, 28)).mesPrimeiraFatura(28),
        DateTime(2028, 2),
      );
      expect(
        compra(DateTime(2028, 2, 29)).mesPrimeiraFatura(28),
        DateTime(2028, 3),
      );
    });

    test('fechamento 0 (dado antigo) sempre cai na fatura seguinte', () {
      expect(
        compra(DateTime(2027, 1, 1)).mesPrimeiraFatura(0),
        DateTime(2027, 2),
      );
    });

    test('virada de ano', () {
      expect(
        compra(DateTime(2026, 12, 20)).mesPrimeiraFatura(10),
        DateTime(2027, 1),
      );
      expect(
        compra(DateTime(2026, 12, 10)).mesPrimeiraFatura(10),
        DateTime(2026, 12),
      );
    });
  });

  group('vencimento da fatura (regra do MyHub)', () {
    test('vencimento depois do fechamento fica no mesmo mês', () {
      expect(
        CompraModel.vencimentoFatura(DateTime(2026, 12), 10, 17),
        DateTime(2026, 12, 17),
      );
    });

    test('vencimento antes do fechamento vai para o mês seguinte', () {
      expect(
        CompraModel.vencimentoFatura(DateTime(2026, 12), 25, 5),
        DateTime(2027, 1, 5),
      );
    });

    test('vencimento 31 em fevereiro vale dia 28', () {
      expect(
        CompraModel.vencimentoFatura(DateTime(2027, 2), 10, 31),
        DateTime(2027, 2, 28),
      );
    });
  });

  group('parcelas', () {
    test('parcelaInicial desloca a numeração sem mexer na data', () {
      final c = compra(DateTime(2027, 1, 5), parcelas: 6, parcelaInicial: 4);
      expect(c.calcularParcelaNoMes(DateTime(2027, 1), 9), 4);
      expect(c.calcularParcelaNoMes(DateTime(2027, 2), 9), 5);
      expect(c.calcularParcelaNoMes(DateTime(2027, 3), 9), 6);
      expect(c.estaAtivaNoMes(DateTime(2027, 3), 9), isTrue);
      expect(c.estaAtivaNoMes(DateTime(2027, 4), 9), isFalse);
      expect(c.dataCompra, DateTime(2027, 1, 5));
    });

    test('rótulos', () {
      final c = compra(DateTime(2027, 1, 5), parcelas: 3);
      expect(c.rotuloParcelaNoMes(DateTime(2027, 1), 9), 'Parcela 1 de 3');
      expect(c.rotuloParcelaNoMes(DateTime(2027, 4), 9), 'Quitada');
      expect(c.rotuloParcelaNoMes(DateTime(2026, 12), 9), 'Ainda não começou');
      expect(
        compra(DateTime(2027, 1, 5)).rotuloParcelaNoMes(DateTime(2027, 1), 9),
        'À vista',
      );
    });

    test('compra depois do fechamento: parcelas começam no mês seguinte', () {
      // Fechamento dia 10, compra dia 11/01 em 3x de R$ 100,00.
      final c = compra(DateTime(2027, 1, 11), parcelas: 3);
      expect(c.estaAtivaNoMes(DateTime(2027, 1), 10), isFalse);
      expect(c.calcularParcelaNoMes(DateTime(2027, 2), 10), 1);
      expect(c.calcularParcelaNoMes(DateTime(2027, 3), 10), 2);
      expect(c.calcularParcelaNoMes(DateTime(2027, 4), 10), 3);
      expect(c.valorParcelaCentavosNoMes(DateTime(2027, 4), 10), 3334);
      expect(c.estaAtivaNoMes(DateTime(2027, 5), 10), isFalse);
      expect(c.rotuloParcelaNoMes(DateTime(2027, 5), 10), 'Quitada');
    });

    test('parcelaInicial com compra depois do fechamento', () {
      final c = compra(
        DateTime(2027, 1, 11),
        parcelas: 6,
        parcelaInicial: 4,
      );
      expect(c.calcularParcelaNoMes(DateTime(2027, 1), 10), 3);
      expect(c.calcularParcelaNoMes(DateTime(2027, 2), 10), 4);
      expect(c.calcularParcelaNoMes(DateTime(2027, 4), 10), 6);
      expect(c.estaAtivaNoMes(DateTime(2027, 5), 10), isFalse);
    });

    test('última parcela é a que recebe o resto dos centavos', () {
      final c = compra(DateTime(2027, 1, 11), parcelas: 3, centavos: 10001);
      final soma = [2, 3, 4]
          .map((m) => c.valorParcelaCentavosNoMes(DateTime(2027, m), 10))
          .reduce((a, b) => a + b);
      expect(soma, 10001);
    });

    test('assinatura vale a partir do mês da primeira fatura', () {
      final c = compra(
        DateTime(2027, 1, 5),
        parcelas: CompraModel.tipoAssinatura,
      );
      expect(c.ehAssinatura, isTrue);
      expect(c.estaAtivaNoMes(DateTime(2026, 12), 9), isFalse);
      expect(c.estaAtivaNoMes(DateTime(2027, 1), 9), isTrue);
      expect(c.estaAtivaNoMes(DateTime(2028, 6), 9), isTrue);
      expect(c.calcularParcelaNoMes(DateTime(2028, 6), 9), 1);
      final depoisDoFechamento = compra(
        DateTime(2027, 1, 11),
        parcelas: CompraModel.tipoAssinatura,
      );
      expect(depoisDoFechamento.estaAtivaNoMes(DateTime(2027, 1), 10), isFalse);
      expect(depoisDoFechamento.estaAtivaNoMes(DateTime(2027, 2), 10), isTrue);
    });
  });

  group('dinheiro e JSON', () {
    test('100,00 em 3x: 33,33 + 33,33 + 33,34 fecha o total', () {
      final c = compra(DateTime(2027, 1, 5), parcelas: 3, centavos: 10000);
      expect(c.valorParcelaCentavos, 3333);
      expect(c.valorParcela, 33.33);
      expect(c.valorParcelaCentavosDaParcela(1), 3333);
      expect(c.valorParcelaCentavosDaParcela(3), 3334);
      final soma = [1, 2, 3]
          .map(c.valorParcelaCentavosDaParcela)
          .reduce((a, b) => a + b);
      expect(soma, 10000);
      expect(c.valorParcelaCentavosNoMes(DateTime(2027, 3), 9), 3334);
    });

    test('lê o formato antigo (valorTotal em reais, sem parcelaInicial)', () {
      final c = CompraModel.fromJson({
        'id': '1',
        'parente': 'Ana',
        'valorTotal': 19.99,
        'local': 'Mercado',
        'cartao': 'X',
        'totalParcelas': 3,
        'dataCompra': '2027-01-05T10:00:00.000',
      });
      expect(c.valorTotalCentavos, 1999);
      expect(c.parcelaInicial, 1);
    });

    test('ida e volta do JSON', () {
      final original = compra(
        DateTime(2027, 1, 5, 10),
        parcelas: 4,
        parcelaInicial: 2,
      );
      final volta = CompraModel.fromJson(original.toJson());
      expect(volta.valorTotalCentavos, original.valorTotalCentavos);
      expect(volta.totalParcelas, 4);
      expect(volta.parcelaInicial, 2);
      expect(volta.dataCompra, original.dataCompra);
    });

    test('formatar e ler centavos', () {
      expect(formatarCentavos(0), '0,00');
      expect(formatarCentavos(5), '0,05');
      expect(formatarCentavos(123456), '1.234,56');
      expect(formatarCentavos(100000), '1.000,00');
      expect(lerCentavos('1.234,56'), 123456);
      expect(lerCentavos(''), isNull);
    });
  });

  group('cartão: conversão de formatos antigos', () {
    test('v2: "melhor dia" 11 vira fechamento 10, vencimento estimado 17', () {
      final c = StorageService.normalizarCartao(
        {'nome': 'Nubank', 'fechamento': 11},
        versao: 2,
      );
      expect(c['diaFechamento'], 10);
      expect(c['diaVencimento'], 17);
      // Comportamento preservado: compra dia 10 fica, dia 11 vai pra próxima.
      expect(compra(DateTime(2027, 1, 10)).mesPrimeiraFatura(10), DateTime(2027, 1));
      expect(compra(DateTime(2027, 1, 11)).mesPrimeiraFatura(10), DateTime(2027, 2));
    });

    test('v2: "melhor dia" 1 vira fechamento 0', () {
      final c = StorageService.normalizarCartao(
        {'nome': 'X', 'fechamento': 1},
        versao: 2,
      );
      expect(c['diaFechamento'], 0);
      expect(c['diaVencimento'], 7);
    });

    test('v1: valor acima de 10 era o vencimento', () {
      final c = StorageService.normalizarCartao(
        {'nome': 'X', 'fechamento': 17},
        versao: 1,
      );
      expect(c['diaFechamento'], 6);
      expect(c['diaVencimento'], 17);
    });

    test('v3: mantém fechamento e vencimento', () {
      final c = StorageService.normalizarCartao({
        'nome': ' X ',
        'diaFechamento': 25,
        'diaVencimento': 5,
      });
      expect(c, {'nome': 'X', 'diaFechamento': 25, 'diaVencimento': 5});
    });

    test('inválido lança FormatException', () {
      expect(
        () => StorageService.normalizarCartao({
          'nome': 'X',
          'diaFechamento': 32,
          'diaVencimento': 5,
        }),
        throwsFormatException,
      );
      expect(
        () => StorageService.normalizarCartao({'nome': '', 'fechamento': 11}, versao: 2),
        throwsFormatException,
      );
    });
  });

  group('nomes', () {
    test('ignora maiúscula, acento e espaços', () {
      expect(chaveNome(' João '), chaveNome('joao'));
      expect(chaveNome('MARIA   Silva'), chaveNome('maria silva'));
    });

    test('reaproveita a grafia que já existe', () {
      const existentes = ['Maria', 'João'];
      expect(canonicalizarNome(' maria ', existentes), 'Maria');
      expect(canonicalizarNome('joao', existentes), 'João');
      expect(canonicalizarNome('Pedro  Lima', existentes), 'Pedro Lima');
    });
  });
}
