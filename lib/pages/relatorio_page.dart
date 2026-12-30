import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/compra_model.dart';
import '../components/menu_lateral.dart';
import '../services/storage_service.dart';
import '../utils/formatadores.dart';
import 'home_page.dart';

class RelatorioPage extends StatefulWidget {
  final List<CompraModel> compras;
  final Function(String) onRemover;
  final Function(CompraModel) onAdicionar;
  final VoidCallback onCartoesAtualizados;

  const RelatorioPage({
    super.key,
    required this.compras,
    required this.onRemover,
    required this.onAdicionar,
    required this.onCartoesAtualizados,
  });

  @override
  State<RelatorioPage> createState() => _RelatorioPageState();
}

class _RelatorioPageState extends State<RelatorioPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime _mesVisualizado = DateTime.now();
  Map<String, int> _fechamentoCartoes = {};
  Map<String, int> _vencimentoCartoes = {};
  bool _carregando = true;
  bool _erro = false;

  @override
  void initState() {
    super.initState();
    _carregarPrazosCartoes();
  }

  Future<void> _carregarPrazosCartoes() async {
    try {
      final listaCartoes = await StorageService.obterConfiguracaoCartoes();
      final Map<String, int> mapaFechamentos = {};
      final Map<String, int> mapaVencimentos = {};
      for (var c in listaCartoes) {
        final nome = c['nome'] as String;
        mapaFechamentos[chaveNome(nome)] =
            StorageService.diaFechamentoCartao(c);
        mapaVencimentos[chaveNome(nome)] =
            StorageService.diaVencimentoCartao(c);
      }
      if (!mounted) return;
      setState(() {
        _fechamentoCartoes = mapaFechamentos;
        _vencimentoCartoes = mapaVencimentos;
        _carregando = false;
        _erro = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar cartões: $e');
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = true;
      });
    }
  }

  /// Vencimento da fatura do mês visualizado neste cartão (dd/MM).
  String _vencimentoTexto(String nomeCartao) {
    final vencimento = CompraModel.vencimentoFatura(
      _mesVisualizado,
      _obterDiaFechamento(nomeCartao),
      _vencimentoCartoes[chaveNome(nomeCartao)] ?? 16,
    );
    return DateFormat('dd/MM').format(vencimento);
  }

  int _obterDiaFechamento(String nomeCartao) {
    // 9 = equivalente ao antigo "melhor dia" 10, para cartão não encontrado.
    return _fechamentoCartoes[chaveNome(nomeCartao)] ?? 9;
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_erro) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Não foi possível carregar seus dados.'),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  setState(() => _carregando = true);
                  _carregarPrazosCartoes();
                },
                child: const Text('Tentar de novo'),
              ),
            ],
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final currencyFormat = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
    );
    final dateFormat = DateFormat('dd/MM');
    final nomeMesFormat = DateFormat("MMMM 'de' yyyy", 'pt_BR');

    final comprasDoMes = widget.compras.where((c) {
      final diaFech = _obterDiaFechamento(c.cartao);
      return c.estaAtivaNoMes(_mesVisualizado, diaFech);
    }).toList();

    // Agrupa por chaveNome (sem acento/caixa), exibindo a primeira grafia.
    final resumoAgrupado =
        <String, ({String nome, Map<String, ({String nome, List<CompraModel> compras})> pessoas})>{};
    for (var compra in comprasDoMes) {
      final cartao = resumoAgrupado.putIfAbsent(
        chaveNome(compra.cartao),
        () => (nome: limparNome(compra.cartao), pessoas: {}),
      );
      final pessoa = cartao.pessoas.putIfAbsent(
        chaveNome(compra.parente),
        () => (nome: limparNome(compra.parente), compras: <CompraModel>[]),
      );
      pessoa.compras.add(compra);
    }

    final List<BoxShadow> profundidadeSutil = [
      BoxShadow(
        color: isDark
            ? Colors.black.withValues(alpha: 0.5)
            : Colors.black.withValues(alpha: 0.03),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
      BoxShadow(
        color: isDark
            ? Colors.white.withValues(alpha: 0.01)
            : Colors.white.withValues(alpha: 0.3),
        blurRadius: 1,
        offset: const Offset(0, -1),
      ),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomePage()),
        );
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.appBarTheme.backgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: Icon(Icons.menu_rounded, color: theme.colorScheme.primary),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(
                  Icons.arrow_back_ios_rounded,
                  size: 14,
                  color: theme.colorScheme.primary,
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  setState(
                    () => _mesVisualizado = DateTime(
                      _mesVisualizado.year,
                      _mesVisualizado.month - 1,
                    ),
                  );
                },
              ),
              const SizedBox(width: 16),
              Text(
                nomeMesFormat.format(_mesVisualizado).toUpperCase(),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 16),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: theme.colorScheme.primary,
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  setState(
                    () => _mesVisualizado = DateTime(
                      _mesVisualizado.year,
                      _mesVisualizado.month + 1,
                    ),
                  );
                },
              ),
            ],
          ),
          centerTitle: true,
        ),
        drawer: MenuLateral(
          compras: widget.compras,
          onRemoverCompra: widget.onRemover,
          onAdicionarCompra: widget.onAdicionar,
          onCartoesAtualizados: () {
            _carregarPrazosCartoes();
            widget.onCartoesAtualizados();
          },
        ),
        body: Column(
          children: [
            const SizedBox(height: 16),
            Expanded(
              child: comprasDoMes.isEmpty
                  ? Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 32,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: profundidadeSutil,
                          border: Border.all(
                            color: isDark ? Colors.white10 : Colors.black12,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 32,
                              color: theme.colorScheme.secondary.withValues(
                                alpha: 0.4,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Nenhuma conta para este mês',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.primary,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Os lançamentos do período aparecerão aqui',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: theme.colorScheme.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      children: resumoAgrupado.values.map((grupoCartao) {
                        final cartao = grupoCartao.nome;
                        final parentesGasto = grupoCartao.pessoas;
                        var totalCartaoCentavos = 0;
                        for (var pessoa in parentesGasto.values) {
                          for (var c in pessoa.compras) {
                            totalCartaoCentavos += c.valorParcelaCentavosNoMes(
                              _mesVisualizado,
                              _obterDiaFechamento(c.cartao),
                            );
                          }
                        }

                        return Container(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: profundidadeSutil,
                            border: Border.all(
                              color: isDark ? Colors.white10 : Colors.black12,
                              width: 1,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      cartao,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    Text(
                                      currencyFormat.format(
                                        totalCartaoCentavos / 100,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Fecha dia ${_obterDiaFechamento(cartao)} • '
                                  'Vence ${_vencimentoTexto(cartao)}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: theme.colorScheme.secondary,
                                  ),
                                ),
                                const Divider(height: 24, thickness: 0.5),
                                ...parentesGasto.values.map((pessoa) {
                                  final nomeParente = pessoa.nome;
                                  final listaDeComprasDoParente =
                                      pessoa.compras;
                                  final totalDoParenteCentavos =
                                      listaDeComprasDoParente.fold(
                                        0,
                                        (s, c) =>
                                            s +
                                            c.valorParcelaCentavosNoMes(
                                              _mesVisualizado,
                                              _obterDiaFechamento(c.cartao),
                                            ),
                                      );

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4.0,
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              nomeParente,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    theme.colorScheme.secondary,
                                              ),
                                            ),
                                            Text(
                                              currencyFormat.format(
                                                totalDoParenteCentavos / 100,
                                              ),
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      ...listaDeComprasDoParente.map((compra) {
                                        final diaFech = _obterDiaFechamento(
                                          compra.cartao,
                                        );
                                        final parcNoMes = compra
                                            .calcularParcelaNoMes(
                                              _mesVisualizado,
                                              diaFech,
                                            );
                                        final textParc =
                                            compra.totalParcelas == 1
                                            ? "À vista"
                                            : (compra.ehAssinatura
                                                  ? "Assinatura"
                                                  : "$parcNoMes de ${compra.totalParcelas}");

                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4.0,
                                            horizontal: 8.0,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    compra.local,
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${dateFormat.format(compra.dataCompra)} • $textParc',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: theme
                                                          .colorScheme
                                                          .secondary
                                                          .withValues(
                                                            alpha: 0.7,
                                                          ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Text(
                                                currencyFormat.format(
                                                  compra.valorParcelaCentavosNoMes(
                                                        _mesVisualizado,
                                                        diaFech,
                                                      ) /
                                                      100,
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                      const SizedBox(height: 8),
                                    ],
                                  );
                                }),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
