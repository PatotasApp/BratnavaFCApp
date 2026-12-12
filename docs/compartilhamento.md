# Compartilhamento por link

## Links

Base: `SHARE_URL` (config/*.json), servido pelo Cloudflare Pages (projeto do BratnavaFCFront).
dev = `https://open-dev.patotasapp.com.br`, prod = `https://open.patotasapp.com.br`.

### Domínios (DNS na HostGator, CNAMEs)

| Subdomínio | Uso | Destino |
|---|---|---|
| `open-dev` / `open` | Links compartilhados | Cloudflare Pages `app-frontend-web-dev` (branch `develop`) / `app-frontend-web` (`main`) |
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

Os caminhos são os mesmos no site (`src/share/shareLinks.ts`) e no app (`lib/core/share/share_links.dart`).

## Abrir no app

Os arquivos de verificação são estáticos e ficam no BratnavaFCFront, em `public/.well-known/`.
O mesmo arquivo serve os dois domínios e lista os dois apps; quem separa os ambientes é o app,
que só reivindica o próprio host. Por isso um link de dev nunca abre o app de prod, e vice-versa.

- **Android (App Links):** `AndroidManifest.xml` tem um intent-filter `autoVerify` com o host do flavor
  (`manifestPlaceholders["shareHost"]` no `build.gradle.kts`). O `assetlinks.json` lista
  `br.com.patotasapp` e `br.com.patotasapp.dev` com os SHA-256 das chaves que assinam cada um. Ao trocar
  de chave, conferir na Play Console (Integridade do app → Assinatura do app).
- **iOS (Universal Links):** o `apple-app-site-association` lista `2PY7CL62VG.br.com.patotasapp` e
  `2PY7CL62VG.br.com.patotasapp.dev`. O app pede o domínio nos entitlements: `Runner.entitlements`
  (prod, `applinks:open.patotasapp.com.br`) e `Runner-dev.entitlements` (config `Release-dev`,
  `applinks:open-dev.patotasapp.com.br`). Exige *Associated Domains* ligado nos dois App IDs
  (Apple Developer).
- Sem o app, o site manda o celular para a loja (Google Play ou App Store) antes de carregar a página
  (BratnavaFCFront `src/share/storeRedirect.ts`). No computador e em dev abre a página pública.
- Ao trocar o domínio de um ambiente, mudar juntos `SHARE_URL`, `shareHost` e o `applinks:` do iOS.

## No app

- Link aberto sem login fica guardado (`PendingShareLink`) e abre depois do login.
- Integrante: o app troca para a patota do link e abre a tela interna. Os demais veem só o aviso.
