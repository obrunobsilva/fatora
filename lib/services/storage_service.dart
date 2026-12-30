import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/compra_model.dart';
import '../utils/formatadores.dart';

class StorageService {
  static const String _keyCompras = 'fatora_compras_key';
  static const String _keyConfigurado = 'fatora_configurado_key';
  static const String _keyCartoesLista = 'fatora_cartoes_lista_key';
  static const String _keyVersao = 'fatora_schema_versao';
  static const int _versaoAtual = 3;

  // ---------------------------------------------------------------
  // Migração (roda uma vez, no main)
  // ---------------------------------------------------------------

  /// Vencimento estimado para cartão antigo que não tinha esse dado:
  /// 7 dias depois do fechamento, virando o mês se passar do dia 31.
  /// É só um ponto de partida; a pessoa ajusta em "Meus cartões".
  static int _vencimentoPadrao(int diaFechamento) =>
      ((diaFechamento + 6) % 31) + 1;

  /// Converte um cartão de qualquer versão para o formato atual:
  /// {'nome', 'diaFechamento', 'diaVencimento'}.
  ///
  /// Formatos antigos guardavam só 'fechamento', que era o "melhor dia de
  /// compra" (primeiro dia que já caía na próxima fatura) — ou seja,
  /// fechamento + 1. Na v1, valor acima de 10 era na verdade o dia de
  /// vencimento (fechamento = valor - 11). A conversão mantém em qual
  /// fatura cada compra cai, exceto compra no último dia de mês curto com
  /// "melhor dia" 29-31, que agora fica na fatura atual (o fechamento vale
  /// o último dia do mês, como no banco). O vencimento é estimado quando
  /// não existia. Lança FormatException se o cartão for inválido.
  static Map<String, dynamic> normalizarCartao(
    Map<String, dynamic> cartao, {
    int versao = _versaoAtual,
  }) {
    final nome = cartao['nome'];
    if (nome is! String || nome.trim().isEmpty) {
      throw const FormatException('Cartão inválido');
    }
    int diaFechamento;
    int diaVencimento;
    if (versao >= 3) {
      final f = cartao['diaFechamento'];
      final v = cartao['diaVencimento'];
      if (f is! num || v is! num) {
        throw const FormatException('Cartão inválido');
      }
      diaFechamento = f.toInt();
      diaVencimento = v.toInt();
    } else {
      final bruto = cartao['fechamento'];
      if (bruto is! num) throw const FormatException('Cartão inválido');
      final valor = bruto.toInt();
      if (versao == 1 && valor > 10) {
        diaVencimento = valor;
        diaFechamento = valor - 11;
      } else {
        diaFechamento = valor - 1;
        diaVencimento = _vencimentoPadrao(diaFechamento);
      }
    }
    // Fechamento 0 só aparece vindo de dado antigo ("melhor dia" = 1).
    if (diaFechamento < 0 ||
        diaFechamento > 31 ||
        diaVencimento < 1 ||
        diaVencimento > 31) {
      throw const FormatException('Cartão inválido');
    }
    return <String, dynamic>{
      'nome': limparNome(nome),
      'diaFechamento': diaFechamento,
      'diaVencimento': diaVencimento,
    };
  }

  /// Dia de fechamento de um cartão já normalizado (ou antigo, por segurança).
  static int diaFechamentoCartao(Map<String, dynamic> cartao) =>
      normalizarCartao(
        cartao,
        versao: cartao.containsKey('diaFechamento') ? 3 : 2,
      )['diaFechamento'] as int;

  /// Dia de vencimento de um cartão já normalizado (ou antigo, por segurança).
  static int diaVencimentoCartao(Map<String, dynamic> cartao) =>
      normalizarCartao(
        cartao,
        versao: cartao.containsKey('diaFechamento') ? 3 : 2,
      )['diaVencimento'] as int;

  /// Atualiza os dados antigos preservando o comportamento do app:
  /// - v1 -> v2: valores em reais viram centavos e nomes são unificados;
  /// - v2 -> v3: cartão ganha diaFechamento/diaVencimento (ver
  ///   [normalizarCartao]), sem mudar em qual fatura as compras caem;
  /// - guarda cópia dos dados originais em chaves *_backup_v1/_v2.
  static Future<void> migrar() async {
    final prefs = await SharedPreferences.getInstance();
    final versao = prefs.getInt(_keyVersao) ?? 1;
    if (versao >= _versaoAtual) return;

    try {
      final comprasBruto = prefs.getString(_keyCompras);
      final cartoesBruto = prefs.getString(_keyCartoesLista);
      final sufixo = versao == 1 ? '_backup_v1' : '_backup_v2';
      if (comprasBruto != null) {
        await prefs.setString('$_keyCompras$sufixo', comprasBruto);
      }
      if (cartoesBruto != null) {
        await prefs.setString('$_keyCartoesLista$sufixo', cartoesBruto);
      }

      // Tudo é calculado em memória primeiro; só depois grava.
      List<Map<String, dynamic>>? cartoesNovos;
      if (cartoesBruto != null) {
        cartoesNovos = (jsonDecode(cartoesBruto) as List)
            .map(
              (item) => normalizarCartao(
                Map<String, dynamic>.from(item as Map),
                versao: versao,
              ),
            )
            .toList();
      }

      List<CompraModel>? comprasNovas;
      if (comprasBruto != null && versao == 1) {
        final compras = (jsonDecode(comprasBruto) as List)
            .map(
              (e) => CompraModel.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
        comprasNovas = _unificarNomes(
          compras,
          (cartoesNovos ?? []).map((c) => c['nome'] as String).toList(),
        );
        ordenar(comprasNovas);
      }

      if (cartoesNovos != null) {
        await prefs.setString(_keyCartoesLista, jsonEncode(cartoesNovos));
      }
      if (comprasNovas != null) {
        await prefs.setString(
          _keyCompras,
          jsonEncode(comprasNovas.map((c) => c.toJson()).toList()),
        );
      }
      await prefs.setInt(_keyVersao, _versaoAtual);
    } catch (e) {
      // Não grava a versão: tenta de novo na próxima abertura.
      // Os dados originais continuam intactos.
      debugPrint('Falha na migração (dados originais preservados): $e');
    }
  }

  static List<CompraModel> _unificarNomes(
    List<CompraModel> compras,
    List<String> nomesCartoes,
  ) {
    // Pessoas: vence a grafia mais frequente.
    final contagem = <String, Map<String, int>>{};
    for (final c in compras) {
      final nome = limparNome(c.parente);
      final grafias = contagem.putIfAbsent(chaveNome(nome), () => {});
      grafias[nome] = (grafias[nome] ?? 0) + 1;
    }
    final canonicoPessoa = <String, String>{};
    contagem.forEach((chave, grafias) {
      final ordenadas = grafias.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      canonicoPessoa[chave] = ordenadas.first.key;
    });

    // Cartões: vale a grafia cadastrada na lista de cartões.
    final canonicoCartao = <String, String>{
      for (final n in nomesCartoes) chaveNome(n): n,
    };

    return compras.map((c) {
      return c.copyWith(
        parente: canonicoPessoa[chaveNome(c.parente)] ?? c.parente,
        cartao: canonicoCartao[chaveNome(c.cartao)] ?? c.cartao,
      );
    }).toList();
  }

  // ---------------------------------------------------------------
  // Cartões
  // ---------------------------------------------------------------

  static Future<void> salvarConfiguracaoCartoes(
    List<Map<String, dynamic>> cartoes,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyCartoesLista,
      jsonEncode(cartoes.map((c) => normalizarCartao(c)).toList()),
    );
    await prefs.setBool(_keyConfigurado, true);
  }

  static Future<bool> isConfigurado() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyConfigurado) ?? false;
  }

  /// Cada cartão: {'nome': String, 'diaFechamento': int, 'diaVencimento': int}.
  /// Compra depois do dia de fechamento cai na fatura do mês seguinte.
  /// Cartão em formato antigo é convertido na leitura, por segurança.
  static Future<List<Map<String, dynamic>>> obterConfiguracaoCartoes() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_keyCartoesLista);
    if (texto == null) return [];
    return (jsonDecode(texto) as List).map((item) {
      final c = Map<String, dynamic>.from(item as Map);
      return normalizarCartao(
        c,
        versao: c.containsKey('diaFechamento') ? 3 : 2,
      );
    }).toList();
  }

  // ---------------------------------------------------------------
  // Compras
  // ---------------------------------------------------------------

  static Future<void> salvarCompras(List<CompraModel> compras) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyCompras,
      jsonEncode(compras.map((c) => c.toJson()).toList()),
    );
  }

  /// Lança exceção se os dados estiverem corrompidos (a tela mostra o erro).
  static Future<List<CompraModel>> carregarCompras() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_keyCompras);
    if (texto == null) return [];
    return (jsonDecode(texto) as List)
        .map((e) => CompraModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Mais recentes primeiro. Use sempre este método para ordenar.
  static void ordenar(List<CompraModel> compras) {
    compras.sort((a, b) => b.dataCompra.compareTo(a.dataCompra));
  }

  static String novoId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(100000)}';

  /// Pessoas já cadastradas (sem repetir "Maria"/"maria"), em ordem alfabética.
  static List<String> nomesPessoas(Iterable<CompraModel> compras) {
    final mapa = <String, String>{};
    for (final c in compras) {
      mapa.putIfAbsent(chaveNome(c.parente), () => limparNome(c.parente));
    }
    return mapa.values.toList()
      ..sort((a, b) => chaveNome(a).compareTo(chaveNome(b)));
  }

  // ---------------------------------------------------------------
  // Backup (sem nuvem): texto JSON que a pessoa copia e cola
  // ---------------------------------------------------------------

  static Future<String> exportarBackup() async {
    final cartoes = await obterConfiguracaoCartoes();
    final compras = await carregarCompras();
    return jsonEncode({
      'app': 'fatora',
      'versao': _versaoAtual,
      'exportadoEm': DateTime.now().toIso8601String(),
      'cartoes': cartoes,
      'compras': compras.map((c) => c.toJson()).toList(),
    });
  }

  /// Substitui TODOS os dados atuais. Valida tudo antes de gravar e, se a
  /// gravação falhar no meio, restaura os dados anteriores.
  /// Lança FormatException se o texto não for um backup válido.
  /// Devolve quantas compras foram importadas.
  static Future<int> importarBackup(String texto) async {
    late final List<Map<String, dynamic>> cartoes;
    late List<CompraModel> compras;
    try {
      final dados = jsonDecode(texto.trim());
      final versao = dados is Map ? dados['versao'] : null;
      if (dados is! Map ||
          dados['app'] != 'fatora' ||
          versao is! int ||
          versao < 1 ||
          versao > _versaoAtual) {
        throw const FormatException('Backup inválido');
      }
      // Backup v1/v2 é convertido para fechamento/vencimento
      // (ver normalizarCartao).
      cartoes = (dados['cartoes'] as List)
          .map(
            (e) => normalizarCartao(
              Map<String, dynamic>.from(e as Map),
              versao: versao,
            ),
          )
          .toList();
      if (cartoes.isEmpty) throw const FormatException('Sem cartões');
      final chavesCartoes = cartoes.map((c) => chaveNome(c['nome'] as String));
      if (chavesCartoes.toSet().length != cartoes.length) {
        throw const FormatException('Cartão duplicado');
      }

      compras = (dados['compras'] as List)
          .map((e) => CompraModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final ids = <String>{};
      for (final c in compras) {
        final parcelasValidas =
            c.ehAssinatura || (c.totalParcelas >= 1 && c.totalParcelas <= 48);
        if (c.id.trim().isEmpty ||
            !ids.add(c.id) ||
            c.parente.trim().isEmpty ||
            c.local.trim().isEmpty ||
            c.valorTotalCentavos <= 0 ||
            !parcelasValidas ||
            c.parcelaInicial < 1 ||
            (!c.ehAssinatura && c.parcelaInicial > c.totalParcelas) ||
            (c.ehAssinatura && c.parcelaInicial != 1) ||
            !chavesCartoes.contains(chaveNome(c.cartao))) {
          throw const FormatException('Compra inválida');
        }
      }
      compras = _unificarNomes(
        compras,
        cartoes.map((c) => c['nome'] as String).toList(),
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Backup inválido');
    }

    ordenar(compras);
    final prefs = await SharedPreferences.getInstance();
    final comprasAntes = prefs.getString(_keyCompras);
    final cartoesAntes = prefs.getString(_keyCartoesLista);
    final configuradoAntes = prefs.getBool(_keyConfigurado);
    if (comprasAntes != null) {
      await prefs.setString('${_keyCompras}_antes_importar', comprasAntes);
    }
    if (cartoesAntes != null) {
      await prefs.setString('${_keyCartoesLista}_antes_importar', cartoesAntes);
    }
    try {
      await prefs.setString(_keyCartoesLista, jsonEncode(cartoes));
      await prefs.setString(
        _keyCompras,
        jsonEncode(compras.map((c) => c.toJson()).toList()),
      );
      await prefs.setBool(_keyConfigurado, true);
      await prefs.setInt(_keyVersao, _versaoAtual);
    } catch (_) {
      // Volta ao estado anterior para não ficar metade importado.
      if (comprasAntes == null) {
        await prefs.remove(_keyCompras);
      } else {
        await prefs.setString(_keyCompras, comprasAntes);
      }
      if (cartoesAntes == null) {
        await prefs.remove(_keyCartoesLista);
      } else {
        await prefs.setString(_keyCartoesLista, cartoesAntes);
      }
      if (configuradoAntes == null) {
        await prefs.remove(_keyConfigurado);
      } else {
        await prefs.setBool(_keyConfigurado, configuradoAntes);
      }
      rethrow;
    }
    return compras.length;
  }
}
