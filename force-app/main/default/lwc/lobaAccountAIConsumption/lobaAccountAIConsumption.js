import { LightningElement, api, wire } from "lwc";
import getSummary from "@salesforce/apex/LOBA_AccountAIConsumptionController.getSummary";

const OPPORTUNITY_COLUMN = {
  label: "Opportunity",
  fieldName: "opportunityUrl",
  type: "url",
  typeAttributes: { label: { fieldName: "opportunityName" }, target: "_self" }
};

const ESTABLISHMENT_COLUMN = {
  label: "Estabelecimento",
  fieldName: "establishmentUrl",
  type: "url",
  typeAttributes: { label: { fieldName: "establishmentName" }, target: "_self" }
};

const METRIC_COLUMNS = [
  {
    label: "Estimated central tokens",
    fieldName: "estimatedTotalTokens",
    type: "number",
    typeAttributes: { maximumFractionDigits: 0 }
  },
  {
    label: "Estimated Flex Credits",
    fieldName: "estimatedFlexCredits",
    type: "number",
    typeAttributes: { maximumFractionDigits: 2 }
  },
  {
    label: "Estimated total action cost (€)",
    fieldName: "estimatedActionCostEur",
    type: "currency",
    typeAttributes: {
      currencyCode: "EUR",
      currencyDisplayAs: "symbol",
      minimumFractionDigits: 2,
      maximumFractionDigits: 2
    }
  },
  {
    label: "Interactions accounted for",
    fieldName: "interactions",
    type: "number",
    typeAttributes: { maximumFractionDigits: 0 }
  },
  {
    label: "Observed business actions",
    fieldName: "observedActions",
    type: "number",
    typeAttributes: { maximumFractionDigits: 0 }
  },
  {
    label: "Last calculated",
    fieldName: "lastUpdated",
    type: "date",
    typeAttributes: {
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit"
    }
  }
];

export default class LobaAccountAIConsumption extends LightningElement {
  @api recordId;
  data;
  error;

  @wire(getSummary, { accountId: "$recordId" })
  wiredSummary({ data, error }) {
    if (data) {
      this.data = data;
      this.error = undefined;
    } else if (error) {
      this.data = undefined;
      this.error =
        error.body?.message ||
        "The Account AI consumption information could not be loaded.";
    }
  }

  get description() {
    return this.data?.isEntity
      ? "Estimated AI consumption across Opportunities belonging to this Entity’s Estabelecimentos."
      : "Estimated AI consumption across Opportunities belonging to this Estabelecimento.";
  }

  get columns() {
    return this.data?.isEntity
      ? [OPPORTUNITY_COLUMN, ESTABLISHMENT_COLUMN, ...METRIC_COLUMNS]
      : [OPPORTUNITY_COLUMN, ...METRIC_COLUMNS];
  }

  get rows() {
    return (this.data?.opportunitySummaries || []).map((row) => ({
      ...row,
      opportunityUrl: `/lightning/r/Opportunity/${row.opportunityId}/view`,
      establishmentUrl: `/lightning/r/Account/${row.establishmentId}/view`
    }));
  }

  get hasRows() {
    return this.rows.length > 0;
  }
}
