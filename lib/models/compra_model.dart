import 'dart:math';

class CompraModel {
  /// Valor usado em totalParcelas para marcar assinatura mensal.
  static const int tipoAssinatura = 999;

  final String id;
  final String parente;

  /// Dinheiro sempre em centavos (int), para não ter erro de ponto flutuante.
  final int valorTotalCentavos;
  final String local;
  final String cartao;
  final int totalParcelas;

  /// Em qual parcela a compra estava quando foi registrada (padrão 1).
  /// Substitui o antigo "truque" de voltar a dataCompra alguns meses.
  final int parcelaInicial;
  final DateTime dataCompra;

  const CompraModel({
    required this.id,
    required this.parente,
    required this.valorTotalCentavos,
    required this.local,
    required this.cartao,
    required this.totalParcelas,
    required this.dataCompra,
    this.parcelaInicial = 1,
  });

  double get valorTotal => valorTotalCentavos / 100;

  bool get ehAssinatura => totalParcelas == tipoAssinatura;

  /// Parcela comum (sem o resto). A diferença de centavos vai na última,
  /// para a soma das parcelas fechar exatamente o total.
  int get valorParcelaCentavos => (ehAssinatura || totalParcelas < 1)
      ? valorTotalCentavos
      : valorTotalCentavos ~/ totalParcelas;

  double get valorParcela => valorParcelaCentavos / 100;

  /// Valor da parcela de número [numero] (1..totalParcelas), em centavos.
  int valorParcelaCentavosDaParcela(int numero) {
    if (ehAssinatura || totalParcelas < 1) return valorTotalCentavos;
    if (numero >= totalParcelas) {
      return valorTotalCentavos -
          valorParcelaCentavos * (totalParcelas - 1);
    }
    return valorParcelaCentavos;
  }

  /// Valor que cai no mês [mesAlvo], em centavos.
  int valorParcelaCentavosNoMes(DateTime mesAlvo, int diaFechamento) =>
      valorParcelaCentavosDaParcela(calcularParcelaNoMes(mesAlvo, diaFechamento));

  /// Quantos dias o mês tem (28, 29, 30 ou 31). Considera ano bissexto.
  static int diasNoMes(int ano, int mes) => DateTime(ano, mes + 1, 0).day;

  /// Mês (dia 1) da primeira fatura em que a compra aparece.
  ///
  /// Regra igual à do MyHub: compra feita depois do dia de fechamento
  /// entra na fatura do mês seguinte; no dia do fechamento, ainda entra
  /// na fatura atual. Se o mês não tem esse dia (ex.: fechamento 31 em
  /// fevereiro), vale o último dia do mês. Fechamento 0 (só de dados
  /// antigos migrados) significa que a fatura fecha no fim do mês
  /// anterior, ou seja, toda compra cai na fatura seguinte.
  DateTime mesPrimeiraFatura(int diaFechamento) {
    final fechamento =
        min(diaFechamento, diasNoMes(dataCompra.year, dataCompra.month));
    if (dataCompra.day > fechamento) {
      return DateTime(dataCompra.year, dataCompra.month + 1);
    }
    return DateTime(dataCompra.year, dataCompra.month);
  }

  /// Data de vencimento da fatura do mês [mesFatura], igual ao MyHub:
  /// se o vencimento é antes do fechamento no calendário, a fatura vence
  /// no mês seguinte; se o mês não tem o dia, vale o último dia.
  static DateTime vencimentoFatura(
    DateTime mesFatura,
    int diaFechamento,
    int diaVencimento,
  ) {
    final mes = DateTime(
      mesFatura.year,
      mesFatura.month + (diaVencimento < diaFechamento ? 1 : 0),
    );
    final dia = min(diaVencimento, diasNoMes(mes.year, mes.month));
    return DateTime(mes.year, mes.month, dia);
  }

  /// Número da parcela que cai no mês [mesAlvo] (pode ser < 1 ou > total).
  int calcularParcelaNoMes(DateTime mesAlvo, int diaFechamento) {
    if (ehAssinatura) return 1;
    final inicio = mesPrimeiraFatura(diaFechamento);
    final alvo = DateTime(mesAlvo.year, mesAlvo.month);
    final diferencaMeses =
        (alvo.year - inicio.year) * 12 + (alvo.month - inicio.month);
    return diferencaMeses + parcelaInicial;
  }

  bool estaAtivaNoMes(DateTime mesAlvo, int diaFechamento) {
    if (ehAssinatura) {
      final inicio = mesPrimeiraFatura(diaFechamento);
      final alvo = DateTime(mesAlvo.year, mesAlvo.month);
      return !alvo.isBefore(inicio);
    }
    final parcela = calcularParcelaNoMes(mesAlvo, diaFechamento);
    return parcela >= 1 && parcela <= totalParcelas;
  }

  /// Texto para listas: "Parcela 3 de 10", "Quitada", "À vista"...
  String rotuloParcelaNoMes(DateTime mes, int diaFechamento) {
    if (ehAssinatura) return 'Assinatura';
    if (totalParcelas == 1) return 'À vista';
    final p = calcularParcelaNoMes(mes, diaFechamento);
    if (p > totalParcelas) return 'Quitada';
    if (p < 1) return 'Ainda não começou';
    return 'Parcela $p de $totalParcelas';
  }

  CompraModel copyWith({String? parente, String? cartao}) {
    return CompraModel(
      id: id,
      parente: parente ?? this.parente,
      valorTotalCentavos: valorTotalCentavos,
      local: local,
      cartao: cartao ?? this.cartao,
      totalParcelas: totalParcelas,
      dataCompra: dataCompra,
      parcelaInicial: parcelaInicial,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'parente': parente,
    'valorTotalCentavos': valorTotalCentavos,
    'local': local,
    'cartao': cartao,
    'totalParcelas': totalParcelas,
    'parcelaInicial': parcelaInicial,
    'dataCompra': dataCompra.toIso8601String(),
  };

  /// Lê tanto o formato novo quanto o antigo (valorTotal em reais).
  factory CompraModel.fromJson(Map<String, dynamic> json) {
    final centavos =
        (json['valorTotalCentavos'] as num?)?.toInt() ??
        ((json['valorTotal'] as num).toDouble() * 100).round();
    return CompraModel(
      id: json['id'] as String,
      parente: json['parente'] as String,
      valorTotalCentavos: centavos,
      local: json['local'] as String,
      cartao: json['cartao'] as String,
      totalParcelas: (json['totalParcelas'] as num).toInt(),
      parcelaInicial: (json['parcelaInicial'] as num?)?.toInt() ?? 1,
      dataCompra: DateTime.parse(json['dataCompra'] as String),
    );
  }
}
