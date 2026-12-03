import 'package:flutter/material.dart';
import '../api.dart';
import '../comum.dart';

/// Painel da presença: cobertura, faltas, férias e atestados do período.
/// Mesmo desenho do painel da mecânica — gráfico feito à mão, sem
/// biblioteca, porque o celular do chão de fábrica não baixa nada.
class TelaDashPresenca extends StatefulWidget {
  final Usuario usuario;
  const TelaDashPresenca({super.key, required this.usuario});

  @override
  State<TelaDashPresenca> createState() => _TelaDashPresencaState();
}

class _TelaDashPresencaState extends State<TelaDashPresenca> {
  Map<String, dynamic>? _d;
  bool _carregando = true;
  String? _erro;
  int _dias = 30;
  DateTime? _de, _ate;       // período escolhido na mão
  String _ordem = 'dia';
  bool _cresce = false;     // começa pelo mais recente

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = _d == null;
      _erro = null;
    });
    try {
      final consulta = (_de != null && _ate != null)
          ? 'de=${_iso(_de!)}&ate=${_iso(_ate!)}'
          : 'dias=$_dias';
      final r = await Api.get('/api/dash-presenca?$consulta') as Map<String, dynamic>;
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

  static String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

  int _i(Object? v) => v is int ? v : int.tryParse('${v ?? 0}') ?? 0;
  int? _talvez(Object? v) => v == null ? null : (v is int ? v : int.tryParse('$v'));

  /// Verde a partir de 95%, que é a meta; amarelo até 80; vermelho abaixo.
  Color _corCobertura(int? c) => c == null
      ? Cores.linha
      : c >= 95
          ? Cores.verde
          : c >= 80
              ? Cores.ambar
              : Cores.vermelho;

  List<Map<String, dynamic>> _lista(String chave) =>
      ((_d?[chave] ?? []) as List).cast<Map<String, dynamic>>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Painel de presença',
            style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: Container(height: 3, color: Cores.verde),
        ),
      ),
      body: _corpo(),
    );
  }

  Widget _corpo() {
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
    final setores = _lista('por_setor');
    final comFalta = [...setores.where((x) => _i(x['faltas']) > 0)]
      ..sort((a, b) => _i(b['faltas']).compareTo(_i(a['faltas'])));
    final faltaram = _faltasOrdenadas();

    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 90),
        children: [
          _seletorPeriodo(d),
          const SizedBox(height: 12),
          _numeros(d),
          const SizedBox(height: 14),
          _caixa('Cobertura por setor', _barrasCobertura(setores)),
          const SizedBox(height: 12),
          _caixa('Faltas por setor', _barrasFalta(comFalta)),
          if (faltaram.isNotEmpty) ...[
            const SizedBox(height: 12),
            _caixaFaltas(faltaram),
          ],
          const SizedBox(height: 12),
          _caixaHistorico(_lista('historico')),
          if (d['historico_cortado'] == true)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Período muito grande: mostrando os 2000 lançamentos mais recentes.',
                  style: TextStyle(fontSize: 11.5, color: Cores.tinta2)),
            ),
        ],
      ),
    );
  }

  /// Histórico: um cartão por lançamento, que no celular lê melhor que tabela.
  Widget _caixaHistorico(List<Map<String, dynamic>> hist) => _caixaCrua(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('HISTÓRICO DOS LANÇAMENTOS${hist.isEmpty ? '' : '  ·  ${hist.length}'}',
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Cores.tinta2,
                    letterSpacing: .5)),
            const SizedBox(height: 8),
            if (hist.isEmpty)
              _vazio('Nenhuma presença lançada no período.')
            else
              ...[
                for (var i = 0; i < hist.length; i++)
                  _linhaHistorico(hist[i], i, hist.length),
              ],
          ],
        ),
      );

  Widget _linhaHistorico(Map<String, dynamic> h, int i, int total) {
    final cob = _talvez(h['cobertura']);
    final numeros = [
      ['faltas', 'faltas'],
      ['atestados', 'atestados'],
      ['ferias', 'férias'],
      ['bh', 'BH'],
    ].where((x) => _i(h[x[0]]) > 0).map((x) => '${_i(h[x[0]])} ${x[1]}').join(' · ');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
              color: i == total - 1 ? Colors.transparent : const Color(0xFFEDF0EC)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 48,
                child: Text(_diaCurto(h['dia']),
                    style: const TextStyle(fontSize: 12.5, color: Cores.tinta2)),
              ),
              Expanded(
                child: Text((h['setor'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              ),
              Text(cob == null ? '—' : '$cob%',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _corCobertura(cob))),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 48, top: 2),
            child: Text(
              '${_i(h['presentes'])} de ${_i(h['capacidade'])}'
              '${numeros.isEmpty ? '' : '  ·  $numeros'}',
              style: const TextStyle(fontSize: 11.5, color: Cores.tinta2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _seletorPeriodo(Map<String, dynamic> d) {
    final br = (Object? x) {
      final p = '${x ?? ''}'.split('-');
      return p.length == 3 ? '${p[2]}/${p[1]}' : '';
    };
    return Row(
      children: [
        const Text('Período', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(width: 10),
        DropdownButton<int>(
          value: _de != null ? 0 : _dias,
          underline: const SizedBox.shrink(),
          style: const TextStyle(fontSize: 14, color: Cores.tinta),
          items: const [
            DropdownMenuItem(value: 7, child: Text('Últimos 7 dias')),
            DropdownMenuItem(value: 30, child: Text('Últimos 30 dias')),
            DropdownMenuItem(value: 90, child: Text('Últimos 90 dias')),
            DropdownMenuItem(value: 0, child: Text('Outro período')),
          ],
          onChanged: (v) {
            if (v == null) return;
            if (v == 0) {
              _escolherPeriodo();
              return;
            }
            setState(() {
              _dias = v;
              _de = null;
              _ate = null;
            });
            _carregar();
          },
        ),
        const Spacer(),
        InkWell(
          onTap: _escolherPeriodo,
          child: Text('${br(d['de'])} a ${br(d['ate'])}',
              style: const TextStyle(fontSize: 12, color: Cores.tinta2)),
        ),
      ],
    );
  }

  /// Período escolhido na mão, no calendário do próprio celular.
  Future<void> _escolherPeriodo() async {
    final hoje = DateTime.now();
    final faixa = await showDateRangePicker(
      context: context,
      firstDate: DateTime(hoje.year - 3),
      lastDate: hoje,
      initialDateRange: (_de != null && _ate != null)
          ? DateTimeRange(start: _de!, end: _ate!)
          : DateTimeRange(start: hoje.subtract(Duration(days: _dias - 1)), end: hoje),
      helpText: 'Escolha o período',
      saveText: 'Aplicar',
    );
    if (faixa == null) return;
    setState(() {
      _de = faixa.start;
      _ate = faixa.end;
    });
    _carregar();
  }

  Widget _numeros(Map<String, dynamic> d) {
    final cob = _talvez(d['cobertura']);
    final faltas = _i(d['faltas']);
    return Column(
      children: [
        _caixaCrua(Row(children: [
          _num(cob == null ? '—' : '$cob%', 'cobertura',
              cor: cob == null ? null : _corCobertura(cob)),
          _risco(),
          _num('$faltas', 'faltas', cor: faltas > 0 ? Cores.vermelho : null),
          _risco(),
          _num('${_i(d['atestados'])}', 'atestados'),
        ])),
        const SizedBox(height: 8),
        _caixaCrua(Row(children: [
          _num('${_i(d['ferias'])}', 'férias'),
          _risco(),
          _num('${_i(d['bh'])}', 'banco de horas'),
          _risco(),
          _num('${_i(d['lancamentos'])}', 'lançamentos'),
        ])),
      ],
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
                    fontSize: 19, fontWeight: FontWeight.w800, color: cor ?? Cores.tinta)),
            Text(rotulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: Cores.tinta2)),
          ],
        ),
      );

  Widget _risco() => Container(
      width: 1, height: 30, color: Cores.linha, margin: const EdgeInsets.only(right: 10));

  Widget _caixaCrua(Widget filho) => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Cores.linha),
        ),
        child: filho,
      );

  Widget _caixa(String titulo, Widget filho) => _caixaCrua(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo.toUpperCase(),
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Cores.tinta2,
                    letterSpacing: .5)),
            const SizedBox(height: 10),
            filho,
          ],
        ),
      );

  Widget _vazio(String texto) =>
      Text(texto, style: const TextStyle(color: Cores.tinta2, fontSize: 13));

  /// Barra horizontal: nome do setor, trilho e o valor à direita. Tocar
  /// abre o balão com os números por extenso.
  Widget _barra(String nome, double fatia, Color cor, String valor,
      {String? dica, String? pct}) {
    final linha = Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          SizedBox(
            width: 108,
            child: Text(nome,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 13,
                child: LayoutBuilder(
                  builder: (_, c) => Row(children: [
                    Container(width: c.maxWidth * fatia.clamp(0.0, 1.0), color: cor),
                    Expanded(child: Container(color: Cores.linha)),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: pct == null ? 46 : 64,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: valor,
                    style:
                        const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                if (pct != null)
                  TextSpan(
                      text: '  $pct',
                      style: const TextStyle(fontSize: 10.5, color: Cores.tinta2)),
              ]),
              textAlign: TextAlign.right,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
    return dica == null ? linha : balaoDica(texto: dica, filho: linha);
  }

  /// Legenda das faixas de cobertura: sem ela a cor não diz nada.
  Widget _legendaCobertura() => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Wrap(spacing: 14, runSpacing: 4, children: [
          _chip(Cores.verde, '95% ou mais'),
          _chip(Cores.ambar, '80% a 94%'),
          _chip(Cores.vermelho, 'abaixo de 80%'),
        ]),
      );

  Widget _chip(Color cor, String texto) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 9,
              height: 9,
              decoration:
                  BoxDecoration(color: cor, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 5),
          Text(texto, style: const TextStyle(fontSize: 11.5, color: Cores.tinta2)),
        ],
      );

  Widget _barrasCobertura(List<Map<String, dynamic>> setores) {
    if (setores.isEmpty) return _vazio('Sem lançamentos no período.');
    return Column(
      children: [
        for (final s in setores)
          _barra(
            (s['nome'] ?? '').toString(),
            (_talvez(s['cobertura']) ?? 0) / 100,
            _corCobertura(_talvez(s['cobertura'])),
            s['cobertura'] == null ? '—' : '${_i(s['cobertura'])}%',
            dica: '${s['nome']}\n${_i(s['presentes'])} presentes de '
                '${_i(s['capacidade'])} · ${_i(s['faltas'])} falta'
                '${_i(s['faltas']) == 1 ? '' : 's'} · ${_i(s['dias'])} dia'
                '${_i(s['dias']) == 1 ? '' : 's'} lançado'
                '${_i(s['dias']) == 1 ? '' : 's'}',
          ),
        _legendaCobertura(),
      ],
    );
  }

  Widget _barrasFalta(List<Map<String, dynamic>> setores) {
    if (setores.isEmpty) return _vazio('Nenhuma falta no período.');
    final maior = setores.map((e) => _i(e['faltas'])).reduce((a, b) => a > b ? a : b);
    final soma = setores.fold<int>(0, (a, e) => a + _i(e['faltas']));
    return Column(
      children: [
        for (final s in setores)
          _barra(
            (s['nome'] ?? '').toString(),
            maior == 0 ? 0 : _i(s['faltas']) / maior,
            Cores.vermelho,
            '${_i(s['faltas'])}',
            pct: soma == 0 ? null : '${(_i(s['faltas']) / soma * 100).round()}%',
            dica: '${s['nome']}\n${_i(s['faltas'])} falta'
                '${_i(s['faltas']) == 1 ? '' : 's'} de $soma no período · '
                '${_i(s['atestados'])} atestado${_i(s['atestados']) == 1 ? '' : 's'}',
          ),
      ],
    );
  }

  /// Quem faltou, uma linha por falta. Pode ordenar por dia, nome ou setor —
  /// no celular não cabe cabeçalho de tabela, então vira um botão.
  List<Map<String, dynamic>> _faltasOrdenadas() {
    final lista = [..._lista('faltaram')];
    lista.sort((a, b) {
      final x = (a[_ordem] ?? '').toString().toLowerCase();
      final y = (b[_ordem] ?? '').toString().toLowerCase();
      final c = x.compareTo(y);
      return _cresce ? c : -c;
    });
    return lista;
  }

  Widget _caixaFaltas(List<Map<String, dynamic>> faltas) => _caixaCrua(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                      'QUEM FALTOU'
                      '${faltas.isEmpty ? '' : '  ·  ${faltas.length}'}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Cores.tinta2,
                          letterSpacing: .5)),
                ),
                if (faltas.isNotEmpty) _botaoOrdem(),
              ],
            ),
            const SizedBox(height: 6),
            if (faltas.isEmpty)
              _vazio('Nenhum nome lançado no período. Os nomes vêm do campo '
                  '"Quem faltou" da tela de Presença — enquanto o líder não '
                  'preencher, aqui fica só a contagem.')
            else
              ...[
              for (var i = 0; i < faltas.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                          color: i == faltas.length - 1
                              ? Colors.transparent
                              : const Color(0xFFEDF0EC)),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 48,
                        child: Text(_diaCurto(faltas[i]['dia']),
                            style: const TextStyle(
                                fontSize: 12.5, color: Cores.tinta2, height: 1.4)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((faltas[i]['nome'] ?? '').toString(),
                                style: const TextStyle(
                                    fontSize: 13.5, fontWeight: FontWeight.w600)),
                            Text((faltas[i]['setor'] ?? '—').toString(),
                                style:
                                    const TextStyle(fontSize: 11.5, color: Cores.tinta2)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
          ],
        ),
      );

  String _diaCurto(Object? iso) {
    final p = '${iso ?? ''}'.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}' : '$iso';
  }

  Widget _botaoOrdem() => PopupMenuButton<String>(
        tooltip: 'Ordenar',
        padding: EdgeInsets.zero,
        icon: Icon(_cresce ? Icons.arrow_upward : Icons.arrow_downward, size: 18),
        onSelected: (v) => setState(() {
          if (_ordem == v) {
            _cresce = !_cresce;
          } else {
            _ordem = v;
            _cresce = v != 'dia';   // dia começa pelo mais recente
          }
        }),
        itemBuilder: (_) => [
          for (final o in const [
            ['dia', 'Dia'],
            ['nome', 'Pessoa'],
            ['setor', 'Setor'],
          ])
            PopupMenuItem(
              value: o[0],
              child: Row(children: [
                Expanded(child: Text(o[1])),
                if (_ordem == o[0])
                  Icon(_cresce ? Icons.arrow_upward : Icons.arrow_downward, size: 16),
              ]),
            ),
        ],
      );
}

