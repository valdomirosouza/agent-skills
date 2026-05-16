#!/usr/bin/env bash
# =============================================================
# setup-agent-skills.sh
# Cria o repositório "agent-skills" no GitHub e faz push de
# todos os skills de engenharia enterprise.
#
# Pré-requisitos:
#   - gh CLI instalado (https://cli.github.com)
#   - Autenticado: gh auth login
#   OU
#   - GITHUB_TOKEN exportado como variável de ambiente
#
# Uso:
#   chmod +x setup-agent-skills.sh
#   ./setup-agent-skills.sh
#
# Opcionalmente, defina o owner se quiser criar em uma org:
#   GITHUB_OWNER=my-org ./setup-agent-skills.sh
# =============================================================

set -euo pipefail

# ── Configuração ──────────────────────────────────────────────
REPO_NAME="agent-skills"
REPO_DESCRIPTION="Expert AI Agent Skills for SDD, SRE, DevSecOps and Enterprise Engineering"
REPO_VISIBILITY="public"          # public | private
GITHUB_OWNER="${GITHUB_OWNER:-}"  # Deixe vazio para usar o usuário autenticado
SKILLS_SOURCE_DIR="${SKILLS_SOURCE_DIR:-./skills}"  # Diretório com os arquivos gerados

# ── Cores ─────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
info()    { echo -e "${BLUE}[INFO]${NC} $*"; }
success() { echo -e "${GREEN}[OK]${NC} $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

# ── Verificações ──────────────────────────────────────────────
info "Verificando pré-requisitos..."

command -v gh  &>/dev/null || error "gh CLI não encontrado. Instale em https://cli.github.com"
command -v git &>/dev/null || error "git não encontrado."

gh auth status &>/dev/null || error "Não autenticado no GitHub. Execute: gh auth login"

success "Pré-requisitos OK."

# ── Determinar owner ──────────────────────────────────────────
if [[ -z "$GITHUB_OWNER" ]]; then
  GITHUB_OWNER=$(gh api user --jq '.login')
fi
info "Owner: ${GITHUB_OWNER}"

# ── Verificar se o repo já existe ─────────────────────────────
FULL_REPO="${GITHUB_OWNER}/${REPO_NAME}"
if gh repo view "$FULL_REPO" &>/dev/null; then
  warn "Repositório ${FULL_REPO} já existe. Continuando com push..."
  REPO_URL=$(gh repo view "$FULL_REPO" --json sshUrl --jq '.sshUrl')
else
  info "Criando repositório ${FULL_REPO}..."
  if [[ -n "$GITHUB_OWNER" ]] && gh api "orgs/${GITHUB_OWNER}" &>/dev/null 2>&1; then
    gh repo create "${FULL_REPO}" \
      --description "$REPO_DESCRIPTION" \
      --"$REPO_VISIBILITY" \
      --add-readme=false
  else
    gh repo create "${REPO_NAME}" \
      --description "$REPO_DESCRIPTION" \
      --"$REPO_VISIBILITY" \
      --add-readme=false
  fi
  REPO_URL=$(gh repo view "$FULL_REPO" --json sshUrl --jq '.sshUrl')
  success "Repositório criado: https://github.com/${FULL_REPO}"
fi

# ── Preparar diretório local ──────────────────────────────────
WORK_DIR=$(mktemp -d)
info "Diretório de trabalho: ${WORK_DIR}"

git -C "$WORK_DIR" init
git -C "$WORK_DIR" checkout -b main

# ── Copiar arquivos dos skills ────────────────────────────────
info "Copiando arquivos dos skills de ${SKILLS_SOURCE_DIR}..."

if [[ ! -d "$SKILLS_SOURCE_DIR" ]]; then
  error "Diretório de skills não encontrado: ${SKILLS_SOURCE_DIR}. \
Defina SKILLS_SOURCE_DIR apontando para onde os arquivos foram gerados."
fi

cp -r "${SKILLS_SOURCE_DIR}/." "${WORK_DIR}/"
success "Arquivos copiados."

# ── Configurar git ────────────────────────────────────────────
GIT_USER=$(gh api user --jq '.name // .login')
GIT_EMAIL=$(gh api user/emails --jq '.[0].email' 2>/dev/null || echo "noreply@github.com")

git -C "$WORK_DIR" config user.name  "$GIT_USER"
git -C "$WORK_DIR" config user.email "$GIT_EMAIL"

# ── Commit inicial ────────────────────────────────────────────
info "Fazendo commit inicial..."

git -C "$WORK_DIR" add .
git -C "$WORK_DIR" commit -m "feat: initial release — 12 enterprise engineering agent skills

Skills included:
- sre-foundations: PRR, TOIL, incident response, postmortem
- observability-engineering: Golden Signals, SLI/SLO, OTel
- large-system-design: NALSD, resilience, cascading failures
- devsecops: SAST, DAST, OWASP, PII anonymization
- security-by-design: STRIDE, Privacy by Design, DPIA
- ai-governance: AI ethics, responsibility, prompt security
- spec-driven-development: SDD cycle, spec template, DoD
- sdlc-governance: RFC/CAB, tech debt, deprecation/EOL
- managing-adrs: ADR lifecycle, archaeology, quarterly review
- credentials-and-secrets: vault, least privilege, .gitignore
- cicd-pipeline: pipeline stages, quality gates, canary
- documentation-standards: dependency-manifest, SBOM, API spec

Generated with AI assistance — Claude Sonnet 4.6
Reviewed and validated by human engineer
Aligned with: Google SRE, OWASP, LGPD/GDPR, EU AI Act"

# ── Push ──────────────────────────────────────────────────────
info "Fazendo push para ${FULL_REPO}..."

git -C "$WORK_DIR" remote add origin "$REPO_URL"
git -C "$WORK_DIR" push -u origin main

success "Push concluído!"

# ── Configurar branch protection ─────────────────────────────
info "Configurando proteção da branch main..."

gh api \
  --method PUT \
  -H "Accept: application/vnd.github+json" \
  "/repos/${FULL_REPO}/branches/main/protection" \
  --field required_status_checks=null \
  --field enforce_admins=false \
  --field required_pull_request_reviews='{"required_approving_review_count":1}' \
  --field restrictions=null \
  --silent && success "Branch protection configurada." \
  || warn "Não foi possível configurar branch protection (pode exigir plano pago para repos privados)."

# ── Adicionar tópicos ─────────────────────────────────────────
info "Adicionando tópicos ao repositório..."

gh api \
  --method PUT \
  -H "Accept: application/vnd.github+json" \
  "/repos/${FULL_REPO}/topics" \
  --field 'names[]=agent-skills' \
  --field 'names[]=sre' \
  --field 'names[]=devsecops' \
  --field 'names[]=security-by-design' \
  --field 'names[]=spec-driven-development' \
  --field 'names[]=observability' \
  --field 'names[]=enterprise-engineering' \
  --field 'names[]=ai-governance' \
  --silent && success "Tópicos adicionados." \
  || warn "Não foi possível adicionar tópicos."

# ── Limpeza ───────────────────────────────────────────────────
rm -rf "$WORK_DIR"

# ── Sumário ───────────────────────────────────────────────────
echo ""
echo -e "${GREEN}════════════════════════════════════════════════════${NC}"
echo -e "${GREEN} Repositório criado com sucesso!${NC}"
echo -e "${GREEN}════════════════════════════════════════════════════${NC}"
echo -e "  URL:      https://github.com/${FULL_REPO}"
echo -e "  Clone:    gh repo clone ${FULL_REPO}"
echo -e "  Skills:   12 skills em $(find "${SKILLS_SOURCE_DIR}" -name 'SKILL.md' | wc -l | tr -d ' ') arquivos SKILL.md"
echo ""
