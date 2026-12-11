import 'package:flutter/material.dart';

import 'package:chirpstack_manager/core/auth/sessao.dart';

/// Cabeçalho de boas-vindas da tela inicial — o "cs-welcome" do painel web (11/12/2026), o
/// mesmo do CSLab WEB, do CardsControl e dos BackOffices: avatar com as iniciais e o ponto de
/// "conectado", saudação com o nome, data por extenso, selos (Online, perfil, e-mail) e os
/// blocos da sessão — seu acesso e a validade do login. No app do ChirpStack Manager a sessão
/// não tem contagem regressiva nem renovação manual (o refresh é automático), então não há
/// "Sessão expira em" nem "Renovar sessão".
///
/// Os textos reduzem em vez de serem cortados (premissa dos apps): títulos e valores numa linha
/// só com FittedBox, detalhes com quebra de linha.
class CabecalhoBoasVindas extends StatefulWidget {
  const CabecalhoBoasVindas({super.key});

  @override
  State<CabecalhoBoasVindas> createState() => _CabecalhoBoasVindasState();
}

class _CabecalhoBoasVindasState extends State<CabecalhoBoasVindas> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Sessao.instancia,
      builder: (context, _) => _conteudo(context),
    );
  }

  Widget _conteudo(BuildContext context) {
    final u = Sessao.instancia.usuario;
    final agora = DateTime.now();
    final hora = agora.hour;
    final saudacao = hora >= 5 && hora < 12 ? 'Bom dia' : (hora >= 12 && hora < 18 ? 'Boa tarde' : 'Boa noite');
    final nomeCompleto = u?.nome ?? '';
    final primeiro = nomeCompleto.split(RegExp(r'\s+')).firstWhere((p) => p.isNotEmpty, orElse: () => '');
    final admin = u?.admin ?? false;
    final perfil = u?.perfilRotulo ?? 'Usuário';
    final email = u?.email ?? '';
    final primaria = Theme.of(context).colorScheme.primary;
    final expira = Sessao.instancia.expiraEm;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [const Color(0xFF0F172A), Color.lerp(const Color(0xFF0F172A), primaria, 0.55)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Avatar(iniciais: u?.iniciais ?? '?', primaria: primaria),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Linha(
                      primeiro.isEmpty ? '$saudacao! 👋' : '$saudacao, $primeiro! 👋',
                      const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    _Linha(
                      _dataPorExtenso(agora),
                      const TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              const _Selo(icone: Icons.circle, texto: 'ONLINE', cor: Color(0xFF5EEAD4), tamanhoIcone: 8),
              _Selo(icone: admin ? Icons.shield_outlined : Icons.person_outline, texto: perfil),
              if (email.isNotEmpty) _Selo(icone: Icons.mail_outline, texto: email),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Bloco(
                icone: admin ? Icons.shield_outlined : Icons.badge_outlined,
                tom: const Color(0xFF38BDF8),
                rotulo: 'Seu acesso',
                valor: perfil,
              ),
              if (expira != null)
                _Bloco(
                  icone: Icons.lock_outline,
                  tom: const Color(0xFFA78BFA),
                  rotulo: 'Válida até',
                  valor: _horaCurta(expira.toLocal()),
                  detalhe: 'renovada automaticamente enquanto você usa o app',
                ),
            ],
          ),
        ],
      ),
    );
  }

  static const _dias = ['Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', 'Sexta-feira', 'Sábado', 'Domingo'];
  static const _meses = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

  static String _dataPorExtenso(DateTime d) =>
      '${_dias[d.weekday - 1]}, ${d.day.toString().padLeft(2, '0')} de ${_meses[d.month - 1]} de ${d.year}';

  static String _horaCurta(DateTime d) {
    final hoje = DateTime.now();
    final hh = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final mesmoDia = d.year == hoje.year && d.month == hoje.month && d.day == hoje.day;
    return mesmoDia ? hh : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} $hh';
  }
}

/// Avatar com iniciais, anel na cor primária e o ponto verde de "conectado".
class _Avatar extends StatelessWidget {
  const _Avatar({required this.iniciais, required this.primaria});

  final String iniciais;
  final Color primaria;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primaria.withValues(alpha: 0.25),
              border: Border.all(color: const Color(0xFF2DD4BF).withValues(alpha: 0.8), width: 2.5),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(iniciais, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            ),
          ),
          Positioned(
            right: 1,
            bottom: 1,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: const Color(0xFF14B8A6),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF0F172A), width: 2.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Texto de uma linha que reduz em vez de cortar.
class _Linha extends StatelessWidget {
  const _Linha(this.texto, this.estilo);

  final String texto;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(texto, style: estilo, maxLines: 1, softWrap: false),
    );
  }
}

/// Selo translúcido (Online, perfil, e-mail).
class _Selo extends StatelessWidget {
  const _Selo({required this.icone, required this.texto, this.cor = const Color(0xFF93C5FD), this.tamanhoIcone = 13});

  final IconData icone;
  final String texto;
  final Color cor;
  final double tamanhoIcone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: tamanhoIcone, color: cor),
          const SizedBox(width: 6),
          Flexible(
            child: _Linha(texto, const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

/// Bloco da sessão: ícone numa pílula colorida pelo assunto ([tom]), rótulo em caixa alta pequena
/// e valor maior. [alerta] troca o tom por âmbar; [destaque] (Renovar) põe a borda e o valor no tom.
class _Bloco extends StatelessWidget {
  const _Bloco({
    required this.icone,
    required this.tom,
    required this.rotulo,
    required this.valor,
    this.detalhe,
    this.alerta = false,
    this.destaque = false,
    this.fracao,
    this.aoTocar,
  });

  final IconData icone;
  final Color tom;
  final String rotulo;
  final String valor;
  final String? detalhe;
  final bool alerta;
  final bool destaque;
  final double? fracao;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    const corAlerta = Color(0xFFFBBF24);
    final cor = alerta ? corAlerta : tom;
    final raio = BorderRadius.circular(16);
    return LayoutBuilder(
      builder: (context, limites) {
        // Dois por linha no celular; ocupa a linha inteira se não couber.
        final largura = limites.maxWidth < 330 ? limites.maxWidth : (limites.maxWidth - 8) / 2;
        return SizedBox(
          width: largura,
          child: Material(
            color: alerta ? corAlerta.withValues(alpha: 0.12) : Colors.white.withValues(alpha: destaque ? 0.10 : 0.06),
            borderRadius: raio,
            child: InkWell(
              borderRadius: raio,
              onTap: aoTocar,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: raio,
                  border: Border.all(color: alerta || destaque ? cor.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.12)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: cor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: cor.withValues(alpha: 0.32)),
                      ),
                      child: Icon(icone, size: 18, color: cor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Linha(
                            rotulo.toUpperCase(),
                            const TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 2),
                          _Linha(
                            valor,
                            TextStyle(color: destaque ? cor : Colors.white, fontSize: 16.5, fontWeight: FontWeight.w700),
                          ),
                          if (fracao != null) ...[
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: fracao,
                                minHeight: 5,
                                color: cor,
                                backgroundColor: Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                          ],
                          if (detalhe != null && detalhe!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(detalhe!, style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12, height: 1.3)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
