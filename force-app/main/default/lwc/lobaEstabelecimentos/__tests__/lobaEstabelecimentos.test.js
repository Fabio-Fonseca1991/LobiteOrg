import { createElement } from "lwc";
import LobaEstabelecimentos from "c/lobaEstabelecimentos";
import { graphql } from "lightning/graphql";

const ENTIDADE_ID = "001000000000001AAA";

function node(id, name, tipo, potencial, perfil, km) {
  return {
    node: {
      Id: id,
      Name: { value: name },
      LOBA_Tipo_Estabelecimento__c: { value: tipo, displayValue: tipo },
      LOBA_Potencial__c: { value: potencial },
      LOBA_Perfil__c: { value: perfil },
      LOBA_Distancia_Armazem_km__c: { value: km }
    }
  };
}

const TWO_SITES = {
  uiapi: {
    query: {
      Account: {
        edges: [
          node(
            "001000000000002AAA",
            "Pousada de Viseu",
            "Pousada",
            "A",
            "Pousada · grupo · todo o ano · Centro",
            239.4
          ),
          node(
            "001000000000003AAA",
            "Pousada Mosteiro de Guimarães",
            "Pousada",
            "A",
            "Pousada · grupo · todo o ano · Norte",
            null
          )
        ],
        totalCount: 2
      }
    }
  }
};

const NO_SITES = {
  uiapi: { query: { Account: { edges: [], totalCount: 0 } } }
};

function flush() {
  return Promise.resolve();
}

function mount() {
  const element = createElement("c-loba-estabelecimentos", {
    is: LobaEstabelecimentos
  });
  element.recordId = ENTIDADE_ID;
  document.body.appendChild(element);
  return element;
}

describe("c-loba-estabelecimentos", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("queries the child accounts of the current record", async () => {
    mount();
    graphql.emit(TWO_SITES);
    await flush();
    expect(graphql.getLastConfig().variables).toEqual({
      parentId: ENTIDADE_ID
    });
  });

  it("shows one row per establishment with a link to the record", async () => {
    const element = mount();
    graphql.emit(TWO_SITES);
    await flush();

    const table = element.shadowRoot.querySelector("lightning-datatable");
    expect(table.data).toHaveLength(2);
    expect(table.data[0]).toMatchObject({
      Id: "001000000000002AAA",
      nome: "Pousada de Viseu",
      url: "/lightning/r/Account/001000000000002AAA/view",
      tipo: "Pousada",
      potencial: "A",
      distancia: 239.4
    });
    expect(table.data[1].distancia).toBeNull();
  });

  it("puts the count in the card title", async () => {
    const element = mount();
    graphql.emit(TWO_SITES);
    await flush();
    expect(element.shadowRoot.querySelector("lightning-card").title).toBe(
      "Estabelecimentos (2)"
    );
  });

  it("shows an empty message when the entity has no establishments", async () => {
    const element = mount();
    graphql.emit(NO_SITES);
    await flush();

    expect(element.shadowRoot.querySelector("lightning-datatable")).toBeNull();
    expect(
      element.shadowRoot.querySelector('[data-id="vazio"]').textContent
    ).toBe("Esta entidade ainda não tem estabelecimentos.");
  });

  it("shows an error message when the query fails", async () => {
    const element = mount();
    graphql.emitErrors([{ message: "boom" }]);
    await flush();

    expect(element.shadowRoot.querySelector("lightning-datatable")).toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="erro"]')).not.toBeNull();
  });
});
