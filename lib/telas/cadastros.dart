import 'package:flutter/material.dart';
import '../api.dart';
import '../comum.dart';

/// Cadastros do gestor: setores, máquinas, funcionários e usuários.
class TelaCadastros extends StatefulWidget {
  final Usuario usuario;
  const TelaCadastros({super.key, required this.usuario});

  @override
  State<TelaCadastros> createState() => _TelaCadastrosState();
}

class _Campo {
  final String chave;
  final String rotulo;
  final bool numero;
  final bool setor;
  final bool pin;
  final bool hora;
  final Map<String, String>? opcoes;
  const _Campo(this.chave, this.rotulo,
      {this.numero = false, this.setor = false, this.pin = false,
      this.hora = false, this.opcoes});
}

class _Tipo {
  final String chave;
  final String titulo;
  final String singular;
  final List<_Campo> campos;
  final String? nota;
  const _Tipo(this.chave, this.titulo, this.singular, this.campos, {this.nota});
}

const _perfis = {
  'LIDER': 'Líder',
  'MECANICO': 'Mecânico',
  'ENGENHARIA': 'Engenharia',
  'SUPERVISAO': 'Supervisor Costura',
  'SUP_MECANICA': 'Supervisor Mecânica',
  'COORDENADOR': 'Coordenador',
  'DONO': 'Dono',
  'ADMIN': 'Gestor',
};

const _tipos = [
  _Tipo('setores', 'Setores', 'setor', [
    _Campo('nome', 'Setor'),
    _Campo('capacidade', 'Capacidade (colaboradores)', numero: true),
    _Campo('hora_ini_manha', 'Entrada', hora: true),
    _Campo('hora_fim_manha', 'Início do intervalo', hora: true),
    _Campo('hora_ini_tarde', 'Fim do intervalo', hora: true),
    _Campo('hora_fim_tarde', 'Saída', hora: true),
  ],
      nota: 'O intervalo é o almoço ou a janta, conforme o turno. O tempo de '
          'máquina parada não conta nessa faixa nem fora do horário. Turno da '
          'noite termina em 00:00. Na sexta o sistema já desconta 1 hora da saída.'),
  _Tipo('defeitos', 'Defeitos', 'defeito', [
    _Campo('nome', 'Defeito'),
    _Campo('descricao', 'Descrição (opcional)'),
  ]),
  _Tipo('maquinas', 'Máquinas', 'máquina', [
    _Campo('codigo', 'Código'),
    _Campo('descricao', 'Descrição'),
    _Campo('setor', 'Setor', setor: true),
  ]),
  _Tipo('funcionarios', 'Funcionários', 'funcionário', [
    _Campo('matricula', 'Matrícula'),
    _Campo('nome', 'Nome'),
    _Campo('setor', 'Setor', setor: true),
  ]),
  _Tipo('usuarios', 'Usuários', 'usuário', [
    _Campo('nome', 'Nome'),
    _Campo('login', 'Usuário'),
    _Campo('perfil', 'Perfil', opcoes: _perfis),
    _Campo('setor', 'Setor', setor: true),
    _Campo('pin', 'PIN', pin: true),
  ]),
];

class _TelaCadastrosState extends State<TelaCadastros> {
  int _indice = 0;
  List<Map<String, dynamic>> _linhas = [];
  List<String> _setores = [];
  bool _carregando = true;
  String _busca = '';
  String? _erro;
  String _carregado = '';   // de qual cadastro são as linhas em tela
  String? _ordem;           // campo escolhido para ordenar
  bool _ordemCresce = true;

  /// Só os cadastros que este perfil mantém. Gestor vê todos.
  late final List<_Tipo> _meusTipos = _tipos
      .where((t) => widget.usuario.cadastros.contains(t.chave))
      .toList();

  _Tipo get _tipo => _meusTipos[_indice];

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final alvo = _tipo.chave;
    setState(() {
      _carregando = true;
      _erro = null;
      _linhas = [];          // limpa antes, para não exibir o cadastro anterior
      _carregado = '';
    });
    try {
      final dados = await Api.get('/api/cad/$alvo') as List;
      final listas = await Api.get('/api/listas') as Map<String, dynamic>;
      if (!mounted || alvo != _tipo.chave) return;   // o usuário já trocou de aba
      setState(() {
        _linhas = dados.cast<Map<String, dynamic>>();
        _setores = (listas['setores'] as List).map((s) => s['nome'].toString()).toList();
        _carregado = alvo;
        _carregando = false;
      });
    } on ErroApi catch (e) {
      if (!mounted || alvo != _tipo.chave) return;
      setState(() {
        _carregando = false;
        _erro = e.status == 404
            ? 'Este cadastro ainda não existe no servidor. Rode o script sql/06_defeitos.sql e atualize o app.py.'
            : e.mensagem;
      });
    }
  }

  Future<void> _editar(Map<String, dynamic>? registro) async {
    final salvou = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => _FormCadastro(tipo: _tipo, registro: registro, setores: _setores),
    );
    if (salvou == true) _carregar();
  }

  String _resumo(Map<String, dynamic> r) {
    final partes = <String>[];
    for (final c in _tipo.campos) {
      if (c.pin || c.hora) continue;
      final v = r[c.chave];
      if (v == null || v.toString().isEmpty) continue;
      partes.add(c.opcoes != null ? (c.opcoes![v.toString()] ?? v.toString()) : v.toString());
    }
    // os quatro horários do setor viram um texto só, senão o cartão vira uma fila de números
    final turno = _turno(r);
    if (turno.isNotEmpty) partes.add(turno);
    return partes.join(' · ');
  }

  String _turno(Map<String, dynamic> r) {
    String faixa(String a, String b) {
      final x = (r[a] ?? '').toString(), y = (r[b] ?? '').toString();
      return (x.isEmpty || y.isEmpty) ? '' : '$x às $y';
    }

    final manha = faixa('hora_ini_manha', 'hora_fim_manha');
    final tarde = faixa('hora_ini_tarde', 'hora_fim_tarde');
    return [manha, tarde].where((x) => x.isNotEmpty).join(' e ');
  }

  /// Ordena pelo campo escolhido. Número vira número, o resto vira texto
  /// sem acento, para "Área" não cair depois de "Zona".
  void _ordenar(List<Map<String, dynamic>> linhas) {
    final campo = _ordem;
    if (campo == null) return;
    final numero = _tipo.campos.any((c) => c.chave == campo && c.numero);
    int comparar(Map<String, dynamic> a, Map<String, dynamic> b) {
      final va = a[campo], vb = b[campo];
      if (va == null && vb == null) return 0;
      if (va == null) return 1;      // vazio sempre no fim
      if (vb == null) return -1;
      if (campo == 'ativo') {
        final x = (va == true || va == 1) ? 1 : 0;
        final y = (vb == true || vb == 1) ? 1 : 0;
        return x.compareTo(y);
      }
      if (numero) {
        final x = va is num ? va.toDouble() : double.tryParse('$va') ?? 0;
        final y = vb is num ? vb.toDouble() : double.tryParse('$vb') ?? 0;
        return x.compareTo(y);
      }
      return _semAcento('$va').compareTo(_semAcento('$vb'));
    }

    linhas.sort((a, b) => _ordemCresce ? comparar(a, b) : comparar(b, a));
  }

  static const _de = 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
  static const _para = 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC';

  static String _semAcento(String t) {
    final b = StringBuffer();
    for (final ch in t.toLowerCase().split('')) {
      final i = _de.indexOf(ch);
      b.write(i < 0 ? ch : _para[i]);
    }
    return b.toString();
  }

  /// Menu de ordenação: faz no app o que o clique no cabeçalho faz na web.
  Widget _botaoOrdem() {
    final itens = [
      for (final c in _tipo.campos)
        if (!c.pin && !c.hora) c,
    ];
    return PopupMenuButton<String>(
      tooltip: 'Ordenar',
      icon: Icon(_ordem == null
          ? Icons.sort
          : (_ordemCresce ? Icons.arrow_upward : Icons.arrow_downward)),
      onSelected: (v) => setState(() {
        if (v == '') {
          _ordem = null;
        } else if (_ordem == v) {
          _ordemCresce = !_ordemCresce;
        } else {
          _ordem = v;
          _ordemCresce = true;
        }
      }),
      itemBuilder: (_) => [
        for (final c in itens)
          PopupMenuItem(
            value: c.chave,
            child: Row(children: [
              Expanded(child: Text(c.rotulo)),
              if (_ordem == c.chave)
                Icon(_ordemCresce ? Icons.arrow_upward : Icons.arrow_downward, size: 16),
            ]),
          ),
        PopupMenuItem(
          value: 'ativo',
          child: Row(children: [
            const Expanded(child: Text('Situação')),
            if (_ordem == 'ativo')
              Icon(_ordemCresce ? Icons.arrow_upward : Icons.arrow_downward, size: 16),
          ]),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: '', child: Text('Como veio do servidor')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _busca.toLowerCase();
    final visiveis = _carregado != _tipo.chave
        ? <Map<String, dynamic>>[]
        : _linhas.where((r) => q.isEmpty || _resumo(r).toLowerCase().contains(q)).toList();
    _ordenar(visiveis);

    return Scaffold(
      backgroundColor: Cores.papel,
      // agora a tela é empilhada (abre pelo nome do usuário), então precisa
      // de barra própria com o voltar
      appBar: AppBar(
        title: const Text('Cadastros',
            style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: Container(height: 3, color: Cores.verde),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editar(null),
        backgroundColor: Cores.verdeEsc,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text('Novo ${_tipo.singular}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
            child: Row(
              children: [
                for (var i = 0; i < _meusTipos.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(_meusTipos[i].titulo),
                      selected: i == _indice,
                      selectedColor: const Color(0xFFE6F4E2),
                      onSelected: (_) {
                        setState(() => _indice = i);
                        _carregar();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 6, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _busca = v),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: 'Buscar ${_tipo.singular}',
                  ),
                ),
              ),
              _botaoOrdem(),
            ]),
          ),
          Expanded(
            child: _carregando
                ? const Center(child: CircularProgressIndicator())
                : _erro != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.info_outline, size: 46, color: Cores.tinta2),
                          const SizedBox(height: 12),
                          Text(_erro!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Cores.tinta2)),
                          const SizedBox(height: 16),
                          FilledButton(onPressed: _carregar, child: const Text('Tentar de novo')),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _carregar,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 88),
                      itemCount: visiveis.length,
                      itemBuilder: (_, i) {
                        final r = visiveis[i];
                        final ativo = r['ativo'] == true || r['ativo'] == 1;
                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 5),
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: Cores.linha),
                          ),
                          child: ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            onTap: () => _editar(r),
                            title: Text(_resumo(r),
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: ativo ? Cores.tinta : Cores.tinta2)),
                            trailing: ativo
                                ? const Icon(Icons.edit_outlined, color: Cores.tinta2, size: 20)
                                : const Text('Inativo',
                                    style: TextStyle(color: Cores.tinta2, fontSize: 12.5)),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FormCadastro extends StatefulWidget {
  final _Tipo tipo;
  final Map<String, dynamic>? registro;
  final List<String> setores;
  const _FormCadastro({required this.tipo, required this.registro, required this.setores});

  @override
  State<_FormCadastro> createState() => _FormCadastroState();
}

class _FormCadastroState extends State<_FormCadastro> {
  final Map<String, TextEditingController> _campos = {};
  final Map<String, String?> _escolhas = {};
  bool _ativo = true;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    final r = widget.registro;
    for (final c in widget.tipo.campos) {
      if (c.opcoes != null || c.setor) {
        _escolhas[c.chave] = r?[c.chave]?.toString();
      } else {
        _campos[c.chave] = TextEditingController(text: r?[c.chave]?.toString() ?? '');
      }
    }
    _ativo = r == null ? true : (r['ativo'] == true || r['ativo'] == 1);
  }

  @override
  void dispose() {
    for (final c in _campos.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Hora pelo relógio do celular: digitar 7:3 e salvar errado é fácil demais.
  Future<void> _escolherHora(String chave) async {
    final texto = _campos[chave]!.text.trim();
    final partes = texto.split(':');
    final inicial = partes.length == 2
        ? TimeOfDay(
            hour: int.tryParse(partes[0]) ?? 7, minute: int.tryParse(partes[1]) ?? 30)
        : const TimeOfDay(hour: 7, minute: 30);
    final escolhida = await showTimePicker(
      context: context,
      initialTime: inicial,
      helpText: 'Escolha o horário',
      builder: (c, filho) => MediaQuery(
        // relógio de 24h: aqui ninguém fala AM/PM
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
        child: filho!,
      ),
    );
    if (escolhida == null) return;
    final hh = escolhida.hour.toString().padLeft(2, '0');
    final mm = escolhida.minute.toString().padLeft(2, '0');
    setState(() => _campos[chave]!.text = '$hh:$mm');
  }

  Future<void> _salvar() async {
    final corpo = <String, dynamic>{'id': widget.registro?['id'], 'ativo': _ativo};
    for (final c in widget.tipo.campos) {
      corpo[c.chave] = (c.opcoes != null || c.setor)
          ? (_escolhas[c.chave] ?? '')
          : _campos[c.chave]!.text.trim();
    }
    setState(() => _enviando = true);
    try {
      await Api.post('/api/cad/${widget.tipo.chave}', corpo);
      if (!mounted) return;
      Navigator.pop(context, true);
      aviso(context, 'Cadastro salvo');
    } on ErroApi catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        aviso(context, e.mensagem, erro: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final novo = widget.registro == null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${novo ? 'Novo' : 'Editar'} ${widget.tipo.singular}',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            for (final c in widget.tipo.campos) ...[
              if (c.opcoes != null)
                DropdownButtonFormField<String>(
                  value: _escolhas[c.chave] ?? c.opcoes!.keys.first,
                  decoration: InputDecoration(labelText: c.rotulo),
                  items: c.opcoes!.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) => setState(() => _escolhas[c.chave] = v),
                )
              else if (c.setor)
                DropdownButtonFormField<String>(
                  value: widget.setores.contains(_escolhas[c.chave])
                      ? _escolhas[c.chave]
                      : null,
                  decoration: InputDecoration(labelText: c.rotulo),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Sem setor')),
                    ...widget.setores.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                  ],
                  onChanged: (v) => setState(() => _escolhas[c.chave] = v),
                )
              else if (c.hora)
                TextField(
                  controller: _campos[c.chave],
                  readOnly: true,
                  onTap: () => _escolherHora(c.chave),
                  decoration: InputDecoration(
                    labelText: c.rotulo,
                    hintText: 'Ex.: 07:30',
                    suffixIcon: _campos[c.chave]!.text.isEmpty
                        ? const Icon(Icons.schedule, size: 20)
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            tooltip: 'Limpar',
                            onPressed: () => setState(() => _campos[c.chave]!.text = ''),
                          ),
                  ),
                )
              else
                TextField(
                  controller: _campos[c.chave],
                  obscureText: c.pin,
                  keyboardType:
                      (c.numero || c.pin) ? TextInputType.number : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: c.rotulo,
                    hintText: c.pin
                        ? (novo ? '4 a 8 números' : 'Deixe em branco para manter o atual')
                        : null,
                  ),
                ),
              const SizedBox(height: 12),
            ],
            if (widget.tipo.nota != null) ...[
              Text(widget.tipo.nota!,
                  style: const TextStyle(fontSize: 12.5, color: Cores.tinta2, height: 1.35)),
              const SizedBox(height: 12),
            ],
            SwitchListTile(
              value: _ativo,
              onChanged: (v) => setState(() => _ativo = v),
              title: const Text('Ativo'),
              contentPadding: EdgeInsets.zero,
              activeColor: Cores.verdeEsc,
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _enviando ? null : _salvar,
              child: _enviando
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}
