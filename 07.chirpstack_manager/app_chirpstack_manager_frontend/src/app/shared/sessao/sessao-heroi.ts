import { Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { DatePipe, NgClass } from '@angular/common';
import { AuthService } from '@/app/core/auth/auth.service';
import { SessaoMonitorService } from '@/app/core/sessao/sessao-monitor.service';
import { Logo } from '@/app/layout/components/icons/logo';

/** Rótulo do perfil de acesso do ChirpStack Manager. */
const ROTULO_PERFIL: Record<string, string> = {
    ADMIN: 'Administrador',
    OPERADOR: 'Operador',
    VISUALIZADOR: 'Visualizador'
};

/**
 * Cabeçalho de boas-vindas do Painel — o mesmo cartão do CSLab WEB, do CardsControl e dos
 * BackOffices (11/12/2026): avatar com ponto de status, saudação com o nome em destaque, data
 * por extenso, selos (Online, perfil, e-mail) e relógio; abaixo, os blocos da sessão.
 *
 * A sessão do ChirpStack Manager tem duas contagens (SessaoMonitorService): o logoff por
 * inatividade e o tempo máximo da sessão. Por isso os blocos são "Desconecta em" (inatividade,
 * com medidor), "Válida até" (tempo máximo) e "Continuar conectado" no lugar do "Renovar
 * sessão" — é a mesma ação do aviso de inatividade.
 *
 * Estilos em assets/layout/_sessao.scss (bloco .cs-welcome), iguais nos dois temas.
 *
 * Pontos de extensão: [heroi-selos], [heroi-acoes] e [heroi-tiles], como nos demais sistemas.
 */
@Component({
    selector: 'app-sessao-heroi',
    standalone: true,
    imports: [DatePipe, NgClass, Logo],
    host: { class: 'block' },
    template: `
        <section class="cs-welcome" [class.cs-welcome--aviso]="m.avisoInatividade() || m.avisoMaximo()" aria-label="Boas-vindas e sessão">
            <div class="cs-welcome__top">
                <div class="cs-welcome__avatar">
                    @if (usuario()?.cadastro?.fotoPerfil; as foto) {
                        <img [src]="foto" alt="" />
                    } @else {
                        <logo />
                    }
                    <span class="cs-welcome__status" title="Conectado"></span>
                </div>

                <div class="cs-welcome__who">
                    <span class="cs-welcome__hello">
                        <i class="pi" [ngClass]="iconeSaudacao()"></i>
                        {{ saudacao() }}@if (primeiroNome()) {, <strong>{{ primeiroNome() }}</strong>}! 👋
                    </span>
                    <span class="cs-welcome__date">{{ agora() | date: "EEEE, dd 'de' MMMM 'de' y" }}</span>
                    <span class="cs-welcome__badges">
                        <span class="cs-welcome__badge cs-welcome__badge--online"><i class="pi pi-circle-fill"></i> Online</span>
                        <span class="cs-welcome__badge"><i class="pi" [ngClass]="auth.isAdmin() ? 'pi-shield' : 'pi-user'"></i> {{ perfil() }}</span>
                        @if (usuario()?.email; as email) {
                            <span class="cs-welcome__badge"><i class="pi pi-envelope"></i> {{ email }}</span>
                        }
                        <ng-content select="[heroi-selos]" />
                    </span>
                </div>

                <div class="cs-welcome__lado">
                    <ng-content select="[heroi-acoes]" />
                    <div class="cs-welcome__clock">
                        <strong>{{ agora() | date: 'HH:mm' }}</strong>
                        <span>{{ agora() | date: 'EEE, dd/MM' }}</span>
                    </div>
                </div>
            </div>

            <div class="cs-welcome__grid">
                <div class="cs-welcome__tile cs-welcome__tile--acesso">
                    <i class="pi" [ngClass]="auth.isAdmin() ? 'pi-shield' : 'pi-id-card'"></i>
                    <div>
                        <span>Seu acesso</span>
                        <strong>{{ perfil() }}</strong>
                        @if (vinculo()) {
                            <small [title]="vinculo()">{{ vinculo() }}</small>
                        }
                    </div>
                </div>

                @if (ultimoLogin(); as ultimo) {
                    <div class="cs-welcome__tile cs-welcome__tile--validade">
                        <i class="pi pi-history"></i>
                        <div>
                            <span>Último login</span>
                            <strong>{{ ultimo | date: 'dd/MM/yyyy, HH:mm' }}</strong>
                            @if (relativo()) {
                                <small>{{ relativo() }}</small>
                            }
                        </div>
                    </div>
                }

                @if (auth.sessao(); as s) {
                    @if (m.restanteInatividade() !== null) {
                        <div class="cs-welcome__tile cs-welcome__tile--sessao" [class.cs-welcome__tile--critico]="(m.restanteInatividade() ?? 999) <= 60">
                            <i class="pi pi-stopwatch"></i>
                            <div>
                                <span>Desconecta em</span>
                                <strong class="cs-welcome__tempo">{{ m.formatar(m.restanteInatividade()) }}</strong>
                                <div class="cs-welcome__meter"><span [style.width.%]="percentualInatividade()"></span></div>
                            </div>
                        </div>
                    }

                    <div class="cs-welcome__tile cs-welcome__tile--sessao" [class.cs-welcome__tile--critico]="(m.restanteMaximo() ?? 999) <= 60">
                        <i class="pi pi-lock"></i>
                        <div>
                            <span>Válida até</span>
                            <strong>{{ s.expiraEm | date: (mesmoDia(s.expiraEm) ? 'HH:mm' : 'dd/MM, HH:mm') }}</strong>
                            <small>tempo máximo · faltam {{ m.formatar(m.restanteMaximo()) }}</small>
                        </div>
                    </div>

                    <ng-content select="[heroi-tiles]" />

                    @if (s.inatividadeSegundos > 0) {
                        <button type="button" class="cs-welcome__tile cs-welcome__renovar" (click)="m.continuar()">
                            <i class="pi pi-refresh"></i>
                            <div>
                                <span>Precisa de mais tempo?</span>
                                <strong>Continuar conectado</strong>
                                <small>Reinicia a contagem de inatividade</small>
                            </div>
                        </button>
                    }
                }
            </div>
        </section>
    `
})
export class SessaoHeroi {
    readonly auth = inject(AuthService);
    readonly m = inject(SessaoMonitorService);

    readonly usuario = this.auth.usuario;

    /** Relógio do cabeçalho (saudação, data e "há X h" acompanham a virada do horário). */
    readonly agora = signal(new Date());

    readonly primeiroNome = computed(() => {
        const nome = this.usuario()?.nome?.trim() ?? '';
        return nome.includes('@') ? '' : nome.split(/\s+/)[0];
    });
    readonly perfil = computed(() => ROTULO_PERFIL[this.auth.perfil() ?? ''] ?? 'Usuário');
    readonly vinculo = computed(() => (this.usuario()?.cadastro?.cargo ?? '').trim());

    readonly ultimoLogin = computed<Date | null>(() => {
        const iso = this.usuario()?.ultimoLogin;
        if (!iso) return null;
        const d = new Date(iso);
        return isNaN(d.getTime()) ? null : d;
    });
    readonly relativo = computed(() => tempoRelativo(this.ultimoLogin(), this.agora()));

    /** Medidor da inatividade: o tempo que ainda resta da janela sem uso. */
    readonly percentualInatividade = computed(() => {
        const s = this.auth.sessao();
        const r = this.m.restanteInatividade();
        if (!s || r === null || s.inatividadeSegundos <= 0) return 0;
        return Math.max(0, Math.min(100, Math.round((r / s.inatividadeSegundos) * 100)));
    });

    readonly saudacao = computed(() => {
        const h = this.agora().getHours();
        return h >= 5 && h < 12 ? 'Bom dia' : h >= 12 && h < 18 ? 'Boa tarde' : 'Boa noite';
    });

    readonly iconeSaudacao = computed(() => {
        const h = this.agora().getHours();
        return h >= 6 && h < 18 ? 'pi-sun' : 'pi-moon';
    });

    constructor() {
        const relogio = setInterval(() => this.agora.set(new Date()), 30_000);
        inject(DestroyRef).onDestroy(() => clearInterval(relogio));
    }

    mesmoDia(iso: string): boolean {
        const d = new Date(iso);
        const h = this.agora();
        return d.getFullYear() === h.getFullYear() && d.getMonth() === h.getMonth() && d.getDate() === h.getDate();
    }
}

/** "agora mesmo", "há 25 min", "há 3 h", "ontem", "há 3 dias". */
function tempoRelativo(data: Date | null, agora: Date): string {
    if (!data) return '';
    const min = Math.floor((agora.getTime() - data.getTime()) / 60_000);
    if (min < 1) return 'agora mesmo';
    if (min < 60) return `há ${min} min`;
    const horas = Math.floor(min / 60);
    if (horas < 24) return `há ${horas} h`;
    const dias = Math.floor(horas / 24);
    return dias === 1 ? 'ontem' : `há ${dias} dias`;
}
