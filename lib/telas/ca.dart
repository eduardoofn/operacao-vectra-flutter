import 'package:flutter/material.dart';
import '../api.dart';
import '../comum.dart';

/// CA — Certificados de Aprovação dos EPIs.
///
/// Diferente da Produção: a vw_CAEPI é do banco de casa, lida ao vivo —
/// não tem API da Millennium, nem carga, nem carimbo de atualização.
/// O que importa aqui é o prazo, então é por ele que a lista vem
/// ordenada: vencido primeiro.
class TelaCA extends StatefulWidget {
  final Usuario usuario;
  const TelaCA({super.key, required this.usuario});

  @override
  State<TelaCA> createState() => _TelaCAState();
}

class _TelaCAState extends State<TelaCA> {
  Map<String, dynamic>? _d;
  bool _carregando = true;
  String? _erro;

  String _busca = '', _situacao = '';
  final _abertos = <int>{};
  late final TextEditingController _campoBusca;

  @override
  void initState() {
    super.initState();
    _campoBusca = TextEditingController();
    _carregar();
  }

  @override
  void dispose() {
    _campoBusca.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = _d == null;
      _erro = null;
    });
    try {
      final p = <String>[];
      if (_busca.isNotEmpty) p.add('busca=${Uri.encodeComponent(_busca)}');
      if (_situacao.isNotEmpty) p.add('situacao=$_situacao');
      final r = await Api.get('/api/ca${p.isEmpty ? '' : '?${p.join('&')}'}');
      if (!mounted) return;
      setState(() {
        _d = r as Map<String, dynamic>;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.toString();
        _carregando = false;
      });
    }
  }

  List<Map<String, dynamic>> get _itens =>
      ((_d?['itens'] ?? []) as List).cast<Map<String, dynamic>>();

  static int? _dias(Object? v) => v is int ? v : int.tryParse('${v ?? ''}');

  static String _dataBr(Object? v) {
    final t = (v ?? '').toString();
    if (t.length < 10) return '—';
    final p = t.substring(0, 10).split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : '—';
  }

  /// Texto e cor do prazo. É o que a pessoa olha primeiro.
  static (String, Color) _prazo(Object? v) {
    final d = _dias(v);
    if (d == null) return ('sem data', Cores.tinta2);
    if (d < 0) return ('vencido há ${-d} dia${d == -1 ? '' : 's'}', Cores.vermelho);
    if (d == 0) return ('vence hoje', Cores.vermelho);
    if (d <= 60) return ('faltam $d dias', Cores.ambar);
    return ('faltam $d dias', Cores.tinta2);
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_erro!,
                textAlign: TextAlign.center,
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
          _numeros(d, itens),
          const SizedBox(height: 10),
          _filtros(),
          const SizedBox(height: 12),
          if (itens.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 30),
              child: Text(
                _busca.isNotEmpty || _situacao.isNotEmpty
                    ? 'Nenhum certificado com esse filtro.'
                    : 'Nenhum certificado cadastrado.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Cores.tinta2),
              ),
            )
          else
            ...[
              for (var n = 0; n < itens.length; n++) _cartao(itens[n], n)
            ],
        ],
      ),
    );
  }

  Widget _numeros(Map<String, dynamic> d, List<Map<String, dynamic>> itens) {
    final vencidos = _dias(d['vencidos']) ?? 0;
    final vencendo = _dias(d['vencendo']) ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Cores.linha),
      ),
      child: Row(children: [
        _num('$vencidos', 'vencidos', cor: vencidos > 0 ? Cores.vermelho : null),
        _num('$vencendo', 'vencem em 60d', cor: vencendo > 0 ? Cores.ambar : null),
        _num('${itens.length}', 'na lista'),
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

  Widget _filtros() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _campoBusca,
            decoration: InputDecoration(
              hintText: 'Produto, CA, tecido ou fabricante',
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _busca.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _campoBusca.clear();
                        setState(() => _busca = '');
                        _carregar();
                      },
                    ),
            ),
            textInputAction: TextInputAction.search,
            onSubmitted: (v) {
              setState(() => _busca = v.trim());
              _carregar();
            },
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final par in const [
                ['', 'Todos'],
                ['vencido', 'Vencidos'],
                ['vencendo', 'Vencem em 60 dias'],
                ['valido', 'Válidos'],
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                    label: Text(par[1]),
                    selected: _situacao == par[0],
                    onSelected: (_) {
                      setState(() => _situacao = par[0]);
                      _carregar();
                    },
                  ),
                ),
            ]),
          ),
        ],
      );

  /// Um cartão por certificado; tocar abre composição, gramatura e fabricante.
  Widget _cartao(Map<String, dynamic> i, int id) {
    // o índice vem de fora: dois certificados iguais na lista compartilhariam
    // o estado de aberto se a posição fosse procurada com indexOf
    final aberto = _abertos.contains(id);
    final (texto, cor) = _prazo(i['dias_para_vencer']);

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
                Row(children: [
                  Expanded(
                    child: Text('${i['produto'] ?? '—'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w800)),
                  ),
                  Text('CA ${i['ca'] ?? '—'}',
                      style: const TextStyle(fontSize: 13, color: Cores.tinta2)),
                  Icon(aberto ? Icons.expand_less : Icons.expand_more,
                      size: 20, color: Cores.tinta2),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  Text(texto,
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700, color: cor)),
                  const Text('  ·  ', style: TextStyle(color: Cores.tinta2)),
                  Text('vale até ${_dataBr(i['validade'])}',
                      style: const TextStyle(fontSize: 12.5, color: Cores.tinta2)),
                ]),
                const SizedBox(height: 4),
                Text(
                    [i['tecido'], i['protecao']]
                        .where((x) => (x ?? '').toString().isNotEmpty)
                        .join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Cores.tinta2)),
                if (aberto) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: Color(0xFFEDF0EC)),
                  ),
                  _linha('Classe', i['classe']),
                  _linha('ATPV', i['atpv']),
                  _linha('Composição', i['composicao']),
                  _linha('Gramatura', i['gramatura']),
                  _linha('Gramatura oz', i['gramatura_oz']),
                  _linha('Faixa refletiva', i['faixa']),
                  _linha('Fabricante do tecido', i['fabricante_tecido']),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linha(String rotulo, Object? valor) {
    final t = (valor ?? '').toString();
    if (t.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 132,
          child: Text(rotulo,
              style: const TextStyle(fontSize: 12.5, color: Cores.tinta2)),
        ),
        Expanded(child: Text(t, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }
}
