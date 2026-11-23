import { LightningElement, api, wire } from "lwc";
import getSummary from "@salesforce/apex/LOBA_AIConsumptionController.getSummary";

const COLUMNS = [
  {
    label: "Date and time",
    fieldName: "occurredAt",
    type: "date",
    typeAttributes: {
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit"
    }
  },
  { label: "Quote", fieldName: "quoteNumber", type: "text" },
  { label: "Estimated tokens", fieldName: "tokens", type: "number" },
  { label: "Estimated Flex Credits", fieldName: "credits", type: "number" },
  { label: "Observed actions", fieldName: "actions", type: "number" },
  { label: "Status", fieldName: "status", type: "text" },
  { label: "Method", fieldName: "method", type: "text" }
];

export default class LobaAIConsumption extends LightningElement {
  @api recordId;
  data;
  error;
  columns = COLUMNS;

  @wire(getSummary, { opportunityId: "$recordId" })
  wiredSummary({ data, error }) {
    if (data) {
      this.data = data;
      this.error = undefined;
    } else if (error) {
      this.data = undefined;
      this.error =
        error.body?.message ||
        "The AI consumption information could not be loaded.";
    }
  }

  get rows() {
    return (this.data?.events || []).map((event) => ({
      Id: event.Id,
      occurredAt: event.LOBA_Occurred_At__c,
      quoteNumber: event.LOBA_Quote__r?.QuoteNumber || "",
      tokens: event.LOBA_Estimated_Total_Tokens__c,
      credits: event.LOBA_Estimated_Flex_Credits__c,
      actions: event.LOBA_Observed_Action_Count__c,
      status: event.LOBA_Status__c,
      method: event.LOBA_Method_Version__c
    }));
  }

  get hasRows() {
    return this.rows.length > 0;
  }
}
