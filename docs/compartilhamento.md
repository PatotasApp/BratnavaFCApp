# Compartilhamento por link

## Links

Base: `SHARE_URL` (config/*.json), servido pela API (Fly.io).
dev = `https://open-dev.patotasapp.com.br`, prod = `https://open.patotasapp.com.br`.

### Domínios (DNS na HostGator, CNAMEs)

| Subdomínio | Uso | Destino |
|---|---|---|
| `open-dev` / `open` | Links compartilhados | Fly.io `development-env` / `production-env`, como a API (certificado em *Certificates* de cada app) |
| `app-dev` / `app` | Versão web do sistema | Mesmos projetos do Pages |
| `api-dev` / `api` | API | Fly.io `development-env` / `production-env` (certificado em *Certificates*; o CNAME aponta para o alvo único que o Fly gera) |

Os endereços antigos (`*.pages.dev`, `*.fly.dev`) continuam respondendo.

| Conteúdo | Caminho | Quem vê |
|---|---|---|
| Perfil | `/perfil/{userId}` | Vitrine, conforme a privacidade da pessoa (nível novo "Qualquer pessoa com o link") e bloqueios |
| Patota | `/patota/{groupId}` | Vitrine, se o admin deixou a página pública ligada (padrão) |
| Partida | `/partida/{matchId}` | Só integrante |
| Votação de MVP | `/votacao/{matchId}` | Só integrante |
| Campeonato | `/campeonato/{id}` | Só integrante |
| Enquete/evento | `/enquete/{pollId}` | Só integrante |

Os caminhos são os mesmos no app (`lib/core/share/share_links.dart`) e na API (`AppLinksController.SharePaths`).

## Abrir no app

A API publica os arquivos de verificação (`AppLinksController`), um ambiente por host:
`open-dev.*`/`api-dev.*` autorizam só `br.com.patotasapp.dev`, os demais só `br.com.patotasapp`.
Por isso um link de dev nunca abre o app de prod, e vice-versa.

- **Android (App Links):** `AndroidManifest.xml` tem um intent-filter `autoVerify` com o host do flavor
  (`manifestPlaceholders["shareHost"]` no `build.gradle.kts`). A API serve `/.well-known/assetlinks.json`
  com os SHA-256 de `AppLinksController.Fingerprints`. Ao trocar de chave, conferir na Play Console
  (Integridade do app → Assinatura do app).
- **iOS (Universal Links):** a API serve `/.well-known/apple-app-site-association`. O app pede o domínio
  nos entitlements: `Runner.entitlements` (prod, `applinks:open.patotasapp.com.br`) e
  `Runner-dev.entitlements` (config `Release-dev`, `applinks:open-dev.patotasapp.com.br`). Exige
  *Associated Domains* ligado nos App IDs `br.com.patotasapp` e `br.com.patotasapp.dev` (Apple Developer).
- Sem o app, a API redireciona o link para a loja do aparelho (prod) ou para o site (dev).
- Ao trocar o domínio de um ambiente, mudar juntos `SHARE_URL`, `shareHost`, o `applinks:` do iOS
  e o DNS/certificado no Fly.

## No app

- Link aberto sem login fica guardado (`PendingShareLink`) e abre depois do login.
- Integrante: o app troca para a patota do link e abre a tela interna. Os demais veem só o aviso.
