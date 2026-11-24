/**
 * Test fixture, never packaged. Gated by the marker in LOBA_Fixture_QuoteAcao: it does nothing for any other Quote.
 */
trigger LOBA_Fixture_QuoteTrigger on Quote(after update) {
  LOBA_Fixture_QuoteAcao.run(Trigger.new);
}
