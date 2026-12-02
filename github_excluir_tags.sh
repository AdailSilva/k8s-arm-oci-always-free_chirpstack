#!/usr/bin/env bash
# =============================================================================
#  08_github_excluir_tags.sh — exclui TODAS as tags (e as releases delas) de um
#                              repositório do GitHub, no remoto e no clone local.
#
#  Uso:
#    ./08_github_excluir_tags.sh                         # repositório do clone atual (origin)
#    ./08_github_excluir_tags.sh -R AdailSilva/<repo>    # qualquer repositório, sem clone
#    ./08_github_excluir_tags.sh -p 'v1.*'               # só as tags que casam com o padrão
#    ./08_github_excluir_tags.sh -n                      # só mostra o plano (não apaga nada)
#
#  Opções:
#    -R, --repo <dono/repo>   repositório alvo (padrão: o "origin" do clone atual)
#    -p, --padrao <glob>      filtra as tags por padrão do shell (padrão: '*' = todas)
#    -n, --dry-run            mostra o que seria apagado e sai
#    -y, --sim                não pede confirmação (cuidado!)
#    -h, --help               esta ajuda
#
#  O que o script faz, nesta ordem:
#    1. Descobre o repositório, confere o gh autenticado e o acesso ao repo.
#    2. Lista as tags do GitHub, as releases e as tags locais (se rodar no clone
#       do mesmo repositório) que casam com o padrão.
#    3. Mostra o plano e pede confirmação ("SIM").
#    4. Apaga as releases ANTES (apagar só a tag deixa a release como rascunho
#       órfão), depois as tags remotas (git push em lotes de 50 no clone, ou API
#       do GitHub sem clone) e, por fim, as tags locais.
#    5. Confere no GitHub o que sobrou e avisa se algo foi rejeitado.
#
#  ATENÇÃO: exclusão irreversível. Workflows/ArgoCD que apontem para uma tag
#  deixam de encontrá-la. Rode primeiro com -n para conferir.
#  Outros clones (notebook, workers) mantêm as tags antigas e podem reenviá-las
#  num "git push --tags"; neles rode: git fetch origin --prune --prune-tags
#
#  Rejeitado com "protected tag / rule violations"? É Ruleset protegendo tags:
#  GitHub > repositório > Settings > Rules > Rulesets (alvo "Tags").
#  Desative/edite, rode de novo e reative.
#
#  Repositórios e pastas locais: 11_github_projects_repositories.txt
#  Comandos manuais equivalentes: 07_github_excluir_tags.txt
#  Requisitos: gh (autenticado: gh auth login), git (no modo clone)
# =============================================================================
set -euo pipefail

uso()  { sed -n '3,/^# =====/p' "$0" 2>/dev/null | sed 's/^# \{0,1\}//' | sed '$d'; exit 0; }
msg()  { echo ">>> $*"; }
ok()   { echo "✅ $*"; }
aviso(){ echo "⚠️  $*" >&2; }
erro() { echo "❌ $*" >&2; exit 1; }

# Codifica o nome da tag para a URL da API (mantém "/" das tags com barra)
enc() {
  local LC_ALL=C s=$1 o="" c i
  for ((i = 0; i < ${#s}; i++)); do
    c=${s:i:1}
    case $c in
      [a-zA-Z0-9._~/-]) o+=$c ;;
      *) printf -v c '%%%02X' "'$c"; o+=$c ;;
    esac
  done
  printf '%s' "$o"
}

# Lista até 30 itens de um array e resume o resto
listar() {
  local n=0 item
  for item in "$@"; do
    ((n < 30)) && echo "      $item"
    n=$((n + 1))
  done
  ((n > 30)) && echo "      ... e mais $((n - 30))"
  return 0
}

# Extrai "dono/repo" de uma URL de remoto (https, ssh ou git@)
repo_da_url() { sed -E 's#^(git@[^:]+:|ssh://[^/]+/|https?://[^/]+/)##; s#\.git$##; s#/$##' <<<"$1"; }

# -----------------------------------------------------------------------------
# Argumentos
# -----------------------------------------------------------------------------
REPO=""
PADRAO="*"
SIM=false
DRY=false
while [[ $# -gt 0 ]]; do
  case $1 in
    -R|--repo)    REPO=${2:?"-R precisa de dono/repo"}; shift 2 ;;
    -p|--padrao)  PADRAO=${2:?"-p precisa de um padrão"}; shift 2 ;;
    -n|--dry-run) DRY=true; shift ;;
    -y|--sim)     SIM=true; shift ;;
    -h|--help)    uso ;;
    *) erro "Opção desconhecida: $1 (veja --help)" ;;
  esac
done

command -v gh >/dev/null || erro "'gh' não encontrado no PATH (https://cli.github.com)."

# -----------------------------------------------------------------------------
# Repositório alvo e modo (clone local x só API)
# -----------------------------------------------------------------------------
ORIGIN_REPO=""
if command -v git >/dev/null && git rev-parse --is-inside-work-tree >/dev/null 2>&1 \
   && git remote get-url origin >/dev/null 2>&1; then
  ORIGIN_REPO=$(repo_da_url "$(git remote get-url origin)")
fi

if [[ -z $REPO ]]; then
  [[ -n $ORIGIN_REPO ]] || erro "Fora de um clone com 'origin': rode na pasta do repositório ou use -R AdailSilva/<repositório>."
  REPO=$ORIGIN_REPO
fi
[[ $REPO == */* ]] || erro "Repositório inválido: '$REPO' (use dono/repo)."

LOCAL=false
[[ -n $ORIGIN_REPO && ${ORIGIN_REPO,,} == "${REPO,,}" ]] && LOCAL=true

gh auth status >/dev/null 2>&1 || erro "gh não autenticado: rode 'gh auth login'."
REPO=$(gh api "repos/$REPO" --jq .full_name 2>/dev/null) \
  || erro "Repositório '$REPO' não encontrado ou sem acesso para este usuário do gh."

# -----------------------------------------------------------------------------
# Levantamento
# -----------------------------------------------------------------------------
msg "Lendo tags e releases de $REPO ..."

TAGS=()
while IFS= read -r t; do
  [[ -n $t ]] || continue
  # shellcheck disable=SC2053  # $PADRAO sem aspas de propósito (glob)
  [[ $t == $PADRAO ]] && TAGS+=("$t")
done < <(gh api --paginate "repos/$REPO/git/matching-refs/tags" --jq '.[].ref | sub("^refs/tags/"; "")')

REL_IDS=()
REL_DESC=()
while IFS=$'\t' read -r id tag estado; do
  [[ -n $id ]] || continue
  # shellcheck disable=SC2053
  if [[ $tag == $PADRAO ]]; then
    REL_IDS+=("$id")
    REL_DESC+=("$tag ($estado)")
  fi
done < <(gh api --paginate "repos/$REPO/releases?per_page=100" \
           --jq '.[] | "\(.id)\t\(.tag_name)\t\(if .draft then "rascunho" else "publicada" end)"')

LOCAIS=()
if $LOCAL; then
  while IFS= read -r t; do
    [[ -n $t ]] || continue
    # shellcheck disable=SC2053
    [[ $t == $PADRAO ]] && LOCAIS+=("$t")
  done < <(git tag -l)
fi

# -----------------------------------------------------------------------------
# Plano
# -----------------------------------------------------------------------------
echo
echo "  Repositório : $REPO"
echo "  Padrão      : $PADRAO"
if $LOCAL; then
  echo "  Modo        : clone local ($(git rev-parse --show-toplevel))"
else
  echo "  Modo        : só GitHub (API) — tags locais não são tocadas"
fi
echo
echo "  Releases a apagar   : ${#REL_IDS[@]}"
listar "${REL_DESC[@]}"
echo "  Tags remotas        : ${#TAGS[@]}"
listar "${TAGS[@]}"
if $LOCAL; then
  echo "  Tags locais         : ${#LOCAIS[@]}"
  listar "${LOCAIS[@]}"
fi
echo

if (( ${#REL_IDS[@]} + ${#TAGS[@]} + ${#LOCAIS[@]} == 0 )); then
  ok "Nada a apagar."
  exit 0
fi

if $DRY; then
  ok "Dry-run: nada foi apagado."
  exit 0
fi

if ! $SIM; then
  read -r -p "Apagar tudo acima em $REPO? Isso é IRREVERSÍVEL. Digite SIM para confirmar: " resp
  [[ $resp == "SIM" ]] || erro "Cancelado — nada foi apagado."
fi

FALHAS=0

# -----------------------------------------------------------------------------
# 1) Releases (antes das tags)
# -----------------------------------------------------------------------------
if (( ${#REL_IDS[@]} )); then
  msg "Apagando ${#REL_IDS[@]} release(s) ..."
  for i in "${!REL_IDS[@]}"; do
    if gh api -X DELETE "repos/$REPO/releases/${REL_IDS[$i]}" --silent 2>/dev/null; then
      echo "    - ${REL_DESC[$i]}"
    else
      aviso "Falhou: release ${REL_DESC[$i]}"
      FALHAS=$((FALHAS + 1))
    fi
  done
fi

# -----------------------------------------------------------------------------
# 2) Tags remotas
# -----------------------------------------------------------------------------
if (( ${#TAGS[@]} )); then
  msg "Apagando ${#TAGS[@]} tag(s) no GitHub ..."
  if $LOCAL; then
    # refs/tags/ explícito: nunca apaga um branch com o mesmo nome da tag
    printf 'refs/tags/%s\n' "${TAGS[@]}" \
      | xargs -r -n 50 git push origin --delete --quiet \
      || { aviso "O git push rejeitou parte das tags (detalhes acima)."; FALHAS=$((FALHAS + 1)); }
  else
    for t in "${TAGS[@]}"; do
      if gh api -X DELETE "repos/$REPO/git/refs/tags/$(enc "$t")" --silent 2>/dev/null; then
        echo "    - $t"
      else
        aviso "Falhou: tag $t"
        FALHAS=$((FALHAS + 1))
      fi
    done
  fi
fi

# -----------------------------------------------------------------------------
# 3) Tags locais
# -----------------------------------------------------------------------------
if $LOCAL && (( ${#LOCAIS[@]} )); then
  msg "Apagando ${#LOCAIS[@]} tag(s) locais ..."
  printf '%s\n' "${LOCAIS[@]}" | xargs -r -n 100 git tag -d >/dev/null \
    || { aviso "Falha ao apagar parte das tags locais."; FALHAS=$((FALHAS + 1)); }
fi

# -----------------------------------------------------------------------------
# 4) Conferência
# -----------------------------------------------------------------------------
msg "Conferindo no GitHub ..."
RESTAM=0
while IFS= read -r t; do
  [[ -n $t ]] || continue
  # shellcheck disable=SC2053
  [[ $t == $PADRAO ]] && { RESTAM=$((RESTAM + 1)); echo "    ainda existe: $t"; }
done < <(gh api --paginate "repos/$REPO/git/matching-refs/tags" --jq '.[].ref | sub("^refs/tags/"; "")')

echo
if (( FALHAS == 0 && RESTAM == 0 )); then
  ok "Concluído: releases e tags ('$PADRAO') removidas de $REPO."
  echo "   Nos outros clones, rode: git fetch origin --prune --prune-tags"
else
  aviso "Terminado com problemas: $FALHAS falha(s), $RESTAM tag(s) ainda no GitHub."
  aviso "Se foi 'protected tag / rule violations': Settings > Rules > Rulesets (alvo \"Tags\")."
  exit 1
fi
