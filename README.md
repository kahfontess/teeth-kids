# Teeth Kids — revisão local

Protótipo acadêmico de aplicativo para registrar uma solicitação, anexar imagens opcionais, consultar referências e avaliar o fluxo. Esta revisão mantém **Flutter/Dart** na interface e acrescenta uma **API local em Node.js 24 com SQLite** para testar o percurso sem acessar o Firebase compartilhado do trabalho original.

**Situação:** código em revisão, execução local. Não há demonstração online. O aplicativo não agenda consultas, não contata dentistas e não presta orientação ou atendimento odontológico. Use dados e imagens fictícios.

## Origem e autoria

O ponto de partida é [matheuspaiva3/teeth_kids_flutter](https://github.com/matheuspaiva3/teeth_kids_flutter), commit `86476d5ff4b8e36974a548a51fb59ce3d9b4789b`. O README original descreve a aplicação da parte do socorrista. O histórico disponível identifica os colaboradores **matheuspaiva3** e **Pimegonho**. A revisão e a documentação são mantidas por **Carlos Fontes**; isso não transforma a autoria do projeto acadêmico original em trabalho individual.

O original foi preservado separadamente. `docs/original-client/` contém os arquivos Dart anteriores mais relevantes para comparar o fluxo. Não foi encontrada uma licença no material consultado; não se atribui aqui uma licença permissiva aos arquivos de terceiros.

## O que esta versão faz

1. Inicia uma sessão anônima local de teste.
2. Valida nome, endereço fictício e telefone de teste.
3. Captura, revisa e remove até três imagens opcionais JPEG/PNG de até 1 MB cada. O fluxo continua sem câmera.
4. Envia a solicitação e suas imagens na mesma transação SQLite, aguardando a confirmação antes de avançar.
5. Exibe o protocolo e duas referências explicitamente fictícias. A seleção é registrada somente no banco local.
6. Salva duas notas de 1 a 5 e comentários opcionais, encerrando a sessão ao concluir.

O mesmo identificador de envio com o mesmo conteúdo retorna o registro existente. Conteúdo diferente com o identificador já utilizado gera conflito, evitando sobrescrever um envio anterior. As avaliações também são idempotentes. Falhas de rede permanecem visíveis e não produzem uma tela de sucesso prematura.

## Tecnologias e organização

| Parte | Implementação |
| --- | --- |
| Interface | Flutter 3.50 / Dart 3.14, Material 3 |
| Câmera | `camera` 0.12.2; permissão solicitada ao abrir a captura |
| HTTP | `http` 1.6.0, sessão em memória e limite de tempo |
| API | Node.js 24, módulos HTTP/crypto nativos, sem dependências npm |
| Persistência | `node:sqlite`, transações, parâmetros SQL e chaves estrangeiras |
| Verificação | Node test runner, Flutter Test e análise estática no GitHub Actions |

`lib/domain.dart` reúne os dados e validações; `lib/local_api.dart` implementa o contrato HTTP; `lib/screens/` contém as etapas; `server/` mantém o banco, a API e os testes de integração. A interface depende de `DentalService`, permitindo testar erros e respostas pendentes sem uma conta externa.

## Rodar no VS Code

Requisitos: **Node.js 24** e **Flutter 3.50.0**, com Dart 3.14. Android exige SDK 36, Java 17 e emulador Android API 24 ou superior. Abra esta pasta no VS Code com as extensões Flutter/Dart.

No primeiro terminal:

```sh
node server/index.mjs
```

No segundo terminal:

```sh
flutter pub get
flutter run -d chrome
```

A API escuta somente em `127.0.0.1:18091`. O banco é criado em `.local/teeth-kids.sqlite`, fora do Git. O cliente web usa `http://127.0.0.1:18091`; o emulador Android usa `http://10.0.2.2:18091`, o endereço do computador anfitrião visto pelo emulador.

```sh
flutter run -d <id-do-emulador>
```

Uma porta diferente pode ser configurada com `PORT` no servidor e `--dart-define=TEETH_API_URL=http://127.0.0.1:PORTA` no cliente. Somente endereços de loopback são aceitos. Celulares físicos e acesso pela rede não estão habilitados nesta revisão. A configuração Android permite HTTP local apenas na variante debug. Os projetos Apple/desktop históricos ainda precisam de validação própria.

## Testes e verificação

```sh
node --test server/service.test.mjs
flutter analyze
flutter test
flutter build web
```

Os **oito testes de API e entrega da interface passaram localmente em 01/12/2026**, com requisições HTTP reais e SQLite: autenticação/expiração, limites e formatos, reenvios simultâneos, isolamento entre sessões e imagens, transições de avaliação, persistência após reiniciar e rejeição de origens/hosts indevidos.

Os **oito testes Flutter**, a análise estática e a compilação web passaram no [workflow 46636277813](https://github.com/kahfontess/teeth-kids/actions/runs/46636277813), em 01/12/2026. Eles cobrem validações, contrato HTTP, espera pela confirmação, bloqueio de cliques duplicados, preservação do formulário após falha e exigência das duas avaliações. O arquivo de dependências pubspec.lock foi recuperado desse mesmo build.

No Windows, o SDK conseguiu formatar o código, mas a resolução das dependências não terminou; a validação Flutter foi feita no Linux pelo GitHub Actions. A compilação Android debug, a análise estática, os oito testes Flutter, os oito testes de API/entrega local e a compilação web passaram no [workflow 46642075772](https://github.com/kahfontess/teeth-kids/actions/runs/46642075772), no commit `6bbdd15`. A câmera em hardware e a interface visual em Android permanecem pendentes.

## Mudanças em relação ao protótipo

O original dependia de Firebase Auth/Firestore/Storage e mapas. Foram encontrados envios sem `await`, navegação anterior ao término das imagens e estados de erro ausentes. Esta revisão substitui a infraestrutura compartilhada pelo serviço local, implementa estados de carregamento/erro, verifica disponibilidade da câmera e descarta seus recursos ao sair.

Configurações antigas de Firebase, chaves de mapas, bancos, imagens de teste e credenciais não fazem parte do repositório. A página de referência informa que mapas estão inativos; não simula geolocalização real. Sessões expiram em oito horas, os tokens são guardados como hash no servidor e os registros só são consultáveis pela sessão proprietária. Isso é uma base de testes local, não uma arquitetura clínica pronta para produção.

Uma integração real futura requer configuração de infraestrutura, autenticação apropriada, regras de acesso, política de retenção, validação de uploads e revisão do tratamento de informações sensíveis. Nenhuma dessas integrações foi publicada nesta etapa.


No VS Code, as tarefas de API e testes usam `node scripts/run.mjs server` e `node scripts/run.mjs test`. O iniciador seleciona Node 24 instalado ou o runtime local do Codex quando disponível. Em outra máquina, instale Node 24 ou informe `NODE24_PATH`; caminhos pessoais não são gravados no repositório.


## Abrir a interface compilada localmente

Nesta cópia entregue, uma compilação Flutter web aprovada no GitHub Actions foi instalada em `.local/web`, fora do Git e separada do banco. Execute na raiz:

```sh
node scripts/run.mjs server
```

Abra **http://127.0.0.1:18091/**.

A mesma porta entrega a interface Flutter real e a API local. Foram conferidos por HTTP o HTML, o inicializador Flutter, o JavaScript compilado e a saúde da API. O teste de arquivos também verifica que caminhos privados e arquivos fora da pasta pública não são entregues. Essa verificação HTTP não substitui a conferência visual num navegador.

Ao clonar o código em outro computador, a compilação ignorada pelo Git não estará presente. Gere-a com o Flutter instalado:

```sh
flutter build web --output .local/web
```

Depois inicie o servidor na raiz. Também é possível baixar o artefato web de uma execução aprovada do workflow e colocar seu conteúdo em `.local/web`. Artefatos do GitHub expiram; o código e as instruções de compilação permanecem no repositório.
