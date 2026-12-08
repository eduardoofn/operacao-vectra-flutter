import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'api.dart';
import 'comum.dart';
import 'telas/login.dart';
import 'telas/cadastros.dart';
import 'telas/chamados.dart';
import 'telas/presenca.dart';
import 'telas/producao.dart';
import 'telas/ca.dart';
import 'telas/balanceamento.dart';
import 'notificacoes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.iniciar();
  await Avisos.iniciar();
  runApp(const AppVectra());
}

class AppVectra extends StatelessWidget {
  const AppVectra({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ColorScheme.fromSeed(seedColor: Cores.verdeEsc, primary: Cores.verdeEsc);
    return MaterialApp(
      title: 'Operação Vectra',
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: base,
        scaffoldBackgroundColor: Cores.papel,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Cores.tinta,
          elevation: 0,
          surfaceTintColor: Colors.white,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Cores.linha),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Cores.linha),
          ),
        ),
        snackBarTheme: const SnackBarThemeData(contentTextStyle: TextStyle(color: Colors.white)),
      ),
      home: const Porta(),
    );
  }
}

/// Decide entre login e app, conferindo se a sessão ainda vale.
class Porta extends StatefulWidget {
  const Porta({super.key});
  @override
  State<Porta> createState() => _PortaState();
}

class _PortaState extends State<Porta> {
  Usuario? _usuario;
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _conferir();
  }

  Future<void> _conferir() async {
    try {
      final dados = await Api.get('/api/me');
      setState(() {
        _usuario = Usuario.deJson(dados as Map<String, dynamic>);
        _carregando = false;
      });
    } catch (_) {
      setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_usuario == null) {
      return TelaLogin(aoEntrar: (u) => setState(() => _usuario = u));
    }
    return Inicio(
      usuario: _usuario!,
      aoSair: () => setState(() => _usuario = null),
    );
  }
}

/// Esqueleto do app: barra inferior com as telas que o perfil pode ver.
class Inicio extends StatefulWidget {
  final Usuario usuario;
  final VoidCallback aoSair;
  const Inicio({super.key, required this.usuario, required this.aoSair});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int _aba = 0;

  /// A barra de baixo sai da lista de telas que o servidor liberou para o
  /// perfil, na ordem em que ele mandou: assim o app e a página web mostram
  /// sempre a mesma coisa, sem regra repetida nos dois lados.
  List<_Destino> get _destinos {
    final u = widget.usuario;
    final feitas = {
      'chamados': () => _Destino('Chamados', const Icon(Icons.build_outlined),
          const Icon(Icons.build, color: Cores.verdeEsc),
          TelaChamados(usuario: u)),
      'presenca': () => _Destino('Presença', const Icon(Icons.groups_outlined),
          const Icon(Icons.groups, color: Cores.verdeEsc),
          TelaPresenca(usuario: u)),
      'bal': () => _Destino('Balanceamento', const Icon(Icons.balance_outlined),
          const Icon(Icons.balance, color: Cores.verdeEsc),
          TelaBalanceamento(usuario: u)),
      'producao': () => _Destino('Produção', const IconeProducao(tamanho: 22),
          const IconeProducao(tamanho: 22, cor: Cores.verdeEsc), TelaProducao(usuario: u)),
      'ca': () => _Destino('CA', const Icon(Icons.verified_outlined),
          const Icon(Icons.verified, color: Cores.verdeEsc), TelaCA(usuario: u)),
    };
    // Três telas não entram na barra, igual à página: o Painel de Presença
    // abre pelo "Ver detalhes" da Presença, o Painel da mecânica fica dentro
    // dos Chamados e os Cadastros saem pelo nome do usuário.
    final fora = [
      for (final t in u.telas)
        if (feitas.containsKey(t)) feitas[t]!()
    ];
    return fora.isEmpty ? [feitas['chamados']!()] : fora;
  }

  Future<void> _sair() async {
    final confirma = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sair do app?'),
        content: const Text('Você vai precisar digitar o usuário e o PIN de novo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Ficar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sair')),
        ],
      ),
    );
    if (confirma != true) return;
    try {
      await Api.post('/api/logout');
    } catch (_) {}
    await Api.limparSessao();
    widget.aoSair();
  }

  @override
  Widget build(BuildContext context) {
    final destinos = _destinos;
    final indice = _aba.clamp(0, destinos.length - 1);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 10,
        toolbarHeight: 48,
        title: Row(
          children: [
            Image.asset('assets/logo.png', height: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(destinos[indice].nome,
                  style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        actions: [
          if (widget.usuario.soConsulta)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F4E2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('Só consulta',
                    style: TextStyle(
                        color: Cores.verdeEsc,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          // o nome abre o menu com Cadastros e Sair, como na página
          PopupMenuButton<String>(
            tooltip: widget.usuario.nome,
            offset: const Offset(0, 42),
            onSelected: (v) {
              if (v == 'sair') {
                _sair();
                return;
              }
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => TelaCadastros(usuario: widget.usuario)));
            },
            itemBuilder: (_) => [
              if (widget.usuario.cadastros.isNotEmpty)
                const PopupMenuItem(
                    value: 'cad',
                    child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.list_alt_outlined, size: 20),
                        title: Text('Cadastros'))),
              const PopupMenuItem(
                  value: 'sair',
                  child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.logout, size: 20),
                      title: Text('Sair'))),
            ],
            // os três pontinhos ficam dentro de uma moldura: sem eles o
            // pessoal não percebia que ali abria o Cadastros
            child: Container(
              margin: const EdgeInsets.only(right: 8, left: 2),
              padding: const EdgeInsets.fromLTRB(3, 3, 1, 3),
              decoration: BoxDecoration(
                border: Border.all(color: Cores.linha, width: 1.5),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: const Color(0xFFE6F4E2),
                  child: Text(
                    widget.usuario.nome.isEmpty ? '?' : widget.usuario.nome[0].toUpperCase(),
                    style: const TextStyle(
                        color: Cores.verdeEsc, fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ),
                const Icon(Icons.more_vert, size: 20, color: Cores.tinta2),
              ]),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: Container(height: 3, color: Cores.verde),
        ),
      ),
      body: IndexedStack(
        index: indice,
        children: destinos.map((d) => d.tela).toList(),
      ),
      bottomNavigationBar: destinos.length < 2
          ? null
          : NavigationBar(
              height: 56,
              selectedIndex: indice,
              onDestinationSelected: (i) => setState(() => _aba = i),
              backgroundColor: Colors.white,
              indicatorColor: const Color(0xFFE6F4E2),
              labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
              destinations: destinos
                  .map((d) => NavigationDestination(
                        icon: d.icone,
                        selectedIcon: d.iconeCheio,
                        label: d.nome,
                      ))
                  .toList(),
            ),
    );
  }
}

class _Destino {
  final String nome;
  final Widget icone;
  final Widget iconeCheio;
  final Widget tela;
  _Destino(this.nome, this.icone, this.iconeCheio, this.tela);
}
