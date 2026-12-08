import 'package:flutter/material.dart';
import '../api.dart';
import '../comum.dart';

/// Produção: o apontamento que a carga trouxe da Millennium.
/// A tela lê do banco, nunca da API — por isso o carimbo da última carga
/// fica à vista: dado velho sem aviso é pior que tela vazia.
class TelaProducao extends StatefulWidget {
  final Usuario usuario;
  const TelaProducao({super.key, required this.usuario});

  @override
  State<TelaProducao> createState() => _TelaProducaoState();
}

class _TelaProducaoState extends State<TelaProducao> {
  Map<String, dynamic>? _d;
  bool _carregando = true;
  bool _buscando = false;
  String? _erro;

  /// Qual aba: 'apontamento' (produção parada por célula) ou 'historico'
  /// (o que foi e voltou das oficinas de costura). São duas consultas
  /// diferentes da Millennium, com colunas diferentes.
  String _fonte = 'apontamento';
  bool get _ehHistorico => _fonte == 'historico';

  // os filtros da rota, iguais aos da página
  String _ordem = '', _oficina = '', _status = '';
  // fase de início: só no apontamento. produto: só no histórico
  String _fase = '', _produto = '';
  DateTime? _de, _ate;

  final _abertos = <String>{};
  late final TextEditingController _campoOrdem;
  late final TextEditingController _campoProduto;

  @override
  void initState() {
    super.initState();
    _campoOrdem = TextEditingController();
    _campoProduto = TextEditingController();
    _carregar();
  }

  @override
  void dispose() {
    _campoOrdem.dispose();
    _campoProduto.dispose();
    super.dispose();
  }

  static String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

  String get _consulta {
    final p = ['fonte=$_fonte'];
    if (_ordem.isNotEmpty) p.add('ordem=${Uri.encodeComponent(_ordem)}');
    // o lugar se chama oficina no histórico e célula no apontamento
    if (_oficina.isNotEmpty) {
      p.add('${_ehHistorico ? 'oficina' : 'celula'}=${Uri.encodeComponent(_oficina)}');
    }
    if (_status.isNotEmpty) p.add('status=${Uri.encodeComponent(_status)}');
    if (!_ehHistorico && _fase.isNotEmpty) {
      p.add('fase=${Uri.encodeComponent(_fase)}');
    }
    if (_ehHistorico && _produto.isNotEmpty) {
      p.add('produto=${Uri.encodeComponent(_produto)}');
    }
    if (_de != null) p.add('de=${_iso(_de!)}');
    if (_ate != null) p.add('ate=${_iso(_ate!)}');
    return '?${p.join('&')}';
  }

  bool get _temFiltro =>
      _ordem.isNotEmpty || _oficina.isNotEmpty || _status.isNotEmpty ||
      _fase.isNotEmpty || _produto.isNotEmpty || _de != null || _ate != null;

  Future<void> _carregar() async {
    setState(() {
      _carregando = _d == null;
      _erro = null;
    });
    try {
      final r = await Api.get('/api/producao$_consulta') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _d = r;
        _carregando = false;
      });
    } on ErroApi catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.mensagem;
        _carregando = false;
      });
    }
  }

  /// Manda a Millennium buscar: sem filtro, repete a janela da carga; com
  /// filtro, pergunta exatamente aquilo (é assim que se puxa algo antigo).
  Future<void> _atualizar() async {
    setState(() => _buscando = true);
    try {
      final r = await Api.post('/api/producao/atualizar', {
        'ordem': _ordem,
        'oficina': _oficina,
        if (_de != null) 'de': _iso(_de!),
        if (_ate != null) 'ate': _iso(_ate!),
      }) as Map<String, dynamic>;
      if (mounted) aviso(context, (r['resumo'] ?? 'Busca feita.').toString());
    } on ErroApi catch (e) {
      if (mounted) aviso(context, e.mensagem, erro: true);
    }
    if (mounted) setState(() => _buscando = false);
    await _carregar();
  }

  int _i(Object? v) => v is int ? v : int.tryParse('${v ?? 0}') ?? 0;
  List<Map<String, dynamic>> get _itens =>
      ((_d?['itens'] ?? []) as List).cast<Map<String, dynamic>>();
  int _soma(String campo) => _itens.fold(0, (t, i) => t + _i(i[campo]));

  @override
  Widget build(BuildContext context) {
    if (_carregando) return const Center(child: CircularProgressIndicator());
    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_erro!, textAlign: TextAlign.center,
                style: const TextStyle(color: Cores.tinta2)),
            const SizedBox(height: 12),
            FilledButton(onPressed: _carregar, child: const Text('Tentar de novo')),
          ]),
        ),
      );
    }
    final d = _d!;
    final itens = _itens;

    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 90),
        children: [
          _abas(),
          const SizedBox(height: 10),
          _barraDaCarga(d),
          _avisoDoSetor(d),
          const SizedBox(height: 10),
          _filtros(d),
          const SizedBox(height: 10),
          _numeros(itens),
          const SizedBox(height: 12),
          if (itens.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 30),
              child: Text(
                _temFiltro
                    ? 'Nada com esse filtro. Toque em Atualizar para perguntar '
                        'à Millennium.'
                    : 'Nada carregado ainda. Toque em Atualizar.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Cores.tinta2),
              ),
            )
          else
            ...[for (final i in itens) _cartao(i)],
        ],
      ),
    );
  }

  /// As duas consultas da Millennium, lado a lado. Trocar de aba limpa os
  /// filtros: eles não querem dizer a mesma coisa nas duas.
  Widget _abas() => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xFFEDF1EB),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          children: [
            for (final par in const [
              ['apontamento', 'Apontamento'],
              ['historico', 'Histórico Costura'],
            ])
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (_fonte == par[0]) return;
                    setState(() {
                      _fonte = par[0];
                      _ordem = _oficina = _status = '';
                      _fase = _produto = '';
                      _de = _ate = null;
                      _campoOrdem.clear();
                      _campoProduto.clear();
                      _abertos.clear();
                      _d = null;
                    });
                    _carregar();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: _fonte == par[0] ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                      boxShadow: _fonte == par[0]
                          ? const [BoxShadow(color: Color(0x14000000), blurRadius: 3)]
                          : null,
                    ),
                    child: Text(par[1],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _fonte == par[0] ? Cores.verdeEsc : Cores.tinta2)),
                  ),
                ),
              ),
          ],
        ),
      );

  /// O líder só enxerga a oficina do setor dele, e precisa saber disso —
  /// senão uma lista curta parece carga falhando.
  Widget _avisoDoSetor(Map<String, dynamic> d) {
    final setor = (d['meu_setor'] ?? '').toString();
    if (setor.isEmpty) return const SizedBox.shrink();
    final meus = [
      for (final o in (d['meus_lugares'] as List? ?? [])) o.toString()
    ];
    final semOficina = meus.isEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: semOficina ? const Color(0xFFFDF1E7) : const Color(0xFFF1F5F0),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          semOficina
              ? 'Nenhuma oficina carregada corresponde ao seu setor $setor. Se a '
                  'carga ainda não rodou, toque em Atualizar; se a oficina tem outro '
                  'nome, avise a TI para amarrar os dois.'
              : 'Mostrando a produção do seu setor $setor — '
                  '${_ehHistorico ? 'oficina' : 'célula'} ${meus.join(', ')}.',
          style: TextStyle(
              fontSize: 12.5,
              color: semOficina ? const Color(0xFF8A4B16) : Cores.tinta2),
        ),
      ),
    );
  }

  /// Quando foi a última carga e o botão de pedir uma agora.
  Widget _barraDaCarga(Map<String, dynamic> d) {
    final c = d['carga'] as Map<String, dynamic>?;
    final dormindo = d['dormindo']?.toString();
    final intervalo = _i(d['intervalo']);
    final min = c == null ? null : _i(c['ha_minutos']);
    // a cor sai do tempo de horário de carga, não do relógio: de madrugada
    // a rotina dorme de propósito e isso não é atraso
    final uteis = c == null ? null : _i(c['ha_minutos_uteis'] ?? c['ha_minutos']);
    final cor = c == null
        ? Cores.vermelho
        : dormindo != null
            ? Cores.verdeEsc
            : uteis! > intervalo * 2
                ? Cores.vermelho
                : uteis > intervalo
                    ? Cores.ambar
                    : Cores.verdeEsc;
    final texto = c == null
        ? 'nenhuma carga ainda'
        : min! < 1
            ? 'atualizado agora há pouco'
            : min < 60
                ? 'atualizado há $min min'
                : 'atualizado há ${min ~/ 60}h${(min % 60).toString().padLeft(2, '0')}';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(texto,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cor)),
              Text(
                dormindo != null
                    ? 'fora do horário, volta $dormindo'
                    : 'a cada $intervalo min, das ${d['horario'] ?? ''}',
                style: const TextStyle(fontSize: 11.5, color: Cores.tinta2),
              ),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: _buscando ? null : _atualizar,
          icon: _buscando
              ? const SizedBox(
                  width: 15, height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.refresh, size: 18),
          label: Text(_buscando ? 'Buscando…' : 'Atualizar'),
          style: FilledButton.styleFrom(
            backgroundColor: Cores.verdeEsc,
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _filtros(Map<String, dynamic> d) {
    final quantos = [
      _ordem.isNotEmpty, _oficina.isNotEmpty, _status.isNotEmpty,
      _ehHistorico ? _produto.isNotEmpty : _fase.isNotEmpty,
      _de != null || _ate != null
    ].where((x) => x).length;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _campoOrdem,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) {
              _ordem = v.trim();
              _carregar();
            },
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 20),
              hintText: 'Ordem',
              suffixIcon: _ordem.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _campoOrdem.clear();
                        _ordem = '';
                        _carregar();
                      },
                    ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Badge(
          isLabelVisible: quantos > 0,
          label: Text('$quantos'),
          child: IconButton(
            tooltip: 'Filtros',
            onPressed: () => _abrirFiltros(d),
            icon: const Icon(Icons.filter_list),
          ),
        ),
      ],
    );
  }

  /// Oficina, status e período numa folha — no celular não cabe tudo na barra.
  Future<void> _abrirFiltros(Map<String, dynamic> d) async {
    // o servidor manda {codigo, nome}: oficina no histórico, célula no
    // apontamento — a tela não precisa saber qual é
    final lugares = ((d['lugares'] ?? []) as List).cast<Map<String, dynamic>>();
    // as opções vêm do servidor, levantadas sem o próprio filtro aplicado:
    // depois de escolher uma fase ainda dá para trocar por outra
    final opcoes = (d['opcoes'] ?? const {}) as Map<String, dynamic>;
    List<String> lista(String chave, String coluna) {
      final vindas = opcoes[chave];
      if (vindas is List && vindas.isNotEmpty) {
        return vindas.map((x) => x.toString()).toList();
      }
      return {
        for (final i in _itens)
          if ((i[coluna] ?? '').toString().isNotEmpty) i[coluna].toString()
      }.toList()
        ..sort();
    }

    final status = lista('status', 'status_producao');
    final fases = lista('fase', 'fase_inicial');
    _campoProduto.text = _produto;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refaz) => Padding(
          padding: EdgeInsets.fromLTRB(
              18, 16, 18, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Filtros',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _oficina,
                isExpanded: true,
                decoration: InputDecoration(
                    labelText: _ehHistorico ? 'Oficina' : 'Célula', isDense: true),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Todas')),
                  for (final o in lugares)
                    DropdownMenuItem(
                      value: (o['codigo'] ?? o['nome']).toString(),
                      child: Text((o['nome'] ?? '').toString(),
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => refaz(() => _oficina = v ?? ''),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _status,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Status', isDense: true),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Todos')),
                  for (final x in status) DropdownMenuItem(value: x, child: Text(x)),
                ],
                onChanged: (v) => refaz(() => _status = v ?? ''),
              ),
              const SizedBox(height: 10),
              if (!_ehHistorico)
                DropdownButtonFormField<String>(
                  value: fases.contains(_fase) ? _fase : '',
                  isExpanded: true,
                  decoration:
                      const InputDecoration(labelText: 'Fase de início', isDense: true),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Todas')),
                    for (final x in fases)
                      DropdownMenuItem(
                          value: x,
                          child: Text(x, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => refaz(() => _fase = v ?? ''),
                )
              else
                // são milhares de produtos: caixa de texto, não lista
                TextField(
                  controller: _campoProduto,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                      labelText: 'Produto (código ou nome)', isDense: true),
                  onChanged: (v) => _produto = v.trim(),
                ),
              const SizedBox(height: 12),
              Text(_ehHistorico ? 'Fim da fase' : 'Início da fase',
                  style: const TextStyle(fontSize: 12.5, color: Cores.tinta2)),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: () async {
                  final hoje = DateTime.now();
                  final faixa = await showDateRangePicker(
                    context: ctx,
                    firstDate: DateTime(hoje.year - 3),
                    lastDate: DateTime(hoje.year + 1),
                    initialDateRange: (_de != null && _ate != null)
                        ? DateTimeRange(start: _de!, end: _ate!)
                        : null,
                    helpText: _ehHistorico ? 'Fim da fase' : 'Início da fase',
                    saveText: 'Usar',
                  );
                  if (faixa != null) {
                    refaz(() {
                      _de = faixa.start;
                      _ate = faixa.end;
                    });
                  }
                },
                icon: const Icon(Icons.calendar_today_outlined, size: 17),
                label: Text(_de == null
                    ? 'Qualquer data'
                    : '${_dataBr(_iso(_de!))} a ${_dataBr(_iso(_ate!))}'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    foregroundColor: Cores.tinta,
                    side: const BorderSide(color: Cores.linha)),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      refaz(() {
                        _oficina = _status = '';
                        _fase = _produto = '';
                        _de = _ate = null;
                      });
                      _campoOrdem.clear();
                      _campoProduto.clear();
                      _ordem = '';
                      Navigator.pop(ctx);
                      _carregar();
                    },
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: const BorderSide(color: Cores.linha)),
                    child: const Text('Limpar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _carregar();
                    },
                    style: FilledButton.styleFrom(
                        backgroundColor: Cores.verdeEsc,
                        minimumSize: const Size.fromHeight(48)),
                    child: const Text('Aplicar'),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numeros(List<Map<String, dynamic>> itens) {
    final pendente = _soma('qtde_pendente');
    final ordens = {for (final i in itens) i['ordem']}.length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Cores.linha),
      ),
      child: Row(children: _ehHistorico
          ? [
              _num('${itens.length}', 'apontam.'),
              _num('$ordens', 'ordens'),
              _num('${_soma('qtde_envio')}', 'enviado'),
              _num('${_soma('qtde_retorno')}', 'retornado'),
              _num('$pendente', 'pendente',
                  cor: pendente > 0 ? Cores.vermelho : null),
            ]
          : [
              _num('${itens.length}', 'linhas'),
              _num('$ordens', 'ordens'),
              _num('${{for (final i in itens) i['celula']}.length}', 'células'),
              _num('${_soma('qtde')}', 'peças'),
            ]),
    );
  }

  Widget _num(String valor, String rotulo, {Color? cor}) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(valor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, color: cor ?? Cores.tinta)),
            Text(rotulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Cores.tinta2)),
          ],
        ),
      );

  /// Um cartão por linha; tocar abre o detalhe. O que aparece no meio
  /// muda com a aba: quantidades no histórico, fase e peças no apontamento.
  Widget _cartao(Map<String, dynamic> i) {
    // o apontamento repete a mesma produção em fases diferentes, então a
    // chave do que está aberto é a do servidor, não o producao_id
    final id = (i['chave'] ?? i['producao_id'] ?? '').toString();
    final aberto = _abertos.contains(id);
    final pendente = _i(i['qtde_pendente']);
    final concluido = (i['status_producao'] ?? '').toString().toUpperCase() == 'CONCLUIDO';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Cores.linha),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() {
            if (aberto) {
              _abertos.remove(id);
            } else {
              _abertos.add(id);
            }
          }),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('${i['ordem'] ?? ''}',
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('${i['cod_produto'] ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: Cores.tinta2)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: concluido ? const Color(0xFFE6F4E2) : const Color(0xFFFDF3E0),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text((i['status_producao'] ?? '—').toString(),
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: concluido ? Cores.verdeEsc : const Color(0xFFB9771A))),
                    ),
                    Icon(aberto ? Icons.expand_less : Icons.expand_more,
                        size: 20, color: Cores.tinta2),
                  ],
                ),
                const SizedBox(height: 3),
                Text((i[_ehHistorico ? 'oficina' : 'celula'] ?? '—').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Cores.tinta2)),
                const SizedBox(height: 7),
                if (_ehHistorico)
                  Row(children: [
                    _qtd('Enviado', _i(i['qtde_envio'])),
                    _qtd('Retornado', _i(i['qtde_retorno'])),
                    _qtd('Atual', _i(i['qtde_atual'])),
                    _qtd('Pendente', pendente,
                        cor: pendente > 0 ? Cores.vermelho : null),
                  ])
                else
                  Row(children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                          '${i['fase_inicial'] ?? '—'} → ${i['fase_final'] ?? '—'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                    _qtd('Dias na fase', _i(i['dias_na_fase']),
                        cor: _i(i['dias_na_fase']) > 7 ? Cores.vermelho : null),
                    _qtd('Peças', _i(i['qtde'])),
                  ]),
                if (aberto) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: Color(0xFFEDF0EC)),
                  ),
                  _linha('Produto', i['produto']),
                  if (_ehHistorico) ...[
                    _linha('Cor', i['cor']),
                    _linha('Estampa', i['estampa']),
                    _linha('Grupo', i['grupo_ordem']),
                    _linha('Fim da fase', _dataBr(i['data_fim_fase'])),
                  ] else ...[
                    _linha('Clientes', i['clientes']),
                    _linha('Status', i['status_producao']),
                    _linha('Grupo', i['grupo_ordem']),
                    _linha('Início da fase', _dataBr(i['data_inicio_fase'])),
                    _linha('Entrou na produção', _dataBr(i['data_entrada_producao'])),
                    _linha('Dias em produção', i['dias_em_producao']),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _qtd(String rotulo, int valor, {Color? cor}) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$valor',
                style: TextStyle(
                    fontSize: 14.5, fontWeight: FontWeight.w700, color: cor ?? Cores.tinta)),
            Text(rotulo, style: const TextStyle(fontSize: 10.5, color: Cores.tinta2)),
          ],
        ),
      );

  Widget _linha(String rotulo, Object? valor) {
    final t = (valor ?? '').toString().trim();
    if (t.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 86,
            child: Text(rotulo,
                style: const TextStyle(fontSize: 11.5, color: Cores.tinta2)),
          ),
          Expanded(
            child: Text(t,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  String _dataBr(Object? iso) {
    final p = '${iso ?? ''}'.split('T').first.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : '';
  }
}
