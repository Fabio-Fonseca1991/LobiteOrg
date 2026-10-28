/** Keeps manual account/type changes consistent with existing quote gifts. */
trigger LOBA_OpportunityTrigger on Opportunity(after update) {
  LOBA_OfertaValidator.afterOpportunities(Trigger.new, Trigger.oldMap);
}
