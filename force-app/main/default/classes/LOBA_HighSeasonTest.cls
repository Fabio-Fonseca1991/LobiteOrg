/**
 * Tests for LOBA_HighSeason, with a fixed reference day (15 October 2026).
 */
@IsTest
private class LOBA_HighSeasonTest {
  private static final Date TODAY = Date.newInstance(2026, 10, 15);

  @IsTest
  static void shouldCountToNextSummer_WhenSeasonIsJuneToSeptember() {
    Assert.areEqual(
      TODAY.daysBetween(Date.newInstance(2027, 6, 1)),
      LOBA_HighSeason.daysUntil('Junho;Julho;Agosto;Setembro', TODAY),
      'Days to 1 June 2027'
    );
  }

  @IsTest
  static void shouldCountToTheNearestBlock_WhenSeasonHasTwoBlocks() {
    Assert.areEqual(
      TODAY.daysBetween(Date.newInstance(2026, 12, 1)),
      LOBA_HighSeason.daysUntil('Julho;Agosto;Dezembro', TODAY),
      'December comes before July'
    );
  }

  @IsTest
  static void shouldCountToNextYear_WhenInsideTheSeason() {
    Assert.areEqual(
      TODAY.daysBetween(Date.newInstance(2027, 10, 1)),
      LOBA_HighSeason.daysUntil('Outubro;Novembro', TODAY),
      'Inside the season: the next one starts in October 2027'
    );
  }

  @IsTest
  static void shouldReturnNull_WhenOpenAllYear() {
    Assert.isNull(
      LOBA_HighSeason.daysUntil(
        'Janeiro;Fevereiro;Marco;Abril;Maio;Junho;Julho;Agosto;Setembro;Outubro;Novembro;Dezembro',
        TODAY
      ),
      'Every month is high season'
    );
  }

  @IsTest
  static void shouldReturnNull_WhenNoMonths() {
    Assert.isNull(LOBA_HighSeason.daysUntil(null, TODAY), 'No months');
  }

  @IsTest
  static void shouldBeInSeason_WhenMonthIsListed() {
    Assert.isTrue(
      LOBA_HighSeason.isInSeason('Junho;Julho', Date.newInstance(2027, 7, 10)),
      'July is high season'
    );
  }

  @IsTest
  static void shouldBeOutOfSeason_WhenMonthIsNotListed() {
    Assert.isFalse(
      LOBA_HighSeason.isInSeason('Junho;Julho', Date.newInstance(2027, 3, 1)),
      'March is low season'
    );
    Assert.isFalse(LOBA_HighSeason.isInSeason(null, TODAY), 'No months');
    Assert.isFalse(LOBA_HighSeason.isInSeason('Junho', null), 'No day');
  }

  @IsTest
  static void shouldReturnNull_WhenMonthsAreUnknown() {
    Assert.isNull(
      LOBA_HighSeason.daysUntil('Verão', TODAY),
      'Not a LOBA_Meses value'
    );
  }
}
