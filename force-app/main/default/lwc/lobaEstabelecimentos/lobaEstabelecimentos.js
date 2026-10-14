import { LightningElement, api, wire } from "lwc";
import { gql, graphql } from "lightning/graphql";

// Lightning has no related list for child Accounts, so this lists them for an Entidade.
const COLUMNS = [
  {
    label: "Nome",
    fieldName: "url",
    type: "url",
    typeAttributes: { label: { fieldName: "nome" }, target: "_self" }
  },
  { label: "Tipo", fieldName: "tipo" },
  { label: "Potencial", fieldName: "potencial", initialWidth: 100 },
  { label: "Perfil", fieldName: "perfil", wrapText: true },
  {
    label: "Distância (km)",
    fieldName: "distancia",
    type: "number",
    initialWidth: 130,
    typeAttributes: { maximumFractionDigits: 1 }
  }
];

export default class LobaEstabelecimentos extends LightningElement {
  @api recordId;

  columns = COLUMNS;
  rows = [];
  total = 0;
  error;
  loaded = false;

  @wire(graphql, {
    query: gql`
      query Estabelecimentos($parentId: ID) {
        uiapi {
          query {
            Account(
              where: { ParentId: { eq: $parentId } }
              orderBy: { Name: { order: ASC } }
              first: 200
            ) {
              edges {
                node {
                  Id
                  Name {
                    value
                  }
                  LOBA_Tipo_Estabelecimento__c {
                    value
                    displayValue
                  }
                  LOBA_Potencial__c {
                    value
                  }
                  LOBA_Perfil__c {
                    value
                  }
                  LOBA_Distancia_Armazem_km__c {
                    value
                  }
                }
              }
              totalCount
            }
          }
        }
      }
    `,
    variables: "$variables"
  })
  wiredEstabelecimentos({ data, errors }) {
    if (data) {
      const result = data.uiapi.query.Account;
      this.rows = result.edges.map(({ node }) => ({
        Id: node.Id,
        nome: node.Name.value,
        url: `/lightning/r/Account/${node.Id}/view`,
        tipo:
          node.LOBA_Tipo_Estabelecimento__c.displayValue ??
          node.LOBA_Tipo_Estabelecimento__c.value,
        potencial: node.LOBA_Potencial__c.value,
        perfil: node.LOBA_Perfil__c.value,
        distancia: node.LOBA_Distancia_Armazem_km__c.value
      }));
      this.total = result.totalCount;
      this.error = undefined;
      this.loaded = true;
    } else if (errors) {
      this.error = errors;
      this.rows = [];
      this.loaded = true;
    }
  }

  get variables() {
    return { parentId: this.recordId };
  }

  get title() {
    return this.loaded && !this.error
      ? `Estabelecimentos (${this.total})`
      : "Estabelecimentos";
  }

  get hasRows() {
    return this.rows.length > 0;
  }

  get isEmpty() {
    return this.loaded && !this.error && this.rows.length === 0;
  }
}
