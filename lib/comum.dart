import 'package:flutter/material.dart';

/// Cores da Vectra Work.
class Cores {
  static const verde = Color(0xFF59C247);
  static const verdeEsc = Color(0xFF3F9631);
  static const tinta = Color(0xFF1D2620);
  static const tinta2 = Color(0xFF5A665E);
  static const papel = Color(0xFFEEF1ED);
  static const linha = Color(0xFFD6DCD4);
  static const ambar = Color(0xFFD98E0B);
  static const roxo = Color(0xFF8257D1);
  static const azul = Color(0xFF2D6CB0);
  static const vermelho = Color(0xFFCF3A2B);
}

/// Quanto tempo um chamado pode ficar esperando antes de virar alerta.
const int kAlertaMinutos = 30;

/// O que cada perfil pode fazer, igual à matriz ACESSO do servidor.
/// Fica aqui só como rede de segurança: se o APK for instalado contra um
/// servidor antigo, que ainda não manda as permissões, o app usa esta cópia.
const Map<String, Map<String, dynamic>> kAcesso = {
  'LIDER': {
    'telas': ['chamados', 'presenca', 'bal'],
    'abre': true, 'lanca_presenca': true,
  },
  'MECANICO': {'telas': ['chamados'], 'atende': true},
  'ENGENHARIA': {
    'telas': ['bal', 'presenca', 'chamados'],
    'lanca_presenca': true, 'atende_bal': true,
  },
  'SUPERVISAO': {'telas': ['presenca', 'dashpres', 'chamados', 'bal']},
  'SUP_MECANICA': {
    'telas': ['dash', 'chamados', 'cad'],
    'atende': true, 'cadastros': ['defeitos', 'maquinas'],
  },
  'COORDENADOR': {'telas': ['dash', 'dashpres', 'chamados', 'presenca', 'bal']},
  'DONO': {'telas': ['dash', 'chamados']},
  'ADMIN': {
    'telas': ['dash', 'dashpres', 'chamados', 'presenca', 'bal', 'cad'],
    'abre': true, 'atende': true, 'lanca_presenca': true, 'atende_bal': true,
    'cadastros': ['setores', 'defeitos', 'maquinas', 'funcionarios', 'usuarios'],
  },
};

/// Balão escuro que aparece ao tocar, igual ao da página. Serve para ler o
/// nome inteiro quando ele não coube na barra e para ver o valor junto da
/// porcentagem, sem poluir o gráfico.
Widget balaoDica({required String texto, required Widget filho}) => Tooltip(
      message: texto,
      triggerMode: TooltipTriggerMode.tap,
      preferBelow: false,
      showDuration: const Duration(seconds: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xF022302A),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.45),
      child: filho,
    );

/// Máquina de costura do menu Produção, o mesmo desenho da página.
/// Não existe ícone de máquina de costura no Material, então vem desenhado
/// aqui — são os mesmos traços do SVG da web, em um quadro de 24x24.
class IconeProducao extends StatelessWidget {
  final double tamanho;
  final Color? cor;
  const IconeProducao({super.key, this.tamanho = 24, this.cor});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tamanho,
        height: tamanho,
        child: CustomPaint(
          painter: _MaquinaPainter(
              cor ?? IconTheme.of(context).color ?? Cores.tinta, tamanho),
        ),
      );
}

class _MaquinaPainter extends CustomPainter {
  final Color cor;
  final double tamanho;
  const _MaquinaPainter(this.cor, this.tamanho);

  @override
  void paint(Canvas tela, Size medida) {
    tela.save();
    tela.scale(medida.width / 24);        // o desenho é feito em 24x24
    final tinta = Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // base da máquina
    tela.drawRRect(
        RRect.fromLTRBR(1.5, 17, 22.5, 20.5, const Radius.circular(1.5)),
        tinta);

    // braço: sobe pela coluna da direita, vira no alto e desce no cabeçote
    tela.drawPath(
        Path()
          ..moveTo(21, 17)
          ..lineTo(21, 8)
          ..arcToPoint(const Offset(18, 5),
              radius: const Radius.circular(3), clockwise: false)
          ..lineTo(9, 5)
          ..arcToPoint(const Offset(6, 8),
              radius: const Radius.circular(3), clockwise: false)
          ..lineTo(6, 9),
        tinta);

    // cabeçote e agulha
    tela.drawRRect(
        RRect.fromLTRBR(3.5, 9, 9.5, 13.5, const Radius.circular(1.5)), tinta);
    tela.drawLine(const Offset(6.5, 14), const Offset(6.5, 17), tinta);

    // volante
    tela.drawCircle(const Offset(18, 11.5), 1.6, tinta);

    tela.restore();
  }

  @override
  bool shouldRepaint(covariant _MaquinaPainter antigo) =>
      antigo.cor != cor || antigo.tamanho != tamanho;
}

class Usuario {
  final int id;
  final String nome;
  final String login;
  final String perfil;
  final String? setor;

  /// Telas liberadas, na ordem em que aparecem na barra de baixo.
  final List<String> telas;

  /// Cadastros que este perfil mantém.
  final List<String> cadastros;

  final bool abre;
  final bool atende;
  final bool lancaPresenca;
  final bool atendeBal;

  Usuario.deJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        nome = (j['nome'] ?? '').toString(),
        login = (j['login'] ?? '').toString(),
        perfil = (j['perfil'] ?? '').toString(),
        setor = j['setor']?.toString(),
        telas = _lista(j, 'telas', (j['perfil'] ?? '').toString()),
        cadastros = _lista(j, 'cadastros', (j['perfil'] ?? '').toString()),
        abre = _liga(j, 'abre', (j['perfil'] ?? '').toString()),
        atende = _liga(j, 'atende', (j['perfil'] ?? '').toString()),
        lancaPresenca = _liga(j, 'lanca_presenca', (j['perfil'] ?? '').toString()),
        atendeBal = _liga(j, 'atende_bal', (j['perfil'] ?? '').toString());

  /// Lê a lista do servidor; sem ela, cai na cópia local do perfil.
  static List<String> _lista(Map<String, dynamic> j, String campo, String perfil) {
    final vindo = j[campo];
    if (vindo is List && vindo.isNotEmpty) {
      return vindo.map((x) => x.toString()).toList();
    }
    final local = kAcesso[perfil]?[campo];
    if (local is List) return local.map((x) => x.toString()).toList();
    return campo == 'telas' ? const ['chamados'] : const [];
  }

  static bool _liga(Map<String, dynamic> j, String campo, String perfil) {
    if (j.containsKey(campo)) return j[campo] == true;
    return kAcesso[perfil]?[campo] == true;
  }

  bool get ehMecanico => perfil == 'MECANICO';
  bool get ehLider => perfil == 'LIDER';
  bool get ehEngenharia => perfil == 'ENGENHARIA';
  bool get ehGestor => perfil == 'ADMIN';
  bool get ehSupervisao => perfil == 'SUPERVISAO';
  bool get ehSupMecanica => perfil == 'SUP_MECANICA';

  bool ve(String tela) => telas.contains(tela);

  /// Perfil que só acompanha os números: não abre, não atende, não lança nada.
  bool get soConsulta =>
      !abre && !atende && !lancaPresenca && !atendeBal && cadastros.isEmpty;

  /// Quem vê o painel com os números dos chamados.
  bool get vePainel => ve('dash');

  /// Quem vê o painel da presença.
  bool get vePainelPresenca => ve('dashpres');

  String get perfilNome => const {
        'LIDER': 'Líder',
        'MECANICO': 'Mecânico',
        'ENGENHARIA': 'Engenharia',
        'SUPERVISAO': 'Supervisor Costura',
        'SUP_MECANICA': 'Supervisor Mecânica',
        'COORDENADOR': 'Coordenador',
        'DONO': 'Dono',
        'ADMIN': 'Gestor',
      }[perfil] ??
      perfil;
}

class Prioridade {
  final String nome;
  final String curto;
  final Color cor;
  final int peso;
  const Prioridade(this.nome, this.curto, this.cor, this.peso);

  static const parada = Prioridade('Máquina parada', 'Parada', Cores.vermelho, 0);
  static const alta = Prioridade('Alta', 'Alta', Cores.ambar, 1);
  static const baixa = Prioridade('Baixa', 'Baixa', Cores.tinta2, 2);

  static Prioridade de(String? chave) {
    switch (chave) {
      case 'PARADA':
        return parada;
      case 'ALTA':
        return alta;
      default:
        return baixa;
    }
  }
}

class Chamado {
  final int id;
  final String status;
  final String prioridade;
  final String problema;
  final String? solucao;
  final String? setor;
  final String? defeito;
  final String maquinaCodigo;
  final String maquinaDescricao;
  final String? funcionario;
  final String lider;
  final int liderId;
  final String? mecanico;
  final int? mecanicoId;
  final DateTime abertura;
  final DateTime? inicio;
  final DateTime? fim;
  final String? pausaMotivo;
  final String? pausaObs;

  Chamado.deJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        status = (j['status'] ?? 'ABERTO').toString(),
        prioridade = (j['prioridade'] ?? (j['maquina_parada'] == true ? 'PARADA' : 'BAIXA')).toString(),
        problema = (j['problema'] ?? '').toString(),
        solucao = j['solucao']?.toString(),
        setor = j['setor']?.toString(),
        defeito = j['defeito_nome']?.toString(),
        maquinaCodigo = (j['maq_codigo'] ?? '').toString(),
        maquinaDescricao = (j['maq_descricao'] ?? '').toString(),
        funcionario = j['func_nome']?.toString(),
        lider = (j['lider_nome'] ?? '').toString(),
        liderId = (j['lider_id'] ?? 0) as int,
        mecanico = j['mecanico_nome']?.toString(),
        mecanicoId = j['mecanico_id'] as int?,
        abertura = DateTime.parse(j['dt_abertura'].toString()),
        inicio = j['dt_inicio'] == null ? null : DateTime.parse(j['dt_inicio'].toString()),
        pausaMotivo = j['pausa_motivo']?.toString(),
        pausaObs = j['pausa_obs']?.toString(),
        fim = j['dt_fim'] == null ? null : DateTime.parse(j['dt_fim'].toString()) {
    // Texto da busca montado uma vez, na chegada. Montar isso dentro do
    // filtro custava uma string nova por chamado a cada tecla digitada, e
    // com alguns milhares de concluídos a digitação engasgava.
    busca = [
      id, maquinaCodigo, maquinaDescricao, problema, defeito ?? '',
      solucao ?? '', funcionario ?? '', lider, mecanico ?? '', setor ?? '',
    ].join(' ').toLowerCase();
  }

  late final String busca;

  Prioridade get prio => Prioridade.de(prioridade);
  bool get aberto => status == 'ABERTO';
  bool get emAndamento => status == 'ANDAMENTO';
  bool get pausado => status == 'PAUSADO';
  bool get concluido => status == 'CONCLUIDO';

  /// Texto do motivo da pausa, pronto para a tela.
  String get pausaNome => MotivoPausa.nomes[pausaMotivo ?? ''] ?? 'Pausado';
}

class Balanceamento {
  final int id;
  final String status;
  final String setor;
  final String produto;
  final String necessidade;
  final int? quantidade;
  final int? costureiros;
  final int? manuais;
  final String? observacao;
  final String? resposta;
  final String lider;
  final int liderId;
  final String? engenharia;
  final DateTime abertura;
  final DateTime? necessidadeEm;
  final DateTime? fim;

  Balanceamento.deJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        status = (j['status'] ?? 'ABERTO').toString(),
        setor = (j['setor'] ?? '').toString(),
        produto = (j['produto'] ?? '').toString(),
        necessidade = (j['necessidade'] ?? 'BAIXA').toString(),
        quantidade = j['quantidade'] as int?,
        costureiros = j['costureiros'] as int?,
        manuais = j['manuais'] as int?,
        observacao = j['observacao']?.toString(),
        resposta = j['resposta']?.toString(),
        lider = (j['lider_nome'] ?? '').toString(),
        liderId = (j['lider_id'] ?? 0) as int,
        engenharia = j['eng_nome']?.toString(),
        abertura = DateTime.parse(j['dt_abertura'].toString()),
        necessidadeEm =
            j['dt_necessidade'] == null ? null : DateTime.parse(j['dt_necessidade'].toString()),
        fim = j['dt_fim'] == null ? null : DateTime.parse(j['dt_fim'].toString());

  bool get alta => necessidade == 'ALTA';
}

/// Status com nome e cor, usado nas três telas de quadro.
/// Motivos possíveis para o mecânico pausar um chamado.
class MotivoPausa {
  static const nomes = {
    'PECA': 'Esperando peça',
    'OUTRA_MAQUINA': 'Foi para outra máquina',
    'OUTRO': 'Outro motivo',
  };
  static const curtos = {
    'PECA': 'Esperando\npeça',
    'OUTRA_MAQUINA': 'Fui para outra\nmáquina',
    'OUTRO': 'Outro',
  };
}

class Situacao {
  final String nome;
  final Color cor;
  final Color fundo;
  const Situacao(this.nome, this.cor, this.fundo);

  static const Map<String, Situacao> chamados = {
    'ABERTO': Situacao('Aberto', Cores.ambar, Color(0xFFFDF2DA)),
    'ANDAMENTO': Situacao('Em andamento', Cores.azul, Color(0xFFE3EDF8)),
    'PAUSADO': Situacao('Em pausa', Cores.roxo, Color(0xFFEFE9FB)),
    'CONCLUIDO': Situacao('Concluído', Cores.verdeEsc, Color(0xFFE6F4E2)),
    'CANCELADO': Situacao('Cancelado', Color(0xFF8A948D), Color(0xFFECEEEC)),
  };

  static const Map<String, Situacao> balanceamento = {
    'ABERTO': Situacao('Solicitado', Cores.ambar, Color(0xFFFDF2DA)),
    'ANDAMENTO': Situacao('Em análise', Cores.azul, Color(0xFFE3EDF8)),
    'CONCLUIDO': Situacao('Atendido', Cores.verdeEsc, Color(0xFFE6F4E2)),
    'CANCELADO': Situacao('Cancelado', Color(0xFF8A948D), Color(0xFFECEEEC)),
  };
}

/// Diferença entre o relógio do celular e o do servidor.
class Relogio {
  static Duration ajuste = Duration.zero;
  static DateTime get agora => DateTime.now().subtract(ajuste);
  static void sincronizar(String? agoraServidor) {
    if (agoraServidor == null) return;
    try {
      ajuste = DateTime.now().difference(DateTime.parse(agoraServidor));
    } catch (_) {}
  }
}

String duracao(Duration? d) {
  if (d == null) return '—';
  var m = d.inMinutes;
  if (m < 0) m = 0;
  if (m < 60) return '$m min';
  final h = m ~/ 60;
  final resto = m % 60;
  if (h < 24) return resto == 0 ? '${h}h' : '${h}h ${resto.toString().padLeft(2, '0')}';
  return '${h ~/ 24}d ${h % 24}h';
}

String _dois(int n) => n.toString().padLeft(2, '0');

String dataHora(DateTime? d) =>
    d == null ? '—' : '${_dois(d.day)}/${_dois(d.month)} ${_dois(d.hour)}:${_dois(d.minute)}';

String dataIso(DateTime d) => '${d.year}-${_dois(d.month)}-${_dois(d.day)}';

String dataBr(DateTime d) => '${_dois(d.day)}/${_dois(d.month)}/${d.year}';

/// Caixa de aviso no rodapé, sempre no mesmo padrão.
void aviso(BuildContext contexto, String texto, {bool erro = false}) {
  ScaffoldMessenger.of(contexto)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(texto, style: const TextStyle(fontWeight: FontWeight.w600)),
      backgroundColor: erro ? Cores.vermelho : Cores.verdeEsc,
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: erro ? 4 : 2),
    ));
}
