# Deploy das correções R01–R05 — 28 de outubro de 2026

**Resultado: instalado e verificado em LobaOrg.** Autorização do responsável: «faz o deploy».

| Item             | Evidência                                                                               |
| ---------------- | --------------------------------------------------------------------------------------- |
| Org              | LobaOrg / Loba, Developer Edition, `00Dbm000013VMDJEA4`                                 |
| Pacote           | `manifest/loba-riscos-r01-r05.xml`, API 67.0                                            |
| Deploy           | `0Afbm00000lYAekCAG`                                                                    |
| Resultado        | `Succeeded`, `success=true`, **`checkOnly=false`**                                      |
| Componentes      | 48 contabilizados no resultado final, zero erros                                        |
| Testes do deploy | 70 classes selecionadas, **650/650 testes aprovados**, zero falhas                      |
| Cobertura        | 13 componentes Apex produtivos, mínimo **86,60%**, máximo 100%; sem avisos de cobertura |

O pacote local manteve os hashes dos 79 ficheiros verificados na validação aprovada de 27 de outubro. A tentativa de quick deploy do ID anterior foi recusada pela Salesforce com `CannotQuickDeployError`; por isso foi usado o deploy normal, com nova execução integral dos testes e rollback em caso de falha. A tentativa rápida não instalou alterações.

## Verificação após a instalação

- Recuperados os metadados instalados para um ZIP separado, sem sobrepor o código local. O corpo das **28 classes e dos dois triggers** corresponde ao pacote aprovado, normalizando apenas BOM, finais de linha e espaço exterior ao ficheiro.
- Regra `Quote.LOBA_Criacao_Exige_Rascunho` ativa, com fórmula igual à preparada.
- `LOBA_Falha_Tecnica__c` com partilha interna e externa **Private**.
- `LOBA_Administrar_Falhas` com leitura dos diagnósticos, sem Create/Edit/Delete/Modify All; os dez campos técnicos têm leitura e não concedem edição.
- Verificação nativa na sessão de **Fábio Fonseca**: `FeatureManagement.checkPermission('LOBA_Importar_Historico') = true`.
- Uma concessão dessa custom permission, exclusivamente em `LOBA_Carga_Dados`; uma atribuição desse permission set, a Fábio. Nenhuma atribuição de `LOBA_Administrar_Falhas`.
- A verificação Apex pós-deploy executou **zero instruções DML**. Não foram importadas propostas, enviados avisos operacionais, executadas recuperações nem publicados agentes.

O permission set técnico está criado e permanece sem atribuições, conforme o âmbito autorizado. A atribuição a um administrador e qualquer recuperação operacional são decisões próprias. Os procedimentos e limites estão em [Operação das falhas técnicas](operacao-falhas-tecnicas-2026-10-27.md); as decisões e a implementação estão no [registo das correções](correcoes-riscos-2026-10-27.md).

## Evidência local

- `.sf/loba-riscos-deploy-report-20261028.json`: resultado Metadata API do deploy efetivo.
- `.sf/loba-riscos-deploy-summary-20261028.json`: resumo do resultado, cobertura e verificações.
- `.sf/loba-riscos-postdeploy-readonly-result-20261028.json`: verificação efetiva das permissões; execução Apex concluída, sem DML.
- `.sf/loba-riscos-postdeploy-org/unpackaged.zip`: metadados recuperados após instalação.
- `.sf/loba-riscos-postdeploy-metadata-verification.json`: comparação do código e controlos declarativos.
- `.sf/loba-riscos-before-org/unpackaged.zip`: cópia anterior dos 16 componentes existentes, obtida em 27 de outubro; não é uma reposição automática.

As distinções entre validação e instalação e os requisitos de cobertura seguem a documentação oficial de [Monitor Deployments](https://help.salesforce.com/s/articleView?id=sf.deploy_monitoring.htm&language=en_US&type=5). Este registo comprova a instalação e as verificações indicadas; não substitui testes conversacionais de agentes nem comprova entrega de emails a destinatários reais.

---

_Nota (repositório, 2026-10-28): registo escrito pelo ChatGPT na sua cópia de trabalho e trazido para aqui por Fábio. Os dois documentos ligados acima, o manifesto `loba-riscos-r01-r05.xml` e a evidência em `.sf/` ficaram nessa cópia e não estão no repositório. O código instalado foi recuperado da org e está em `force-app` (manifestos `passo5` e `passo7`); a revisão face às regras de negócio está em `docs/passo7/build-notes.md`, secção «ChatGPT's R01–R05»._
