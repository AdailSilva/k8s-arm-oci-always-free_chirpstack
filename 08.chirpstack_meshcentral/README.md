# ChirpStack - MeshCentral

Suporte remoto self-hosted ([MeshCentral](https://github.com/Ylianst/MeshCentral)) publicado em
`https://mesh-chirpstack.adailsilva.com.br`, no namespace `chirpstack-meshcentral`: acesso remoto às máquinas dos
clientes pelo navegador, com o instalador de agente identificado como ChirpStack.

Usa a imagem oficial (`ghcr.io/ylianst/meshcentral`, multi-arch com arm64) — não há build próprio.

## Implantação

Mesmo modelo dos demais sistemas do repositório:

| Quem | O quê |
|---|---|
| **Pipeline** (`main.yml`, job *ChirpStack - MeshCentral*) | Namespace, diretório no FSS, StorageClass/PV/PVC, Secret, Service e Ingress; depois espera o ArgoCD e testa o HTTPS |
| **ArgoCD** (Application `chirpstack-meshcentral`, automática, `selfHeal`) | ConfigMap + Deployment, a partir da `kustomization.yaml` |

O job roda quando muda algo em `08.chirpstack_meshcentral/` ou em `gitops/apps/chirpstack-meshcentral.yaml`,
ou pelo *Run workflow* com `target=chirpstack-meshcentral`. Como os outros deploys, passa pela aprovação
(environment `producao`) e falha com aviso se o namespace estiver pausado
(`bash ~/Apps/OracleCloud/00.Useful/05_ns_toggle.sh chirpstack-meshcentral resume`).

**Versão / rollback:** o `newTag` em [`kubernetes/kustomization.yaml`](kubernetes/kustomization.yaml)
é o único lugar da versão (tags em https://github.com/Ylianst/MeshCentral/pkgs/container/meshcentral).

## Estrutura

```
08.chirpstack_meshcentral/
├── README.md
└── kubernetes/
    ├── 00.UsefulScripts/
    │   ├── 01.deploy_full_chirpstack-meshcentral_script.sh        # deploy à mão, na mesma ordem do pipeline
    │   ├── 02.destroy_full_chirpstack-meshcentral_script.sh       # remove app/Service/Ingress, mantém os dados
    │   ├── 03.gerar_segredos_chirpstack-meshcentral_script.sh     # Secret com o SESSION_KEY (nunca impresso)
    │   ├── 04.criar_administrador_chirpstack-meshcentral_script.sh # primeiro administrador (senha pedida no terminal)
    │   └── 05.garantir_diretorio_fss_chirpstack-meshcentral_script.sh # cria o diretório no FSS com um pod temporário
    ├── 01.create__Namespace.yaml
    ├── 02.chirpstack-meshcentral__StorageClass__PersistentVolume__PersistentVolumeClaim.yaml  # FSS, 2Gi, Retain
    ├── 03.chirpstack-meshcentral__ConfigMap.yaml       # config.json-semente (sessionKey vem do Secret)
    ├── 04.chirpstack-meshcentral__Deployment.yaml      # 1 réplica, Recreate
    ├── 05.chirpstack-meshcentral__Service.yaml
    ├── 06.chirpstack-meshcentral__Ingress.yaml         # TLS pelo cert-manager (letsencrypt-prod)
    ├── tema/chirpstack.css                       # aparência da marca
    └── kustomization.yaml                         # o que o ArgoCD aplica + versão da imagem + tema
```

## Dados

Um único volume no OCI FSS (`/FileSystem-K8S/chirpstack-meshcentral-data`, PV com `Retain`), em subpastas:

| Subpasta | Conteúdo |
|---|---|
| `meshcentral-data` | `config.json`, banco NeDB e certificados |
| `meshcentral-files` | arquivos enviados nas sessões |
| `meshcentral-backups` | backups automáticos (a cada 24 h, mantidos por 10 dias) |

O `config.json` do volume é regravado a cada subida do pod a partir do ConfigMap
(`03.chirpstack-meshcentral__ConfigMap.yaml`), que é a fonte da configuração; só o `sessionKey` do volume é
preservado. Ajuste feito à mão no volume se perde, e a cópia anterior fica em `config.json.anterior`. Ao mudar o
ConfigMap, troque também a anotação `meshcentral/config` do Deployment, que reinicia o pod. Se o endereço
público (`cert`/`certUrl`) mudar, os agentes já instalados precisam ser reinstalados.

## Aparência

A interface moderna do MeshCentral (`siteStyle: 3`) usa o tema da marca, em `kubernetes/tema/chirpstack.css`:
cores, login e logo de `brand/BRAND.md`, claro e escuro. O kustomize gera um ConfigMap com o arquivo e o Deployment
o monta em `meshcentral-web/public/styles`. É só CSS: ao atualizar a versão do MeshCentral, confira as telas.
O idioma segue o navegador; para fixar, use *Minha conta → Configurações de idioma*.

## Consentimento na estação

Toda conexão (tela, terminal ou arquivos) pede autorização a quem está no computador e mostra a barra
de privacidade enquanto durar. Sem resposta em 60 segundos, ou sem ninguém no computador, a conexão é
recusada. Vem do `config.json` (`userConsentFlags`).

## Primeiro acesso

Até existir a primeira conta, a tela de login mostra "Create one", e **quem criar essa conta vira
administrador**: rode o script abaixo logo depois do primeiro deploy.

O auto-cadastro está desligado (`newAccounts: false`). Depois do primeiro deploy, crie o administrador:

```bash
bash 08.chirpstack_meshcentral/kubernetes/00.UsefulScripts/04.criar_administrador_chirpstack-meshcentral_script.sh
```

## Deploy e remoção à mão

```bash
bash 08.chirpstack_meshcentral/kubernetes/00.UsefulScripts/01.deploy_full_chirpstack-meshcentral_script.sh
```

```bash
bash 08.chirpstack_meshcentral/kubernetes/00.UsefulScripts/02.destroy_full_chirpstack-meshcentral_script.sh
```

O destroy mantém PVC, PV, Secret e namespace. Com a Application ativa, o ArgoCD recria ConfigMap e
Deployment: pause o namespace antes (`bash ~/Apps/OracleCloud/00.Useful/05_ns_toggle.sh chirpstack-meshcentral pause`).
