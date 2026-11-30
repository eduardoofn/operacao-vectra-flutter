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
      final r = await Api.get('/api/dash-presenca?dias=$_dias') as Map<String, dynamic>;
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
    final lancados = _lista('por_dia').where((x) => x['lancado'] == true).toList();
    final comFalta = [...setores.where((x) => _i(x['faltas']) > 0)]
      ..sort((a, b) => _i(b['faltas']).compareTo(_i(a['faltas'])));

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
          if (lancados.isNotEmpty) ...[
            _caixa('Cobertura por dia', _coberturaDia(lancados)),
            const SizedBox(height: 12),
          ],
          _caixa('Faltas por setor', _barrasFalta(comFalta)),
          const SizedBox(height: 12),
          if (lancados.isNotEmpty) ...[
            _caixa('Faltas por dia', _faltasDia(lancados)),
            const SizedBox(height: 12),
          ],
          _caixa(
              'Quem mais faltou',
              _pessoas(_lista('faltou'),
                  'Nenhum nome lançado. O líder preenche no campo "Quem faltou".')),
          const SizedBox(height: 12),
          _caixa('Quem está de férias',
              _pessoas(_lista('ferias_lista'), 'Nenhum nome lançado no período.')),
          const SizedBox(height: 12),
          _caixa('Quem apresentou atestado',
              _pessoas(_lista('atestado_lista'), 'Nenhum nome lançado no período.')),
          const SizedBox(height: 12),
          _caixa('Quem está em banco de horas',
              _pessoas(_lista('bh_lista'), 'Nenhum nome lançado no período.')),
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
          value: _dias,
          underline: const SizedBox.shrink(),
          style: const TextStyle(fontSize: 14, color: Cores.tinta),
          items: const [
            DropdownMenuItem(value: 7, child: Text('Últimos 7 dias')),
            DropdownMenuItem(value: 30, child: Text('Últimos 30 dias')),
            DropdownMenuItem(value: 90, child: Text('Últimos 90 dias')),
          ],
          onChanged: (v) {
            if (v == null) return;
            setState(() => _dias = v);
            _carregar();
          },
        ),
        const Spacer(),
        Text('${br(d['de'])} a ${br(d['ate'])}',
            style: const TextStyle(fontSize: 12, color: Cores.tinta2)),
      ],
    );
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

  /// Barra horizontal: nome do setor, trilho e o valor à direita.
  Widget _barra(String nome, double fatia, Color cor, String valor) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(
          children: [
            SizedBox(
              width: 112,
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
              width: 46,
              child: Text(valor,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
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
          ),
      ],
    );
  }

  Widget _barrasFalta(List<Map<String, dynamic>> setores) {
    if (setores.isEmpty) return _vazio('Nenhuma falta no período.');
    final maior = setores.map((e) => _i(e['faltas'])).reduce((a, b) => a > b ? a : b);
    return Column(
      children: [
        for (final s in setores)
          _barra((s['nome'] ?? '').toString(), maior == 0 ? 0 : _i(s['faltas']) / maior,
              Cores.vermelho, '${_i(s['faltas'])}'),
      ],
    );
  }

  /// No celular cabem poucas colunas: acima de 16 dias, junta em blocos.
  List<_ColP> _serie(List<Map<String, dynamic>> dias, {required bool cobertura}) {
    String dd(String iso) {
      final p = iso.split('-');
      return p.length == 3 ? p[2] : iso;
    }

    if (dias.length <= 16) {
      return [
        for (final d in dias)
          _ColP(cobertura ? (_talvez(d['cobertura']) ?? 0) : _i(d['faltas']),
              dd(d['dia'].toString()))
      ];
    }
    final passo = (dias.length / 12).ceil();
    final fora = <_ColP>[];
    for (var i = 0; i < dias.length; i += passo) {
      final bloco = dias.sublist(i, (i + passo).clamp(0, dias.length));
      final valor = cobertura
          // média do bloco, para a cor continuar fazendo sentido
          ? (bloco.fold<int>(0, (a, e) => a + (_talvez(e['cobertura']) ?? 0)) / bloco.length)
              .round()
          : bloco.fold<int>(0, (a, e) => a + _i(e['faltas']));
      fora.add(_ColP(valor, dd(bloco.first['dia'].toString())));
    }
    return fora;
  }

  Widget _coberturaDia(List<Map<String, dynamic>> dias) {
    final cols = _serie(dias, cobertura: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _grafico(cols, 100, (v) => _corCobertura(v)),
        const SizedBox(height: 6),
        const Text('verde ≥ 95%  ·  amarelo ≥ 80%  ·  vermelho abaixo',
            style: TextStyle(fontSize: 11.5, color: Cores.tinta2)),
      ],
    );
  }

  Widget _faltasDia(List<Map<String, dynamic>> dias) {
    final cols = _serie(dias, cobertura: false);
    final maior = cols.map((e) => e.valor).fold<int>(1, (a, b) => a > b ? a : b);
    final agrupado = cols.length < dias.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _grafico(cols, maior, (_) => Cores.vermelho),
        const SizedBox(height: 6),
        Text(agrupado ? 'dias agrupados, só os lançados' : 'só os dias com presença lançada',
            style: const TextStyle(fontSize: 11.5, color: Cores.tinta2)),
      ],
    );
  }

  /// Colunas com o número em cima e o dia embaixo. Quando não cabe tudo,
  /// os rótulos aparecem espaçados em vez de embolar.
  Widget _grafico(List<_ColP> cols, int maior, Color Function(int) cor) {
    final passo = cols.length <= 8 ? 1 : (cols.length <= 14 ? 2 : 3);
    bool mostra(int i) => i % passo == 0 || i == cols.length - 1;
    return SizedBox(
      height: 140,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < cols.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: 14,
                      child: mostra(i)
                          ? FittedBox(
                              child: Text('${cols[i].valor}',
                                  style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: Cores.tinta)),
                            )
                          : null,
                    ),
                    Expanded(
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          FractionallySizedBox(
                            heightFactor:
                                maior == 0 ? 0 : (cols[i].valor / maior).clamp(0.0, 1.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: cor(cols[i].valor),
                                borderRadius:
                                    const BorderRadius.vertical(top: Radius.circular(2)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 15,
                      child: mostra(i)
                          ? FittedBox(
                              child: Text(cols[i].rotulo,
                                  style: const TextStyle(fontSize: 10, color: Cores.tinta2)))
                          : null,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Lista de nomes com o setor e quantas vezes apareceu no período.
  Widget _pessoas(List<Map<String, dynamic>> gente, String vazio) {
    if (gente.isEmpty) return _vazio(vazio);
    return Column(
      children: [
        for (var i = 0; i < gente.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                    color: i == gente.length - 1 ? Colors.transparent : const Color(0xFFEDF0EC)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text((gente[i]['nome'] ?? '').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text((gente[i]['setor'] ?? '—').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 11.5, color: Cores.tinta2)),
                ),
                const SizedBox(width: 8),
                Text(
                    _i(gente[i]['vezes']) > 1
                        ? '${_i(gente[i]['vezes'])}×'
                        : '${_i(gente[i]['vezes'])}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
      ],
    );
  }
}

class _ColP {
  final int valor;
  final String rotulo;
  const _ColP(this.valor, this.rotulo);
}
